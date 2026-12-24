// Created by Jobs on 2026年12月24日，星期四.
package main

import (
	"bufio"
	"encoding/json"
	"io"
	"net/http"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func TestInteractivePresenceLifecycle(t *testing.T) {
	ticks := make(chan time.Time, 1)
	states := make(chan bool, 5)
	m, _ := newTestAuth(t, func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			Online *bool `json:"online"`
		}
		if r.Method != "PATCH" || r.URL.Path != "/api/me/presence" || r.Header.Get("Authorization") != "Bearer test-access-original" || json.NewDecoder(r.Body).Decode(&body) != nil || body.Online == nil {
			t.Error("unverified presence request")
			w.WriteHeader(400)
			return
		}
		states <- *body.Online
		w.WriteHeader(http.StatusNoContent)
	})
	check := func(online bool) {
		t.Helper()
		select {
		case got := <-states:
			if got != online {
				t.Fatalf("presence=%v, want %v", got, online)
			}
		case <-time.After(3 * time.Second):
			t.Fatal("missing presence update")
		}
	}
	stop := m.c.presenceLoop(ticks)
	check(true)
	m.c.promptMu.Lock()
	ticks <- time.Now()
	check(true)
	m.c.promptMu.Unlock()
	stop()
	check(false)
	ticks <- time.Now()
	if len(states) != 0 {
		t.Fatal("unexpected heartbeat after exit")
	}
}

func TestIdlePresenceRefreshAndForegroundExclusion(t *testing.T) {
	old := authTestPair()
	fresh := old
	fresh.Token = "test-access-fresh"
	fresh.RefreshToken = "test-refresh-fresh"
	fresh.RefreshGeneration = "2"
	calls := make(chan string, 8)
	m, _ := newTestAuth(t, func(w http.ResponseWriter, r *http.Request) {
		switch {
		case r.URL.Path == "/api/auth/refresh":
			calls <- "refresh"
			_ = json.NewEncoder(w).Encode(fresh)
		case r.Header.Get("Authorization") == "Bearer "+old.Token:
			calls <- "expired"
			w.WriteHeader(401)
			_, _ = w.Write([]byte(`{"error":{"code":"ACCESS_EXPIRED"}}`))
		case r.Header.Get("Authorization") == "Bearer "+fresh.Token:
			calls <- "fresh"
			w.WriteHeader(204)
		default:
			t.Error("wrong authorization")
		}
	})
	fresh.AbsoluteExpiresAt = m.pair.AbsoluteExpiresAt
	m.c.promptMu.Lock()
	m.c.reportPresence(true)
	m.c.promptMu.Unlock()
	if len(calls) != 1 || <-calls != "expired" {
		t.Fatal("heartbeat stole foreground refresh")
	}
	m.c.reportPresence(true)
	if len(calls) != 3 || <-calls != "expired" || <-calls != "refresh" || <-calls != "fresh" {
		t.Fatal("idle refresh did not renew")
	}
	m.state.Status = "signed_out"
	m.c.reportPresence(true)
	if len(calls) != 0 {
		t.Fatal("inactive session sent a heartbeat")
	}
}

// Simulate a user paused at a command-specific prompt. Drive a real 401
// and a refresh instead of waiting for the 15-minute access lifetime.
type presenceInput struct {
	waiting chan struct{}
	resume  chan struct{}
	io.Reader
}

func (in *presenceInput) Read(data []byte) (int, error) {
	if in.waiting != nil {
		close(in.waiting)
		<-in.resume
		in.waiting = nil
	}
	return in.Reader.Read(data)
}

func TestPresenceRenewsDuringNestedInput(t *testing.T) {
	for _, tc := range []struct{ name, command, args, prefix, answer string }{
		{"add-friend", "add-friend", "", "", "@someone\n"},
		{"chat-help", "chat", socialPeer, "help\n", "\n/back\n"},
		{"chat-retry-id", "chat", socialPeer, "/retry\n", "\n/back\n"},
		{"conversation-picker", "chat", "", "", "\n"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var fresh authPair
			renewed := make(chan bool, 2)
			m, _ := newTestAuth(t, func(w http.ResponseWriter, r *http.Request) {
				switch r.URL.Path {
				case "/api/me/presence":
					if r.Header.Get("Authorization") == "Bearer test-access-original" {
						cliSyncJSON(w, 401, map[string]any{"error": map[string]string{"code": "ACCESS_EXPIRED"}})
						return
					}
					renewed <- r.Header.Get("Authorization") == "Bearer test-access-fresh"
					w.WriteHeader(204)
				case "/api/auth/refresh":
					cliSyncJSON(w, 200, fresh)
				case "/api/bootstrap":
					cliSyncJSON(w, 200, map[string]any{"deploymentId": "test-deployment", "restoreEpoch": "1"})
				case "/api/conversations/" + socialPeer + "/messages":
					cliSyncJSON(w, 200, map[string]any{"items": []any{}, "cursor": "1:0"})
				case "/api/contacts":
					cliSyncJSON(w, 200, map[string]any{"items": []any{}})
				case "/api/conversations":
					cliSyncJSON(w, 200, map[string]any{"items": []any{map[string]string{"id": socialPeer, "kind": "direct", "title": "peer"}}})
				case "/api/users":
					if r.Header.Get("Authorization") != "Bearer test-access-fresh" {
						t.Error("resumed request did not use refreshed access")
					}
					cliSyncJSON(w, 200, map[string]any{"items": []any{}})
				default:
					t.Errorf("unexpected route %s", r.URL.Path)
					w.WriteHeader(404)
				}
			})
			fresh = m.pair
			fresh.Token = "test-access-fresh"
			fresh.RefreshToken = "test-refresh-fresh"
			fresh.RefreshGeneration = "2"
			c := m.c
			c.store = testStore(t, filepath.Join(t.TempDir(), "nested.sqlite"), "1")
			defer c.store.close()
			waiting, resume := make(chan struct{}), make(chan struct{})
			input := &presenceInput{waiting: waiting, resume: resume, Reader: strings.NewReader(tc.answer)}
			c.reader = bufio.NewReader(io.MultiReader(strings.NewReader(tc.prefix), input))
			previous := consoleInput
			consoleInput = c.reader
			defer func() { consoleInput = previous }()
			done := make(chan error, 1)
			go func() { done <- c.runSessionCommand(tc.command, tc.args) }()
			select {
			case <-waiting:
			case err := <-done:
				t.Fatalf("prompt ended early: %v", err)
			case <-time.After(8 * time.Second):
				close(resume)
				t.Fatal("missing input prompt")
			}
			c.reportPresence(true)
			close(resume)
			if err := <-done; err != nil {
				t.Fatal(err)
			}
			if len(renewed) != 1 || !<-renewed || c.token != fresh.Token || readTestAuthState(t, m).RefreshGeneration != "2" {
				t.Fatal("access not renewed while blocked on input")
			}
		})
	}
}

func TestLateExpiredPresenceDoesNotReviveRetiredSession(t *testing.T) {
	for _, action := range []string{"logout", "switch", "stop"} {
		t.Run(action, func(t *testing.T) {
			started, reply, done, stop := make(chan struct{}), make(chan struct{}), make(chan struct{}), make(chan struct{})
			m, _ := newTestAuth(t, func(w http.ResponseWriter, r *http.Request) {
				switch r.URL.Path {
				case "/api/me/presence":
					close(started)
					<-reply
					cliSyncJSON(w, 401, map[string]any{"error": map[string]string{"code": "ACCESS_EXPIRED"}})
				case "/api/auth/logout":
					w.WriteHeader(204)
				default:
					t.Errorf("late heartbeat initiated %s", r.URL.Path)
					w.WriteHeader(400)
				}
			})
			go func() { defer close(done); m.c.sendPresence(true, stop) }()
			<-started
			want := m.pair.Token
			switch action {
			case "logout":
				if err := m.c.runSessionCommand("logout", ""); err != nil {
					t.Error(err)
				}
				want = ""
			case "switch":
				m.mu.Lock()
				next := m.pair
				next.Token, next.FamilyID = "test-next-access", "test-next-family"
				if err := m.accept(next, "next"); err != nil {
					t.Error(err)
				}
				m.mu.Unlock()
				want = next.Token
			case "stop":
				close(stop)
			}
			close(reply)
			<-done
			if m.c.token != want || m.pair.Token != want {
				t.Fatal("an expired heartbeat overwrote the latest session")
			}
		})
	}
}
