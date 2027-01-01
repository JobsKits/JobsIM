// support_logs_test.go
// JobsIM
// Created by Jobs on 2026年12月28日，星期一.

package jobsim

import (
	"bytes"
	"context"
	"encoding/json"
	"net"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"github.com/jackc/pgx/v5"
)

func TestSupportLogFilters(t *testing.T) {
	id := newID()
	for _, q := range []string{"", id, "404", "RATE_LIMITED", "status:429 AND level:warn", "service:\"media\" CODE:HTTP_422 traceId:" + id} {
		if !new(supportFilter).parse(q) {
			t.Errorf("rejected %q", q)
		}
	}
	for _, q := range []string{"service:*", "status:399", "code:", "service:journal", "status:500 OR status:400", "level:error level:warn", "level:info", "traceId:abc", "traceId:------------------------------------", "message:hi", "status:500 AND", "AND level:error", "a b", "status:500'", "code:abc;", "code:" + strings.Repeat("X", 600)} {
		if new(supportFilter).parse(q) {
			t.Errorf("accepted %q", q)
		}
	}
	now := time.Now()
	for _, q := range []supportSearch{
		{ViewID: "chat", Minutes: 31}, {ViewID: "chat", Minutes: 60, Before: -1}, {ViewID: "chat", Minutes: 15, To: now},
		{ViewID: "chat", From: now.Add(-25 * time.Hour), To: now}, {ViewID: "chat", From: now, To: now.Add(time.Minute)},
		{ViewID: "chat", From: now, To: now},
	} {
		if q.window(now) {
			t.Fatal("accepted invalid time or cursor")
		}
	}
}

func TestSupportLogBoundedQueue(t *testing.T) {
	down := httptest.NewServer(http.NotFoundHandler())
	down.Close()
	a := &App{Role: "gateway", Config: Config{RoleURLs: map[string]string{"identity": down.URL, "control": down.URL}}}
	a.supportLogs.queue = make(chan supportEvent, 1)
	h := a.Handler()
	for _, path := range []string{"/api/admin/users", "/api/support/logs/query", "/api/host/token", "/internal/monitor/support-logs", "/api/auth/login", "/api/auth/login"} {
		resp := httptest.NewRecorder()
		h.ServeHTTP(resp, httptest.NewRequest("GET", path, nil))
		if path == "/api/auth/login" {
			if resp.Code != 503 || !validObjectID(resp.Header().Get(supportTraceHeader)) {
				t.Fatal("missing failure trace")
			}
		} else if len(a.supportLogs.queue) != 0 {
			t.Fatal("logged administrative request")
		}
	}
	if !a.supportLogs.gap.Load() || a.monitorHTTPStage() != "http" || (<-a.supportLogs.queue).Code != "DEPENDENCY_UNAVAILABLE" {
		t.Fatal("queue overflow or dependency failure not signaled")
	}
}

func TestSupportLogsPostgres(t *testing.T) {
	dsn := os.Getenv("JOBS_IM_TEST_SUPPORT_LOGS_DATABASE_URL")
	if dsn == "" {
		t.Skip("requires an empty local jobsim_logs_test_* database")
	}
	cfg, err := pgx.ParseConfig(dsn)
	if err != nil || !(net.ParseIP(cfg.Host).IsLoopback() || filepath.IsAbs(cfg.Host)) || !strings.HasPrefix(cfg.Database, "jobsim_logs_test_") || len(cfg.Fallbacks) > 0 {
		t.Fatal("dedicated local database required")
	}
	ctx, cancel := context.WithTimeout(t.Context(), 30*time.Second)
	defer cancel()
	check := func(err error) {
		t.Helper()
		if err != nil {
			t.Fatal(err)
		}
	}
	db, err := pgx.ConnectConfig(ctx, cfg)
	check(err)
	var empty bool
	err = db.QueryRow(ctx, "SELECT to_regnamespace('auth') IS NULL").Scan(&empty)
	defer db.Close(ctx)
	if err != nil || !empty {
		t.Fatal("fresh database required")
	}

	// 从上一版表结构升级。既有记录不能丢失，也不能推断历史账号。
	_, err = db.Exec(ctx, `CREATE SCHEMA auth;
        CREATE TABLE auth.support_events (
            seq bigserial PRIMARY KEY, at timestamptz NOT NULL, service text NOT NULL,
            status smallint NOT NULL CHECK(status BETWEEN 400 AND 599), code text NOT NULL,
            trace_id uuid UNIQUE NOT NULL, duration_ms bigint NOT NULL CHECK(duration_ms >= 0)
        );
        INSERT INTO auth.support_events(at,service,status,code,trace_id,duration_ms)
        VALUES(now()-interval '10 hours','identity',403,'HTTP_403',gen_random_uuid(),7)`)
	check(err)

	c, err := PrepareConfig(Config{StateDir: t.TempDir(), DatabaseURL: dsn})
	check(err)
	journal := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) { respond(w, 200, journalState{1}) }))
	defer journal.Close()
	c.RoleURLs["journal"] = journal.URL
	directory, err := NewApp(ctx, c, "directory")
	check(err)
	defer directory.Close()
	directoryServer := httptest.NewServer(directory.Handler())
	defer directoryServer.Close()
	c.RoleURLs["directory"] = directoryServer.URL
	a, err := NewApp(ctx, c, "identity")
	check(err)
	defer a.Close()
	check(a.migrate(ctx))
	var migrated bool
	check(a.DB.QueryRow(ctx, `SELECT actor_id IS NULL AND client='' AND version='' AND action='' AND spans='[]'::jsonb
        FROM auth.support_events WHERE code='HTTP_403'`).Scan(&migrated))
	if !migrated {
		t.Fatal("invalid legacy migration")
	}
	identity := httptest.NewServer(a.Handler())
	defer identity.Close()
	c.RoleURLs["identity"] = identity.URL
	makeActor := func(name string, admin bool) initialAuthDelivery {
		t.Helper()
		u := User{ID: newID(), Username: name, Admin: admin}
		tx, err := a.DB.Begin(ctx)
		check(err)
		defer tx.Rollback(ctx)
		_, err = tx.Exec(ctx, `INSERT INTO auth.users(id,username,display_name,password_hash,admin) VALUES($1,$2,$2,'fixture',$3)`, u.ID, name, admin)
		check(err)
		result, err := a.issueSession(ctx, tx, u, "support-test", 1, 1, 1, false)
		check(err)
		check(tx.Commit(ctx))
		return result
	}
	reader, other, admin := makeActor("SupportUser", false), makeActor("RegularUser", false), makeActor("AdminUser", true)
	media := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/api/media/ok" {
			respond(w, 200, nil)
			return
		}
		writeError(w, r, fail(429, "RATE_LIMITED", "private-message"))
	}))
	defer media.Close()
	c.RoleURLs["media"] = media.URL
	gateway, err := NewApp(ctx, c, "gateway")
	check(err)
	defer gateway.Close()
	h := gateway.Handler()
	call := func(token, method, path, body string, want int) *httptest.ResponseRecorder {
		t.Helper()
		req := httptest.NewRequest(method, path, strings.NewReader(body))
		if token != "" {
			req.Header.Set("Authorization", "Bearer "+token)
		}
		req.Header.Set("X-Request-ID", "untrusted-secret")
		req.Header.Set("X-JobsIM-Trace-ID", "not-a-trace")
		w := httptest.NewRecorder()
		h.ServeHTTP(w, req)
		if w.Code != want {
			t.Fatalf("%s: %d want %d: %s", path, w.Code, want, w.Body.String())
		}
		return w
	}
	const access = "/api/support/logs/access"
	const query = "/api/support/logs/query"
	const all = `{"viewId":"media","minutes":15}`
	call("", "GET", access, "", 401)
	call(other.Result.Token, "POST", query, all, 403)
	call(reader.Result.Token, "GET", "/api/admin/users", "", 403)
	call(reader.Result.Token, "POST", supportLogIngest, "{}", 404)
	call(reader.Result.Token, "GET", "/api/media/ok", "", 200)
	if len(gateway.supportLogs.queue) != 0 {
		t.Fatal("logged support, admin or successful request")
	}
	read := func(payload string, want int) string {
		t.Helper()
		w := call(reader.Result.Token, "POST", query, payload, want)
		if w.Header().Get("Cache-Control") != "no-store" {
			t.Fatal("cacheable result")
		}
		return w.Body.String()
	}
	const instanceQuery = `{"viewId":"@instance","minutes":15}`
	var accessReply struct {
		Allowed  bool
		Admin    bool
		Advanced bool
		Views    []supportLogView
	}
	check(json.Unmarshal(call(admin.Result.Token, "GET", access, "", 200).Body.Bytes(), &accessReply))
	if !accessReply.Allowed || !accessReply.Admin || !accessReply.Advanced || len(accessReply.Views) != 1 || accessReply.Views[0].ID != instanceLogViewID ||
		len(accessReply.Views[0].Services) != 8 {
		t.Fatal("missing administrator view on an unconfigured instance")
	}
	var ungranted struct {
		Allowed bool
		Views   []supportLogView
	}
	check(json.Unmarshal(call(other.Result.Token, "GET", access, "", 200).Body.Bytes(), &ungranted))
	if ungranted.Allowed || len(ungranted.Views) != 0 {
		t.Fatal("unexpected default access for a non-admin")
	}
	call(other.Result.Token, "POST", query, instanceQuery, 403)
	var emptyPage supportResult
	check(json.Unmarshal(call(admin.Result.Token, "POST", query, instanceQuery, 200).Body.Bytes(), &emptyPage))
	if emptyPage.Items == nil || emptyPage.Total != 0 {
		t.Fatal("empty event history should be searchable")
	}
	events := supportBatch{}
	now := time.Now().UTC()
	for i := range 33 {
		service := "media"
		if i == 32 {
			service = "message"
		}
		events.Events = append(events.Events, supportEvent{At: now.Add(time.Duration(i-45) * time.Second), Service: service, Status: 503, Code: "private-message", TraceID: newID(), DurationMS: 5})
	}
	check(gateway.rpc(ctx, "identity", supportLogIngest, events, nil))
	// A real reverse proxy error is collected asynchronously and is searchable by its response header.
	w := call(reader.Result.Token, "GET", "/api/media/private-message?token=private-message", "", 429)
	trace := w.Header().Get(supportTraceHeader)
	if !validObjectID(trace) {
		t.Fatal("trace not minted by gateway")
	}
	workerCtx, stop := context.WithCancel(ctx)
	done := make(chan struct{})
	go func() { defer close(done); gateway.flushSupportLogs(workerCtx) }()
	defer func() { stop(); <-done }()
	deadline := time.Now().Add(4 * time.Second)
	for {
		var n int
		check(a.DB.QueryRow(ctx, `SELECT count(*) FROM auth.support_events WHERE trace_id=$1`, trace).Scan(&n))
		if n == 1 {
			break
		}
		if time.Now().After(deadline) {
			t.Fatal("worker failed to persist event")
		}
		time.Sleep(25 * time.Millisecond)
	}
	var found supportResult
	byTrace := `{"viewId":"@instance","minutes":15,"query":"traceId:` + trace + `"}`
	reply := call(admin.Result.Token, "POST", query, byTrace, 200)
	check(json.Unmarshal(reply.Body.Bytes(), &found))
	if found.Total != 1 || len(found.Items) != 1 || found.Items[0].TraceID != trace || found.Items[0].Status != 429 ||
		strings.Contains(reply.Body.String(), "private-message") {
		t.Fatal("default view did not return the redacted gateway event")
	}
	var audited bool
	check(a.DB.QueryRow(ctx, `SELECT EXISTS(SELECT FROM auth.support_queries
		WHERE actor_id=$1 AND view_id=$2 AND outcome='allowed' AND returned=1)`, admin.Result.User.ID, instanceLogViewID).Scan(&audited))
	if !audited {
		t.Fatal("missing default view audit")
	}

	for _, service := range []string{"media", "message"} {
		check(ApplySupportLogView(ctx, c, "set-log-view", newID(), service, service, service, ""))
	}
	grant := func(action string) {
		t.Helper()
		check(ApplySupportLogView(ctx, c, action+"-log-view", newID(), "media", "", "", reader.Result.User.ID))
	}
	grant("grant")

	call(admin.Result.Token, "POST", query, instanceQuery, 403)
	read(instanceQuery, 403)
	if strings.Contains(call(reader.Result.Token, "GET", access, "", 200).Body.String(), "message") || !strings.Contains(call(admin.Result.Token, "GET", access, "", 200).Body.String(), "message") {
		t.Fatal("view scope")
	}
	read(`{"viewId":"message","minutes":15}`, 403)
	read(`{"viewId":"media","minutes":15,"query":"service:message"}`, 403)
	read(`{"viewId":"media","minutes":15,"userId":"x"}`, 400)
	read(all+"{}", 400)
	read(`{"viewId":"media","minutes":15,"query":"body:private-message"}`, 400)
	result := func(payload string) supportResult {
		t.Helper()
		b := read(payload, 200)
		for _, unsafe := range []string{"private-message", "untrusted-secret", "not-a-trace", reader.Result.Token, "/api/", "message", reader.Result.User.ID} {
			if strings.Contains(b, unsafe) {
				t.Fatal("raw or unauthorized fields escaped")
			}
		}
		var page supportResult
		check(json.Unmarshal([]byte(b), &page))
		sum := 0
		for _, count := range page.Buckets {
			sum += count
		}
		if sum != page.Total {
			t.Fatal("histogram differs from results")
		}
		return page
	}
	page := result(all)
	if page.Total != 33 || len(page.Items) != 30 || page.NextBefore == 0 || page.Items[0].TraceID != trace || page.Items[0].Code != "RATE_LIMITED" || page.Items[1].Code != "HTTP_503" {
		t.Fatalf("bad first page: %+v", page)
	}
	if page.Stats.Error != 32 || page.Stats.Warn != 1 || len(page.Stats.Groups) != 2 || page.Stats.Groups[0].Count != 32 ||
		len(page.Stats.Rankings) != 1 || page.Stats.Rankings[0].Count != 33 || page.Stats.Previous != nil {
		t.Fatal("statistics must reflect every matching row and suppress incomplete comparisons")
	}
	if result(`{"viewId":"media","minutes":30,"scene":"server"}`).Total != 32 || result(`{"viewId":"media","minutes":360,"scene":"rate"}`).Total != 1 {
		t.Fatal("status scene mismatch")
	}
	cursor, err := json.Marshal(supportSearch{ViewID: "media", Minutes: 15, Before: page.NextBefore, From: page.From, To: page.To})
	check(err)
	next := result(string(cursor))
	if !next.From.Equal(page.From) || !next.To.Equal(page.To) || next.Total != page.Total {
		t.Fatal("pagination shifted time window")
	}
	if len(next.Items) != 3 || next.NextBefore != 0 || next.Items[0].TraceID == page.Items[29].TraceID {
		t.Fatal("invalid cursor")
	}
	focused := result(`{"viewId":"media","minutes":60,"query":"traceId:` + trace + ` AND service:media level:warn status:429"}`)
	if focused.Total != 1 || focused.Items[0].TraceID != trace {
		t.Fatal("trace query")
	}
	custom, _ := json.Marshal(supportSearch{ViewID: "media", From: now.Add(-time.Minute), To: now, Query: "code:HTTP_503"})
	if result(string(custom)).Total != 32 {
		t.Fatal("custom time range")
	}
	if result(`{"viewId":"media","minutes":15,"query":"404"}`).Total != 0 {
		t.Fatal("empty query")
	}
	var raw []byte
	check(a.DB.QueryRow(ctx, `SELECT json_agg(t) FROM auth.support_queries t`).Scan(&raw))
	if bytes.Contains(raw, []byte("private-message")) || bytes.Contains(raw, []byte(trace)) || !bytes.Contains(raw, []byte("denied")) || !bytes.Contains(raw, []byte("allowed")) {
		t.Fatal("unsafe or missing access audit")
	}
	_, err = a.DB.Exec(ctx, `UPDATE auth.support_health SET seen_at=now()-interval '80 seconds',cleaned_at=now()-interval '2 minutes';
		INSERT INTO auth.support_events(at,service,status,code,trace_id,duration_ms) VALUES(now()-interval '25 hours','media',404,'HTTP_404',gen_random_uuid(),10);
		INSERT INTO auth.support_queries(actor_id,at,view_id,outcome,filters,returned) VALUES(gen_random_uuid(),now()-interval '31 days','media','allowed','',0)`)
	check(err)
	if !result(all).Limited {
		t.Fatal("stale collector was not signaled")
	}
	check(gateway.rpc(ctx, "identity", supportLogIngest, supportBatch{}, nil))
	var expired bool
	check(a.DB.QueryRow(ctx, `SELECT EXISTS(SELECT FROM auth.support_events WHERE at<now()-interval '24 hours')
		OR EXISTS(SELECT FROM auth.support_queries WHERE at<now()-interval '30 days')`).Scan(&expired))
	if expired || !result(all).Limited {
		t.Fatal("cleanup or collection gap missing")
	}
	grant("revoke")
	read(all, 403)
	grant("grant")
	_, err = a.DB.Exec(ctx, `INSERT INTO auth.rate_windows(subject,window_start,count)
		SELECT $1,date_trunc('minute',now())+n*interval '1 minute',30 FROM generate_series(0,1) n
		ON CONFLICT(subject,window_start) DO UPDATE SET count=30`, "support-logs:"+reader.Result.User.ID)
	check(err)
	read(all, 429)
	_, err = a.DB.Exec(ctx, `UPDATE auth.sessions SET revoked_at=now() WHERE id=$1`, reader.SessionID)
	check(err)
	call(reader.Result.Token, "POST", query, all, 401)
	t.Run("trace-and-dimensions", func(t *testing.T) { verifySupportTracing(t, ctx, a, c, admin, other) })
}
