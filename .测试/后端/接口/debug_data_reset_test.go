package jobsim

import (
	"context"
	"encoding/hex"
	"encoding/json"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func debugResetTestConfig(t *testing.T) (Config, string, string) {
	t.Helper()
	cfg, err := PrepareConfig(Config{StateDir: t.TempDir(), PublicURL: "https://127.0.0.1:8443", LocalTestRegistration: true})
	if err != nil {
		t.Fatal(err)
	}
	code := strings.Repeat("a8", 32)
	codeFile := filepath.Join(cfg.StateDir, "owner.code")
	if err = os.WriteFile(codeFile, []byte(code+"\n"), 0600); err != nil {
		t.Fatal(err)
	}
	return cfg, code, codeFile
}

func debugResetHTTP(app *App, method, host, peer, bearer string, body any) *httptest.ResponseRecorder {
	data, _ := json.Marshal(body)
	r := httptest.NewRequest(method, host+debugDataResetPath, strings.NewReader(string(data)))
	r.RemoteAddr = peer
	if bearer != "" {
		r.Header.Set("Authorization", "Bearer "+bearer)
	}
	w := httptest.NewRecorder()
	app.Handler().ServeHTTP(w, r)
	return w
}

func TestDebugResetRequiresExplicitPrivateOwnerAuthorization(t *testing.T) {
	cfg, code, path := debugResetTestConfig(t)
	gateway := &App{Role: "gateway", Config: cfg}
	body := map[string]string{"requestId": newID(), "confirmation": "YES", "authorizationCode": code}
	bearer := strings.Repeat("b", 48)
	if got := debugResetHTTP(gateway, "POST", cfg.PublicURL, "127.0.0.1:1024", bearer, body); got.Code != 404 {
		t.Fatalf("disabled status %d", got.Code)
	}
	cfg.LocalTestRegistration = false
	if ConfigureDebugDataReset(&cfg, path) == nil {
		t.Fatal("debug-only reset accepted production policy")
	}
	cfg.LocalTestRegistration = true
	if err := ConfigureDebugDataReset(&cfg, path); err != nil {
		t.Fatal(err)
	}
	gateway.Config = cfg
	for _, check := range []struct {
		method, origin, peer, bearer string
		code                         int
	}{
		{"GET", cfg.PublicURL, "127.0.0.1:1024", "", 401},
		{"POST", "http://127.0.0.1:8443", "127.0.0.1:1024", bearer, 404},
		{"POST", "https://example.test", "127.0.0.1:1024", bearer, 404},
		{"POST", cfg.PublicURL, "203.0.113.2:1024", bearer, 404},
	} {
		got := debugResetHTTP(gateway, check.method, check.origin, check.peer, check.bearer, body)
		if got.Code != check.code {
			t.Errorf("%s origin %s peer %s: status %d, want %d", check.method, check.origin, check.peer, got.Code, check.code)
		}
	}
	body["authorizationCode"] = strings.Repeat("f", 64)
	if got := debugResetHTTP(gateway, "POST", cfg.PublicURL, "127.0.0.1:1024", bearer, body); got.Code != 403 {
		t.Fatalf("wrong owner code status %d", got.Code)
	}
	body["authorizationCode"], body["confirmation"] = code, "yes"
	if got := debugResetHTTP(gateway, "POST", cfg.PublicURL, "127.0.0.1:1024", bearer, body); got.Code != 400 {
		t.Fatalf("wrong confirmation status %d", got.Code)
	}
	if _, err := os.Stat(cfg.debugDataReset.path); !os.IsNotExist(err) {
		t.Fatal("rejected requests must not start or persist a reset")
	}
}

func TestDebugResetCompletedReceiptCanOnlyReplayOriginalBearer(t *testing.T) {
	cfg, code, codePath := debugResetTestConfig(t)
	request, bearer := newID(), strings.Repeat("b", 48)
	record := debugResetRecord{
		DeploymentID: cfg.DeploymentID,
		RequestID:    request,
		BearerDigest: hex.EncodeToString(keyedDigest(cfg.Key, "debug-data-reset:"+request, []byte(bearer))),
		RestoreEpoch: 2,
		Complete:     true,
	}
	recordFile := filepath.Join(cfg.StateDir, "debug-data-reset.json")
	if err := writePrivateJSON(recordFile, record); err != nil {
		t.Fatal(err)
	}
	if err := ConfigureDebugDataReset(&cfg, codePath); err != nil {
		t.Fatal(err)
	}
	app := &App{Config: cfg, Role: "gateway"}
	body := map[string]string{"requestId": strings.ToUpper(request), "confirmation": "YES", "authorizationCode": code}
	got := debugResetHTTP(app, "POST", cfg.PublicURL, "192.168.0.15:1024", bearer, body)
	var result struct {
		DeploymentID string `json:"deploymentId"`
		RequestID    string `json:"requestId"`
		RestoreEpoch string `json:"restoreEpoch"`
		Reset        bool   `json:"reset"`
	}
	if err := json.Unmarshal(got.Body.Bytes(), &result); err != nil || got.Code != 200 ||
		!result.Reset || result.DeploymentID != cfg.DeploymentID || result.RequestID != request || result.RestoreEpoch != "2" {
		t.Fatalf("saved receipt replay status %d", got.Code)
	}
	if got := debugResetHTTP(app, "POST", cfg.PublicURL, "192.168.0.15:1024", strings.Repeat("c", 48), body); got.Code != 403 {
		t.Fatalf("unbound receipt replay status %d", got.Code)
	}
	record.Complete = false
	if err := writePrivateJSON(recordFile, record); err != nil {
		t.Fatal(err)
	}
	if err := ConfigureDebugDataReset(&cfg, ""); err == nil {
		t.Fatal("disabled mode started with an unfinished multi-database reset")
	}
	if err := ConfigureDebugDataReset(&cfg, codePath); err != nil {
		t.Fatal(err)
	}
	app.Config = cfg
	health := httptest.NewRecorder()
	app.Handler().ServeHTTP(health, httptest.NewRequest("GET", cfg.PublicURL+"/api/health", nil))
	if health.Code != 503 {
		t.Fatalf("unfinished reset admitted health/readiness: %d", health.Code)
	}
}

func TestDebugResetDrainsWorkerAndRejectsSymlinkRoot(t *testing.T) {
	cfg, _, code := debugResetTestConfig(t)
	if err := ConfigureDebugDataReset(&cfg, code); err != nil {
		t.Fatal(err)
	}
	app := &App{Config: cfg}
	d := cfg.debugDataReset
	parent, cancel := context.WithTimeout(context.Background(), 2*time.Second)
	defer cancel()
	entered := make(chan struct{}, 2)
	app.startRuntimeWorker(parent, func(ctx context.Context) {
		entered <- struct{}{}
		<-ctx.Done()
	})
	select {
	case <-entered:
	case <-parent.Done():
		t.Fatal("worker did not start")
	}
	d.pause()
	select {
	case <-d.drained:
	case <-parent.Done():
		t.Fatal("paused reset did not drain worker")
	}
	if _, leave, _ := d.enter(parent); leave != nil {
		leave()
		t.Fatal("reset admitted new work before success")
	}
	d.resume()
	select {
	case <-entered:
	case <-parent.Done():
		t.Fatal("worker did not restart after reset")
	}

	protected := t.TempDir()
	stateRoot, err := os.OpenRoot(cfg.StateDir)
	if err != nil {
		t.Fatal(err)
	}
	defer stateRoot.Close()
	if err = os.Symlink(protected, filepath.Join(cfg.StateDir, "Exports")); err != nil {
		t.Skip("symbolic link unavailable on this host")
	}
	if validateDebugResetDirectory(stateRoot, filepath.Join("Exports", "Artifacts")) == nil {
		t.Fatal("reset accepted a redirected data directory")
	}
}
