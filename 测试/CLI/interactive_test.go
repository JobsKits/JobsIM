// interactive_test.go
// JobsIM
// Created by Jobs on 2026年12月16日，星期三.

package main

import (
	"bufio"
	"encoding/json"
	"fmt"
	"net/http"
	"path/filepath"
	"strings"
	"sync/atomic"
	"testing"
)

func TestHelpActionMatchesChineseAndNumberedFallback(t *testing.T) {
	previous := consoleInput
	defer func() { consoleInput = previous }()
	for _, menu := range [][]menuItem{accountMenu, sessionMenu, chatMenu} {
		for index, entry := range menu {
			cmd, _, err := readAction(entry.zh, "", menu)
			if err != nil || cmd != entry.command {
				t.Fatalf("alias %q: %q, %v", entry.zh, cmd, err)
			}
			consoleInput = bufio.NewReader(strings.NewReader(fmt.Sprintf("%d\n", index+1)))
			out, err := captureCollaboration(t, func() error {
				var e error
				cmd, _, e = readAction("help", "帮助", menu)
				return e
			})
			if err != nil || cmd != entry.command || !strings.Contains(out, entry.zh) {
				t.Fatalf("help did not select %s: %q, %v", entry.command, cmd, err)
			}
		}
	}
	for _, input := range []string{"\n", "-1\n", "999\n", "1 extra\n"} {
		i, _ := numberedChoice(bufio.NewReader(strings.NewReader(input)), "title", []string{"first"})
		if i != -1 {
			t.Fatal("cancel or invalid input selected an action")
		}
	}
	if got := terminalText("名字\n0\t\u001b[2J\u202e"); strings.ContainsAny(got, "\n\t\u001b\u202e") || !strings.HasPrefix(got, "名字") {
		t.Fatal("multiline, control or direction override in picker label")
	}
	if msg := errorText(&apiFailure{Status: 401, Code: "INVALID_CREDENTIALS"}); !strings.Contains(msg, "用户名或密码错误") || !strings.Contains(msg, "401 INVALID_CREDENTIALS") {
		t.Fatalf("missing sign-in guidance or diagnostic: %s", msg)
	}
}

func TestHelpConversationPickerAndChatCancel(t *testing.T) {
	const groupID = "11111111-1111-4111-8111-111111111111"
	var groupReads atomic.Int32
	c := socialFixture(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "GET" {
			t.Errorf("menu sent an unexpected %s", r.Method)
		}
		switch r.URL.Path {
		case "/api/conversations":
			fmt.Fprintf(w, `{"items":[{"id":"%s","kind":"direct","title":"同事"},{"id":"%s","kind":"group","title":"读书会"}]}`, incomingID, groupID)
		case "/api/conversations/" + groupID + "/messages":
			groupReads.Add(1)
			fmt.Fprint(w, `{"items":[],"cursor":"1:0"}`)
		case "/api/bootstrap":
			serveAdmissionMetadata(w, r)
		default:
			t.Errorf("unexpected request %s", r.URL.Path)
			w.WriteHeader(404)
		}
	})
	c.store = testStore(t, filepath.Join(t.TempDir(), "chat.sqlite"), "1")
	defer c.store.close()
	c.token = "fixture"
	out, err := socialRun(t, c, "chat", "", "2\nhelp\n\n/back\nnext\n")
	if err != nil || !strings.Contains(out, "群聊  读书会") || !strings.Contains(out, "单聊  同事") || !strings.Contains(out, "聊天帮助") || groupReads.Load() != 1 {
		t.Fatalf("group selection: %q, %v", out, err)
	}
	if next, _ := c.reader.ReadString('\n'); next != "next\n" {
		t.Fatal("chat consumed the next command")
	}
}

func TestHelpCreateGroupOnlyAfterSelectionAndTitle(t *testing.T) {
	var created atomic.Int32
	c := socialFixture(t, func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/api/contacts":
			fmt.Fprintf(w, `{"items":[{"id":"%s","username":"one"},{"id":"%s","username":"two"}]}`, socialPeer, incomingID)
		case "/api/conversations":
			if r.Method != "POST" {
				serveAdmissionMetadata(w, r)
				return
			}
			var body struct {
				Kind, Title, RequestID string
				MemberIDs              []string
				ContactSelection       bool
			}
			if json.NewDecoder(r.Body).Decode(&body) != nil || body.Kind != "group" || body.Title != "读书会" ||
				!body.ContactSelection || !syncUUIDPattern.MatchString(body.RequestID) ||
				strings.Join(body.MemberIDs, ",") != socialPeer+","+incomingID {
				t.Error("incorrect group members or metadata")
			}
			created.Add(1)
			fmt.Fprintf(w, `{"kind":"group","id":"%s"}`, socialPeer)
		case "/api/bootstrap":
			serveAdmissionMetadata(w, r)
		case "/api/conversations/" + socialPeer + "/messages":
			fmt.Fprint(w, `{"items":[],"cursor":"1:0"}`)
		default:
			t.Errorf("unexpected request %s", r.URL.Path)
			w.WriteHeader(404)
		}
	})
	c.store = testStore(t, filepath.Join(t.TempDir(), "chat.sqlite"), "1")
	defer c.store.close()
	c.token = "fixture"
	for _, input := range []string{"\n", "1\n\n", "1\n1\n\n"} {
		if _, err := socialRun(t, c, "group", "", input); err != nil || created.Load() != 0 {
			t.Fatalf("cancel submitted a group, %v", err)
		}
	}
	if _, err := socialRun(t, c, "group", "", "1\n1\n读书会\n/back\n"); err != nil || created.Load() != 1 {
		t.Fatalf("group submission: %v", err)
	}
}

func TestTemporaryMenuLabelsPreserveAccountActions(t *testing.T) {
	items := temporaryAccountMenu()
	if len(items) != len(accountMenu) {
		t.Fatal("temporary menu lost actions")
	}
	for i, item := range items {
		original := accountMenu[i]
		if item.command != original.command {
			t.Fatal("account action changed")
		}
		if oneOf(item.command, "register", "login", "reauthenticate") {
			if !strings.Contains(item.zh, "仅本次登录") || strings.Contains(original.zh, "仅本次登录") {
				t.Fatalf("missing or leaked temporary mode for %s", item.command)
			}
		} else if item != original {
			t.Fatal("unrelated action changed")
		}
		for _, input := range []string{item.command, original.zh, item.zh} {
			cmd, args, err := readAction(input, "账号帮助", items)
			if err != nil || cmd != original.command || args != "" {
				t.Fatalf("wrong action for %s", input)
			}
		}
	}
}
