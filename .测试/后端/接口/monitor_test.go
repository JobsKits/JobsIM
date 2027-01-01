// monitor_test.go
// JobsIM
// Created by Jobs on 2026年12月18日，星期五.

package jobsim

import (
	"context"
	"encoding/base64"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"sync/atomic"
	"testing"
	"time"
)

func monitorRequest(a *App, path, token string) *httptest.ResponseRecorder {
	r := httptest.NewRequest("GET", "https://im.example"+path, nil)
	if token != "" {
		r.Header.Set("Authorization", "Bearer "+token)
	}
	w := httptest.NewRecorder()
	a.Handler().ServeHTTP(w, r)
	return w
}

func TestMonitorGatewayBoundaries(t *testing.T) {
	chatToken, readToken := strings.Repeat("a", 40), strings.Repeat("b", 40)
	gateway := &App{Role: "gateway", Client: http.DefaultClient, Config: Config{Key: []byte("fixture-key")}}
	if monitorRequest(gateway, "/api/host/monitor", readToken).Code != 404 {
		t.Fatal("unconfigured host access must be closed")
	}
	gateway.Config.HostChat = &HostChatConfig{Bearer: chatToken}
	gateway.monitorToken = readToken
	for _, test := range []struct{ url, token, origin string }{
		{"http://127.0.0.1", readToken, ""}, {"https://im.example", "", ""}, {"https://im.example", "other", ""}, {"https://im.example", chatToken, "https://im.example"},
	} {
		r := httptest.NewRequest("GET", test.url+"/api/host/monitor", nil)
		r.Header.Set("Authorization", "Bearer "+test.token)
		if test.origin != "" {
			r.Header.Set("Origin", test.origin)
		}
		w := httptest.NewRecorder()
		gateway.Handler().ServeHTTP(w, r)
		if w.Code != 403 {
			t.Fatal("untrusted host request succeeded")
		}
	}
	if deletionCall(gateway, "/api/host-chat", readToken, nil).Code != 403 {
		t.Fatal("read-only token permitted host chat")
	}
	for _, path := range []string{monitorProbePath, monitorUsersPath} {
		if deletionCall(gateway, path, readToken, nil).Code != 404 {
			t.Fatal("private routes accessible via gateway")
		}
		identity := &App{Config: gateway.Config, Role: "identity"}
		if deletionCall(identity, path, readToken, nil).Code != 403 {
			t.Fatal("internal caller missing service key")
		}
		request := httptest.NewRequest("POST", path, nil)
		request.Header.Set("X-JobsIM-Service-Key", base64.RawURLEncoding.EncodeToString(identity.Config.Key))
		request.Header.Set("X-JobsIM-Caller", "media")
		w := httptest.NewRecorder()
		identity.Handler().ServeHTTP(w, request)
		if w.Code != 403 {
			t.Fatal("non-gateway caller accepted")
		}
	}
}

func TestMonitorHTTPFailureWindow(t *testing.T) {
	role := &App{Role: "sync", Client: http.DefaultClient}
	governance := &App{Role: "governance"}
	r := httptest.NewRequest("GET", "/api/sync/context", nil)
	role.writeServiceError(httptest.NewRecorder(), r, fail(403, "DENIED", "denied"))
	ctx, cancel := context.WithCancel(r.Context())
	cancel()
	role.writeServiceError(httptest.NewRecorder(), r.WithContext(ctx), fail(503, "DISCONNECTED", "disconnected"))
	role.writeServiceError(httptest.NewRecorder(), httptest.NewRequest("POST", monitorUsersPath, nil), fail(503, "NO_COUNTS", "missing"))
	if role.monitorHTTPStage() != "ok" {
		t.Fatal("a client rejection, cancellation or statistics error produced a service alert")
	}
	// Missing identity endpoint is a real dependency failure in the sync handler.
	w := httptest.NewRecorder()
	role.Handler().ServeHTTP(w, r)
	if w.Code != http.StatusServiceUnavailable || role.monitorHTTPStage() != "http" || governance.monitorHTTPStage() != "ok" {
		t.Fatal("expected a role-local alert after a failed business request")
	}
	role.monitorLastFailure.Store(time.Now().Add(-monitorFailureWindow).UnixMilli())
	if role.monitorHTTPStage() != "ok" {
		t.Fatal("an old alert remained visible")
	}
}

func TestMonitorTokenFile(t *testing.T) {
	if runtime.GOOS == "windows" {
		t.Skip("requires the private Windows ACL fixture")
	}
	token := strings.Repeat("test", 10)
	name := filepath.Join(t.TempDir(), "monitor")
	if err := os.WriteFile(name, []byte(token+"\r\n"), 0600); err != nil {
		t.Fatal(err)
	}
	t.Setenv("JOBS_IM_MONITOR_TOKEN_FILE", name)
	gateway, err := NewApp(context.Background(), Config{StateDir: t.TempDir()}, "gateway")
	if err != nil || gateway.monitorToken != token {
		t.Fatal("private monitor credential could not be loaded")
	}
	if _, err := loadMonitorToken(name, &HostChatConfig{Bearer: token}); err == nil {
		t.Fatal("host token must remain separate")
	}
	if err := os.Symlink(name, name+".alias"); err != nil {
		t.Fatal(err)
	}
	if _, err := loadMonitorToken(name+".alias", nil); err == nil {
		t.Fatal("symlink accepted")
	}
	if err := os.Chmod(name, 0644); err != nil {
		t.Fatal(err)
	}
	if _, err := loadMonitorToken(name, nil); err == nil {
		t.Fatal("public monitor token accepted")
	}
}

func TestMonitorRoleProbesAndRecovery(t *testing.T) {
	gateway := &App{Role: "gateway", Client: http.DefaultClient, monitorToken: strings.Repeat("b", 40)}
	gateway.Config = Config{HostChat: &HostChatConfig{Bearer: strings.Repeat("a", 40)}, Key: []byte("fixture-key"), RoleURLs: map[string]string{}}
	var faults, invalidCount atomic.Bool
	var calls, stats atomic.Int32
	for _, role := range internalRoleNames {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.Header().Set("X-JobsIM-Admission-Fence", gateway.admissionFenceIdentity())
			if r.Header.Get("X-JobsIM-Caller") != "gateway" || r.Header.Get("X-JobsIM-Service-Key") != base64.RawURLEncoding.EncodeToString(gateway.Config.Key) {
				w.WriteHeader(403)
				return
			}
			switch r.URL.Path {
			case "/internal/authorize":
				var body map[string]string
				if json.NewDecoder(r.Body).Decode(&body) != nil || body["token"] == "" {
					w.WriteHeader(401)
					return
				}
				respond(w, 200, User{Admin: body["token"] == "admin"})
			case monitorUsersPath:
				stats.Add(1)
				if invalidCount.Load() {
					respond(w, 200, map[string]int{})
					return
				}
				respond(w, 200, monitorCounts{Registered: 140, Online: 30, Offline: 110})
			case monitorProbePath:
				calls.Add(1)
				stage := "ok"
				if faults.Load() {
					switch role {
					case "message":
						stage = "pool"
					case "directory":
						stage = "database"
					case "conversation":
						stage = "private diagnostic"
					case "media":
						time.Sleep(520 * time.Millisecond)
					case "control":
						writeError(w, r, fail(503, "PRIVATE", "private diagnostic"))
						return
					case "journal":
						respond(w, 200, map[string]string{"role": "wrong", "stage": "ok"})
						return
					case "sync":
						stage = "jetstream"
					}
				}
				respond(w, 200, map[string]string{"role": role, "stage": stage, "reason": "private diagnostic"})
			default:
				w.WriteHeader(404)
			}
		}))
		t.Cleanup(server.Close)
		gateway.Config.RoleURLs[role] = server.URL
	}
	for token, status := range map[string]int{"": 401, "ordinary": 403, gateway.monitorToken: 403} {
		if monitorRequest(gateway, "/api/admin/monitor", token).Code != status || calls.Load() != 0 || stats.Load() != 0 {
			t.Fatal("admin authentication must precede the fanout")
		}
	}
	faults.Store(true)
	w := monitorRequest(gateway, "/api/host/monitor", gateway.monitorToken)
	var snapshot monitorSnapshot
	if w.Code != 200 || json.Unmarshal(w.Body.Bytes(), &snapshot) != nil || snapshot.CheckedAt.IsZero() ||
		snapshot.Status != "failed" || len(snapshot.Services) != 10 || calls.Load() != 9 || stats.Load() != 0 ||
		w.Header().Get("Cache-Control") != "no-store" || strings.Contains(w.Body.String(), "private") || strings.Contains(w.Body.String(), "users") {
		t.Fatal("invalid host projection")
	}
	want := []string{"ok", "ok", "database", "http", "pool", "latency", "http", "http", "ok", "jetstream"}
	for i, service := range snapshot.Services {
		if service.Stage != want[i] || (service.Stage == "pool" || service.Stage == "latency") && service.Status != "overloaded" {
			t.Fatalf("unexpected reading: %+v", service)
		}
	}
	faults.Store(false)
	w = monitorRequest(gateway, "/api/host/monitor", gateway.Config.HostChat.Bearer)
	if json.Unmarshal(w.Body.Bytes(), &snapshot) != nil || snapshot.Status != "healthy" || stats.Load() != 0 {
		t.Fatal("host did not recover or requested private statistics")
	}
	result := deletionBody(t, monitorRequest(gateway, "/api/admin/monitor", "admin"), 200)
	if result["users"].(map[string]any)["registered"] != float64(140) {
		t.Fatal("admin statistics truncated")
	}
	invalidCount.Store(true)
	result = deletionBody(t, monitorRequest(gateway, "/api/admin/monitor", "admin"), 200)
	if counts, ok := result["users"]; !ok || counts != nil || result["status"] != "healthy" {
		t.Fatal("missing statistics must be null independently of probe status")
	}
}

func TestMonitorDeadline(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		select {
		case <-r.Context().Done():
		case <-time.After(3 * time.Second):
		}
	}))
	defer server.Close()
	gateway := &App{Role: "gateway", Client: http.DefaultClient, Config: Config{RoleURLs: map[string]string{"identity": server.URL}}}
	start := time.Now()
	snapshot := gateway.monitorServices(context.Background(), monitorSlow)
	if snapshot.Services[0].Stage != "latency" || snapshot.Services[1].Stage != "timeout" || time.Since(start) > 2600*time.Millisecond {
		t.Fatal("deadline not applied to the slow role")
	}
}

func TestMonitorPGAccountCounts(t *testing.T) {
	f := newDeletionPG(t, 7)
	identity := f.nodes["identity"]
	gateway := &App{Role: "gateway", Config: identity.Config, Client: identity.Client}
	if monitorRequest(gateway, "/api/admin/monitor", f.token).Code != 403 {
		t.Fatal("ordinary account could read aggregate statistics")
	}
	peer, token := uiRegressionPeer(t, f)
	deletionExec(t, f.ctx, identity, `UPDATE auth.users SET admin=true WHERE id=$1`, f.user.ID)
	deletionExec(t, f.ctx, identity, `INSERT INTO auth.users(id,username,display_name,password_hash,state,deletion_state)
		SELECT gen_random_uuid(),'fixture_'||i,'fixture','fixture',status,deletion
		FROM (VALUES(1,'banned','none'),(2,'pending','none'),(3,'tombstoned','none'),(4,'active','completed')) v(i,status,deletion)`)
	for _, auth := range []string{f.token, token} {
		w := uiRegressionCall(identity, "PATCH", ownPresencePath, auth, map[string]bool{"online": true})
		if w.Code != 204 {
			t.Fatal("could not renew presence")
		}
	}
	deletionExec(t, f.ctx, identity, `INSERT INTO auth.presence_leases(session_id,expires_at)
		SELECT id, now()+interval '1 minute' FROM auth.sessions WHERE user_id=$1 ON CONFLICT DO NOTHING`, f.user.ID)
	check := func(online int) {
		t.Helper()
		result := deletionBody(t, monitorRequest(gateway, "/api/admin/monitor", f.token), 200)
		counts := result["users"].(map[string]any)
		if counts["registered"] != float64(3) || counts["online"] != float64(online) || counts["offline"] != float64(3-online) {
			t.Fatalf("incorrect account totals: %v", counts)
		}
		accounts := readRegisteredAccounts(t, identity, f.token, "", 3)
		seen := map[string]bool{}
		active := 0
		for _, item := range accounts {
			name := item.Username
			if seen[name] || (name != f.user.Username && name != peer.Username && name != "fixture_1") {
				t.Fatal("duplicate or excluded registration")
			}
			seen[name] = true
			if item.Online {
				active++
				if name == "fixture_1" {
					t.Fatal("a banned account appeared online")
				}
			}
		}
		if len(seen) != 3 || active != online {
			t.Fatal("registration table disagrees with the workbench")
		}
	}
	check(2)
	deletionExec(t, f.ctx, identity, `UPDATE auth.sessions SET revoked_at=now() WHERE user_id=$1`, peer.ID)
	check(1)
	deletionExec(t, f.ctx, identity, `UPDATE auth.presence_leases SET expires_at=now()-interval '1 second'`)
	check(0)
	if f.nodes["sync"].monitorStage(f.ctx) != "jetstream" {
		t.Fatal("unavailable JetStream reported as healthy")
	}
	for range identity.DB.Stat().MaxConns() {
		conn, err := identity.DB.Acquire(f.ctx)
		if err != nil {
			t.Fatal("could not reserve test pool")
		}
		defer conn.Release()
	}
	if identity.monitorStage(f.ctx) != "pool" {
		t.Fatal("saturated connection pool not detected")
	}
}

const registeredAccountsPath = "/api/admin/users/registered"

func readRegisteredAccounts(t *testing.T, identity *App, token, query string, total int) []registeredAccount {
	t.Helper()
	w := monitorRequest(identity, registeredAccountsPath+query, token)
	var page struct {
		Items []registeredAccount `json:"items"`
		Total int                 `json:"total"`
	}
	decoder := json.NewDecoder(w.Body)
	decoder.DisallowUnknownFields()
	if w.Code != http.StatusOK || w.Header().Get("Cache-Control") != "no-store" ||
		decoder.Decode(&page) != nil || page.Items == nil || page.Total != total {
		t.Fatalf("invalid registration response for %q: status %d, total %d, wanted %d", query, w.Code, page.Total, total)
	}
	return page.Items
}

func TestMonitorRegistrationAccessAndPagination(t *testing.T) {
	identity := &App{Role: "identity", Config: Config{RoleURLs: map[string]string{"identity": "http://127.0.0.1:1"}}}
	identity.Client = &http.Client{Transport: syncRegisterAuthFixture{User{}}}
	if monitorRequest(identity, registeredAccountsPath, "ordinary").Code != http.StatusForbidden {
		t.Fatal("only administrators may read registrations")
	}
	identity.Client = &http.Client{Transport: syncRegisterAuthFixture{User{Admin: true}}}
	for _, query := range []string{"?page=0", "?page=bad", "?page=99999999999999", "?limit=-3", "?limit=101", "?q=%00"} {
		if monitorRequest(identity, registeredAccountsPath+query, "administrator").Code != http.StatusBadRequest {
			t.Fatalf("invalid search parameters accepted: %q", query)
		}
	}
}

func TestMonitorPGRegistrationSearch(t *testing.T) {
	f := newDeletionPG(t, 7)
	identity := f.nodes["identity"]
	peer, token := uiRegressionPeer(t, f)
	deletionExec(t, f.ctx, identity, `UPDATE auth.users SET admin = true WHERE id = $1`, f.user.ID)
	deletionExec(t, f.ctx, identity, `UPDATE directory.profiles SET display_name = '最新昵称' WHERE user_id = $1`, peer.ID)
	deletionExec(t, f.ctx, identity, `INSERT INTO auth.users(id,username,display_name,password_hash,created_at)
		SELECT gen_random_uuid(),'member_'||i,'fixture','fixture',now()-interval '1 day' FROM generate_series(1,105) AS i`)
	for _, unauthorized := range []string{"", "host-monitor-token", token} {
		status := monitorRequest(identity, registeredAccountsPath, unauthorized).Code
		if status != http.StatusForbidden && status != http.StatusUnauthorized {
			t.Fatalf("registration list available without admin session: %d", status)
		}
	}
	read := func(query string, total int) []registeredAccount {
		t.Helper()
		return readRegisteredAccounts(t, identity, f.token, query, total)
	}
	if len(read("", 107)) != 20 {
		t.Fatal("unexpected default page size")
	}
	for _, query := range []string{"?q=+%40" + strings.ToUpper(peer.Username) + "+", "?q=" + strings.ToUpper(peer.ID[:20])} {
		items := read(query, 1)
		if len(items) != 1 || items[0].ID != peer.ID || items[0].DisplayName != "最新昵称" || items[0].RegisteredAt.IsZero() {
			t.Fatal("wrong account, current nickname or timestamp")
		}
	}
	first := read("?q=EMBER_&limit=100", 105)
	last := read("?q=member_&limit=100&page=2", 105)
	if len(first) != 100 || len(last) != 5 || len(read("?page=3&limit=100", 107)) != 0 || len(read("?q=%25", 0)) != 0 {
		t.Fatal("search truncated, wildcard expanded or empty page returned data")
	}
	ordered := append(first, last...)
	for i := 1; i < len(ordered); i++ {
		if ordered[i-1].ID <= ordered[i].ID {
			t.Fatal("registration order unstable across pages with equal timestamps")
		}
	}
	all := read("?limit=3", 107)
	if len(all) != 3 || all[0].ID != peer.ID || all[1].ID != f.user.ID || !all[1].RegisteredAt.After(all[2].RegisteredAt) {
		t.Fatal("registrations not ordered most recent first")
	}
}

func TestMonitorPGDebugDeviceProjection(t *testing.T) {
	f := newDeletionPG(t, 7)
	identity := f.nodes["identity"]
	identity.Config.DeploymentMode = "debug"
	deletionExec(t, f.ctx, identity, `UPDATE auth.users SET admin=true WHERE id=$1`, f.user.ID)
	f.user.Admin = true
	tx, err := identity.DB.Begin(f.ctx)
	if err != nil {
		t.Fatal(err)
	}
	defer tx.Rollback(f.ctx)
	session, err := identity.issueSession(f.ctx, tx, f.user, "debug administrator", 1, 1, 1, true)
	if err != nil || tx.Commit(f.ctx) != nil {
		t.Fatal("failed to create debug web session")
	}
	ref := syncRef{Owner: "auth", Kind: "devices", ID: f.user.ID}
	p, err := identity.syncHydrateOnce(httptest.NewRequest("POST", "/internal/sync/hydrate", nil), f.user.ID, ref)
	if err != nil {
		t.Fatal("failed to read device projection")
	}
	raw, err := json.Marshal(p.Object)
	if err != nil {
		t.Fatalf("device projection must be encodable in local time zones: %v", err)
	}
	var devices struct {
		Items []struct {
			ID       string `json:"deviceId"`
			Access   string `json:"accessExpiresAt"`
			Idle     string `json:"idleExpiresAt"`
			Absolute string `json:"absoluteExpiresAt"`
		} `json:"items"`
	}
	if json.Unmarshal(raw, &devices) != nil {
		t.Fatal("invalid device projection")
	}
	for _, device := range devices.Items {
		if device.ID == session.Result.DeviceID {
			want := debugWebSessionDeadline.Format(time.RFC3339)
			if device.Access != want || device.Idle != want || device.Absolute != want {
				t.Fatal("debug browser deadlines changed in sync transport")
			}
			return
		}
	}
	t.Fatal("debug browser session missing")
}
