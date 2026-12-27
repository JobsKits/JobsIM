// voip_test.go
// JobsIM
// Created by Jobs on 2026年12月25日，星期五.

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
	"testing"
	"time"

	"github.com/jackc/pgx/v5"
)

type voipTransport func(*http.Request) (*http.Response, error)

func (send voipTransport) RoundTrip(r *http.Request) (*http.Response, error) { return send(r) }

func testVoIPProvider(send voipTransport) *voipAPNS {
	return &voipAPNS{environment: "sandbox", bundle: "com.jobs.im", validUntil: time.Now().Add(time.Hour), slots: make(chan struct{}, 4), client: &http.Client{Transport: send}}
}

func TestVoIPConfiguration(t *testing.T) {
	var c Config
	if err := ConfigureVoIP(&c, "identity", "", "", "", ""); err != nil || c.voip.ready() {
		t.Fatal("unconfigured provider is enabled")
	}
	if err := ConfigureVoIP(&c, "identity", "other", "com.jobs.im", "", ""); err == nil || c.voip.ready() {
		t.Fatal("invalid environment accepted")
	}
	if err := ConfigureVoIP(&c, "identity", "sandbox", "com.jobs.im", "", ""); err == nil || c.voip.ready() {
		t.Fatal("missing key pair accepted")
	}
	if err := ConfigureVoIP(&c, "conversation", "sandbox", "", "", ""); err != nil || !c.voipNotify || c.voip != nil {
		t.Fatal("conversation should not require a private key")
	}
	q := voipRegistration{Token: strings.Repeat("ab", 32), Environment: "sandbox", Bundle: "com.jobs.im"}
	if !q.valid() {
		t.Fatal("valid token rejected")
	}
	for _, bad := range []string{"", strings.Repeat("B", 64), strings.Repeat("a", 63), strings.Repeat("a", 513), strings.Repeat("x", 64)} {
		q.Token = bad
		if q.valid() {
			t.Fatal("invalid token accepted")
		}
	}
	app := &App{Role: "identity"}
	if app.voipToken(httptest.NewRecorder(), httptest.NewRequest("GET", voipTokenPath, nil)) == nil {
		t.Fatal("native bearer not required")
	}
	if app.receiveVoIP(httptest.NewRecorder(), httptest.NewRequest("POST", voipNotifyPath, nil)) == nil {
		t.Fatal("unauthorised dispatch")
	}
}

func TestVoIPRequestAndInvalidation(t *testing.T) {
	v := voipInvite{newID(), "video", newID(), "1", time.Now().Add(40 * time.Second).Unix()}
	payload := voipPayload{voipInvite: v, DeploymentID: newID(), DeviceID: newID(), FamilyID: newID()}
	token := strings.Repeat("a1", 32)
	for _, tc := range []struct {
		status int
		reason string
		drop   bool
	}{
		{200, "", false}, {400, `{"reason":"BadDeviceToken"}`, true}, {400, `{"reason":"DeviceTokenNotForTopic"}`, true},
		{410, `{"reason":"Unregistered"}`, true}, {410, `{"reason":"Unregistered","timestamp":1}`, false},
		{403, `{"reason":"BadCertificate"}`, false}, {429, "", false}, {500, "", false},
	} {
		count := 0
		p := testVoIPProvider(func(r *http.Request) (*http.Response, error) {
			count++
			if r.URL.String() != voipSandbox+"/3/device/"+token || r.Method != "POST" || r.Header.Get("apns-topic") != "com.jobs.im.voip" ||
				r.Header.Get("apns-push-type") != "voip" || r.Header.Get("apns-priority") != "10" || r.Header.Get("apns-expiration") != "0" || r.Header.Get("apns-id") != v.CallID {
				t.Error("wrong APNs request")
			}
			var body map[string]any
			if json.NewDecoder(r.Body).Decode(&body) != nil || len(body) != 9 || body["callId"] != v.CallID || body["calleeId"] != v.CalleeID ||
				body["deviceId"] != payload.DeviceID || body["familyId"] != payload.FamilyID || body["mode"] != "video" || body["deploymentId"] != payload.DeploymentID ||
				body["restoreEpoch"] != "1" || body["expiresAt"] != float64(v.ExpiresAt) || body["aps"] == nil {
				t.Error("unexpected payload scope")
			}
			return &http.Response{StatusCode: tc.status, Body: io.NopCloser(strings.NewReader(tc.reason))}, nil
		})
		if p.invalidDevice(t.Context(), token, payload, time.Now()) != tc.drop || count != 1 {
			t.Fatalf("unexpected policy for %d", tc.status)
		}
		expired := payload
		expired.ExpiresAt = time.Now().Unix()
		p.invalidDevice(t.Context(), token, expired, time.Now())
		if count != 1 {
			t.Fatal("expired call sent")
		}
	}
}

func TestVoIPPostgres(t *testing.T) {
	dsn := os.Getenv("JOBS_IM_TEST_VOIP_DATABASE_URL")
	if dsn == "" {
		t.Skip("requires a new private local jobsim_voip_test_* database")
	}
	cfg, err := pgx.ParseConfig(dsn)
	if err != nil || !(net.ParseIP(cfg.Host).IsLoopback() || filepath.IsAbs(cfg.Host)) || !strings.HasPrefix(cfg.Database, "jobsim_voip_test_") || len(cfg.Fallbacks) > 0 {
		t.Fatal("expected dedicated local database with TLS disabled and no failover")
	}
	ctx, cancel := context.WithTimeout(t.Context(), 30*time.Second)
	defer cancel()
	db, err := pgx.ConnectConfig(ctx, cfg)
	if err != nil {
		t.Fatal(err)
	}
	var empty bool
	err = db.QueryRow(ctx, `SELECT to_regnamespace('auth') IS NULL`).Scan(&empty)
	db.Close(ctx)
	if err != nil || !empty {
		t.Fatal("use a fresh disposable database")
	}
	settings, err := PrepareConfig(Config{StateDir: t.TempDir(), DatabaseURL: dsn})
	if err != nil {
		t.Fatal(err)
	}
	journal := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) { respond(w, 200, journalState{1}) }))
	defer journal.Close()
	settings.RoleURLs["journal"] = journal.URL
	a, err := NewApp(ctx, settings, "identity")
	if err != nil {
		t.Fatal(err)
	}
	defer a.Close()
	identity := httptest.NewServer(a.Handler())
	defer identity.Close()
	settings.RoleURLs["identity"] = identity.URL
	issue := func(name string) initialAuthDelivery {
		t.Helper()
		u := User{ID: newID(), Username: name}
		tx, err := a.DB.Begin(ctx)
		if err != nil {
			t.Fatal(err)
		}
		defer tx.Rollback(ctx)
		if _, err = tx.Exec(ctx, `INSERT INTO auth.users(id,username,display_name,password_hash) VALUES($1,$2,$2,'fixture')`, u.ID, name); err != nil {
			t.Fatal(err)
		}
		account, err := a.issueSession(ctx, tx, u, "voip-test", 1, 1, 1, false)
		if err != nil {
			t.Fatal(err)
		}
		if err = tx.Commit(ctx); err != nil {
			t.Fatal(err)
		}
		return account
	}
	alice, bob := issue("AliceVOIP"), issue("BobVOIP")
	request := func(owner initialAuthDelivery, method, path string, body any, want int) string {
		t.Helper()
		data, _ := json.Marshal(body)
		req := httptest.NewRequest(method, path, bytes.NewReader(data))
		req.Header.Set("Authorization", "Bearer "+owner.Result.Token)
		res := httptest.NewRecorder()
		a.Handler().ServeHTTP(res, req)
		if res.Code != want {
			t.Fatalf("wrong response for %s %s: %d %s", method, path, res.Code, res.Body.String())
		}
		return res.Body.String()
	}
	q := voipRegistration{Token: strings.Repeat("a0", 32), Environment: "sandbox", Bundle: "com.jobs.im"}
	if !strings.Contains(request(alice, "GET", voipTokenPath, nil, 200), `"enabled":false`) {
		t.Fatal("missing disabled status")
	}
	request(alice, "POST", voipTokenPath, q, 503)
	deliveries := make(chan voipPayload, 8)
	p := testVoIPProvider(func(r *http.Request) (*http.Response, error) {
		var v voipPayload
		if err := json.NewDecoder(r.Body).Decode(&v); err != nil {
			t.Error(err)
		}
		deliveries <- v
		return &http.Response{StatusCode: 200, Body: http.NoBody}, nil
	})
	a.Config.voip = p
	if !strings.Contains(request(alice, "GET", voipTokenPath, nil, 200), `"enabled":true`) {
		t.Fatal("missing configured status")
	}
	other := q
	other.Environment = "production"
	request(alice, "POST", voipTokenPath, other, 400)
	request(alice, "POST", voipTokenPath, q, 200)
	request(bob, "POST", voipTokenPath, q, 200)
	request(alice, "POST", voipTokenPath+"/revoke", q, 200)
	check := func(n int) {
		t.Helper()
		var count int
		if err := a.DB.QueryRow(ctx, `SELECT count(*) FROM auth.voip_tokens WHERE session_id=$1 AND position($2::bytea in token_ciphertext)=0`, bob.SessionID, []byte(q.Token)).Scan(&count); err != nil || count != n {
			t.Fatalf("wrong stored binding %d %v", count, err)
		}
	}
	check(1)
	original := q
	q.Token = strings.Repeat("b0", 32)
	request(bob, "POST", voipTokenPath, q, 200)
	request(bob, "POST", voipTokenPath+"/revoke", original, 200)
	check(1)
	call := rtcCall{ID: newID(), Conversation: newID(), Callee: bob.Result.User.ID, Epoch: "1", Mode: "audio", Deadline: time.Now().Add(rtcRingDuration), State: "ringing"}
	// The real invite route and identity service run here. Only membership,
	// the message publisher, journal and APNs are test doubles.
	publisher := httptest.NewServer(a.securityHeaders(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/internal/member":
			var member map[string]string
			if err := json.NewDecoder(r.Body).Decode(&member); err != nil {
				t.Error(err)
				return
			}
			peer := alice.Result.User.ID
			if member["userId"] == peer {
				peer = bob.Result.User.ID
			}
			respond(w, 200, map[string]string{"kind": "direct", "state": "active", "peerId": peer, "sendAdmission": "fixture"})
		case rtcMessagePath:
			var invitation rtcMessageRequest
			if err := json.NewDecoder(r.Body).Decode(&invitation); err != nil || invitation.ID != call.ID {
				w.WriteHeader(http.StatusServiceUnavailable)
				return
			}
			respond(w, 200, Message{ClientMsgID: rtcMessagePrefix + invitation.ID, SenderID: invitation.Caller,
				ConversationID: invitation.Conversation, Text: rtcTitle(invitation.Mode) + rtcPending, CreatedAt: time.Now()})
		default:
			w.WriteHeader(http.StatusNotFound)
		}
	})))
	defer publisher.Close()
	conversation := &App{Config: a.Config, Role: "conversation", Client: identity.Client()}
	conversation.Config.voipNotify = true
	conversation.Config.RoleURLs = map[string]string{"identity": identity.URL, "conversation": publisher.URL, "message": publisher.URL}
	scope, release := conversation.heldAdmissionScope(ctx, "shared")
	defer release()
	invite := func(id string, want int) {
		t.Helper()
		body, _ := json.Marshal(map[string]string{"id": id, "conversationId": call.Conversation, "mode": call.Mode, "offer": "v=0\nm=audio 9 RTP/AVP 0\n"})
		req := httptest.NewRequest("POST", rtcCallsPath, bytes.NewReader(body)).WithContext(scope)
		req.Header.Set("Authorization", "Bearer "+alice.Result.Token)
		w := httptest.NewRecorder()
		conversation.Handler().ServeHTTP(w, req)
		if w.Code != want {
			t.Fatalf("invite status %d, want %d: %s", w.Code, want, w.Body.String())
		}
	}
	invite(newID(), 503)
	if len(p.slots) != 0 || len(deliveries) != 0 {
		t.Fatal("failed publication sent a wake-up")
	}
	invite(call.ID, 201)
	invite(call.ID, 200)
	select {
	case got := <-deliveries:
		if got.CallID != call.ID || got.FamilyID != bob.Result.FamilyID || got.DeviceID != bob.Result.DeviceID || got.Mode != "audio" {
			t.Fatal("wrong destination")
		}
	case <-time.After(3 * time.Second):
		t.Fatal("no wake-up for newly created call")
	}
	conversation.notifyVoIP(scope, call, 201)
	request(bob, "POST", voipTokenPath+"/revoke", q, 200)
	check(0)
	request(bob, "POST", voipTokenPath, q, 200)
	check(1)
	if _, err = a.DB.Exec(ctx, `UPDATE auth.sessions SET revoked_at=now() WHERE id=$1`, bob.SessionID); err != nil {
		t.Fatal(err)
	}
	check(0)
	request(bob, "POST", voipTokenPath, q, 401)
	call.ID = newID()
	conversation.notifyVoIP(scope, call, 201)
	select {
	case <-deliveries:
		t.Fatal("duplicate or revoked device received push")
	case <-time.After(50 * time.Millisecond):
	}
}
