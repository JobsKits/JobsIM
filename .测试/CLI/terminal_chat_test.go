package main

import (
	"bufio"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"path/filepath"
	"slices"
	"strings"
	"sync"
	"testing"
)

func TestTerminalChatSendsTextForSelectedConversation(t *testing.T) {
	const conversation = "11111111-1111-4111-8111-111111111111"
	const user = "66666666-6666-4666-8666-666666666666"
	messagePath := "/api/conversations/" + conversation + "/messages"
	store := testStore(t, filepath.Join(t.TempDir(), "chat.sqlite"), "1")
	defer store.close()
	var mu sync.Mutex
	var sent []json.RawMessage
	d := chatTestPeers(t, 2)
	results := make(map[string]json.RawMessage)
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if d.serve(w, r) || serveAdmissionMetadata(w, r) {
			return
		}
		if r.URL.Path == messagePath && r.Method == http.MethodGet {
			_, _ = w.Write([]byte(`{"items":[],"cursor":"1:0"}`))
			return
		}
		resultPath := "/api/conversations/" + conversation + "/message-results"
		if r.URL.Path != messagePath && r.URL.Path != resultPath || r.Method != http.MethodPost {
			t.Errorf("unexpected request %s %s", r.Method, r.URL.Path)
			w.WriteHeader(http.StatusNotFound)
			return
		}
		var payload map[string]string
		if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
			t.Error(err)
			w.WriteHeader(http.StatusBadRequest)
			return
		}
		mu.Lock()
		defer mu.Unlock()
		clientID := payload["clientMsgId"]
		if r.URL.Path == resultPath {
			if result, ok := results[clientID]; ok {
				_, _ = w.Write(result)
			} else {
				w.WriteHeader(http.StatusNotFound)
				_, _ = w.Write([]byte(`{"error":{"code":"MESSAGE_RESULT_NOT_FOUND"}}`))
			}
			return
		}
		if !strings.HasPrefix(payload["text"], "JIM1.") {
			t.Error("terminal sent plaintext")
		}
		results[clientID] = sealedResult(clientID, payload["text"])
		sent = append(sent, results[clientID])
		_, _ = w.Write(results[clientID])
	}))
	defer server.Close()
	c := &client{
		base: server.URL, http: server.Client(), token: "fixture", deployment: "deployment",
		keys: d.clients[0], user: user, epoch: "1", store: store,
		reader: bufio.NewReader(strings.NewReader("\nhello world\n//literal slash\n/sync\n/back\nnot in the chat\n")),
	}
	if err := c.command("chat", conversation); err != nil {
		t.Fatal(err)
	}
	mu.Lock()
	defer mu.Unlock()
	var texts []string
	for _, raw := range c.visibleChat(sent) {
		var item struct{ Text string }
		if err := json.Unmarshal(raw, &item); err != nil {
			t.Fatal(err)
		}
		texts = append(texts, item.Text)
	}
	if !slices.Equal(texts, []string{"hello world", "/literal slash"}) {
		t.Fatalf("unexpected chat messages: %q", texts)
	}
	if next, err := c.reader.ReadString('\n'); err != nil || next != "not in the chat\n" {
		t.Fatalf("return to command prompt consumed input: %q, %v", next, err)
	}
}
