// Created by Jobs on 2026年12月31日，星期四.
// Run only through the isolated iOS gateway launcher. No production credentials.
package jobsim

import (
	"bytes"
	"context"
	"crypto/rand"
	"crypto/sha256"
	"crypto/tls"
	"crypto/x509"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"net/url"
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"sync"
	"testing"
	"time"
)

type iosPeer struct{ id, token, pass, name string }
type iosRoom struct {
	id, name string
	peer     *iosPeer
	members  int
}

type iosStatus struct {
	http.ResponseWriter
	code    int
	problem []byte
}

func (w *iosStatus) WriteHeader(code int) { w.code = code; w.ResponseWriter.WriteHeader(code) }
func (w *iosStatus) Write(b []byte) (int, error) {
	if w.code >= 400 && len(w.problem)+len(b) <= 4096 {
		w.problem = append(w.problem, b...)
	}
	return w.ResponseWriter.Write(b)
}
func (w *iosStatus) Unwrap() http.ResponseWriter { return w.ResponseWriter }

type iosEvents struct {
	mu    sync.Mutex
	file  *os.File
	fail  error
	reads map[string]int
}

var iosCodePattern = regexp.MustCompile("^[A-Z0-9_]{1,80}$")

// Never log raw paths, queries, headers, messages, files or credentials.
func (s *iosEvents) record(r *http.Request, w *iosStatus, elapsed time.Duration) {
	var problem struct{ Error struct{ Code string } }
	if w.code >= 400 {
		_ = json.Unmarshal(w.problem, &problem)
	}
	if !iosCodePattern.MatchString(problem.Error.Code) {
		problem.Error.Code = ""
	}
	kind := "other"
	switch filepath.Base(r.URL.Path) {
	case "register", "login", "health", "bootstrap", "refresh", "splash", "capabilities", "messages", "message-results", "read", "read-results", "read-sharing", "read-receipts", "contacts", "members", "conversations", "devices", "e2ee", "snapshots", "changes", "context", "device", "validate", "announcements", "favorites", "blocks", "requests", "reopen":
		kind = filepath.Base(r.URL.Path)
	}
	method := r.Method
	switch method {
	case "GET", "PUT", "POST", "DELETE", "PATCH":
	default:
		method = "other"
	}
	actor := "client"
	if r.UserAgent() == "JobsIMTempWeb" {
		actor = "fixture"
	}
	key := method + " " + kind
	s.mu.Lock()
	defer s.mu.Unlock()
	if kind == "read" || kind == "read-results" {
		s.reads[key]++
		if w.code >= 200 && w.code < 300 {
			s.reads[key+" ok"]++
		}
	}
	if s.fail == nil {
		s.fail = json.NewEncoder(s.file).Encode(map[string]any{"at": time.Now().UTC(), "actor": actor, "method": method, "route": kind, "status": w.code, "error": problem.Error.Code, "ms": float64(elapsed.Microseconds()) / 1000})
	}
}
func (s *iosEvents) check(t *testing.T, required bool) {
	s.mu.Lock()
	defer s.mu.Unlock()
	iosCheck(t, s.fail)
	fmt.Printf("READ PUT /read successes=%d total=%d POST /read-results successes=%d total=%d\n", s.reads["PUT read ok"], s.reads["PUT read"], s.reads["POST read-results ok"], s.reads["POST read-results"])
	if required && s.reads["PUT read ok"] < 2 {
		t.Error("missing successful read updates")
	}
}

type iosContent struct {
	Text string
	File *struct{ Data, Name string }
}

func iosCheckAttachment(t *testing.T, file []byte, name string, out iosContent) {
	t.Helper()
	if out.File == nil || len(file) == 0 || out.File.Name != name {
		t.Fatal("unexpected attachment or name")
	}
	actual, err := joseEncoding.DecodeString(out.File.Data)
	if err != nil || len(actual) != len(file) || sha256.Sum256(actual) != sha256.Sum256(file) || !bytes.Equal(actual, file) {
		t.Fatal("attachment byte length, SHA-256 or content mismatch")
	}
}
func iosCheck(t *testing.T, err error) {
	t.Helper()
	if err != nil {
		t.Fatal(err)
	}
}
func iosWrite(t *testing.T, path string, data []byte) {
	t.Helper()
	f, err := os.CreateTemp(filepath.Dir(path), ".out-")
	iosCheck(t, err)
	defer os.Remove(f.Name())
	_, err = f.Write(data)
	iosCheck(t, err)
	iosCheck(t, f.Close())
	iosCheck(t, os.Rename(f.Name(), path))
}
func iosPassword() string {
	b := make([]byte, 10)
	if _, err := rand.Read(b); err != nil {
		panic(err)
	}
	return fmt.Sprintf("Ab2%x", b)
}
func TestIOSLiveGateway(t *testing.T) {
	if !iosGatewayFixture(t) {
		t.Skip("requires an explicitly provisioned isolated iOS test gateway")
	}
	testOnly := os.Getenv("IOS_TEST_ONLY") == "1"
	allowRegistration := os.Getenv("IOS_TEST_REGISTRATION") == "1"
	if testOnly && !allowRegistration {
		t.Fatal("dedicated native test mode requires test registration")
	}
	nats, err := url.Parse(os.Getenv("IOS_NATS"))
	if err != nil || nats.Scheme != "nats" || nats.Hostname() != "127.0.0.1" || nats.Port() == "" || nats.User != nil || !filepath.IsAbs(os.Getenv("IOS_TOKEN")) {
		t.Fatal("local isolated NATS required")
	}
	fileName := os.Getenv("IOS_FILE_NAME")
	var expectedFile []byte
	if path := os.Getenv("IOS_FILE"); path != "" {
		info, err := os.Stat(path)
		if !filepath.IsAbs(path) || err != nil || !info.Mode().IsRegular() || info.Size() < 1 || info.Size() > 256*1024 {
			t.Fatal("expected a small test attachment")
		}
		expectedFile, err = os.ReadFile(path)
		iosCheck(t, err)
		if fileName == "" {
			fileName = filepath.Base(path)
		}
		if fileName != filepath.Base(fileName) {
			t.Fatal("invalid display filename")
		}
	}
	state, addr := os.Getenv("IOS_STATE"), os.Getenv("IOS_ADDR")
	host, _, err := net.SplitHostPort(addr)
	iosCheck(t, err)
	ip := net.ParseIP(host)
	if !filepath.IsAbs(state) || ip == nil || (!ip.IsLoopback() && !ip.IsPrivate()) {
		t.Fatal("private test address and absolute path required")
	}
	smoke := os.Getenv("IOS_SMOKE") == "1"
	if smoke && !ip.IsLoopback() {
		t.Fatal("smoke only allowed on loopback")
	}
	info, err := os.Lstat(state)
	if err != nil || !info.IsDir() || info.Mode().Perm()&0077 != 0 {
		t.Fatal("private test directory required")
	}
	logFile, err := os.OpenFile(filepath.Join(state, "events.jsonl"), os.O_CREATE|os.O_EXCL|os.O_WRONLY, 0600)
	iosCheck(t, err)
	defer logFile.Close()
	events := iosEvents{file: logFile, reads: map[string]int{}}
	web := webEndpointBridge(t)
	f := newDeletionPG(t, 7)
	alice, _ := uiRegressionPeer(t, f)
	bob, _ := uiRegressionPeer(t, f)
	a := &iosPeer{alice.ID, "", iosPassword(), "WebAlice"}
	b := &iosPeer{bob.ID, "", iosPassword(), "WebBob"}
	main := &iosPeer{f.user.ID, "", iosPassword(), "Phone"}
	auth := f.nodes["identity"]
	for _, p := range []*iosPeer{a, b, main} {
		deletionExec(t, f.ctx, auth, "UPDATE auth.users SET username=$2,display_name=$2,password_hash=$3 WHERE id=$1", p.id, p.name, hashPassword(p.pass))
		deletionExec(t, f.ctx, auth, "UPDATE directory.profiles SET display_name=$2 WHERE user_id=$1", p.id, p.name)
	}
	// Keep a dynamic service secret and isolated, authenticated NATS. No runtime uses a real deployment.
	workerCtx, cancel := context.WithCancel(f.ctx)
	defer cancel()
	secret := make([]byte, 32)
	_, err = rand.Read(secret)
	iosCheck(t, err)
	urls := map[string]string{}
	for name, n := range f.nodes {
		n.Config.DeploymentMode = "debug"
		n.Config.Key = secret
		n.Config.PublicURL = "https://" + addr
		n.Config.Name = "JobsIM E2EE"
		n.Config.NATSURL = os.Getenv("IOS_NATS")
		n.Config.NATSTokenFile = os.Getenv("IOS_TOKEN")
		if name == "sync" {
			n.syncLive = newSyncLiveHub()
		}
		n.StartSyncWorkers(workerCtx)
		svc := httptest.NewServer(n.Handler())
		t.Cleanup(svc.Close)
		urls[name] = svc.URL
	}
	for deadline := time.Now().Add(10 * time.Second); ; time.Sleep(100 * time.Millisecond) {
		ok := true
		for role, node := range f.nodes {
			if (syncOwnerSchema(role) != "" || role == "sync") && !node.syncTransportConnected.Load() {
				ok = false
			}
		}
		if ok {
			break
		}
		if time.Now().After(deadline) {
			t.Fatal("isolated NATS not ready")
		}
	}
	cfg := auth.Config
	cfg.RoleURLs = urls
	gateway := (&App{Role: "gateway", Config: cfg, Client: auth.Client}).Handler()
	listener, err := net.Listen("tcp", addr)
	iosCheck(t, err)
	defer listener.Close()
	crt, key := os.Getenv("IOS_CRT"), os.Getenv("IOS_KEY")
	pair, err := tls.LoadX509KeyPair(crt, key)
	iosCheck(t, err)
	pool := x509.NewCertPool()
	for _, file := range []string{crt, os.Getenv("IOS_CA")} {
		if file == "" {
			continue
		}
		pem, err := os.ReadFile(file)
		iosCheck(t, err)
		if !pool.AppendCertsFromPEM(pem) {
			cert, err := x509.ParseCertificate(pem)
			iosCheck(t, err)
			pool.AddCert(cert)
		}
	}
	client := &http.Client{Timeout: 15 * time.Second, Transport: &http.Transport{TLSClientConfig: &tls.Config{RootCAs: pool, MinVersion: tls.VersionTLS12}}}
	defer client.CloseIdleConnections()
	handler := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		src, _, _ := net.SplitHostPort(r.RemoteAddr)
		remote := net.ParseIP(src)
		if remote == nil || (!remote.IsLoopback() && !remote.IsPrivate()) || !strings.HasPrefix(r.URL.Path, "/api/") || (!allowRegistration && r.URL.Path == "/api/auth/register") || strings.HasPrefix(r.URL.Path, "/api/admin/") {
			http.NotFound(w, r)
			return
		}
		if r.URL.Path == "/api/sync/live" {
			gateway.ServeHTTP(w, r)
			return
		}
		trace := &iosStatus{ResponseWriter: w, code: 200}
		start := time.Now()
		gateway.ServeHTTP(trace, r)
		events.record(r, trace, time.Since(start))
	})
	server := &http.Server{Handler: handler, ReadHeaderTimeout: 5 * time.Second, IdleTimeout: 90 * time.Second, TLSConfig: &tls.Config{Certificates: []tls.Certificate{pair}, MinVersion: tls.VersionTLS12}}
	defer server.Close()
	terminated := make(chan error, 1)
	go func() { terminated <- server.ServeTLS(listener, "", "") }()
	call := func(token, method, path string, body, dest any) {
		t.Helper()
		var data bytes.Buffer
		if body != nil {
			iosCheck(t, json.NewEncoder(&data).Encode(body))
		}
		req, err := http.NewRequestWithContext(f.ctx, method, "https://"+addr+"/api/"+path, &data)
		iosCheck(t, err)
		req.Header.Set("Content-Type", "application/json")
		req.Header.Set("User-Agent", "JobsIMTempWeb")
		req.Header.Set("X-JobsIM-Auth-Feedback", "fields-v1")
		if token != "" {
			req.Header.Set("Authorization", "Bearer "+token)
		}
		res, err := client.Do(req)
		if err != nil {
			t.Fatalf("HTTPS %s request failed during %s", method, filepath.Base(strings.Split(path, "?")[0]))
		}
		defer res.Body.Close()
		if res.StatusCode < 200 || res.StatusCode >= 300 {
			var v struct{ Error struct{ Code string } }
			_ = json.NewDecoder(res.Body).Decode(&v)
			t.Fatalf("HTTPS %s %s unexpected status=%d code=%s", method, strings.Split(path, "?")[0], res.StatusCode, v.Error.Code)
		}
		if dest == nil {
			_, _ = io.Copy(io.Discard, res.Body)
		} else {
			iosCheck(t, json.NewDecoder(res.Body).Decode(dest))
		}
	}
	var boot struct {
		DeploymentID, RestoreEpoch string
		Features                   map[string]bool
	}
	call("", "GET", "health", nil, nil)
	call("", "GET", "bootstrap", nil, &boot)
	if boot.DeploymentID != cfg.DeploymentID || boot.RestoreEpoch != "1" || !boot.Features["sync_jetstream"] {
		t.Fatal("bootstrap mismatch")
	}
	login := func(p *iosPeer) {
		var r authResult
		call("", "POST", "auth/login", map[string]string{"username": p.name, "password": p.pass, "requestId": newID(), "deviceName": "JobsIM iOS"}, &r)
		if r.Token == "" || r.RefreshToken == "" || r.User.ID != p.id || r.DeviceID == "" || r.FamilyID == "" {
			t.Fatal("login mismatch")
		}
		p.token = r.Token
	}
	register := func(p *iosPeer) {
		var q map[string]string
		web(t, "create", map[string]any{"user": p.id}, &q)
		var d publicDevice
		call(p.token, "POST", "e2ee/devices", q, &d)
		if d.Status != "active" || d.UserID != p.id {
			t.Fatal("incorrect initial key status")
		}
	}
	login(a)
	login(b)
	login(main)
	f.token = main.token
	register(a)
	register(b)
	uiRegressionFriend(t, f, alice, a.token)
	uiRegressionFriend(t, f, bob, b.token)
	direct := uiRegressionDirect(t, f, alice)["id"].(string)
	group := deletionBody(t, uiRegressionCall(f.nodes["conversation"], "POST", "/api/conversations", f.token, map[string]any{
		"kind": "group", "title": "WebGroup", "contactSelection": true, "requestId": newID(), "memberIds": []string{a.id, b.id},
	}), 200)["id"].(string)
	rooms := []iosRoom{{direct, "One", a, 2}, {group, "Group", b, 3}}
	var contacts struct{ Items []User }
	call(main.token, "GET", "contacts", nil, &contacts)
	if len(contacts.Items) != 2 {
		t.Fatal("missing contacts")
	}
	admission := func(p *iosPeer, cid string) string {
		var list struct{ Items []Conversation }
		call(p.token, "GET", "conversations", nil, &list)
		for _, c := range list.Items {
			if c.ID == cid && c.SendAdmission != "" {
				return c.SendAdmission
			}
		}
		t.Fatal("missing conversation or admission")
		return ""
	}
	for _, room := range rooms {
		_ = admission(main, room.id)
	}
	call(main.token, "GET", "me", nil, nil)
	call(main.token, "GET", "capabilities", nil, nil)
	// Check the actual production sync endpoint with a disposable authenticated session.
	store := newID()
	call(main.token, "PUT", "sync/device", map[string]string{"requestId": newID(), "storeGeneration": store, "schemaVersion": "2"}, nil)
	call(main.token, "GET", "sync/context?schemaVersion=2", nil, nil)
	var manifest struct {
		SnapshotID, BoundaryToken string
		PageManifest              []struct{ Digest string }
	}
	call(main.token, "POST", "sync/snapshots", map[string]any{"requestId": newID(), "storeGeneration": store, "schemaVersion": "2", "pageSize": 100}, &manifest)
	snapPath := "sync/snapshots/" + manifest.SnapshotID
	pages := []string{}
	for i, page := range manifest.PageManifest {
		call(main.token, "GET", fmt.Sprintf("%s/pages/%d", snapPath, i), nil, nil)
		pages = append(pages, page.Digest)
	}
	call(main.token, "POST", snapPath+"/validate", map[string]any{"pageDigests": pages}, nil)
	call(main.token, "GET", "sync/changes?cursor="+url.QueryEscape(manifest.BoundaryToken)+"&limit=500&schemaVersion=2", nil, nil)
	fmt.Printf("HTTPS health bootstrap native-login contacts(2) conversations(2) NATS sync-V2 snapshot(%d) validate changes OK\n", len(pages))
	ready, err := json.Marshal(map[string]string{"username": main.name, "password": main.pass, "userId": main.id, "deploymentId": cfg.DeploymentID, "directId": direct, "groupId": group, "peer": a.name, "group": "WebGroup", "url": cfg.PublicURL, "fileName": fileName})
	iosCheck(t, err)
	iosWrite(t, filepath.Join(state, "ready.json"), ready)
	defer os.Remove(filepath.Join(state, "ready.json"))
	if smoke {
		register(main)
	}
	verify := func(reader *iosPeer, row Message, expected string) iosContent {
		var stored string
		err := auth.DB.QueryRow(f.ctx, "SELECT text FROM message.messages WHERE id=$1", row.ID).Scan(&stored)
		if err != nil || stored != row.Text || !strings.HasPrefix(stored, "JIM1.") {
			t.Fatal("database ciphertext mismatch")
		}
		parts := strings.Split(stored, ".")
		var header struct{ Kid string }
		if len(parts) != 4 || json.Unmarshal(joseEncodingOrNil(parts[1]), &header) != nil || header.Kid == "" {
			t.Fatal("missing signer")
		}
		var signer publicDevice
		call(reader.token, "GET", "e2ee/keys/"+header.Kid, nil, &signer)
		var out iosContent
		web(t, "read", map[string]any{"user": reader.id, "message": row, "signer": signer}, &out)
		if out.File == nil && (out.Text == "" || (expected != "" && out.Text != expected)) {
			t.Fatal("unexpected decrypted content")
		}
		if out.File != nil {
			iosCheckAttachment(t, expectedFile, fileName, out)
		}
		return out
	}
	send := func(room iosRoom, p *iosPeer, text string, attachment ...[]byte) Message {
		path := "conversations/" + room.id
		var roster deviceRoster
		call(p.token, "GET", path+"/e2ee", nil, &roster)
		if len(roster.Items) != room.members || len(roster.Missing) != 0 {
			t.Fatal("incomplete roster")
		}
		mid := newID()
		var wire string
		req := map[string]any{"user": p.id, "roster": roster.Items, "text": text, "binding": map[string]string{"senderId": p.id, "conversationId": room.id, "clientMsgId": mid}}
		if len(attachment) > 0 {
			req["file"] = map[string]string{"name": fileName, "mime": "application/octet-stream", "data": joseEncoding.EncodeToString(attachment[0]), "caption": text}
		}
		web(t, "send", req, &wire)
		var sent Message
		call(p.token, "POST", path+"/messages", map[string]string{"clientMsgId": mid, "type": "text", "text": wire, "restoreEpoch": "1", "sendAdmission": admission(p, room.id)}, &sent)
		if sent.Text != wire || sent.ClientMsgID != mid || sent.SenderID != p.id || sent.ConversationID != room.id {
			t.Fatal("message response mismatch")
		}
		verify(p, sent, text)
		if smoke && p != main {
			verify(main, sent, text)
		}
		if room.members == 3 && p != a {
			verify(a, sent, text)
		}
		return sent
	}
	history := func(room iosRoom, reader *iosPeer) []Message {
		var rows struct{ Items []Message }
		call(reader.token, "GET", "conversations/"+room.id+"/messages", nil, &rows)
		return rows.Items
	}
	greetings := map[string]string{}
	echoed := map[string]bool{}
	fileOK := false
	initialized := false
	seen := map[string]bool{}
	receipts := map[string]int{}
	deadline := time.Now().Add(30 * time.Minute)
	renew := time.Now().Add(12 * time.Minute)
	fmt.Println("READY waiting for device registration")
	for time.Now().Before(deadline) {
		select {
		case err := <-terminated:
			t.Fatalf("listener: %v", err)
		default:
		}
		if _, err := os.Stat(filepath.Join(state, "stop")); err == nil {
			break
		}
		if time.Now().After(renew) {
			login(a)
			login(b)
			renew = time.Now().Add(12 * time.Minute)
		}
		if !initialized {
			var registered bool
			iosCheck(t, auth.DB.QueryRow(f.ctx, "SELECT EXISTS(SELECT 1 FROM message.e2ee_devices WHERE user_id=$1 AND status='active')", main.id).Scan(&registered))
			if registered {
				fmt.Println("Device registered, sending encrypted greetings")
				for _, room := range rooms {
					sent := send(room, room.peer, "Ready"+room.name)
					greetings[room.name] = sent.ID
					fmt.Printf("Web -> %s initial ciphertext and signature OK\n", room.name)
					if smoke {
						path := "conversations/" + room.id
						var view selfReadView
						call(main.token, "GET", path+"/read", nil, &view)
						patch := selfReadPatch{RequestID: newID(), RevisionEpoch: view.RevisionEpoch, MembershipGeneration: view.MembershipGeneration, ObservedMessageIDs: []string{sent.ID}}
						var op, replay selfReadOperation
						call(main.token, "PUT", path+"/read", patch, &op)
						call(main.token, "POST", path+"/read-results", patch, &replay)
						if op.OperationID == "" || op.OperationID != replay.OperationID {
							t.Fatal("read update result mismatch")
						}
						send(room, main, "Hello"+room.name)
						if room.members == 2 && len(expectedFile) > 0 {
							send(room, main, "", expectedFile)
						}
					}
				}
				initialized = true
			}
		}
		if initialized {
			for _, room := range rooms {
				var count int
				iosCheck(t, auth.DB.QueryRow(f.ctx, "SELECT count(*) FROM message.messages WHERE conversation_id=$1 AND sender_id=$2", room.id, main.id).Scan(&count))
				if count <= receipts[room.name] {
					continue
				}
				for _, row := range history(room, room.peer) {
					if row.SenderID != main.id || seen[row.ID] {
						continue
					}
					out := verify(room.peer, row, "")
					if room.members == 3 {
						verify(a, row, out.Text)
					}
					if out.File != nil {
						sent := send(room, room.peer, "FileOK")
						fmt.Printf("File name and SHA-256 match; %d bytes; encrypted confirmation sent\n", len(expectedFile))
						iosWrite(t, filepath.Join(state, "fileOK"), []byte(sent.ID))
						fileOK = true
					} else {
						if out.Text != "Hello"+room.name {
							t.Fatal("unexpected message for test conversation")
						}
						echo := send(room, room.peer, "Echo"+out.Text)
						iosWrite(t, filepath.Join(state, "echo"+room.name), []byte(echo.ID))
						echoed[room.name] = true
					}
					fmt.Printf("%s history and PostgreSQL ciphertext match, WebCrypto signature and decryption OK, readers=%d\n", room.name, room.members-1)
					seen[row.ID] = true
					receipts[room.name]++
				}
			}
			if smoke && len(echoed) == 2 && (len(expectedFile) == 0 || fileOK) {
				break
			}
		}
		time.Sleep(250 * time.Millisecond)
	}
	events.check(t, !testOnly)
	if testOnly {
		return
	}
	for _, room := range rooms {
		if !echoed[room.name] {
			t.Errorf("missing verified %s echo", room.name)
			continue
		}
		var observed bool
		iosCheck(t, auth.DB.QueryRow(f.ctx, "SELECT EXISTS(SELECT 1 FROM sync.read_operations o JOIN sync.read_cursors c USING(scope_id,user_id,conversation_id) WHERE o.user_id=$1 AND o.conversation_id=$2 AND (o.result->'observedMessageIds') ? $3 AND c.read_seq>0)", main.id, room.id, greetings[room.name]).Scan(&observed))
		fmt.Printf("%s read observation persisted=%t\n", room.name, observed)
		if !observed {
			t.Errorf("no persisted phone read observation for %s", room.name)
		}
	}
	if len(expectedFile) > 0 && !fileOK {
		t.Error("expected validated attachment was not received")
	}
}
func joseEncodingOrNil(raw string) []byte { v, _ := joseEncoding.DecodeString(raw); return v }
