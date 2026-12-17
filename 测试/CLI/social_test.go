// social_test.go
// JobsIM
// Created by Jobs on 2026年12月16日，星期三.

package main

import (
	"bufio"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"path/filepath"
	"strings"
	"testing"
)

const (
	socialPeer = "11111111-1111-4111-8111-111111111111"
	incomingID = "22222222-2222-4222-8222-222222222222"
)

func socialFixture(t *testing.T, serve http.HandlerFunc) *client {
	t.Helper()
	server := httptest.NewServer(serve)
	t.Cleanup(server.Close)
	return &client{base: server.URL, http: server.Client(), deployment: "deployment", epoch: "1", user: identityForTest().UserID}
}

func socialRun(t *testing.T, c *client, command, args, input string) (string, error) {
	t.Helper()
	previous := consoleInput
	defer func() { consoleInput = previous }()
	consoleInput = bufio.NewReader(strings.NewReader(input))
	c.reader = consoleInput
	return captureCollaboration(t, func() error {
		return c.command(command, args)
	})
}

func TestSocialAddFriendSearchAndDurableRequest(t *testing.T) {
	store := testStore(t, filepath.Join(t.TempDir(), "social.sqlite"), "1")
	defer store.close()
	posts := 0
	c := socialFixture(t, func(w http.ResponseWriter, r *http.Request) {
		switch r.Method + " " + r.URL.Path {
		case "GET /api/users":
			if r.URL.Query().Get("q") != "a&b" || r.URL.Query().Get("match") != "contains" {
				t.Error("search query changed")
			}
			fmt.Fprintf(w, `{"items":[
				{"id":%q,"username":"self"},
				{"id":"33333333-3333-4333-8333-333333333333","username":"hidden","usernameSearchAllowed":false},
				{"id":%q,"username":"friend","displayName":"用户\u001b\n甲","usernameSearchAllowed":true}
			]}`, identityForTest().UserID, socialPeer)
		case "GET /api/bootstrap":
			fmt.Fprint(w, `{"deploymentId":"deployment","restoreEpoch":"1"}`)
		case "POST /api/contacts/requests":
			posts++
			var payload map[string]string
			if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
				t.Error(err)
			}
			ops, err := store.operations()
			if err != nil || len(ops) != 1 || ops[0].State != "pending" || ops[0].ID != payload["requestId"] || payload["userId"] != socialPeer {
				t.Error("missing original request before POST")
			}
			fmt.Fprint(w, `{"state":"pending","id":"server-only"}`)
		default:
			t.Errorf("unexpected %s %s", r.Method, r.URL.Path)
			http.NotFound(w, r)
		}
	})
	c.store = store
	if _, err := socialRun(t, c, "add-friend", "a&b", "\n"); err != nil || posts != 0 {
		t.Fatal("cancel submitted a request", err)
	}
	if ops, err := store.operations(); err != nil || len(ops) != 0 {
		t.Fatal("cancel created a durable operation", err)
	}
	out, err := socialRun(t, c, "add-friend", "", "a&b\n1\n")
	if err != nil || posts != 1 || !strings.Contains(out, "@friend") || !strings.Contains(out, "申请已发送") {
		t.Fatal(out, err)
	}
	for _, unwanted := range []string{"@self", "@hidden", "server-only", "\x1b"} {
		if strings.Contains(out, unwanted) {
			t.Errorf("unexpected terminal output %q", unwanted)
		}
	}
}

func TestSocialListsAndResolveOnlyPendingIncoming(t *testing.T) {
	owner := identityForTest().UserID
	var actions []string
	c := socialFixture(t, func(w http.ResponseWriter, r *http.Request) {
		switch r.Method + " " + r.URL.Path {
		case "GET /api/contacts":
			fmt.Fprintf(w, `{"items":[{"id":%q,"username":"friend"}],"requests":[
				{"requesterId":%q,"recipientId":%q,"state":"pending"},
				{"requesterId":%q,"recipientId":%q,"state":"rejected","requesterName":"past"},
				{"requesterId":%q,"recipientId":%q,"state":"pending","id":%q,"requester":{"username":"waiting"},"verificationText":"你好\u001b\n"}
			]}`, socialPeer, owner, socialPeer, socialPeer, owner, socialPeer, owner, incomingID)
		case "POST /api/contacts/requests/" + incomingID + "/accept":
			actions = append(actions, "accept")
			fmt.Fprint(w, `{"state":"accepted"}`)
		case "POST /api/contacts/requests/" + incomingID + "/reject":
			actions = append(actions, "reject")
			fmt.Fprint(w, `{"state":"rejected"}`)
		default:
			t.Error("unexpected request", r.URL.Path)
			http.NotFound(w, r)
		}
	})
	friends, err := socialRun(t, c, "friends", "", "")
	if err != nil || !strings.Contains(friends, "@friend") || strings.Contains(friends, "@waiting") {
		t.Fatal(friends, err)
	}
	requests, err := socialRun(t, c, "requests", "", "")
	if err != nil || !strings.Contains(requests, "发给") || !strings.Contains(requests, "@past") || !strings.Contains(requests, incomingID) || strings.Contains(requests, "\x1b") {
		t.Fatal(requests, err)
	}
	for _, cmd := range []string{"accept-friend", "reject-friend"} {
		if _, err := socialRun(t, c, cmd, "", "\n"); err != nil {
			t.Fatal(err)
		}
		out, err := socialRun(t, c, cmd, "", "1\n")
		if err != nil || !strings.Contains(out, "@waiting") || strings.Contains(out, "发给") || strings.Contains(out, "@past") {
			t.Fatal(out, err)
		}
	}
	if strings.Join(actions, ",") != "accept,reject" {
		t.Fatal(actions)
	}
}

func TestSocialProfileEditSingleFieldAndGuard(t *testing.T) {
	owner := identityForTest().UserID
	var reads, writes int
	var conflict bool
	c := socialFixture(t, func(w http.ResponseWriter, r *http.Request) {
		switch r.Method + " " + r.URL.Path {
		case "GET /api/me":
			reads++
			version := "9007199254740993"
			if conflict && reads == 2 {
				version = "9007199254740994"
			}
			fmt.Fprintf(w, `{"id":%q,"username":"me","displayName":"小明","profileVersion":%q,"signature":"之前","contactBindings":{"email":"never-print"},"deviceId":"never-print"}`, owner, version)
		case "PATCH /api/me":
			writes++
			var fields map[string]string
			if err := json.NewDecoder(r.Body).Decode(&fields); err != nil || len(fields) != 1 || fields["signature"] != "新签名" {
				t.Error("unexpected patch", fields, err)
			}
			fmt.Fprintf(w, `{"id":%q,"signature":"新签名"}`, owner)
		default:
			t.Error("unexpected request", r.URL.Path)
			http.NotFound(w, r)
		}
	})
	out, err := socialRun(t, c, "profile", "", "")
	if err != nil || !strings.Contains(out, "小明") || strings.Contains(out, "never-print") {
		t.Fatal(out, err)
	}
	if _, err = socialRun(t, c, "edit-profile", "", "2\n\n"); err != nil {
		t.Fatal(err)
	}
	if _, err = socialRun(t, c, "edit-profile", "birthday", "2023-02-29\n"); err == nil {
		t.Fatal("invalid birthday accepted")
	}
	if _, err = socialRun(t, c, "edit-profile", "displayName", "/clear\n"); err == nil {
		t.Fatal("empty display name accepted")
	}
	conflict, reads = true, 0
	if _, err = socialRun(t, c, "edit-profile", "signature", "新签名\n"); err == nil || reads != 2 || writes != 0 {
		t.Fatal("stale, cancelled or invalid edit was submitted", err)
	}
	conflict, reads = false, 0
	if _, err = socialRun(t, c, "edit-profile", "", "2\n新签名\n"); err != nil || writes != 1 || reads != 2 {
		t.Fatal("expected a single field update", err)
	}
}
