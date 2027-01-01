// support_log_trace_test.go
// JobsIM
// Created by Jobs on 2026年12月30日，星期三.

package jobsim

import (
	"context"
	"encoding/json"
	"maps"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

func TestSupportLogDimensions(t *testing.T) {
	for _, duration := range []int{5, 15, 30, 60, 360, 1440} {
		q := supportSearch{ViewID: instanceLogViewID, Minutes: duration}
		if !q.window(time.Now()) || q.To.Sub(q.From) != time.Duration(duration)*time.Minute {
			t.Errorf("range %d", duration)
		}
	}
	for _, tc := range []struct{ role, method, path, scene string }{
		{"identity", "POST", "/api/auth/login", "login"},
		{"identity", "POST", "/api/auth/recover", "account"},
		{"message", "POST", "/api/conversations/123/messages", "send"},
		{"message", "GET", "/api/conversations/123/messages", "request"},
		{"media", "POST", "/api/media", "upload"},
		{"sync", "GET", "/api/sync/changes", "sync"},
	} {
		if supportAction(tc.role, tc.method, tc.path) != tc.scene {
			t.Errorf("wrong action %v", tc)
		}
	}
	for _, q := range []supportSearch{{Version: "2.1 private"}, {Client: "unknown"}, {Scene: "request"}, {User: " "}} {
		if new(supportFilter).additional(q) {
			t.Error("invalid dimensions")
		}
	}
}

// 复用专用临时身份库及权限样本，走真实网关、媒体、身份和功能控制四个角色。
func verifySupportTracing(t *testing.T, ctx context.Context, identity *App, c Config, admin, user initialAuthDelivery) {
	t.Helper()
	must := func(err error) {
		t.Helper()
		if err != nil {
			t.Fatal(err)
		}
	}
	c.RoleURLs = maps.Clone(c.RoleURLs)
	for _, role := range []string{"control", "media"} {
		app, err := NewApp(ctx, c, role)
		must(err)
		defer app.Close()
		endpoint := httptest.NewServer(app.Handler())
		defer endpoint.Close()
		c.RoleURLs[role] = endpoint.URL
	}
	gateway, err := NewApp(ctx, c, "gateway")
	must(err)
	defer gateway.Close()
	h := gateway.Handler()
	post := func(actor initialAuthDelivery, path string, payload any, want int) string {
		t.Helper()
		data, err := json.Marshal(payload)
		must(err)
		req := httptest.NewRequest("POST", "/api/"+path, strings.NewReader(string(data)))
		req.Header.Set("Content-Type", "application/json")
		req.Header.Set("Authorization", "Bearer "+actor.Result.Token)
		req.Header.Set("X-JobsIM-Client", "android")
		req.Header.Set("X-JobsIM-Version", "3.2.1")
		fake := newID()
		req.Header.Set(supportTraceHeader, fake)
		req.Header.Set(supportDetailHeader, "untrusted")
		w := httptest.NewRecorder()
		h.ServeHTTP(w, req)
		if w.Code != want {
			t.Fatalf("%s: got %d want %d: %s", path, w.Code, want, w.Body.String())
		}
		if w.Header().Get(supportDetailHeader) != "" || w.Header().Get(supportTraceHeader) == fake {
			t.Fatal("untrusted metadata escaped")
		}
		if path == "media" {
			return w.Header().Get(supportTraceHeader)
		}
		if w.Header().Get("Cache-Control") != "no-store" {
			t.Fatal("cacheable support response")
		}
		return w.Body.String()
	}
	must(ApplySupportLogView(ctx, c, "set-log-view", newID(), "detail", "Detail", "media,identity,control", ""))
	must(ApplySupportLogView(ctx, c, "grant-log-view", newID(), "media", "", "", user.Result.User.ID))
	const phone = "+12025550123"
	_, err = identity.DB.Exec(ctx, `INSERT INTO auth.contact_binding_claims(kind,value_digest,user_id) VALUES ('phone',$1,$2)`,
		identity.contactBindingDigest("phone", phone), user.Result.User.ID)
	must(err)
	_, err = identity.DB.Exec(ctx, `UPDATE auth.users SET display_name='旧昵称' WHERE id=$1`, user.Result.User.ID)
	must(err)
	_, err = identity.DB.Exec(ctx, `INSERT INTO directory.profiles(user_id,display_name) VALUES($1,'客服样本')`, user.Result.User.ID)
	must(err)
	// 上传结果核对走独立鉴权。即使请求中提供另一账号，也只能关联真实会话。
	post(user, "media/upload-results", mediaUploadRequest{
		RequestID: newID(), UserID: admin.Result.User.ID, DeviceID: newID(), FamilyID: newID(),
		Epoch: "1", Name: "fixture", Size: "1", Digest: strings.Repeat("0", 64),
	}, http.StatusConflict)
	if len(gateway.supportLogs.queue) != 1 {
		t.Fatal("missing upload verification failure")
	}
	verification := <-gateway.supportLogs.queue
	if verification.ActorID != user.Result.User.ID || len(verification.Spans) < 2 || verification.Spans[0].Action != "authorize" {
		t.Fatal("upload verification used untrusted identity")
	}
	trace := post(user, "media", struct{}{}, http.StatusRequestEntityTooLarge)
	if !validObjectID(trace) || len(gateway.supportLogs.queue) != 1 {
		t.Fatal("missing upload failure")
	}
	const client = "support/logs/client"
	const timeline = "support/logs/timeline"
	const query = "support/logs/query"
	// 先上报客户端，再落网关事件。另一账号提交同一排查码不得影响结果。
	post(admin, client, map[string]any{"traceId": trace, "durationMs": 111}, 202)
	post(user, client, map[string]any{"traceId": trace, "durationMs": 321}, 202)
	post(user, client, map[string]any{"traceId": trace, "durationMs": 777}, 202)
	post(user, client, map[string]any{"service": "media", "action": "upload", "at": time.Now().UTC().Add(-time.Minute), "durationMs": 512}, 202)
	post(user, client, map[string]any{"traceId": trace, "durationMs": 500, "private": "test"}, 400)
	post(user, client, map[string]any{"traceId": trace, "durationMs": 300001}, 400)
	post(user, client, map[string]any{"service": "media", "action": "upload", "at": time.Now().Add(-2 * time.Hour), "durationMs": 23}, 400)
	event := <-gateway.supportLogs.queue
	if event.ActorID != user.Result.User.ID || len(event.Spans) < 3 || event.Action != "upload" {
		t.Fatal("missing verified actor or service calls")
	}
	must(gateway.rpc(ctx, "identity", supportLogIngest, supportBatch{Events: []supportEvent{event}}, nil))
	_, err = identity.DB.Exec(ctx, `UPDATE auth.support_health SET started_at=now()-interval '2 hours',gap_at=NULL`)
	must(err)
	_, err = identity.DB.Exec(ctx, `INSERT INTO auth.support_events(at,service,status,code,trace_id,duration_ms,actor_id,client,version,action)
        VALUES(now()-interval '8 minutes','media',413,'HTTP_413',gen_random_uuid(),10,$1,'android','3.2.1','upload')`, user.Result.User.ID)
	must(err)
	q := supportSearch{ViewID: "detail", Minutes: 5, Client: "android", Version: "3.2.1", Scene: "upload"}
	for _, key := range []string{user.Result.User.ID, "@RegularUser", "RegularUser", "客服样本", phone} {
		q.User = key
		var page supportResult
		raw := post(admin, query, q, 200)
		must(json.Unmarshal([]byte(raw), &page))
		stats := page.Stats
		if page.Total != 1 || len(page.Items) != 1 || page.Items[0].ActorID != user.Result.User.ID || page.Items[0].TraceID != trace ||
			stats.Error != 0 || stats.Warn != 1 || stats.Users != 1 || stats.Previous == nil || *stats.Previous != 1 || stats.SeenAt == nil ||
			strings.Contains(raw, phone) || strings.Contains(raw, "客服样本") || strings.Contains(raw, "spans") {
			t.Fatal("invalid user result, trend, or sensitive field")
		}
	}
	for _, key := range []string{"旧昵称", "@MissingUser", "@regularuser", "regularuser", "+12025550124", "客服", newID()} {
		q.User = key
		if !strings.Contains(post(admin, query, q, 200), `"total":0`) {
			t.Fatalf("unexpected name match: %s", key)
		}
	}
	q.ViewID = "media"
	post(user, query, q, 403)
	q.User = ""
	low := post(user, query, q, 200)
	if strings.Contains(low, "userId") || strings.Contains(low, user.Result.User.ID) || !strings.Contains(low, trace) {
		t.Fatal("low privilege exposure")
	}
	network := q
	network.Scene = "network"
	var offline supportResult
	must(json.Unmarshal([]byte(post(user, query, network, 200)), &offline))
	if offline.Total != 1 || len(offline.Items) != 1 || offline.Items[0].Status != 0 || offline.Items[0].ActorID != "" ||
		offline.Items[0].Code != "NETWORK_ERROR" || offline.Stats.Warn != 1 || offline.Stats.Previous != nil {
		t.Fatal("offline report unavailable or exposed")
	}
	rawOffline := post(user, timeline, map[string]string{"viewId": "media", "traceId": offline.Items[0].TraceID}, 200)
	if !strings.Contains(rawOffline, "NETWORK_ERROR") || strings.Contains(rawOffline, trace) {
		t.Fatal("offline trace isolation")
	}
	if !strings.Contains(post(admin, timeline, map[string]string{"viewId": "detail", "traceId": offline.Items[0].TraceID}, 200), trace) {
		t.Fatal("missing related administrative events")
	}
	q.Version = "3.2.2"
	if !strings.Contains(post(user, query, q, 200), `"total":0`) {
		t.Fatal("version mismatch")
	}
	q.Version = ""
	q.Client = "ios"
	if !strings.Contains(post(user, query, q, 200), `"total":0`) {
		t.Fatal("client mismatch")
	}
	for _, actor := range []initialAuthDelivery{admin, user} {
		view := "detail"
		if !actor.Result.User.Admin {
			view = "media"
		}
		raw := post(actor, timeline, map[string]string{"viewId": view, "traceId": trace}, 200)
		var reply struct {
			Events []supportStep `json:"events"`
		}
		must(json.Unmarshal([]byte(raw), &reply))
		seen := map[string]bool{}
		for i, s := range reply.Events {
			if i > 0 && s.At.Before(reply.Events[i-1].At) {
				t.Fatal("unsorted timeline")
			}
			if s.Source == "client" && s.Code != "NETWORK_ERROR" && s.DurationMS != 321 {
				t.Fatal("foreign or duplicated timing")
			}
			if !actor.Result.User.Admin && (s.Service != "media" || s.TraceID != trace) {
				t.Fatal("unauthorized timeline event")
			}
			seen[s.Source+":"+s.Service] = true
		}
		if !seen["client:media"] || !seen["gateway:media"] || !seen["service:media"] ||
			actor.Result.User.Admin && (!seen["service:identity"] || !seen["service:control"] || !strings.Contains(raw, "NETWORK_ERROR")) {
			t.Fatal("incomplete timeline")
		}
	}
	post(user, timeline, map[string]string{"viewId": "detail", "traceId": trace}, 403)
	post(user, timeline, map[string]string{"viewId": "media", "traceId": newID()}, 404)
	var audit bool
	must(identity.DB.QueryRow(ctx, `SELECT bool_or(filters='timeline') AND bool_or(outcome='denied' AND filters LIKE '%user%')
        AND bool_and(position($1 in filters)=0 AND position($2 in filters)=0) FROM auth.support_queries`, phone, trace).Scan(&audit))
	if !audit {
		t.Fatal("unsafe or missing trace audit")
	}
	if len(gateway.supportLogs.queue) != 0 {
		t.Fatal("support requests were recorded recursively")
	}
}
