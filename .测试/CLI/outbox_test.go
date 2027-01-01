package main

import (
	"bytes"
	"crypto/rand"
	"crypto/rsa"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"sync/atomic"
	"testing"
	"time"
)

func TestUnavailableContentNeverExposesOlderBodyInPresentation(t *testing.T) {
	raw := json.RawMessage(`{"id":"9007199254740993123","contentUnavailable":true,"text":"stale body retained by an older cache","attachmentId":"older-object","deleted":false}`)
	original := bytes.Clone(raw)
	reader, writer, err := os.Pipe()
	if err != nil {
		t.Fatal(err)
	}
	previous := os.Stdout
	os.Stdout = writer
	err = printJSON(map[string]any{"items": []json.RawMessage{raw}})
	os.Stdout = previous
	writer.Close()
	output, readErr := io.ReadAll(reader)
	reader.Close()
	if err != nil || readErr != nil {
		t.Fatalf("render failed: %v %v", err, readErr)
	}
	if bytes.Contains(output, []byte("stale body")) || bytes.Contains(output, []byte("older-object")) {
		t.Fatal("recovery placeholder exposed an older body or attachment")
	}
	if !bytes.Contains(output, []byte("Content unavailable after restore")) || !bytes.Contains(output, []byte("9007199254740993123")) || !bytes.Contains(output, []byte(`"deleted": false`)) {
		t.Fatal("placeholder lost its identity or became a deletion")
	}
	if !bytes.Equal(raw, original) {
		t.Fatal("presentation changed canonical data")
	}
}

func identityForTest() localIdentity {
	return localIdentity{Origin: "https://verified.example", DeploymentID: "deployment", UserID: "66666666-6666-4666-8666-666666666666", DeviceID: "physical-installation", Space: "personal"}
}
func testStore(t *testing.T, path, epoch string) *localStore {
	t.Helper()
	store, err := openStore(path, identityForTest(), epoch)
	if err != nil {
		t.Fatal(err)
	}
	return store
}
func authoritative(id, clientID, conversation, version string) json.RawMessage {
	if !decimal.MatchString(id) && !syncUUIDPattern.MatchString(id) {
		digest := fingerprint(id)[:32]
		id = digest[:8] + "-" + digest[8:12] + "-" + digest[12:16] + "-" + digest[16:20] + "-" + digest[20:]
	}
	raw, _ := json.Marshal(map[string]any{"id": id, "clientMsgId": clientID, "conversationId": conversation, "senderId": "66666666-6666-4666-8666-666666666666", "createdAt": time.Now().UTC().Format(time.RFC3339Nano), "type": "text", "deleted": false, "contentVersion": "1", "version": version, "sequence": "9007199254740993", "text": "authoritative"})
	return raw
}

const chatTestCID = "11111111-1111-4111-8111-111111111111"

// Only the device directory and HTTP receipts are fixtures. The CLI seals,
// signs, verifies and opens each message using independent in-memory keys.
type chatTestDirectory struct {
	clients   []*chatIdentity
	devices   []chatDevice
	members   []string
	admission string
}

func chatTestIdentity(t *testing.T, user string) *chatIdentity {
	t.Helper()
	generate := func() *rsa.PrivateKey {
		key, err := rsa.GenerateKey(rand.Reader, 2048)
		if err != nil {
			t.Fatal(err)
		}
		return key
	}
	keys, err := identityFor(user, generate(), generate())
	if err != nil {
		t.Fatal(err)
	}
	keys.Status = "active"
	return keys
}

func chatTestPeers(t *testing.T, n int) *chatTestDirectory {
	t.Helper()
	d := &chatTestDirectory{admission: "original-admission"}
	for i := 0; i < n; i++ {
		user := identityForTest().UserID
		if i > 0 {
			user = fmt.Sprintf("77777777-7777-4777-8777-%012d", i)
		}
		keys := chatTestIdentity(t, user)
		d.clients = append(d.clients, keys)
		d.devices = append(d.devices, keys.chatDevice)
		d.members = append(d.members, user)
	}
	return d
}

func (d *chatTestDirectory) conversation() json.RawMessage {
	kind := "direct"
	if len(d.members) > 2 {
		kind = "group"
	}
	raw, _ := json.Marshal(map[string]any{"id": chatTestCID, "kind": kind, "memberIds": d.members, "sendAdmission": d.admission})
	return raw
}

func (d *chatTestDirectory) serve(w http.ResponseWriter, r *http.Request) bool {
	switch r.URL.Path {
	case "/api/e2ee/keys/" + d.devices[0].ID:
		_ = json.NewEncoder(w).Encode(d.devices[0])
	case "/api/e2ee/devices":
		var req chatDevice
		if r.Method != "POST" || json.NewDecoder(r.Body).Decode(&req) != nil {
			w.WriteHeader(400)
			return true
		}
		for _, device := range d.devices {
			if device.Enc == req.Enc && device.Sign == req.Sign && device.Proof == req.Proof {
				_ = json.NewEncoder(w).Encode(device)
				return true
			}
		}
		w.WriteHeader(403)
	case "/api/conversations":
		_ = json.NewEncoder(w).Encode(map[string]any{"items": []json.RawMessage{d.conversation()}})
	case "/api/conversations/" + chatTestCID + "/e2ee":
		_ = json.NewEncoder(w).Encode(map[string]any{"items": d.devices, "missing": []string{}})
	default:
		return false
	}
	return true
}

func sealedResult(mid, wire string) json.RawMessage {
	return chatTestWithWire(authoritative("server-message-"+mid, mid, chatTestCID, "1"), wire)
}

func chatTestWithWire(source json.RawMessage, wire string) json.RawMessage {
	var item map[string]json.RawMessage
	_ = json.Unmarshal(source, &item)
	item["text"], _ = json.Marshal(wire)
	raw, _ := json.Marshal(item)
	return raw
}

func (d *chatTestDirectory) seal(t *testing.T, p pending) pending {
	t.Helper()
	wire, err := d.clients[0].seal(p.ConversationID, p.ClientMsgID, p.Text, d.devices)
	if err != nil {
		t.Fatal(err)
	}
	p.Text = wire
	return p
}

func TestOutboxPersistsBeforeSendAndKeepsUnknownIdentity(t *testing.T) {
	directory := chatTestPeers(t, 2)
	path := filepath.Join(t.TempDir(), "client.sqlite")
	store := testStore(t, path, "1")
	defer store.close()
	var seen string
	var originalWire string
	var calls atomic.Int32
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if directory.serve(w, r) || serveAdmissionMetadata(w, r) {
			return
		}
		count := calls.Add(1)
		var q map[string]string
		if err := json.NewDecoder(r.Body).Decode(&q); err != nil {
			t.Error(err)
			return
		}
		if seen != "" && seen != q["clientMsgId"] {
			t.Error("retry changed original ID")
		}
		seen = q["clientMsgId"]
		if !strings.HasPrefix(q["text"], "JIM1.") || strings.Contains(q["text"], "durable world") || originalWire != "" && originalWire != q["text"] {
			t.Error("message or result lookup did not retain the same ciphertext")
		}
		originalWire = q["text"]
		var state string
		if err := store.db.QueryRow("SELECT state FROM outbox WHERE client_msg_id=?", seen).Scan(&state); err != nil || state != "pending" {
			t.Error("HTTP preceded committed SQLite Outbox")
		}
		if count == 1 {
			w.WriteHeader(503)
			_, _ = w.Write([]byte(`{"error":{"code":"TEMPORARY","message":"temporary"}}`))
			return
		}
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write(sealedResult(seen, originalWire))
	}))
	defer server.Close()
	c := &client{base: server.URL, http: server.Client(), token: "never-persist-this", deployment: "deployment", user: "66666666-6666-4666-8666-666666666666", store: store, epoch: "1"}
	c.keys = directory.clients[0]
	if err := c.send(chatTestCID, "durable world", "stable-original-id", "text"); err == nil {
		t.Fatal("failed send reported success")
	}
	items, err := c.readOutbox()
	if err != nil || items["stable-original-id"].State != "pending" {
		t.Fatal("unknown send lost")
	}
	if err = c.send("other-conversation", "durable world", "stable-original-id", "text"); err == nil {
		t.Fatal("same ID changed target")
	}
	if err = c.send(chatTestCID, "changed body", "stable-original-id", "text"); err == nil {
		t.Fatal("same ID changed text")
	}
	if calls.Load() != 1 {
		t.Fatal("changed original payload reached HTTP")
	}
	if err = c.send(chatTestCID, "durable world", "stable-original-id", "text"); err != nil {
		t.Fatal(err)
	}
	items, err = c.readOutbox()
	if err != nil || items["stable-original-id"].State != "confirmed" || calls.Load() != 2 {
		t.Fatal("retry not confirmed")
	}
	data, err := os.ReadFile(path)
	if err != nil || !bytes.HasPrefix(data, []byte("SQLite format 3\x00")) {
		t.Fatal("not a real SQLite database")
	}
	info, _ := os.Stat(path)
	if info.Mode().Perm() != 0600 {
		t.Fatal("database not private")
	}
	for _, suffix := range []string{"", "-wal", "-shm"} {
		raw, _ := os.ReadFile(path + suffix)
		if bytes.Contains(raw, []byte(c.token)) {
			t.Fatal("credential persisted")
		}
	}
}

func TestCachedAdmissionKeepsOfflineOriginalAndRetryRequiresExactAbsence(t *testing.T) {
	const conversation = "11111111-1111-4111-8111-111111111111"
	const originalID = "offline-original"
	const admission = "cached-admission"
	path := filepath.Join(t.TempDir(), "client.sqlite")
	store := testStore(t, path, "1")
	directory := chatTestPeers(t, 2)
	directory.admission = admission
	if err := store.rememberConversations([]json.RawMessage{directory.conversation()}); err != nil {
		t.Fatal(err)
	}
	var mode, writes atomic.Int32
	var originalWire string
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if mode.Load() == 0 {
			panic(http.ErrAbortHandler)
		}
		if directory.serve(w, r) || serveAdmissionMetadata(w, r) {
			return
		}
		var payload map[string]any
		if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
			t.Error(err)
			return
		}
		if payload["clientMsgId"] != originalID || payload["text"] != originalWire ||
			payload["sendAdmission"] != admission {
			t.Errorf("original payload changed: %v", payload)
		}
		if strings.HasSuffix(r.URL.Path, "/message-results") {
			if mode.Load() == 1 {
				w.WriteHeader(404)
				_, _ = w.Write([]byte(`{"error":{"code":"ROUTE_NOT_FOUND","message":"route not found"}}`))
				return
			}
			if writes.Load() == 0 {
				w.WriteHeader(404)
				_, _ = w.Write([]byte(`{"error":{"code":"MESSAGE_RESULT_NOT_FOUND","message":"original result not found"}}`))
				return
			}
		} else {
			writes.Add(1)
		}
		_, _ = w.Write(sealedResult(originalID, originalWire))
	}))
	defer server.Close()
	c := &client{base: server.URL, http: server.Client(), token: "fixture", deployment: "deployment", user: identityForTest().UserID, store: store, epoch: "1"}
	c.keys = directory.clients[0]
	if err := c.send(conversation, "no trusted device list", "unverified", "text"); err == nil {
		t.Fatal("offline send without keys accepted")
	}
	if items, err := store.outbox(); err != nil || len(items) != 0 {
		t.Fatal("created an envelope without verified devices")
	}
	mode.Store(1)
	if _, err := c.chatRoster(conversation, ""); err != nil {
		t.Fatal(err)
	}
	mode.Store(0)
	if err := c.send(conversation, "offline text", originalID, "text"); err == nil {
		t.Fatal("transport failure was reported as a confirmed send")
	}
	if err := store.close(); err != nil {
		t.Fatal(err)
	}
	store = testStore(t, path, "1")
	defer store.close()
	c.store = store
	items, err := c.readOutbox()
	if err != nil || items[originalID].State != "pending" || items[originalID].SendAdmission != admission {
		t.Fatalf("reopened Outbox lost the original: %v, %v", items, err)
	}
	originalWire = items[originalID].Text
	message := cacheMessage{ConversationID: conversation, SenderID: c.user, ClientMsgID: originalID}
	if plain, ok := c.openChat(message, originalWire); !ok || plain != "offline text" {
		t.Fatal("offline original was not sealed")
	}
	mode.Store(1)
	if err = c.retry(originalID, false); err == nil || writes.Load() != 0 {
		t.Fatalf("unexpected 404 allowed a write: err=%v, writes=%d", err, writes.Load())
	}
	mode.Store(2)
	if err = c.retry(originalID, false); err != nil || writes.Load() != 1 {
		t.Fatalf("precise absence did not reuse the original exactly once: err=%v, writes=%d", err, writes.Load())
	}
	items, err = c.readOutbox()
	if err != nil || items[originalID].State != "confirmed" {
		t.Fatalf("original did not become confirmed: %v, %v", items, err)
	}
}

func TestOutboxCrashReopenAndRestoreFreeze(t *testing.T) {
	path := filepath.Join(t.TempDir(), "client.sqlite")
	store := testStore(t, path, "1")
	p := pending{DeploymentID: "deployment", UserID: "66666666-6666-4666-8666-666666666666", ConversationID: "11111111-1111-4111-8111-111111111111", ClientMsgID: "original", Type: "audio", AttachmentID: "private-object", ReplyToID: "source", RestoreEpoch: "1", State: "pending"}
	if err := store.enqueue(p); err != nil {
		t.Fatal(err)
	}
	store.close()
	store = testStore(t, path, "1")
	items, err := store.outbox()
	if err != nil || items["original"].AttachmentID != "private-object" || items["original"].ReplyToID != "source" {
		t.Fatal("payload did not survive reopen")
	}
	store.close()
	store = testStore(t, path, "2")
	defer store.close()
	items, err = store.outbox()
	if err != nil || items["original"].State != "frozen" || items["original"].RestoreEpoch != "1" {
		t.Fatal("old queue not frozen with original epoch")
	}
	var calls atomic.Int32
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if serveAdmissionMetadata(w, r) {
			return
		}
		calls.Add(1)
		var body map[string]string
		json.NewDecoder(r.Body).Decode(&body)
		if body["clientMsgId"] != "original" || body["restoreEpoch"] != "1" || body["attachmentId"] != "private-object" {
			t.Error("reconciliation changed original")
		}
		w.WriteHeader(409)
		_, _ = w.Write([]byte(`{"error":{"code":"RESTORE_EPOCH_CHANGED","message":"frozen"}}`))
	}))
	defer server.Close()
	c := &client{store: store, epoch: "2", base: server.URL, http: server.Client(), deployment: "deployment", user: "66666666-6666-4666-8666-666666666666"}
	if err = c.retry("original", false); err == nil || calls.Load() != 0 {
		t.Fatal("frozen operation retried automatically")
	}
	if err = c.retry("original", true); err == nil || calls.Load() != 0 {
		t.Fatal("old epoch reconciliation reached network")
	}
	other := identityForTest()
	other.UserID = "another-user"
	if foreign, err := openStore(path, other, "2"); err == nil {
		foreign.close()
		t.Fatal("cross-account cache reused")
	}
}
func TestCursorAndMessagesCommitTogetherWithoutVersionRollback(t *testing.T) {
	path := filepath.Join(t.TempDir(), "client.sqlite")
	store := testStore(t, path, "1")
	defer store.close()
	valid := authoritative("9007199254740993123456", "original", "11111111-1111-4111-8111-111111111111", "9")
	invalid := authoritative("other", "other", "different-conversation", "1")
	if err := store.savePage("11111111-1111-4111-8111-111111111111", "1:9007199254740993123", []json.RawMessage{valid, invalid}); err == nil {
		t.Fatal("cross-conversation page accepted")
	}
	cursor, err := store.cursor("11111111-1111-4111-8111-111111111111")
	if err != nil || cursor != "0" {
		t.Fatal("failed page advanced cursor")
	}
	history, _ := store.history("11111111-1111-4111-8111-111111111111")
	if len(history) != 0 {
		t.Fatal("failed page partially committed")
	}
	if err = store.savePage("11111111-1111-4111-8111-111111111111", "1:9007199254740993123", []json.RawMessage{valid}); err != nil {
		t.Fatal(err)
	}
	older := authoritative("9007199254740993123456", "original", "11111111-1111-4111-8111-111111111111", "2")
	if err = store.savePage("11111111-1111-4111-8111-111111111111", "1:3", []json.RawMessage{older}); err != nil {
		t.Fatal(err)
	}
	cursor, _ = store.cursor("11111111-1111-4111-8111-111111111111")
	if cursor != "1:9007199254740993123" {
		t.Fatal("cursor lost precision or regressed")
	}
	history, _ = store.history("11111111-1111-4111-8111-111111111111")
	if len(history) != 1 || !strings.Contains(string(history[0]), `"version":"9"`) {
		t.Fatal("authoritative version regressed")
	}
	if err = store.savePage("11111111-1111-4111-8111-111111111111", "2:4", nil); err == nil {
		t.Fatal("old database accepted other restore epoch")
	}
	if err = store.draft("11111111-1111-4111-8111-111111111111", "unsent draft"); err != nil {
		t.Fatal(err)
	}
	drafts, _ := store.drafts()
	if drafts["11111111-1111-4111-8111-111111111111"] != "unsent draft" {
		t.Fatal("draft not durable")
	}
}
func TestLegacyImportIsExplicitAtomicAndRetainsOriginal(t *testing.T) {
	directory := t.TempDir()
	source := filepath.Join(directory, "outbox.jsonl")
	p := pending{DeploymentID: "deployment", UserID: "66666666-6666-4666-8666-666666666666", ConversationID: "11111111-1111-4111-8111-111111111111", ClientMsgID: "old-id", Type: "text", Text: "old pending", State: "pending"}
	raw, _ := json.Marshal(p)
	original := append(raw, '\n')
	if err := os.WriteFile(source, original, 0600); err != nil {
		t.Fatal(err)
	}
	store := testStore(t, filepath.Join(directory, "client.sqlite"), "1")
	defer store.close()
	if err := store.importLegacy(source, "wrong-instance"); err == nil {
		t.Fatal("legacy origin not confirmed")
	}
	if err := store.importLegacy(source, "deployment"); err != nil {
		t.Fatal(err)
	}
	items, _ := store.outbox()
	if len(items) != 1 || items["old-id"].ClientMsgID != "old-id" {
		t.Fatal("legacy identity changed")
	}
	after, _ := os.ReadFile(source)
	if !bytes.Equal(original, after) {
		t.Fatal("original legacy file changed")
	}
	if err := store.importLegacy(source, "deployment"); err == nil {
		t.Fatal("same legacy source imported twice")
	}
	broken := filepath.Join(directory, "broken.jsonl")
	os.WriteFile(broken, []byte(fmt.Sprintf("%s\n%s\n", raw, "not-json")), 0600)
	if err := store.importLegacy(broken, "deployment"); err == nil {
		t.Fatal("broken source accepted")
	}
	items, _ = store.outbox()
	if len(items) != 1 {
		t.Fatal("broken source partly imported")
	}
}

func serveAdmissionMetadata(w http.ResponseWriter, r *http.Request) bool {
	switch r.URL.Path {
	case "/api/bootstrap":
		_, _ = w.Write([]byte(`{"deploymentId":"deployment","restoreEpoch":"1","features":{"send_admission":true}}`))
		return true
	case "/api/conversations":
		_, _ = w.Write([]byte(`{"items":[{"id":"11111111-1111-4111-8111-111111111111","kind":"group","sendAdmission":"original-admission"}]}`))
		return true
	}
	return false
}

func TestSendingAdmissionSurvivesRestartAndNeverUpgradesOriginalIntent(t *testing.T) {
	path := filepath.Join(t.TempDir(), "admission.sqlite")
	store := testStore(t, path, "1")
	defer func() { _ = store.close() }()
	directory := chatTestPeers(t, 3)
	directory.admission = "admission-before-exit"
	var enabled = true
	var posts int
	var originalBody string
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if directory.serve(w, r) {
			return
		}
		switch r.URL.Path {
		case "/api/bootstrap":
			_ = json.NewEncoder(w).Encode(map[string]any{"deploymentId": "deployment", "restoreEpoch": "1", "features": map[string]bool{"send_admission": enabled}})
			return
		}
		if strings.HasSuffix(r.URL.Path, "/message-results") {
			raw, _ := io.ReadAll(r.Body)
			if len(originalBody) > 0 && string(raw) != originalBody && strings.Contains(string(raw), "original-id") {
				t.Error("readonly lookup replaced original admission")
			}
			w.WriteHeader(404)
			fmt.Fprint(w, `{"error":{"code":"MESSAGE_RESULT_NOT_FOUND"}}`)
			return
		}
		posts++
		raw, _ := io.ReadAll(r.Body)
		if posts == 1 {
			originalBody = string(raw)
			w.WriteHeader(503)
			_, _ = w.Write([]byte(`{"error":{"code":"TEMPORARY","message":"unknown"}}`))
			return
		}
		if posts <= 3 && string(raw) != originalBody {
			t.Error("original sending payload or admission was replaced")
		}
		w.WriteHeader(409)
		_, _ = w.Write([]byte(`{"error":{"code":"SEND_ADMISSION_CHANGED","message":"old admission"}}`))
	}))
	defer server.Close()
	c := &client{base: server.URL, http: server.Client(), deployment: "deployment", user: "66666666-6666-4666-8666-666666666666", epoch: "1", store: store}
	c.keys = directory.clients[0]
	if err := c.send(chatTestCID, "original text", "original-id", "text"); err == nil {
		t.Fatal("unknown send succeeded")
	}
	before, _ := store.outbox()
	digest := operationDigest(before["original-id"])
	if !strings.HasPrefix(before["original-id"].Text, "JIM1.") || strings.Contains(originalBody, "original text") {
		t.Fatal("expected an encrypted group message")
	}
	directory.admission = "admission-after-rejoin"
	_ = store.close()
	store = testStore(t, path, "1")
	c.store = store
	if err := c.retry("original-id", false); err == nil {
		t.Fatal("old admission accepted")
	}
	after, _ := store.outbox()
	item := after["original-id"]
	if item.State != "frozen" || item.FreezeReason != "SEND_ADMISSION_CHANGED" || item.SendAdmission != "admission-before-exit" || operationDigest(item) != digest {
		t.Fatal("original intent not durably frozen intact")
	}
	if err := c.retry("original-id", false); err == nil || posts != 2 {
		t.Fatal("frozen intent was resent automatically")
	}
	if err := c.retry("original-id", true); err == nil || posts != 2 {
		t.Fatal("explicit reconciliation did not preserve original payload")
	}
	enabled = false
	if err := c.retry("original-id", true); err == nil || posts != 2 {
		t.Fatal("capability loss created an original intent")
	}
	legacy := pending{DeploymentID: "deployment", UserID: "66666666-6666-4666-8666-666666666666", ConversationID: "11111111-1111-4111-8111-111111111111", ClientMsgID: "legacy-id", Type: "text", Text: "legacy", RestoreEpoch: "1", State: "pending"}
	if err := store.enqueue(legacy); err != nil {
		t.Fatal(err)
	}
	enabled = true
	if err := c.retry("legacy-id", false); err == nil {
		t.Fatal("legacy absent snapshot was accepted")
	}
	after, _ = store.outbox()
	if after["legacy-id"].State != "frozen" || after["legacy-id"].SendAdmission != "" || posts != 2 {
		t.Fatal("legacy snapshot was inferred or not frozen")
	}
}

func TestAdmissionLookupFailureKeepsDraftWithoutInventingQualification(t *testing.T) {
	store := testStore(t, filepath.Join(t.TempDir(), "draft.sqlite"), "1")
	defer store.close()
	var posts int
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method == "POST" {
			posts++
		}
		w.WriteHeader(503)
		_, _ = w.Write([]byte(`{"error":{"code":"OFFLINE","message":"unavailable"}}`))
	}))
	defer server.Close()
	c := &client{base: server.URL, http: server.Client(), deployment: "deployment", user: "66666666-6666-4666-8666-666666666666", epoch: "1", store: store}
	if err := c.send("11111111-1111-4111-8111-111111111111", "keep this draft", "new-original", "text"); err == nil {
		t.Fatal("unqualified intent sent")
	}
	drafts, err := store.drafts()
	if err != nil || drafts["11111111-1111-4111-8111-111111111111"] != "keep this draft" {
		t.Fatal("new draft lost before qualification lookup")
	}
	rows, err := store.outbox()
	if err != nil || len(rows) != 0 || posts != 0 {
		t.Fatal("invented qualification or sent before authoritative admission")
	}
}

func TestForwardRejectsNewSendsBeforeHTTP(t *testing.T) {
	store := testStore(t, filepath.Join(t.TempDir(), "forward.sqlite"), "1")
	defer store.close()
	var calls atomic.Int32
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		calls.Add(1)
		w.WriteHeader(500)
	}))
	defer server.Close()
	c := &client{base: server.URL, http: server.Client(), store: store, user: identityForTest().UserID, deployment: "deployment", epoch: "1"}
	if err := store.draft(chatTestCID, "existing draft"); err != nil {
		t.Fatal(err)
	}
	for _, cmd := range []string{"migration-pair", "migration-create", "migration-import", "migration-retry", "cloud-draft-set", "cloud-draft-reply", "edit", "upload", "send-media"} {
		if err := c.command(cmd, "original"); err == nil || !strings.Contains(err.Error(), "E2EE") && !strings.Contains(err.Error(), "端到端加密") {
			t.Errorf("unsafe legacy command %s: %v", cmd, err)
		}
	}
	for _, v := range []string{"1", "2", "9007199254740997"} {
		if err := c.command("forward", chatTestCID+" source "+v); err == nil {
			t.Fatal("forward command succeeded")
		}
		p := pending{ConversationID: chatTestCID, Type: "forward", ForwardOfID: "source", ForwardSourceVersion: v, ForwardAdmission: "original-source-proof"}
		if err := c.queueAndSend(p); err == nil {
			t.Fatal("forward queued through internal sender")
		}
	}
	drafts, err := store.drafts()
	if err != nil || drafts[chatTestCID] != "existing draft" {
		t.Fatal("draft changed")
	}
	items, err := store.outbox()
	if err != nil || len(items) != 0 || calls.Load() != 0 {
		t.Fatal("unsupported forward accessed the network or created an intent")
	}
}

func TestLegacyForwardRemainsLocalAndIntactAfterSQLiteReopen(t *testing.T) {
	path := filepath.Join(t.TempDir(), "legacy-forward.sqlite")
	store := testStore(t, path, "1")
	original := pending{DeploymentID: "deployment", UserID: identityForTest().UserID, ConversationID: chatTestCID, ClientMsgID: "original-forward", Type: "forward", ForwardOfID: "source", ForwardSourceVersion: "9007199254740997", ForwardAdmission: "original-source-proof", SendAdmission: "original-target-proof", RestoreEpoch: "1", State: "pending"}
	if err := store.enqueue(original); err != nil {
		t.Fatal(err)
	}
	if err := store.close(); err != nil {
		t.Fatal(err)
	}
	var calls atomic.Int32
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		calls.Add(1)
		w.WriteHeader(500)
	}))
	defer server.Close()
	for _, reconcile := range []bool{false, true} {
		store = testStore(t, path, "1")
		c := &client{base: server.URL, http: server.Client(), store: store, user: identityForTest().UserID, deployment: "deployment", epoch: "1"}
		if err := c.retry(original.ClientMsgID, reconcile); err == nil {
			t.Fatal("legacy forward replayed")
		}
		items, err := store.outbox()
		actual := items[original.ClientMsgID]
		if err != nil || len(items) != 1 || operationDigest(actual) != operationDigest(original) || actual.ForwardAdmission != original.ForwardAdmission || actual.State != "frozen" || actual.FreezeReason != "E2EE_REQUIRED" || calls.Load() != 0 {
			t.Fatalf("legacy reference or proof changed, or went online: state=%s reason=%s err=%v", actual.State, actual.FreezeReason, err)
		}
		if err := store.close(); err != nil {
			t.Fatal(err)
		}
	}
}

func chatTestClient(t *testing.T, server *httptest.Server, keys *chatIdentity) *client {
	t.Helper()
	identity := identityForTest()
	identity.UserID = keys.User
	store, err := openStore(filepath.Join(t.TempDir(), "client.sqlite"), identity, "1")
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = store.close() })
	return &client{base: server.URL, http: server.Client(), store: store, user: keys.User, keys: keys, deployment: "deployment", epoch: "1"}
}

func TestEncryptedRetryRequiresOriginalRecipientsEvenAfterReverification(t *testing.T) {
	d := chatTestPeers(t, 2)
	var writes atomic.Int32
	server := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if d.serve(w, r) || serveAdmissionMetadata(w, r) {
			return
		}
		if strings.HasSuffix(r.URL.Path, "/message-results") {
			w.WriteHeader(404)
			_ = json.NewEncoder(w).Encode(map[string]any{"error": map[string]string{"code": "MESSAGE_RESULT_NOT_FOUND"}})
			return
		}
		writes.Add(1)
		w.WriteHeader(503)
	}))
	defer server.Close()
	c := chatTestClient(t, server, d.clients[0])
	const mid = "original-recipients"
	if err := c.send(chatTestCID, "original", mid, "text"); err == nil || writes.Load() != 1 {
		t.Fatal("missing original send")
	}
	before, _ := c.readOutbox()
	d.devices[1] = chatTestIdentity(t, d.members[1]).chatDevice
	if err := c.retry(mid, false); err == nil || writes.Load() != 1 {
		t.Fatal("changed key accepted without verification")
	}
	if _, exists := c.keys.verified[chatTestCID]; exists {
		t.Fatal("stale roster retained for offline sends")
	}
	var ids []string
	for _, device := range d.devices {
		ids = append(ids, device.User+"="+device.ID)
	}
	sort.Strings(ids)
	if err := c.command("verify-devices", chatTestCID+" "+fingerprint(strings.Join(ids, "\n"))); err != nil {
		t.Fatal(err)
	}
	if err := c.retry(mid, false); err == nil || !strings.Contains(err.Error(), "recipient list changed") || writes.Load() != 1 {
		t.Fatalf("old envelope sent after key change: %v", err)
	}
	after, _ := c.readOutbox()
	if operationDigest(after[mid]) != operationDigest(before[mid]) {
		t.Fatal("re-encrypted an old intent for a new key")
	}
}

func TestCLIEncryptedFileAtLimitRequiresExplicitNewDestination(t *testing.T) {
	d := chatTestPeers(t, 2)
	var record json.RawMessage
	var writes atomic.Int32
	server := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if d.serve(w, r) || serveAdmissionMetadata(w, r) {
			return
		}
		if strings.HasPrefix(r.URL.Path, "/api/messages/") && r.Method == "GET" {
			_, _ = w.Write(record)
			return
		}
		body, err := io.ReadAll(r.Body)
		var payload map[string]string
		if err != nil || bytes.Contains(body, []byte("fixture.bin")) || json.Unmarshal(body, &payload) != nil || !strings.HasPrefix(payload["text"], "JIM1.") || payload["attachmentId"] != "" {
			t.Error("attachment metadata or body escaped the encrypted envelope")
			w.WriteHeader(400)
			return
		}
		if strings.HasSuffix(r.URL.Path, "/messages") {
			writes.Add(1)
			record = sealedResult(payload["clientMsgId"], payload["text"])
		} else if !strings.HasSuffix(r.URL.Path, "/message-results") {
			t.Error("unexpected upload route")
		}
		_, _ = w.Write(record)
	}))
	defer server.Close()
	sender := chatTestClient(t, server, d.clients[0])
	reader := chatTestClient(t, server, d.clients[1])
	from := filepath.Join(t.TempDir(), "fixture.bin")
	to := filepath.Join(t.TempDir(), "received.bin")
	original := bytes.Repeat([]byte{0, 255, 67, 129}, 64<<10)
	for _, invalid := range [][]byte{nil, append(bytes.Clone(original), 1)} {
		if err := os.WriteFile(from, invalid, 0600); err != nil {
			t.Fatal(err)
		}
		if err := sender.command("send-file", chatTestCID+" | "+from); err == nil || writes.Load() != 0 {
			t.Fatal("invalid file accepted")
		}
	}
	if err := os.WriteFile(from, original, 0600); err != nil {
		t.Fatal(err)
	}
	if err := sender.command("send-file", chatTestCID+" | "+from); err != nil || writes.Load() != 1 {
		t.Fatalf("encrypted send failed: %v", err)
	}
	var item cacheMessage
	if err := json.Unmarshal(record, &item); err != nil {
		t.Fatal(err)
	}
	if err := reader.command("save-file", item.ID+" | "+to); err != nil {
		t.Fatal(err)
	}
	if err := reader.command("save-file", item.ID+" | "+to); err == nil {
		t.Fatal("overwrote existing file")
	}
	received, err := os.ReadFile(to)
	if err != nil || !bytes.Equal(received, original) {
		t.Fatal("attachment changed")
	}
}

func TestCLIEncryptedDirectAndGroupRoundTrip(t *testing.T) {
	for _, members := range []int{2, 3} {
		t.Run(fmt.Sprintf("%d-members", members), func(t *testing.T) {
			d := chatTestPeers(t, members)
			const text = "来自终端的保密消息 🔒"
			const mid = "encrypted-cli-original"
			var wire string
			var writes atomic.Int32
			server := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				if d.serve(w, r) || serveAdmissionMetadata(w, r) {
					return
				}
				body, err := io.ReadAll(r.Body)
				var msg map[string]string
				if err != nil || bytes.Contains(body, []byte(text)) || json.Unmarshal(body, &msg) != nil || msg["clientMsgId"] != mid || !strings.HasPrefix(msg["text"], "JIM1.") {
					t.Error("expected only encrypted content on the wire")
					w.WriteHeader(400)
					return
				}
				switch r.URL.Path {
				case "/api/conversations/" + chatTestCID + "/messages":
					writes.Add(1)
					wire = msg["text"]
				case "/api/conversations/" + chatTestCID + "/message-results":
					if wire != msg["text"] {
						t.Error("changed ciphertext on lookup")
					}
				default:
					t.Errorf("unexpected URL %s", r.URL.Path)
					w.WriteHeader(404)
					return
				}
				_, _ = w.Write(sealedResult(mid, wire))
			}))
			defer server.Close()
			sender := chatTestClient(t, server, d.clients[0])
			if err := sender.send(chatTestCID, text, mid, "text"); err != nil {
				t.Fatal(err)
			}
			items, err := sender.readOutbox()
			if err != nil || items[mid].State != "confirmed" || items[mid].Text != wire || writes.Load() != 1 {
				t.Fatal("sender did not retain a single confirmed encrypted envelope")
			}
			records := []json.RawMessage{sealedResult(mid, wire)}
			for _, keys := range d.clients {
				reader := chatTestClient(t, server, keys)
				var result map[string]any
				if err := json.Unmarshal(reader.visibleChat(records)[0], &result); err != nil || result["text"] != text {
					t.Fatalf("member %s could not open the original", keys.User)
				}
			}
			newDevice := chatTestClient(t, server, chatTestIdentity(t, d.members[1]))
			if bytes.Contains(newDevice.visibleChat(records)[0], []byte(text)) || bytes.Contains(records[0], []byte(text)) {
				t.Fatal("an unenrolled device or canonical cache received plaintext")
			}
		})
	}
}

func TestForwardCacheAndPresentationCannotRetainProjectedBodyOrProof(t *testing.T) {
	store := testStore(t, filepath.Join(t.TempDir(), "cache.sqlite"), "1")
	defer store.close()
	raw := json.RawMessage(`{"id":"f","conversationId":"11111111-1111-4111-8111-111111111111","clientMsgId":"original","senderId":"peer","createdAt":"2026-11-15T00:00:00Z","version":"9007199254740997","forwarded":true,"text":"private-source-body","attachmentId":"source-media","attachmentURL":"/api/messages/f/attachment","forwardAdmission":"transient-proof"}`)
	if err := store.savePage("11111111-1111-4111-8111-111111111111", "1:1", []json.RawMessage{raw}); err != nil {
		t.Fatal(err)
	}
	rows, err := store.history("11111111-1111-4111-8111-111111111111")
	if err != nil || len(rows) != 1 {
		t.Fatal(err)
	}
	for _, secret := range []string{"private-source-body", "source-media", "/api/messages/f/attachment", "transient-proof"} {
		if bytes.Contains(rows[0], []byte(secret)) {
			t.Fatal("offline cache retained projection", secret)
		}
	}
	var cached map[string]any
	json.Unmarshal(rows[0], &cached)
	if cached["forwardUnavailable"] != true || cached["version"] != "9007199254740997" {
		t.Fatal("cache lost placeholder identity")
	}
	view := map[string]any{"id": "plain", "forwardAdmission": "transient", "text": "ordinary text"}
	projectUnavailable(view)
	if _, ok := view["forwardAdmission"]; ok {
		t.Fatal("presentation retained transient permit")
	}
	if view["text"] != "ordinary text" {
		t.Fatal("ordinary source body lost")
	}
}
