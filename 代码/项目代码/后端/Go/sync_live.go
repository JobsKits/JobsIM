package jobsim

import (
	"context"
	"errors"
	"net/http"
	"strings"
	"sync"
	"time"

	"github.com/coder/websocket"
	"github.com/jackc/pgx/v5"
)

const (
	syncLivePath           = "/api/sync/live"
	syncLiveProtocol       = "jobsim-sync-v1"
	syncLiveFamilyPrefix   = "jobsim-family."
	syncLiveTopic          = "jobsim_sync_live"
	syncLivePayload        = `{"type":"sync_available","version":1}`
	syncLiveMaxConnections = 128
	syncLiveMaxPerUser     = 4
	syncLiveMaxPerDevice   = 2
	syncLiveMaxScopes      = 512
	syncLiveAuthTimeout    = 2 * time.Second
	syncLiveWriteTimeout   = time.Second
	syncLiveCheckInterval  = 15 * time.Second
	syncLivePingInterval   = 30 * time.Second
	syncLivePongTimeout    = 60 * time.Second
	syncLiveWakeInterval   = 250 * time.Millisecond
	syncLiveMaxAge         = 15 * time.Minute
)

type syncLiveSession struct {
	user, device, epoch string
	registration        syncRegistration
}

type syncLiveWatch struct {
	session syncLiveSession
	scopes  map[string]bool
	pending chan syncRef
	cancel  context.CancelFunc
}

type syncLiveHub struct {
	mu      sync.Mutex
	start   sync.Once
	ready   bool
	watches map[*syncLiveWatch]struct{}
	opening chan struct{}
	origins chan string
}

func newSyncLiveHub() *syncLiveHub {
	return &syncLiveHub{
		watches: make(map[*syncLiveWatch]struct{}),
		opening: make(chan struct{}, 16),
		origins: make(chan string, 128),
	}
}

func (h *syncLiveHub) setReady(ready bool) {
	h.mu.Lock()
	defer h.mu.Unlock()
	h.ready = ready
	if !ready {
		for watch := range h.watches {
			watch.cancel()
		}
	}
}

func (h *syncLiveHub) add(watch *syncLiveWatch) error {
	h.mu.Lock()
	defer h.mu.Unlock()
	if !h.ready {
		return fail(503, "SYNC_LIVE_UNAVAILABLE", "Live notifications unavailable; synchronize over HTTPS")
	}
	if len(h.watches) >= syncLiveMaxConnections {
		return fail(429, "SYNC_LIVE_LIMIT", "Live notification connection limit reached")
	}
	users, devices := 0, 0
	for active := range h.watches {
		if watch.session.user == active.session.user {
			users++
			if watch.session.device == active.session.device {
				devices++
			}
		}
	}
	if users >= syncLiveMaxPerUser || devices >= syncLiveMaxPerDevice {
		return fail(429, "SYNC_LIVE_LIMIT", "Live notification connection limit reached")
	}
	h.watches[watch] = struct{}{}
	return nil
}

func (h *syncLiveHub) remove(watch *syncLiveWatch) {
	h.mu.Lock()
	defer h.mu.Unlock()
	delete(h.watches, watch)
}

func (h *syncLiveHub) replaceScopes(watch *syncLiveWatch, scopes map[string]bool) {
	h.mu.Lock()
	defer h.mu.Unlock()
	watch.scopes = scopes
}

func (h *syncLiveHub) offer(ref syncRef) {
	h.mu.Lock()
	defer h.mu.Unlock()
	if !h.ready {
		return
	}
	for watch := range h.watches {
		if watch.session.epoch != ref.RevisionEpoch || !syncSchemaIncludes(watch.session.registration.Schema, ref.Kind) || !syncRelevant(ref, watch.session.user, watch.scopes) {
			continue
		}
		select {
		case watch.pending <- ref:
		default:
			// One pending reference already causes an HTTPS catch-up.
		}
	}
}

// Notifications are transient hints. They are published after commit, outside
// the origin transaction, so a full notification queue cannot affect replay.
func (a *App) queueSyncLiveOrigin(id string) {
	if a.syncLive == nil {
		return
	}
	select {
	case a.syncLive.origins <- id:
	default:
	}
}

func (a *App) startSyncLive(ctx context.Context) {
	hub := a.syncLive
	if hub == nil {
		return
	}
	hub.start.Do(func() {
		a.startRuntimeWorker(ctx, a.syncLiveListen)
		a.startRuntimeWorker(ctx, func(ctx context.Context) {
			for ctx.Err() == nil {
				select {
				case <-ctx.Done():
					return
				case id := <-hub.origins:
					write, cancel := context.WithTimeout(ctx, syncLiveWriteTimeout)
					_, _ = a.DB.Exec(write, `SELECT pg_notify($1, $2)`, syncLiveTopic, id)
					cancel()
				}
			}
		})
	})
}

func (a *App) syncLiveListen(ctx context.Context) {
	for ctx.Err() == nil {
		_ = a.syncLiveListenConnection(ctx)
		a.syncLive.setReady(false)
		if !syncNATSWait(ctx, time.Second) {
			return
		}
	}
}

func (a *App) syncLiveListenConnection(ctx context.Context) error {
	initial, cancel := context.WithTimeout(ctx, syncLiveAuthTimeout)
	// LISTEN is connection-scoped. Use a dedicated connection so it doesn't
	// stay attached to a pooled session or consume a pool slot indefinitely.
	conn, err := pgx.ConnectConfig(initial, a.DB.Config().ConnConfig)
	if err != nil {
		cancel()
		return err
	}
	defer func() {
		closeCtx, stop := context.WithTimeout(context.WithoutCancel(ctx), syncLiveWriteTimeout)
		defer stop()
		_ = conn.Close(closeCtx)
	}()
	_, err = conn.Exec(initial, `LISTEN jobsim_sync_live`)
	cancel()
	if err != nil {
		return err
	}
	a.syncLive.setReady(true)
	for {
		notice, err := conn.WaitForNotification(ctx)
		if err != nil {
			return err
		}
		if notice.Channel != syncLiveTopic || !validObjectID(notice.Payload) {
			continue
		}
		var ref syncRef
		read, stop := context.WithTimeout(ctx, syncLiveWriteTimeout)
		err = a.DB.QueryRow(read, `SELECT ref FROM sync.origins WHERE origin_event_id=$1 AND scope_id=$2`, notice.Payload, a.Config.DeploymentID).Scan(&ref)
		stop()
		if err == nil {
			a.syncLive.offer(ref)
		}
	}
}

func (a *App) syncLiveHandshake(r *http.Request) (*http.Request, error) {
	if r.Method != http.MethodGet || r.URL.RawQuery != "" || r.ContentLength != 0 {
		return nil, fail(400, "SYNC_LIVE_REQUEST_INVALID", "Expected a WebSocket upgrade without query or body")
	}
	if !strings.EqualFold(r.Header.Get("Upgrade"), "websocket") {
		return nil, fail(426, "SYNC_LIVE_UPGRADE_REQUIRED", "WebSocket upgrade required")
	}
	origins := r.Header.Values("Origin")
	native := strings.HasPrefix(r.Header.Get("Authorization"), "Bearer ")
	if len(origins) == 0 && !native || len(origins) > 1 || len(origins) == 1 && (a.Config.PublicURL == "" || origins[0] != a.Config.PublicURL) {
		return nil, fail(403, "ORIGIN_REJECTED", "Cross-origin WebSocket upgrade rejected")
	}
	if native {
		return r, nil
	}
	var family string
	familyOffered, protocol := false, false
	for _, line := range r.Header.Values("Sec-WebSocket-Protocol") {
		for _, value := range strings.Split(line, ",") {
			value = strings.TrimSpace(value)
			switch {
			case value == syncLiveProtocol && !protocol:
				protocol = true
			case strings.HasPrefix(value, syncLiveFamilyPrefix) && !familyOffered:
				familyOffered = true
				family = strings.TrimPrefix(value, syncLiveFamilyPrefix)
			default:
				return nil, fail(400, "SYNC_LIVE_PROTOCOL_INVALID", "Invalid live notification protocol")
			}
		}
	}
	if !protocol || !validObjectID(family) {
		return nil, fail(400, "SYNC_LIVE_PROTOCOL_INVALID", "Current browser account context required")
	}
	auth := r.Clone(r.Context())
	auth.Header.Set("X-JobsIM-Auth-Family", family)
	return auth, nil
}

func (a *App) withSyncLiveSession(r *http.Request, previous *syncLiveSession, run func(context.Context, User, syncLiveSession) error) error {
	ctx, cancel := context.WithTimeout(r.Context(), syncLiveAuthTimeout)
	defer cancel()
	lock, err := a.admissionFence(ctx, false)
	if err != nil {
		return fail(503, "SYNC_LIVE_UNAVAILABLE", "Live authorization unavailable")
	}
	defer closeExportFence(lock)
	pending, err := a.admissionMarkers()
	if err != nil || len(pending) != 0 {
		return fail(503, "SYNC_LIVE_UNAVAILABLE", "Live authorization unavailable")
	}
	ctx, expire := a.heldAdmissionScope(ctx, "shared")
	defer expire()
	user, err := a.syncUser(r.WithContext(ctx))
	if err != nil {
		return err
	}
	schema := "2"
	if previous != nil {
		schema = previous.registration.Schema
	}
	registration, err := a.syncRegistered(ctx, user, schema)
	if previous == nil {
		var api *apiError
		if errors.As(err, &api) && api.Code == "SYNC_DEVICE_REQUIRED" {
			registration, err = a.syncRegistered(ctx, user, "1")
		}
	}
	if err != nil {
		return err
	}
	session := syncLiveSession{user.ID, user.DeviceID, user.RestoreEpoch, registration}
	if previous != nil && session != *previous {
		return fail(409, "SYNC_LIVE_CONTEXT_CHANGED", "Live notification context changed")
	}
	return run(ctx, user, session)
}

func (a *App) syncLiveScopes(ctx context.Context, user string) (map[string]bool, error) {
	var scopes struct {
		Items []readableScope `json:"items"`
	}
	if err := a.rpc(ctx, "conversation", "/internal/read-scopes", map[string]string{"userId": user}, &scopes); err != nil {
		return nil, err
	}
	if len(scopes.Items) > syncLiveMaxScopes {
		return nil, fail(429, "SYNC_LIVE_LIMIT", "Live scope limit reached; synchronize over HTTPS")
	}
	result := make(map[string]bool, len(scopes.Items))
	for _, scope := range scopes.Items {
		result[scope.ID] = true
	}
	return result, nil
}

func (a *App) syncLiveConnect(w http.ResponseWriter, r *http.Request) error {
	auth, err := a.syncLiveHandshake(r)
	if err != nil {
		return err
	}
	hub := a.syncLive
	if hub == nil {
		return fail(503, "SYNC_LIVE_UNAVAILABLE", "Live notifications unavailable; synchronize over HTTPS")
	}
	select {
	case hub.opening <- struct{}{}:
	default:
		w.Header().Set("Retry-After", "2")
		return fail(429, "SYNC_LIVE_LIMIT", "Live notification connection limit reached")
	}
	ctx, cancel := context.WithTimeout(r.Context(), syncLiveMaxAge)
	defer cancel()
	watch := &syncLiveWatch{pending: make(chan syncRef, 1), cancel: cancel}
	err = func() error {
		defer func() { <-hub.opening }()
		if err := a.withSyncLiveSession(auth.WithContext(ctx), nil, func(check context.Context, user User, session syncLiveSession) error {
			scopes, scopeErr := a.syncLiveScopes(check, user.ID)
			watch.session, watch.scopes = session, scopes
			return scopeErr
		}); err != nil {
			return err
		}
		return hub.add(watch)
	}()
	if err != nil {
		var api *apiError
		if errors.As(err, &api) && api.Status == 429 {
			w.Header().Set("Retry-After", "2")
		}
		return err
	}
	defer hub.remove(watch)
	w.Header().Set("Cache-Control", "no-store")
	// The full Origin was already compared above. Keep the library's own
	// check for the configured public origin through the private proxy.
	originPattern := strings.NewReplacer(`\`, `\`, `[`, `\[`, `]`, `\]`, `*`, `\*`, `?`, `\?`).Replace(a.Config.PublicURL)
	conn, err := websocket.Accept(w, r, &websocket.AcceptOptions{
		Subprotocols:    []string{syncLiveProtocol},
		OriginPatterns:  []string{originPattern},
		CompressionMode: websocket.CompressionDisabled,
	})
	if err != nil {
		// Accept has already written the handshake error.
		return nil
	}
	defer conn.CloseNow()
	conn.SetReadLimit(256)
	// Reader services control frames until any application data arrives.
	// Cancel at its header without consuming the data or waiting for a handshake.
	go func() {
		defer cancel()
		_, _, _ = conn.Reader(ctx)
	}()
	go syncLivePing(ctx, conn, cancel)
	a.syncLiveServe(auth.WithContext(ctx), conn, watch)
	cancel()
	return nil
}

func syncLivePing(ctx context.Context, conn *websocket.Conn, cancel context.CancelFunc) {
	pulse := time.NewTicker(syncLivePingInterval)
	defer pulse.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case <-pulse.C:
			ping, stop := context.WithTimeout(ctx, syncLivePongTimeout)
			err := conn.Ping(ping)
			stop()
			if err != nil {
				cancel()
				return
			}
		}
	}
}

func (a *App) syncLiveServe(r *http.Request, conn *websocket.Conn, watch *syncLiveWatch) {
	check := time.NewTicker(syncLiveCheckInterval)
	defer check.Stop()
	wake := time.NewTicker(syncLiveWakeInterval)
	defer wake.Stop()
	for {
		select {
		case <-r.Context().Done():
			return
		case <-check.C:
			err := a.withSyncLiveSession(r, &watch.session, func(ctx context.Context, user User, _ syncLiveSession) error {
				scopes, err := a.syncLiveScopes(ctx, user.ID)
				if err == nil {
					a.syncLive.replaceScopes(watch, scopes)
				}
				return err
			})
			var api *apiError
			if errors.As(err, &api) && (api.Status == 401 || api.Status == 403 || api.Status == 409) {
				return
			}
		case <-wake.C:
			select {
			case ref := <-watch.pending:
				_ = a.withSyncLiveSession(r, &watch.session, func(ctx context.Context, user User, _ syncLiveSession) error {
					projection, err := a.syncProject(ctx, user, ref)
					if err != nil || projection.CurrentRevisionEpoch != watch.session.epoch {
						return nil
					}
					switch projection.State {
					case "available", "global", "unavailable":
						write, cancel := context.WithTimeout(ctx, syncLiveWriteTimeout)
						defer cancel()
						if err := conn.Write(write, websocket.MessageText, []byte(syncLivePayload)); err != nil {
							watch.cancel()
						}
					}
					return nil
				})
			default:
			}
		}
	}
}
