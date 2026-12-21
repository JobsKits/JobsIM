// Created by Jobs on 2026年12月17日，星期四.
package jobsim

import (
	"bytes"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

func TestHostTeacherConfiguredGateway(t *testing.T) {
	coordinator := User{ID: newID(), Username: "coordinator"}
	peerID := newID()
	requestID := newID()
	teacher := hostTeacherResult{ID: newID(), Username: "jt_" + strings.ReplaceAll(newID(), "-", "")[:24], Initial: true}
	if !reservedSystemUsername(teacher.Username) || reservedSystemUsername("jt_personal") {
		t.Fatal("unexpected teacher namespace")
	}
	count := 0
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/api/me" {
			respond(w, 200, coordinator)
			return
		}
		var cmd hostTeacherCommand
		if r.URL.Path != "/internal/host-teacher" || r.Header.Get("X-JobsIM-Caller") != "gateway" || r.Header.Get("X-JobsIM-Service-Key") == "" ||
			json.NewDecoder(r.Body).Decode(&cmd) != nil || cmd.HostID != peerID {
			t.Error("invalid host identity request")
			http.Error(w, "denied", 403)
			return
		}
		count++
		switch cmd.Action {
		case "register_teacher":
			if cmd.RequestID != requestID {
				t.Error("unstable registration key")
			}
			out := teacher
			out.InitialPassword = randomToken(18)
			respond(w, 200, out)
		case "lookup":
			respond(w, 200, teacher)
		default:
			t.Error("unexpected identity action")
		}
	}))
	defer server.Close()
	cfg := &HostChatConfig{Bearer: randomToken(36), Accounts: map[string]*hostChatAccount{
		"admin": {UserID: coordinator.ID, session: authResult{Token: randomToken(36), AccessExpiresAt: time.Now().Add(time.Hour)}},
	}}
	app := &App{Role: "gateway", Config: Config{HostChat: cfg, RoleURLs: map[string]string{"identity": server.URL}, Key: []byte(randomToken(32))}, Client: server.Client()}
	invoke := func(action, actor, origin, bearer string, status int) map[string]string {
		t.Helper()
		body, _ := json.Marshal(hostChatRequest{Action: action, ActorID: actor, PeerID: peerID, ClientID: requestID})
		req := httptest.NewRequest("POST", "https://example.test/api/host-chat", bytes.NewReader(body))
		req.Header.Set("Origin", origin)
		req.Header.Set("Authorization", "Bearer "+bearer)
		out := httptest.NewRecorder()
		err := app.hostChat(out, req)
		if status != 200 {
			if problem, ok := err.(*apiError); !ok || problem.Status != status {
				t.Fatalf("wanted %d, got %v", status, err)
			}
			return nil
		}
		var data map[string]string
		if err != nil || out.Header().Get("Cache-Control") != "no-store" || json.Unmarshal(out.Body.Bytes(), &data) != nil || data["peer_user_id"] != teacher.ID || data["initial_password_required"] != "true" {
			t.Fatalf("incorrect teacher response: %v", err)
		}
		return data
	}
	invoke("register_teacher", "admin", "", "", 403)
	invoke("register_teacher", "admin", "https://example.test", cfg.Bearer, 403)
	invoke("register_teacher", "customer", "", cfg.Bearer, 403)
	invoke("verify_teacher", "customer", "", cfg.Bearer, 403)
	if count != 0 {
		t.Fatal("unauthorized request reached identity")
	}
	if data := invoke("register_teacher", "admin", "", cfg.Bearer, 200); data["initial_password"] == "" {
		t.Fatal("missing first delivery")
	}
	if data := invoke("lookup", "admin", "", cfg.Bearer, 200); data["initial_password"] != "" {
		t.Fatal("lookup disclosed secret")
	}
	invoke("open", "admin", "", cfg.Bearer, 403)
}
