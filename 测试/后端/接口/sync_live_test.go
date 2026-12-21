package jobsim

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"github.com/coder/websocket"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/nats-io/nats.go"
)

func TestSyncLiveOriginAndBrowserContext(t *testing.T) {
	app := App{Config: Config{PublicURL: "https://localhost:8443"}}
	family := newID()
	tests := []struct {
		name, origin, authorization, protocol, query string
		allowed                                      bool
	}{
		{"browser", app.Config.PublicURL, "", syncLiveProtocol + ", " + syncLiveFamilyPrefix + family, "", true},
		{"native", "", "Bearer native-fixture", "", "", true},
		{"different host", "https://evil.test", "", syncLiveProtocol + ", " + syncLiveFamilyPrefix + family, "", false},
		{"different scheme", "http://localhost:8443", "", syncLiveProtocol + ", " + syncLiveFamilyPrefix + family, "", false},
		{"different port", "https://localhost:8444", "", syncLiveProtocol + ", " + syncLiveFamilyPrefix + family, "", false},
		{"missing origin", "", "", syncLiveProtocol + ", " + syncLiveFamilyPrefix + family, "", false},
		{"missing family", app.Config.PublicURL, "", syncLiveProtocol, "", false},
		{"duplicate family", app.Config.PublicURL, "", syncLiveProtocol + ", " + syncLiveFamilyPrefix + family + ", " + syncLiveFamilyPrefix + family, "", false},
		{"URL credential", app.Config.PublicURL, "", syncLiveProtocol + ", " + syncLiveFamilyPrefix + family, "?access_token=fixture", false},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			r := httptest.NewRequest(http.MethodGet, app.Config.PublicURL+syncLivePath+tc.query, nil)
			r.Header.Set("Upgrade", "websocket")
			if tc.origin != "" {
				r.Header.Set("Origin", tc.origin)
			}
			if tc.authorization != "" {
				r.Header.Set("Authorization", tc.authorization)
			}
			if tc.protocol != "" {
				r.Header.Set("Sec-WebSocket-Protocol", tc.protocol)
			}
			r.Header.Set("X-JobsIM-Auth-Family", newID())
			auth, err := app.syncLiveHandshake(r)
			if (err == nil) != tc.allowed {
				t.Fatalf("allowed=%v, want %v", err == nil, tc.allowed)
			}
			if tc.name == "browser" && auth.Header.Get("X-JobsIM-Auth-Family") != family {
				t.Fatal("verified browser family did not replace untrusted header")
			}
		})
	}
}

func TestSyncLiveBrowserCSP(t *testing.T) {
	root := t.TempDir()
	if err := os.WriteFile(filepath.Join(root, "index.html"), []byte("<html>fixture</html>"), 0600); err != nil {
		t.Fatal(err)
	}
	cases := []struct {
		public, want string
		insecure     bool
	}{
		{"https://example.test:8443", "wss://example.test:8443" + syncLivePath, false},
		{"http://127.0.0.1:8443", "ws://127.0.0.1:8443" + syncLivePath, true},
		{"http://example.test", "", true},
		{"https://*.example.test", "", false},
	}
	for _, tc := range cases {
		t.Run(tc.public, func(t *testing.T) {
			app := App{Config: Config{WebDir: root, PublicURL: tc.public, InsecureLoopback: tc.insecure}}
			w := httptest.NewRecorder()
			app.webHandler().ServeHTTP(w, httptest.NewRequest(http.MethodGet, "/", nil))
			policy := w.Header().Get("Content-Security-Policy")
			want := "connect-src 'self'"
			if tc.want != "" {
				want += " " + tc.want
			}
			if w.Code != 200 || !strings.Contains(policy, want+";") {
				t.Fatal("WebSocket policy did not restrict itself to the configured public endpoint")
			}
		})
	}
}

func TestSyncLivePendingAndConnectionBounds(t *testing.T) {
	hub := newSyncLiveHub()
	hub.setReady(true)
	user, device, own, other := newID(), newID(), newID(), newID()
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	watch := &syncLiveWatch{
		session: syncLiveSession{user: user, device: device, epoch: "1", registration: syncRegistration{Schema: "2"}},
		scopes:  map[string]bool{own: true}, pending: make(chan syncRef, 1), cancel: cancel,
	}
	if err := hub.add(watch); err != nil {
		t.Fatal(err)
	}
	ref := syncRef{Owner: "message", Kind: "message", RevisionEpoch: "1", ConversationID: other}
	hub.offer(ref)
	if len(watch.pending) != 0 {
		t.Fatal("unrelated conversation entered the per-connection queue")
	}
	ref.ConversationID = own
	for i := 0; i < 1000; i++ {
		hub.offer(ref)
	}
	if len(watch.pending) != 1 {
		t.Fatal("burst failed to coalesce into exactly one pending item")
	}
	for i := 1; i < syncLiveMaxPerDevice; i++ {
		peer := *watch
		if err := hub.add(&peer); err != nil {
			t.Fatal(err)
		}
	}
	peer := *watch
	if err := hub.add(&peer); err == nil {
		t.Fatal("accepted device over quota")
	}
	for i := syncLiveMaxPerDevice; i < syncLiveMaxPerUser; i++ {
		peer := *watch
		peer.session.device = newID()
		if err := hub.add(&peer); err != nil {
			t.Fatal(err)
		}
	}
	peer.session.device = newID()
	if err := hub.add(&peer); err == nil {
		t.Fatal("accepted user over quota")
	}
	for i := syncLiveMaxPerUser; i < syncLiveMaxConnections; i++ {
		peer := *watch
		peer.session.user, peer.session.device = newID(), newID()
		if err := hub.add(&peer); err != nil {
			t.Fatal(err)
		}
	}
	peer.session.user = newID()
	if err := hub.add(&peer); err == nil {
		t.Fatal("accepted a connection over the total quota")
	}
	hub.setReady(false)
	select {
	case <-ctx.Done():
	default:
		t.Fatal("listener shutdown retained the active connection")
	}
	hub.remove(watch)
	hub.setReady(true)
	peer.session.user, peer.session.device = user, device
	if err := hub.add(&peer); err != nil {
		t.Fatal("released slot could not be reused", err)
	}
}

func TestSyncLivePGCommitGatewayAndRevocation(t *testing.T) {
	database := os.Getenv("JOBS_IM_SYNC_LIVE_PG_URL")
	if database == "" {
		t.Skip("explicit isolated sync-live PostgreSQL database required")
	}
	cfg, err := pgxpool.ParseConfig(database)
	if err != nil || !strings.HasPrefix(cfg.ConnConfig.Database, "jobsim_live_test_") || cfg.ConnConfig.Host != "127.0.0.1" {
		t.Fatal("expected a dedicated loopback jobsim_live_test_ database")
	}
	ctx, stop := context.WithTimeout(context.Background(), 45*time.Second)
	defer stop()
	pool, err := pgxpool.NewWithConfig(ctx, cfg)
	if err != nil {
		t.Fatal("isolated PostgreSQL fixture unavailable")
	}
	defer pool.Close()
	scope, actor, store := newID(), User{ID: newID(), DeviceID: newID(), RestoreEpoch: "1"}, newID()
	stream, family, accessible, unrelated := newID(), newID(), newID(), newID()
	tx, err := pool.Begin(ctx)
	if err != nil {
		t.Fatal("isolated PostgreSQL transaction unavailable")
	}
	defer tx.Rollback(ctx)
	if _, err = tx.Exec(ctx, `CREATE SCHEMA sync`); err != nil {
		t.Fatal("isolated PostgreSQL database must begin without sync schema")
	}
	if _, err = tx.Exec(ctx, migrations["sync"]+`CREATE TABLE sync.instance(singleton boolean PRIMARY KEY, deployment_id text NOT NULL, restore_epoch bigint NOT NULL)`); err != nil {
		t.Fatal(err)
	}
	if _, err = tx.Exec(ctx, `INSERT INTO sync.instance VALUES(true,$1,1)`, scope); err != nil {
		t.Fatal(err)
	}
	if err = migrateSyncSchemas(ctx, tx, scope); err != nil {
		t.Fatal(err)
	}
	if _, err = tx.Exec(ctx, `INSERT INTO sync.streams(id,user_id,source_context_id,restore_epoch,schema_version) VALUES($1,$2,'personal',1,'2')`, stream, actor.ID); err != nil {
		t.Fatal(err)
	}
	if _, err = tx.Exec(ctx, `INSERT INTO sync.device_stores(scope_id,user_id,device_id,restore_epoch,store_generation) VALUES($1,$2,$3,1,$4)`, scope, actor.ID, actor.DeviceID, store); err != nil {
		t.Fatal(err)
	}
	if _, err = tx.Exec(ctx, `INSERT INTO sync.registrations(user_id,device_id,restore_epoch,store_generation,request_id,stream_id,schema_version) VALUES($1,$2,1,$3,'fixture',$4,'2')`, actor.ID, actor.DeviceID, store, stream); err != nil {
		t.Fatal(err)
	}
	if err = tx.Commit(ctx); err != nil {
		t.Fatal(err)
	}
	app := &App{Role: "sync", DB: pool, Client: &http.Client{Timeout: time.Second}, syncLive: newSyncLiveHub(), Config: Config{
		DeploymentID: scope, NATSURL: "configured-for-test", StateDir: t.TempDir(), Key: []byte("owned-test-key"), RoleURLs: make(map[string]string),
	}}
	var revoked atomic.Bool
	var projectionPermitted atomic.Bool
	projectionPermitted.Store(true)
	var projectionCalls atomic.Int64
	owner := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("X-JobsIM-Admission-Fence", app.admissionFenceIdentity())
		switch r.URL.Path {
		case "/internal/authorize":
			var input struct{ Token, Authorization, AuthFamily string }
			_ = json.NewDecoder(r.Body).Decode(&input)
			if revoked.Load() || input.Token == "" {
				writeError(w, r, fail(401, "UNAUTHORIZED", "fixture rejected"))
				return
			}
			if input.Authorization == "" && input.AuthFamily != family {
				writeError(w, r, fail(409, "AUTH_CONTEXT_CHANGED", "fixture rejected old browser context"))
				return
			}
			respond(w, 200, actor)
		case "/internal/read-scopes":
			respond(w, 200, map[string]any{"items": []map[string]string{{"id": accessible}}})
		case "/internal/sync/hydrate":
			projectionCalls.Add(1)
			state := "redacted"
			if projectionPermitted.Load() {
				state = "available"
			}
			respond(w, 200, syncProjection{State: state, CurrentRevisionEpoch: "1", Object: "private-fixture-must-not-appear"})
		default:
			http.NotFound(w, r)
		}
	}))
	defer owner.Close()
	for _, role := range []string{"identity", "conversation", "message"} {
		app.Config.RoleURLs[role] = owner.URL
	}
	role := httptest.NewServer(app.Handler())
	defer role.Close()
	gatewayApp := &App{Config: Config{RoleURLs: map[string]string{"sync": role.URL}}, Role: "gateway"}
	gateway := httptest.NewTLSServer(gatewayApp.Handler())
	defer gateway.Close()
	app.Config.PublicURL = gateway.URL
	workers, shutdown := context.WithCancel(ctx)
	defer shutdown()
	app.startSyncLive(workers)
	waitSyncLiveTest(t, time.Second*3, func() bool {
		app.syncLive.mu.Lock()
		defer app.syncLive.mu.Unlock()
		return app.syncLive.ready
	})

	dial := func(headers http.Header, protocols ...string) (*websocket.Conn, *http.Response, error) {
		return websocket.Dial(ctx, "wss"+strings.TrimPrefix(gateway.URL, "https")+syncLivePath, &websocket.DialOptions{
			HTTPClient: gateway.Client(), HTTPHeader: headers, Subprotocols: protocols,
		})
	}
	browser := http.Header{"Origin": {gateway.URL}, "Cookie": {"__Host-jobsim_session=fixture-cookie"}}
	if _, status, err := dial(browser, syncLiveProtocol, syncLiveFamilyPrefix+newID()); err == nil || status == nil || status.StatusCode != 409 {
		t.Fatal("wrong browser family succeeded through the proxy")
	}
	wrongOrigin := browser.Clone()
	wrongOrigin.Set("Origin", "https://other.test")
	if _, status, err := dial(wrongOrigin, syncLiveProtocol, syncLiveFamilyPrefix+family); err == nil || status == nil || status.StatusCode != 403 {
		t.Fatal("wrong browser origin succeeded through the proxy")
	}
	if _, status, err := dial(http.Header{"Origin": {gateway.URL}}, syncLiveProtocol, syncLiveFamilyPrefix+family); err == nil || status == nil || status.StatusCode != 401 {
		t.Fatal("anonymous WebSocket succeeded through the proxy")
	}
	conn, _, err := dial(browser, syncLiveProtocol, syncLiveFamilyPrefix+family)
	if err != nil {
		t.Fatal(err)
	}
	defer conn.CloseNow()
	if conn.Subprotocol() != syncLiveProtocol {
		t.Fatal("browser family was not isolated from the selected protocol")
	}
	native, _, err := dial(http.Header{"Authorization": {"Bearer fixture-native"}})
	if err != nil {
		t.Fatal("native bearer upgrade failed", err)
	}
	defer native.CloseNow()
	fenceContext, stopFence := context.WithTimeout(ctx, time.Second)
	fence, err := app.admissionFence(fenceContext, true)
	stopFence()
	if err != nil {
		t.Fatal("idle WebSockets retained an admission read lock")
	}
	closeExportFence(fence)
	if _, status, err := dial(browser, syncLiveProtocol, syncLiveFamilyPrefix+family); err == nil || status == nil || status.StatusCode != 429 || status.Header.Get("Retry-After") == "" {
		t.Fatal("real upgrades did not enforce device quota")
	}
	readCtx := native.CloseRead(ctx)
	if err = native.Write(ctx, websocket.MessageText, []byte("unsolicited application message")); err != nil {
		t.Fatal(err)
	}
	select {
	case <-readCtx.Done():
	case <-time.After(2 * time.Second):
		t.Fatal("server did not close a connection after a client application message")
	}
	waitSyncLiveTest(t, time.Second, func() bool {
		app.syncLive.mu.Lock()
		defer app.syncLive.mu.Unlock()
		return len(app.syncLive.watches) == 1
	})

	frames := make(chan string, 4)
	disconnected := make(chan struct{})
	go func() {
		defer close(disconnected)
		for {
			kind, payload, err := conn.Read(ctx)
			if err != nil {
				return
			}
			if kind != websocket.MessageText {
				frames <- "non-text frame"
			} else {
				frames <- string(payload)
			}
		}
	}()
	publish := func(revision, conversation string) {
		t.Helper()
		wire := syncWireEvent{Owner: "message", OriginEventID: newID(), ScopeID: scope, RestoreEpoch: "1", Revision: revision,
			Ref: syncRef{Owner: "message", Kind: "message", ID: newID(), Revision: revision, RevisionEpoch: "1", SubjectUserID: newID(), ConversationID: conversation, State: "active"}}
		msg := nats.NewMsg("jobsim." + scope + ".1.message")
		msg.Header.Set(nats.MsgIdHdr, wire.OriginEventID)
		msg.Data, _ = json.Marshal(wire)
		if err := app.syncNATSStore(ctx, msg); err != nil {
			t.Fatal(err)
		}
	}
	noFrame := func() {
		t.Helper()
		select {
		case <-frames:
			t.Fatal("an unrelated or forbidden event emitted a notification")
		case <-disconnected:
			t.Fatal("connection closed before a relevant event")
		case <-time.After(700 * time.Millisecond):
		}
	}
	publish("1", unrelated)
	noFrame()
	if projectionCalls.Load() != 0 {
		t.Fatal("unrelated event reached the projection check")
	}
	projectionPermitted.Store(false)
	publish("2", accessible)
	waitSyncLiveTest(t, time.Second*2, func() bool { return projectionCalls.Load() == 1 })
	noFrame()
	projectionPermitted.Store(true)
	publish("3", accessible)
	select {
	case frame := <-frames:
		if frame != syncLivePayload {
			t.Fatal("WebSocket contains data beyond the fixed wake signal")
		}
	case <-time.After(3 * time.Second):
		t.Fatal("committed, permitted origin failed to wake the client")
	}
	var streamEntries int
	if err := pool.QueryRow(ctx, `SELECT count(*) FROM sync.events`).Scan(&streamEntries); err != nil || streamEntries != 0 {
		t.Fatal("wake transport mutated the authoritative stream")
	}
	revoked.Store(true)
	publish("4", accessible)
	noFrame()
	select {
	case <-disconnected:
	case <-time.After(syncLiveCheckInterval + syncLiveAuthTimeout):
		t.Fatal("an idle socket outlived authoritative authorization revocation")
	}
	revoked.Store(false)
	reconnected, _, err := dial(browser, syncLiveProtocol, syncLiveFamilyPrefix+family)
	if err != nil {
		t.Fatal("fresh authorized connection failed", err)
	}
	defer reconnected.CloseNow()
	reconnectedRead := reconnected.CloseRead(ctx)
	shutdown()
	select {
	case <-reconnectedRead.Done():
	case <-time.After(3 * time.Second):
		t.Fatal("worker cancellation retained an open WebSocket")
	}
}

func waitSyncLiveTest(t *testing.T, timeout time.Duration, condition func() bool) {
	t.Helper()
	until := time.Now().Add(timeout)
	for !condition() {
		if time.Now().After(until) {
			t.Fatal("sync live fixture did not reach expected state")
		}
		time.Sleep(10 * time.Millisecond)
	}
}
