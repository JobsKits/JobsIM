// interactive_chat_screen_test.go
// JobsIM
// Created by Jobs on 2026年12月24日，星期四.

package main

import (
	"bufio"
	"bytes"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"golang.org/x/term"
)

func TestTerminalHistoryRemembersOnlySelectedCommands(t *testing.T) {
	var h commandHistory
	h.Add("login secret")
	h.remember("123456", sessionMenu)
	h.remember("help password", sessionMenu)
	h.remember("message text", chatMenu)
	h.remember("/say", chatMenu)
	if h.Len() != 0 {
		t.Fatal("raw or sensitive input recorded")
	}
	h.remember("friends", sessionMenu)
	h.remember("add-friend", sessionMenu)
	h.remember("add-friend", sessionMenu)
	if h.Len() != 2 {
		t.Fatal("duplicate command saved")
	}
	for keys, want := range map[string]string{
		"\x1b[A":                 "add-friend",
		"\x1b[A\x1b[A":           "friends",
		"\x1b[A\x1b[A\x1b[B":     "add-friend",
		"unfinished\x1b[A\x1b[B": "unfinished",
	} {
		reader := bufio.NewReader(strings.NewReader(keys + "\rnext\n"))
		editor := term.NewTerminal(commandInput{reader, io.Discard}, "JobsGo> ")
		editor.History = &h
		got, err := editor.ReadLine()
		if err != nil || got != want || h.Len() != 2 {
			t.Fatalf("input=%q got=%q err=%v", keys, got, err)
		}
		if next, _ := reader.ReadString('\n'); next != "next\n" {
			t.Fatal("next prompt lost input")
		}
	}
}

func TestChatReceivesWhileTypingAndPreservesDraft(t *testing.T) {
	var out bytes.Buffer
	reader, writer := io.Pipe()
	defer reader.Close()
	defer writer.Close()
	editor := term.NewTerminal(commandInput{bufio.NewReader(reader), &out}, "JobsGo/chat> ")
	ticks := make(chan time.Time)
	go func() {
		fmt.Fprint(writer, "尚未")
		ticks <- time.Now()
	}()
	line, err := readWithUpdates(editor, ticks, func(screen io.Writer) {
		fmt.Fprintln(screen, "来自对方")
		fmt.Fprint(writer, "发出\r")
	})
	if err != nil || line != "尚未发出" || !strings.Contains(out.String(), "来自对方") || !strings.Contains(out.String(), "JobsGo/chat> ") {
		t.Fatalf("draft=%q err=%v display=%q", line, err, out.String())
	}
}

func TestChatDisplayFiltersOtherChatsOwnEchoAndHiddenText(t *testing.T) {
	var out bytes.Buffer
	s := chatScreen{conversation: socialPeer, user: "self", output: &out}
	if err := s.display(nil); err != nil {
		t.Fatal(err)
	}
	var items []json.RawMessage
	for _, msg := range []map[string]any{
		{"id": "1", "senderId": "peer", "text": "new\x1b[2J\nreply"},
		{"id": "2", "senderId": "self", "text": "secret"},
		{"id": "3", "text": "secret", "deleted": true},
		{"id": "4", "text": "secret", "contentUnavailable": true},
		{"id": "5", "text": "secret", "forwardUnavailable": true},
		{"id": "6", "text": "secret", "forwarded": true},
		{"id": "7", "text": "secret", "conversationId": incomingID},
	} {
		if msg["conversationId"] == nil {
			msg["conversationId"] = socialPeer
		}
		msg["type"] = "text"
		raw, _ := json.Marshal(msg)
		items = append(items, raw)
	}
	for range 2 {
		if err := s.display(items); err != nil {
			t.Fatal(err)
		}
	}
	if strings.ContainsAny(out.String(), "\x1b\r") || strings.Contains(out.String(), "secret") || strings.Count(out.String(), "reply") != 1 {
		t.Fatalf("unsafe or repeated display: %q", out.String())
	}
	err := fmt.Errorf("private input: %w", &apiFailure{Status: 403, Code: "NOT_A_MEMBER", Message: "private response"})
	if detail := chatErrorDetail(err); detail != "HTTP 403 NOT_A_MEMBER" {
		t.Fatalf("unsafe diagnostic: %q", detail)
	}
}

func TestChatSilentSendPreservesMachineReceipt(t *testing.T) {
	d := chatTestPeers(t, 2)
	c := socialFixture(t, func(w http.ResponseWriter, r *http.Request) {
		if d.serve(w, r) || serveAdmissionMetadata(w, r) {
			return
		}
		if r.Method != http.MethodPost || (!strings.HasSuffix(r.URL.Path, "/messages") && !strings.HasSuffix(r.URL.Path, "/message-results")) {
			t.Errorf("unexpected route %s %s", r.Method, r.URL.Path)
			w.WriteHeader(404)
			return
		}
		var body struct{ ClientMsgID, Text string }
		if err := json.NewDecoder(r.Body).Decode(&body); err != nil {
			t.Error(err)
		}
		if !strings.HasPrefix(body.Text, "JIM1.") {
			t.Error("live chat sent plaintext")
		}
		w.Write(sealedResult(body.ClientMsgID, body.Text))
	})
	c.store = testStore(t, filepath.Join(t.TempDir(), "outbox.sqlite"), "1")
	defer c.store.close()
	c.keys = d.clients[0]
	c.token = "fixture"
	for _, live := range []bool{true, false} {
		c.liveChat = nil
		if live {
			c.liveChat = &chatScreen{conversation: socialPeer, user: c.user, output: io.Discard}
		}
		out, err := captureCollaboration(t, func() error { return c.send(socialPeer, "hello", id(), "text") })
		if err != nil || live && out != "" || !live && !strings.Contains(out, "read_only_original_result") {
			t.Fatalf("live=%t output=%q err=%v", live, out, err)
		}
	}
}

func TestChatAuthoritativeRefreshPrintsOnlyNewPeerMessage(t *testing.T) {
	f := newCLISyncFixture(t)
	c := f.client
	c.liveChat = &chatScreen{conversation: f.conversation, user: c.user, output: io.Discard}
	if err := c.command("sync", f.conversation); err != nil {
		t.Fatal(err)
	}
	var output bytes.Buffer
	c.refreshChat(&output)
	if output.Len() != 0 || len(f.calls("/api/sync/changes")) != 2 || len(f.calls("/api/sync/device")) != 1 {
		t.Fatal("idle chat reinstalled the same history")
	}
	const replyID = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa"
	const peerID = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb"
	var reply map[string]any
	_ = syncDecode(f.message(), &reply)
	reply["id"], reply["senderId"], reply["clientMsgId"] = replyID, peerID, "6bc5de26636a4216a76bbbefb911399a"
	reply["text"] = "来自手机的回复"
	body, _ := json.Marshal(reply)
	ref := f.ref("message", replyID)
	ref.SubjectUserID = peerID
	fact := map[string]any{"position": "1", "originEventId": replyID, "ref": ref}
	raw, _ := json.Marshal(fact)
	fact["eventEnvelope"], fact["eventDigest"] = cliSyncEnvelope(raw)
	fact["kind"] = "reference"
	fact["projection"] = f.projection(ref, body, "available")
	// Keep /context.head pinned to zero. Only /changes allocates a reply in the actual service.
	f.setHook(func(w http.ResponseWriter, r *http.Request) bool {
		if r.URL.Path != "/api/sync/changes" {
			return false
		}
		v := f.changes()
		v["head"], v["position"], v["cursor"] = "1", "1", "signed-1"
		if r.URL.Query().Get("cursor") != "signed-1" {
			v["items"] = []any{fact}
		}
		cliSyncJSON(w, 200, v)
		return true
	})
	c.refreshChat(&output)
	c.refreshChat(&output)
	if strings.Count(output.String(), "来自手机的回复") != 1 || strings.Contains(output.String(), "原始") || strings.Contains(output.String(), "{") || len(f.calls("/api/sync/changes")) != 5 || len(f.calls("/api/sync/device")) != 2 {
		t.Fatalf("live output=%q, control=%s", output.String(), f.control().Position)
	}
}
