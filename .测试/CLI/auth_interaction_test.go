// auth_interaction_test.go
// JobsIM
// Created by Jobs on 2026年12月16日，星期三.

package main

import (
	"bufio"
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync/atomic"
	"testing"
)

func TestAuthTemporaryConsentRequiresExplicitAnswer(t *testing.T) {
	for _, answer := range []string{"是\n", "yes\r\n", "否\n", "y\n", "\n", "是", "yes please\n"} {
		out, err := captureCollaboration(t, func() error {
			return confirmTemporarySession(bufio.NewReader(strings.NewReader(answer)))
		})
		want := answer == "是\n" || answer == "yes\r\n"
		if (err == nil) != want || !strings.Contains(out, "输入 是 或 yes 确认") {
			t.Fatalf("unexpected default consent prompt or decision for %q", answer)
		}
	}
}

func newInteractiveTestAuth(t *testing.T, post http.HandlerFunc) *authManager {
	t.Helper()
	m, _ := newTestAuth(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Header.Get("Authorization") != "" {
			t.Error("anonymous authentication carried an access token")
		}
		if r.Method == "GET" && r.URL.Path == "/api/bootstrap" {
			io.WriteString(w, `{"deploymentId":"test-deployment","restoreEpoch":"1","registrationPasswordMinimum":4,"features":{"auth_refresh":true,"auth_retirement_chain":true}}`)
			return
		}
		post(w, r)
	})
	m.state, m.pair, m.c.token = authState{}, authPair{}, ""
	if err := m.persist(); err != nil {
		t.Fatal(err)
	}
	return m
}

func TestAuthExplicitRejectionAllowsChangingActionAfterReload(t *testing.T) {
	for _, tc := range []struct {
		first, second, code string
		status              int
	}{
		{"login", "register", "INVALID_CREDENTIALS", 401},
		{"register", "login", "USERNAME_TAKEN", 409},
		{"register", "login", "INVALID_PASSWORD", 400},
	} {
		t.Run(tc.code, func(t *testing.T) {
			var posts atomic.Int32
			m := newInteractiveTestAuth(t, func(w http.ResponseWriter, r *http.Request) {
				var body map[string]string
				if r.Method != "POST" || json.NewDecoder(r.Body).Decode(&body) != nil || body["requestId"] == "" || body["username"] != "test_user" {
					t.Error("invalid authentication request")
				}
				if posts.Add(1) == 1 {
					if r.URL.Path != "/api/auth/"+tc.first {
						t.Error("unexpected initial endpoint")
					}
					w.WriteHeader(tc.status)
					json.NewEncoder(w).Encode(map[string]any{"error": map[string]string{"code": tc.code}})
					return
				}
				if r.URL.Path != "/api/auth/"+tc.second {
					t.Error("user selection silently changed to a different action")
				}
				json.NewEncoder(w).Encode(authTestPair())
			})
			run := func(mode string) error {
				return m.authenticate(mode, bufio.NewReader(strings.NewReader("test-password-sample\n")))
			}
			var api *apiFailure
			if err := run(tc.first); !errors.As(err, &api) || api.Code != tc.code {
				t.Fatal("expected original API rejection")
			}
			m.state = readTestAuthState(t, m)
			if len(m.state.Pending) != 0 || m.c.token != "" {
				t.Fatal("definite rejection left an unresolved request or token")
			}
			if err := run(tc.second); err != nil || posts.Load() != 2 || readTestAuthState(t, m).Status != "active" {
				t.Fatalf("chosen follow-up action failed: %v", err)
			}
		})
	}
}

func TestAuthPendingLoginRemainsAfterRejection(t *testing.T) {
	for _, action := range []string{"login", "reauthenticate"} {
		t.Run(action, func(t *testing.T) {
			originalID := id()
			m := newInteractiveTestAuth(t, func(w http.ResponseWriter, r *http.Request) {
				var body map[string]any
				json.NewDecoder(r.Body).Decode(&body)
				if action == "login" && body["requestId"] != originalID || action == "reauthenticate" && body["previousRequestId"] != originalID {
					t.Error("old request lost during verification")
				}
				w.WriteHeader(401)
				io.WriteString(w, `{"error":{"code":"INVALID_CREDENTIALS"}}`)
			})
			m.state = authState{Status: "initial_pending", Pending: []authIntent{{Mode: "login", Username: m.username, RequestID: originalID, DeviceName: "JobsIM CLI"}}}
			if err := m.persist(); err != nil {
				t.Fatal(err)
			}
			if m.authenticate(action, bufio.NewReader(strings.NewReader("test-password-proof\n"))) == nil {
				t.Fatal("rejected login treated as success")
			}
			m.state = readTestAuthState(t, m)
			if len(m.state.Pending) != 1 || m.state.Pending[0].RequestID != originalID {
				t.Fatal("a later rejection discarded the original unknown login")
			}
		})
	}
}

func TestAuthRegisterAfterLegacyPendingLogin(t *testing.T) {
	for _, scenario := range []string{"success", "cancel", "taken", "unknown"} {
		t.Run(scenario, func(t *testing.T) {
			loginID := id()
			posts := make(chan string, 4)
			var attempts atomic.Int32
			var m *authManager
			m = newInteractiveTestAuth(t, func(w http.ResponseWriter, r *http.Request) {
				var body map[string]string
				if r.Method != "POST" || r.URL.Path != "/api/auth/register" || json.NewDecoder(r.Body).Decode(&body) != nil ||
					len(body) != 4 || body["username"] != "test_user" || body["password"] != "test-password-new" ||
					body["deviceName"] != "JobsIM CLI" || body["requestId"] == "" || body["requestId"] == loginID {
					t.Error("registration replayed login or included predecessor parameters")
				}
				var raw string
				var saved authState
				if err := m.db.QueryRow("SELECT payload FROM authentication_state WHERE singleton=1").Scan(&raw); err != nil ||
					json.Unmarshal([]byte(raw), &saved) != nil || len(saved.Pending) != 2 ||
					saved.Pending[0].RequestID != loginID || saved.Pending[1].Mode != "register" || saved.Pending[1].RequestID != body["requestId"] {
					t.Error("both request IDs must be durable before registration is sent")
				}
				posts <- body["requestId"]
				n := attempts.Add(1)
				if scenario == "taken" {
					w.WriteHeader(409)
					io.WriteString(w, `{"error":{"code":"USERNAME_TAKEN"}}`)
					return
				}
				if scenario == "unknown" && n == 1 {
					w.WriteHeader(502)
					io.WriteString(w, `{"error":{"code":"UPSTREAM_UNKNOWN"}}`)
					return
				}
				json.NewEncoder(w).Encode(authTestPair())
			})
			m.state = authState{Status: "initial_pending", Pending: []authIntent{{Mode: "login", Username: m.username, RequestID: loginID, DeviceName: "JobsIM CLI"}}}
			if err := m.persist(); err != nil {
				t.Fatal(err)
			}
			register := func(proof string) error {
				m.state = readTestAuthState(t, m)
				return m.authenticate("register", bufio.NewReader(strings.NewReader(proof+"\n")))
			}
			proof := "test-password-new"
			if scenario == "cancel" {
				proof = ""
			}
			err := register(proof)
			saved := readTestAuthState(t, m)
			if scenario == "cancel" || scenario == "taken" {
				if err == nil || len(saved.Pending) != 1 || saved.Pending[0].RequestID != loginID || saved.Pending[0].Mode != "login" ||
					(scenario == "cancel" && len(posts) != 0) || (scenario == "taken" && len(posts) != 1) {
					t.Fatalf("cancel or rejection did not preserve the prior login: %v", err)
				}
				return
			}
			if scenario == "unknown" {
				if err == nil || len(saved.Pending) != 2 || len(posts) != 1 {
					t.Fatal("missing unknown registration")
				}
				original := <-posts
				if _, err = m.prepareInitial("login"); err == nil {
					t.Fatal("pending registration was reused for login")
				}
				if _, err = m.prepareInitial("reauthenticate"); err == nil {
					t.Fatal("unconfirmed registration was abandoned")
				}
				err = register(proof)
				if len(posts) != 1 || <-posts != original {
					t.Fatal("registration retry changed request ID")
				}
			} else if len(posts) != 1 {
				t.Fatal("registration was not submitted exactly once")
			}
			saved = readTestAuthState(t, m)
			if err != nil || saved.Status != "active" || len(saved.Pending) != 0 || saved.InitialRequestID == loginID || m.c.token == "" {
				t.Fatalf("registration not activated: %v", err)
			}
		})
	}
}

func TestAuthRegisterCannotBypassBoundLogin(t *testing.T) {
	m := newInteractiveTestAuth(t, func(http.ResponseWriter, *http.Request) { t.Error("bound login should not allow registration") })
	login := authIntent{Mode: "login", Username: m.username, RequestID: id(), DeviceName: "JobsIM CLI"}
	for _, mutate := range []func(*authState){
		func(s *authState) { s.FamilyID = "bound" },
		func(s *authState) { s.UserID = "existing" },
		func(s *authState) { s.Pending[0].PreviousRequestIDs = []string{id()} },
		func(s *authState) { s.Pending[0].DeliveryExpired = true },
		func(s *authState) { s.Pending[0].Username = "another_user" },
		func(s *authState) { s.Pending = append(s.Pending, login) },
	} {
		m.state = authState{Status: "initial_pending", Pending: []authIntent{login}}
		mutate(&m.state)
		if _, err := m.prepareInitial("register"); err == nil {
			t.Fatal("registration bypassed prior authentication")
		}
	}
}

func TestAuthUnknownResultNeverReplaysAcrossEndpoints(t *testing.T) {
	for _, mode := range []string{"register", "login"} {
		t.Run(mode, func(t *testing.T) {
			var posts atomic.Int32
			m := newInteractiveTestAuth(t, func(w http.ResponseWriter, r *http.Request) {
				posts.Add(1)
				w.WriteHeader(502)
				io.WriteString(w, `{"error":{"code":"UPSTREAM_UNKNOWN"}}`)
			})
			other := "register"
			if mode == "register" {
				other = "login"
			}
			run := func(action string) error {
				return m.authenticate(action, bufio.NewReader(strings.NewReader("test-password-proof\n")))
			}
			if run(mode) == nil {
				t.Fatal("unknown result treated as success")
			}
			original := readTestAuthState(t, m).Pending[0]
			expectedPosts := int32(1)
			if mode == "login" {
				expectedPosts = 2 // A separate registration may follow an unbound login.
			}
			if run(other) == nil || posts.Load() != expectedPosts {
				t.Fatal("unexpected change of authentication endpoint")
			}
			if mode == "login" && run("reauthenticate") == nil {
				t.Fatal("unconfirmed successor treated as success")
			}
			if got := readTestAuthState(t, m).Pending; len(got) == 0 || got[0].RequestID != original.RequestID {
				t.Fatal("original unknown request was lost")
			}
		})
	}
}

func TestAuthRecoveryProofAndResetGrantAreExclusive(t *testing.T) {
	for _, tc := range []struct {
		path, field, prompt string
		run                 func(*client) error
	}{
		{"/api/auth/recover", "code", "恢复码：", (*client).recoverAccount},
		{"/api/auth/reset-password", "grant", "管理员签发的重置凭据：", (*client).resetPassword},
	} {
		t.Run(tc.field, func(t *testing.T) {
			server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				var body map[string]string
				if r.Method != "POST" || r.URL.Path != tc.path || r.Header.Get("Authorization") != "" {
					t.Error("recovery must be anonymous on the selected endpoint")
				}
				if json.NewDecoder(r.Body).Decode(&body) != nil || len(body) != 4 || body["requestId"] == "" ||
					body["username"] != "test_user" || body[tc.field] != "dummy-proof" || body["password"] != "新a12" {
					t.Error("recovery credential was lost or mixed with a different credential")
				}
				io.WriteString(w, `{"status":"recovered"}`)
			}))
			defer server.Close()
			c := &client{base: server.URL, http: server.Client(), token: "unrelated-session", passwordPolicy: 4, reader: bufio.NewReader(strings.NewReader(" test_user \r\ndummy-proof\r\n新a12\r\n"))}
			out, err := captureCollaboration(t, func() error { return tc.run(c) })
			if err != nil || !strings.Contains(out, tc.prompt) || !strings.Contains(out, "新密码：") || !strings.Contains(out, "recovered") ||
				strings.Contains(out, "dummy-proof") || strings.Contains(out, "新a12") || !strings.Contains(out, "4 至 128") {
				t.Fatal("recovery prompts, receipt or hidden input were incorrect")
			}
			if tc.field == "grant" {
				c.reader = bufio.NewReader(strings.NewReader("reset-password\ntest_user\ndummy-proof\n新a12\nquit\n"))
				out, err = captureCollaboration(t, func() error { return c.accountLobby("", "", nil, false) })
				if err != nil || !strings.Contains(out, "recovered") {
					t.Fatal("interactive session lost the verified password policy")
				}
			}
		})
	}
}

func TestAuthInteractiveTemporaryRegistration(t *testing.T) {
	var posts atomic.Int32
	m := newInteractiveTestAuth(t, func(w http.ResponseWriter, r *http.Request) {
		posts.Add(1)
		var payload map[string]string
		if r.URL.Path != "/api/auth/register" || json.NewDecoder(r.Body).Decode(&payload) != nil || payload["password"] != "test-password-new" {
			t.Error("expected one registration with the entered password")
		}
		json.NewEncoder(w).Encode(authTestPair())
	})
	m.temporary = true
	m.confirmWithPassword = true
	m.vault = nil
	run := func(input string) (string, error) {
		return captureCollaboration(t, func() error {
			return m.authenticate("register", bufio.NewReader(strings.NewReader(input)))
		})
	}
	for _, input := range []string{"\n", ""} {
		out, err := run(input)
		if err == nil || posts.Load() != 0 || len(readTestAuthState(t, m).Pending) != 0 || m.c.token != "" {
			t.Fatal("empty password or EOF created a registration")
		}
		notice := strings.Index(out, "仅本次登录")
		if notice < 0 || strings.Index(out, "请设置注册密码") <= notice || !strings.Contains(out, "留空取消") || strings.Contains(out, "yes") {
			t.Fatal("temporary login must be explained before the sole password prompt")
		}
	}
	out, err := run("test-password-new\n")
	if err != nil || posts.Load() != 1 || m.c.token == "" || strings.Contains(out, "test-password") || strings.Contains(out, "yes") {
		t.Fatalf("interactive registration failed: %v", err)
	}
	if readTestAuthState(t, m).Status != "active" {
		t.Fatal("registration did not activate the correct local account")
	}
}
