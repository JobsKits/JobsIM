package jobsim

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"sync"
	"testing"
	"time"
)

func TestNewHostChatDebugCustomersUseDistinctStableAccounts(t *testing.T) {
	admin := User{ID: newID(), Username: "debug_coordinator"}
	var mu sync.Mutex
	registered := map[string]User{}
	contacts := map[string]string{}
	service := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		defer mu.Unlock()
		var body map[string]string
		if r.Method == http.MethodPost {
			_ = json.NewDecoder(r.Body).Decode(&body)
		}
		username := body["username"]
		switch r.URL.Path {
		case "/api/auth/login", "/api/auth/register":
			user := registered[username]
			if r.URL.Path == "/api/auth/register" && user.ID == "" {
				user = User{ID: newID(), Username: username}
				registered[username] = user
			}
			if user.ID == "" {
				respond(w, http.StatusUnauthorized, map[string]any{"error": map[string]string{"code": "INVALID_CREDENTIALS"}})
				return
			}
			respond(w, http.StatusOK, authResult{User: user, Token: user.ID})
		case "/api/me":
			respond(w, http.StatusOK, admin)
		case "/api/contacts":
			list := []User{}
			if contacts[r.Header.Get("Authorization")] != "" {
				list = append(list, admin)
			}
			respond(w, http.StatusOK, map[string]any{"items": list})
		case "/api/contacts/requests":
			if body["userId"] != admin.ID {
				t.Errorf("unexpected coordinator %q", body["userId"])
			}
			contacts[r.Header.Get("Authorization")] = body["requestId"]
			respond(w, http.StatusOK, map[string]string{"id": body["requestId"]})
		default:
			if r.Header.Get("Authorization") != "Bearer "+admin.ID {
				t.Errorf("contact approval did not use the coordinator session")
			}
			respond(w, http.StatusOK, map[string]any{})
		}
	}))
	defer service.Close()

	coordinator := &hostChatAccount{
		UserID:  admin.ID,
		session: authResult{User: admin, Token: admin.ID, AccessExpiresAt: time.Now().Add(time.Hour)},
	}
	config := &HostChatConfig{
		Bearer: randomToken(40), Accounts: map[string]*hostChatAccount{"admin": coordinator},
		debug: &hostChatDebugAccounts{accounts: map[string]*hostChatAccount{}},
	}
	app := &App{
		Config: Config{
			HostChat: config,
			RoleURLs: map[string]string{"identity": service.URL, "directory": service.URL},
		},
		Client: service.Client(),
	}
	first, second := newID(), newID()
	ctx := context.Background()
	open := func(actor, peer string) (*hostChatAccount, *hostChatAccount) {
		t.Helper()
		lhs, rhs, err := app.resolveHostChatDebugAccounts(ctx, hostChatRequest{
			Action: "open", ActorID: actor, PeerID: peer,
		}, config.Accounts[actor], config.Accounts[peer])
		if err != nil || lhs == nil || rhs == nil {
			t.Fatalf("open: actor=%v peer=%v err=%v", lhs != nil, rhs != nil, err)
		}
		return lhs, rhs
	}
	_, unpaired, err := app.resolveHostChatDebugAccounts(ctx, hostChatRequest{
		Action: "open", ActorID: first, PeerID: second,
	}, nil, nil)
	if err != nil || unpaired != nil {
		t.Fatal("a pair without the configured coordinator was provisioned")
	}
	withoutOpen, _, err := app.resolveHostChatDebugAccounts(ctx, hostChatRequest{
		Action: "messages", ActorID: first, PeerID: "admin",
	}, nil, coordinator)
	if err != nil || withoutOpen != nil {
		t.Fatal("messages provisioned an unknown account")
	}
	firstAccount, _ := open(first, "admin")
	_, secondAccount := open("admin", second)
	if firstAccount.UserID == secondAccount.UserID {
		t.Fatal("two host customers shared a JobsIM account")
	}
	config.debug.accounts = map[string]*hostChatAccount{}
	resumed, _ := open(first, "admin")
	if resumed.UserID != firstAccount.UserID {
		t.Fatal("reopening after losing the in-memory mapping changed the JobsIM account")
	}
}
