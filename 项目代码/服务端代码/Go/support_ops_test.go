// support_ops_test.go
// JobsIM
// Created by Jobs on 2026年12月30日，星期三.

package jobsim

import (
	"bytes"
	"context"
	"encoding/json"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"github.com/jackc/pgx/v5"
)

func TestSupportOpsAI(t *testing.T) {
	t.Setenv("JOBS_IM_SUPPORT_AI_MODEL", "support-model")
	key := newID()
	t.Setenv("JOBS_IM_SUPPORT_AI_KEY", key)
	for _, endpoint := range []string{"", "http://localhost/v1/chat/completions", "https://example.com/v1/chat/completions",
		"http://127.0.0.1/v1/chat/completions?private=1", "http://example.com@127.0.0.1/v1/chat/completions", "http://127.0.0.1/other"} {
		t.Setenv("JOBS_IM_SUPPORT_AI_URL", endpoint)
		if supportAIEnabled() {
			t.Fatal("unsafe endpoint enabled")
		}
	}
	event := supportTicket{ID: newID(), TraceID: newID(), Status: 503, Code: "untrusted payload", Service: "media"}
	var hits atomic.Int32
	stub := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		data, err := io.ReadAll(r.Body)
		if err != nil || r.Method != "POST" || r.URL.Path != "/v1/chat/completions" || r.Header.Get("Authorization") != "Bearer "+key {
			t.Error("unexpected AI request")
		}
		for _, forbidden := range []string{event.TraceID, event.ID, event.Code, key, "traceId", "userId"} {
			if bytes.Contains(data, []byte(forbidden)) {
				t.Error("unexpected private data in AI payload")
			}
		}
		if !json.Valid(data) || !bytes.Contains(data, []byte("HTTP_503")) || !bytes.Contains(data, []byte("media")) {
			t.Error("missing safe diagnostic")
		}
		switch hits.Add(1) {
		case 1:
			io.WriteString(w, `{"choices":[{"message":{"content":"Check the media service."}}]}`)
		case 2:
			http.Redirect(w, r, "/unexpected", 307)
		case 3:
			io.WriteString(w, `{"choices":[{"message":{"content":"https://example.com"}}]}`)
		case 4:
			io.WriteString(w, strings.Repeat("X", 17000))
		case 5:
			io.WriteString(w, `{"choices":[{"message":{"content":"`+key+`"}}]}`)
		default:
			http.Error(w, "private", 503)
		}
	}))
	defer stub.Close()
	t.Setenv("JOBS_IM_SUPPORT_AI_URL", stub.URL+"/v1/chat/completions")
	if text, source := supportAnalysis(t.Context(), event, "en"); source != "ai" || text != "Check the media service." {
		t.Fatalf("missing local AI result (%s)", source)
	}
	for range 5 {
		if text, source := supportAnalysis(t.Context(), event, "en"); source != "rules" || text == "" || strings.Contains(text, key) {
			t.Fatal("unsafe response not discarded")
		}
	}
	if hits.Load() != 6 {
		t.Fatal("redirect followed")
	}
}

func TestSupportOpsPostgres(t *testing.T) {
	dsn := os.Getenv("JOBS_IM_TEST_SUPPORT_OPS_DATABASE_URL")
	if dsn == "" {
		t.Skip("requires an empty local jobsim_ops_test_* database")
	}
	cfg, err := pgx.ParseConfig(dsn)
	if err != nil || !(net.ParseIP(cfg.Host).IsLoopback() || filepath.IsAbs(cfg.Host)) || !strings.HasPrefix(cfg.Database, "jobsim_ops_test_") || len(cfg.Fallbacks) > 0 {
		t.Fatal("dedicated local database required")
	}
	ctx, cancel := context.WithTimeout(t.Context(), 30*time.Second)
	defer cancel()
	must := func(err error) {
		t.Helper()
		if err != nil {
			t.Fatal(err)
		}
	}
	db, err := pgx.ConnectConfig(ctx, cfg)
	must(err)
	var empty bool
	err = db.QueryRow(ctx, "SELECT to_regnamespace('auth') IS NULL").Scan(&empty)
	db.Close(ctx)
	if err != nil || !empty {
		t.Fatal("fresh database required")
	}
	t.Setenv("JOBS_IM_SUPPORT_AI_URL", "")
	t.Setenv("JOBS_IM_SUPPORT_AI_MODEL", "")
	t.Setenv("JOBS_IM_SUPPORT_AI_KEY", "")

	c, err := PrepareConfig(Config{StateDir: t.TempDir(), DatabaseURL: dsn})
	must(err)
	journal := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) { respond(w, 200, journalState{1}) }))
	defer journal.Close()
	c.RoleURLs["journal"] = journal.URL
	a, err := NewApp(ctx, c, "identity")
	must(err)
	defer a.Close()
	identity := httptest.NewServer(a.Handler())
	defer identity.Close()
	c.RoleURLs["identity"] = identity.URL
	gateway, err := NewApp(ctx, c, "gateway")
	must(err)
	defer gateway.Close()
	h := gateway.Handler()
	actor := func(name string, admin bool) authResult {
		t.Helper()
		u := User{ID: newID(), Username: name, Admin: admin}
		tx, err := a.DB.Begin(ctx)
		must(err)
		defer tx.Rollback(ctx)
		_, err = tx.Exec(ctx, `INSERT INTO auth.users(id,username,display_name,password_hash,admin) VALUES($1,$2,$2,'fixture',$3)`, u.ID, name, admin)
		must(err)
		session, err := a.issueSession(ctx, tx, u, "ops-test", 1, 1, 1, false)
		must(err)
		must(tx.Commit(ctx))
		return session.Result
	}
	admin := actor("AdminTest", true)
	reader := actor("ReaderTest", false)
	call := func(token, view, fields string, want int) supportOperationsResult {
		t.Helper()
		req := httptest.NewRequest("POST", "/api/support/logs/ops", strings.NewReader(`{"viewId":"`+view+`",`+fields+`}`))
		if token != "" {
			req.Header.Set("Authorization", "Bearer "+token)
		}
		w := httptest.NewRecorder()
		h.ServeHTTP(w, req)
		if w.Code != want || w.Header().Get("Cache-Control") != "no-store" {
			t.Fatalf("ops %d want %d: %s", w.Code, want, w.Body)
		}
		var result supportOperationsResult
		if want == 200 {
			must(json.Unmarshal(w.Body.Bytes(), &result))
			if result.Tickets == nil || result.Alerts == nil || strings.Contains(w.Body.String(), "private") || strings.Contains(w.Body.String(), reader.User.ID) {
				t.Fatal("invalid operations response")
			}
		}
		return result
	}
	list := `"action":"list"`
	threshold := `"action":"configure","threshold":2`
	call("", "@instance", list, 401)
	call(reader.Token, "@instance", list, 403)
	first := call(admin.Token, "@instance", list, 200)
	if !first.Admin || first.AIEnabled || first.Threshold != 0 || len(first.Alerts)+len(first.Tickets) != 0 {
		t.Fatal("incorrect defaults")
	}
	call(admin.Token, "@instance", threshold, 200)
	for _, service := range []string{"media", "message"} {
		must(ApplySupportLogView(ctx, c, "set-log-view", newID(), service, service, service, ""))
	}
	must(ApplySupportLogView(ctx, c, "grant-log-view", newID(), "media", "", "", reader.User.ID))
	call(admin.Token, "@instance", list, 403)
	call(reader.Token, "message", list, 403)
	call(reader.Token, "media", threshold, 403)
	for _, bad := range []string{
		`"action":"configure"`, `"action":"configure","threshold":10001`, `"action":"private"`,
		list + `,"phone":"private"`, list + `,"id":"private"`, `"action":"analyze","traceId":"private"`,
		`"action":"create","traceId":"00000000-0000-0000-0000-0000000000--"`,
	} {
		call(admin.Token, "media", bad, 400)
	}
	call(admin.Token, "media", threshold, 200)
	call(admin.Token, "message", `"action":"configure","threshold":1`, 200)
	send := func(service string, status int) string {
		t.Helper()
		trace := newID()
		event := supportEvent{Service: service, Status: status, Code: "private", TraceID: trace, At: time.Now().UTC().Add(-time.Second)}
		must(gateway.rpc(ctx, "identity", supportLogIngest, supportBatch{Events: []supportEvent{event}}, nil))
		return trace
	}
	media := send("media", 503)
	send("media", 429)
	other := send("message", 503)
	var count int
	countAlerts := func(want int) {
		t.Helper()
		must(a.DB.QueryRow(ctx, "SELECT count(*) FROM auth.support_alerts").Scan(&count))
		if count != want {
			t.Fatalf("ingestion generated %d alerts, want %d", count, want)
		}
	}
	countAlerts(1)
	send("media", 502)
	countAlerts(2)
	send("media", 500)
	countAlerts(2)
	queue := call(reader.Token, "media", list, 200)
	if queue.Admin || queue.Threshold != 2 || len(queue.Alerts) != 1 || queue.Alerts[0].Service != "media" || queue.Alerts[0].Count != 3 {
		t.Fatalf("bad queue %+v", queue)
	}
	ack := `"action":"ack","id":"` + queue.Alerts[0].ID + `"`
	call(reader.Token, "media", ack, 403)
	call(admin.Token, "message", ack, 404)
	if !call(admin.Token, "media", ack, 200).Alerts[0].Acknowledged {
		t.Fatal("alert not acknowledged")
	}
	send("media", 503)
	countAlerts(2)

	create := `"action":"create","traceId":"`
	call(reader.Token, "media", create+other+`"`, 404)
	for range 2 {
		queue = call(reader.Token, "media", create+media+`"`, 200)
		if len(queue.Tickets) != 1 || queue.Tickets[0].TraceID != media || queue.Tickets[0].Code != "HTTP_503" || queue.Tickets[0].Resolved {
			t.Fatal("ticket was not deduplicated or redacted")
		}
	}
	resolve := `"action":"resolve","id":"` + queue.Tickets[0].ID + `"`
	call(reader.Token, "media", resolve, 403)
	call(admin.Token, "message", resolve, 404)
	if !call(admin.Token, "media", resolve, 200).Tickets[0].Resolved {
		t.Fatal("ticket not resolved")
	}

	analyze := `"action":"analyze","language":"zh-CN","traceId":"` + media + `"`
	if x := call(reader.Token, "media", analyze, 200); x.Source != "rules" || x.Analysis == "" {
		t.Fatal("no rules fallback")
	}
	var hits atomic.Int32
	stub := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if hits.Add(1) == 2 {
			_, err := a.DB.Exec(ctx, "DELETE FROM auth.support_log_grants WHERE user_id=$1", reader.User.ID)
			if err != nil {
				t.Error(err)
			}
		}
		io.WriteString(w, `{"choices":[{"message":{"content":"检查媒体服务。"}}]}`)
	}))
	defer stub.Close()
	t.Setenv("JOBS_IM_SUPPORT_AI_URL", stub.URL+"/v1/chat/completions")
	t.Setenv("JOBS_IM_SUPPORT_AI_MODEL", "test")
	call(reader.Token, "media", list, 200)
	call(reader.Token, "media", `"action":"analyze","traceId":"`+other+`"`, 404)
	if hits.Load() != 0 {
		t.Fatal("model invoked without an explicit authorized analysis")
	}
	if x := call(reader.Token, "media", analyze, 200); x.Source != "ai" || x.Analysis != "检查媒体服务。" {
		t.Fatal("missing authorized AI result")
	}
	call(reader.Token, "media", analyze, 403)
	call(reader.Token, "media", list, 403)
	if hits.Load() != 2 {
		t.Fatal("unexpected AI call count")
	}
	must(a.DB.QueryRow(ctx, `SELECT count(*) FROM auth.support_queries
		WHERE actor_id=$1 AND filters='ops:analyze' AND outcome='denied' AND returned=0`, reader.User.ID).Scan(&count))
	if count != 1 {
		t.Fatal("revocation during analysis was not audited")
	}
	_, err = a.DB.Exec(ctx, `DELETE FROM auth.support_events WHERE trace_id=$1`, media)
	must(err)
	if x := call(admin.Token, "media", list, 200); len(x.Tickets) != 1 || !x.Tickets[0].Resolved || !x.Alerts[0].Acknowledged {
		t.Fatal("lost durable operation state")
	}
	call(admin.Token, "media", `"action":"configure","threshold":0`, 200)
	_, err = a.DB.Exec(ctx, `UPDATE auth.support_alerts SET at=now()-interval '10 minutes' WHERE service='media'`)
	must(err)
	send("media", 503)
	countAlerts(2)
	must(ApplySupportLogView(ctx, c, "set-log-view", newID(), "media", "media", "media", ""))
	if x := call(admin.Token, "media", list, 200); x.Threshold != 0 || len(x.Alerts) != 0 {
		t.Fatal("view replacement reused alert configuration")
	}

	must(a.DB.QueryRow(ctx, `SELECT count(DISTINCT outcome) FROM auth.support_queries WHERE filters LIKE 'ops:%'`).Scan(&count))
	if count < 4 {
		t.Fatal("allowed/denied/missing/invalid operations not audited")
	}
	must(a.DB.QueryRow(ctx, `SELECT count(*) FROM auth.support_queries WHERE filters LIKE '%private%' OR view_id LIKE '%private%'`).Scan(&count))
	if count != 0 {
		t.Fatal("unsafe audit data")
	}
	_, err = a.DB.Exec(ctx, `INSERT INTO auth.rate_windows(subject,window_start,count)
        SELECT $1::text,date_trunc('minute',now())+delta*interval '1 minute',30 FROM generate_series(0,1) delta
        ON CONFLICT(subject,window_start) DO UPDATE SET count=30`, "support-logs:ops:"+admin.User.ID)
	must(err)
	call(admin.Token, "media", list, 429)
}
