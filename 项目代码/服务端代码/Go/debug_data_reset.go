package jobsim

import (
	"context"
	"crypto/hmac"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"log/slog"
	"net"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"sync"
	"time"
)

const debugDataResetPath = "/api/debug/data-reset"

type debugResetRecord struct {
	DeploymentID string `json:"deploymentId"`
	RequestID    string `json:"requestId"`
	BearerDigest string `json:"bearerDigest"`
	RestoreEpoch int64  `json:"restoreEpoch"`
	Complete     bool   `json:"complete"`
}

// Each role and its workers use the same pause gate in an all-role test server.
type debugDataReset struct {
	codeDigest []byte
	host       string
	path       string
	roles      map[string]*App
	request    sync.Mutex
	record     debugResetRecord

	gate    sync.Mutex
	paused  bool
	ctx     context.Context
	cancel  context.CancelFunc
	resumed chan struct{}
	drained chan struct{}
	active  sync.WaitGroup
}

func ConfigureDebugDataReset(cfg *Config, codeFile string) error {
	path := filepath.Join(cfg.StateDir, "debug-data-reset.json")
	var record debugResetRecord
	info, err := os.Lstat(path)
	if err == nil {
		if !info.Mode().IsRegular() || info.Mode().Perm()&0077 != 0 || info.Size() > 2048 {
			return fmt.Errorf("invalid debug data reset checkpoint")
		}
		data, e := os.ReadFile(path)
		if e != nil || json.Unmarshal(data, &record) != nil || record.DeploymentID != cfg.DeploymentID ||
			!syncNATSID(record.RequestID) || record.RestoreEpoch < 2 || len(record.BearerDigest) != 64 {
			return fmt.Errorf("invalid debug data reset checkpoint")
		}
	} else if !os.IsNotExist(err) {
		return err
	}
	if codeFile == "" {
		if record.RequestID != "" && !record.Complete {
			return fmt.Errorf("pending debug data reset; resume with the same local test configuration")
		}
		return nil
	}
	if !cfg.LocalTestRegistration {
		return fmt.Errorf("debug data reset requires local test registration")
	}
	origin, err := url.Parse(cfg.PublicURL)
	if err != nil || origin.Scheme != "https" || origin.Host == "" {
		return fmt.Errorf("debug data reset requires a private HTTPS endpoint")
	}
	code, err := syncNATSToken(codeFile)
	if err != nil || len(code) != 64 {
		return fmt.Errorf("debug data reset requires a private file containing a 64-digit hexadecimal owner code")
	}
	if _, err = hex.DecodeString(code); err != nil {
		return fmt.Errorf("debug data reset owner code must contain 64 hexadecimal digits")
	}
	d := &debugDataReset{
		codeDigest: keyedDigest(cfg.Key, "debug-data-reset-code", []byte(code)),
		host:       origin.Host,
		path:       path,
		roles:      make(map[string]*App),
		record:     record,
	}
	if record.RequestID == "" || record.Complete {
		d.ctx, d.cancel = context.WithCancel(context.Background())
	} else {
		d.paused = true
		d.resumed = make(chan struct{})
		d.drained = make(chan struct{})
		close(d.drained)
	}
	cfg.debugDataReset = d
	return nil
}

func BindDebugDataResetRole(app *App) {
	if d := app.Config.debugDataReset; d != nil {
		d.roles[app.Role] = app
	}
}

// The persisted checkpoint already records the operator's authorized intent.
// Complete it before binding the gateway listener or restarting role workers.
func ResumeDebugDataReset(parent context.Context, gateway *App) error {
	d := gateway.Config.debugDataReset
	if d == nil || d.record.RequestID == "" || d.record.Complete {
		return nil
	}
	ctx, cancel := context.WithTimeout(parent, 25*time.Second)
	defer cancel()
	if err := d.finish(ctx, gateway); err != nil {
		return fmt.Errorf("pending debug data reset could not resume: %w", err)
	}
	return nil
}

func (d *debugDataReset) enter(parent context.Context) (context.Context, func(), <-chan struct{}) {
	d.gate.Lock()
	defer d.gate.Unlock()
	if d.paused {
		return nil, nil, d.resumed
	}
	d.active.Add(1)
	ctx, cancel := context.WithCancel(parent)
	stop := context.AfterFunc(d.ctx, cancel)
	return ctx, func() {
		stop()
		cancel()
		d.active.Done()
	}, nil
}

func (d *debugDataReset) pause() {
	d.gate.Lock()
	defer d.gate.Unlock()
	if !d.paused {
		d.paused = true
		d.resumed = make(chan struct{})
		d.drained = make(chan struct{})
		d.cancel()
		go func(drained chan struct{}) {
			d.active.Wait()
			close(drained)
		}(d.drained)
	}
}

func (d *debugDataReset) resume() {
	d.gate.Lock()
	defer d.gate.Unlock()
	d.ctx, d.cancel = context.WithCancel(context.Background())
	d.paused = false
	close(d.resumed)
}

func (a *App) withDebugResetDrain(next http.Handler) http.Handler {
	d := a.Config.debugDataReset
	if d == nil {
		return next
	}
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if a.Role == "gateway" && r.Method == http.MethodPost && r.URL.Path == debugDataResetPath {
			next.ServeHTTP(w, r)
			return
		}
		ctx, leave, _ := d.enter(r.Context())
		if leave == nil {
			writeError(w, r, fail(503, "DEBUG_RESET_PENDING", "The local test instance is being reset"))
			return
		}
		defer leave()
		next.ServeHTTP(w, r.WithContext(ctx))
	})
}

func (a *App) startRuntimeWorker(parent context.Context, fn func(context.Context)) {
	d := a.Config.debugDataReset
	if d == nil {
		go fn(parent)
		return
	}
	go func() {
		for parent.Err() == nil {
			ctx, leave, resumed := d.enter(parent)
			if leave == nil {
				select {
				case <-parent.Done():
					return
				case <-resumed:
					continue
				}
			}
			fn(ctx)
			interrupted := ctx.Err() != nil
			leave()
			if !interrupted {
				return
			}
		}
	}()
}

func (a *App) debugResetRequestBearer(r *http.Request) (string, error) {
	d := a.Config.debugDataReset
	peerHost, _, _ := net.SplitHostPort(r.RemoteAddr)
	peer := net.ParseIP(peerHost)
	if r.TLS == nil || r.Host != d.host || peer == nil || (!peer.IsLoopback() && !peer.IsPrivate()) {
		return "", fail(404, "NOT_FOUND", "API route unavailable")
	}
	value, ok := strings.CutPrefix(r.Header.Get("Authorization"), "Bearer ")
	if !ok || len(value) < 32 || len(value) > 1024 || strings.ContainsAny(value, " \t\r\n") {
		return "", fail(401, "AUTH_REQUIRED", "An active native session is required")
	}
	return value, nil
}

func (a *App) debugResetAvailability(w http.ResponseWriter, r *http.Request) error {
	if _, err := a.debugResetRequestBearer(r); err != nil {
		return err
	}
	if _, err := a.current(r); err != nil {
		return err
	}
	respond(w, 200, map[string]bool{"available": true})
	return nil
}

func (a *App) debugResetData(w http.ResponseWriter, r *http.Request) error {
	d := a.Config.debugDataReset
	bearer, err := a.debugResetRequestBearer(r)
	if err != nil {
		return err
	}
	var q struct {
		RequestID         string `json:"requestId"`
		Confirmation      string `json:"confirmation"`
		AuthorizationCode string `json:"authorizationCode"`
	}
	r.Body = http.MaxBytesReader(w, r.Body, 2048)
	decoder := json.NewDecoder(r.Body)
	decoder.DisallowUnknownFields()
	qErr := decoder.Decode(&q)
	q.RequestID = strings.ToLower(q.RequestID)
	if qErr != nil || decoder.Decode(new(any)) != io.EOF || !syncNATSID(q.RequestID) || q.Confirmation != "YES" {
		return fail(400, "INVALID_DEBUG_RESET_REQUEST", "Reset requires a valid requestId and explicit YES confirmation")
	}
	if len(q.AuthorizationCode) != 64 || !hmac.Equal(d.codeDigest, keyedDigest(a.Config.Key, "debug-data-reset-code", []byte(q.AuthorizationCode))) {
		return fail(403, "DEBUG_RESET_AUTHORIZATION_REQUIRED", "The deployment owner's reset code is required")
	}
	if !d.request.TryLock() {
		return fail(503, "DEBUG_RESET_PENDING", "A debug reset is in progress. Retry the original request")
	}
	defer d.request.Unlock()
	binding := hex.EncodeToString(keyedDigest(a.Config.Key, "debug-data-reset:"+q.RequestID, []byte(bearer)))
	if d.record.RequestID == q.RequestID {
		if !hmac.Equal([]byte(d.record.BearerDigest), []byte(binding)) {
			return fail(403, "DEBUG_RESET_AUTHORIZATION_REQUIRED", "The original native session is required")
		}
		if d.record.Complete {
			d.writeResult(w)
			return nil
		}
	} else {
		if d.record.RequestID != "" && !d.record.Complete {
			return fail(503, "DEBUG_RESET_PENDING", "Retry the original debug reset request")
		}
		actor, e := a.current(r)
		if e != nil {
			return e
		}
		epoch, e := strconv.ParseInt(actor.RestoreEpoch, 10, 64)
		if e != nil || epoch < 1 || epoch == 1<<63-1 {
			return fail(503, "DEBUG_RESET_STATE_UNAVAILABLE", "The current deployment epoch is unavailable")
		}
		d.pause()
		d.record = debugResetRecord{DeploymentID: a.Config.DeploymentID, RequestID: q.RequestID, BearerDigest: binding, RestoreEpoch: epoch + 1}
	}
	ctx, cancel := context.WithTimeout(context.WithoutCancel(r.Context()), 25*time.Second)
	defer cancel()
	if err = writePrivateJSON(d.path, d.record); err != nil {
		return debugResetFailure(err)
	}
	select {
	case <-ctx.Done():
		return debugResetFailure(ctx.Err())
	case <-d.drained:
	}
	if err = d.finish(ctx, a); err != nil {
		return debugResetFailure(err)
	}
	d.writeResult(w)
	return nil
}

func (d *debugDataReset) finish(ctx context.Context, gateway *App) error {
	if err := d.apply(ctx, gateway); err != nil {
		return err
	}
	completed := d.record
	completed.Complete = true
	if err := writePrivateJSON(d.path, completed); err != nil {
		return err
	}
	d.record = completed
	// Requests and workers are drained. Discard queued events from the old instance.
	for len(gateway.supportLogs.queue) > 0 {
		<-gateway.supportLogs.queue
	}
	gateway.supportLogs.gap.Store(false)
	d.resume()
	return nil
}

func debugResetFailure(err error) error {
	// SQL errors can include database details. Keep them out of HTTP responses.
	slog.Error("JobsIM debug data reset pending", "error", err)
	return fail(503, "DEBUG_RESET_PENDING", "Reset has not completed. Retry the original request with the owner code")
}

func (d *debugDataReset) writeResult(w http.ResponseWriter) {
	respond(w, 200, map[string]any{"deploymentId": d.record.DeploymentID, "requestId": d.record.RequestID, "restoreEpoch": str(d.record.RestoreEpoch), "reset": true})
}
