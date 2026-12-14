// Created by Jobs on 2026年12月8日，星期二.

package jobsim

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/http/cookiejar"
	"net/http/httptest"
	"net/url"
	"os"
	"strings"
	"testing"
)

func TestWebsiteContactHTTPSOrigin(t *testing.T) {
	a := &App{Config: Config{Key: bytes.Repeat([]byte{0x31}, 32)}}
	request := httptest.NewRequest(http.MethodPost, "https://website.example/api/website-contact", nil)
	request.Header.Set("X-JobsIM-Website", "contact")
	request.Header.Set("Origin", "https://another.example")
	if err := a.attestWebsiteContact(request); err == nil {
		t.Fatal("cross-origin request was accepted")
	}
	request.Header.Set("Origin", "https://website.example")
	request.Header.Set(websiteContactClient, "untrusted")
	if err := a.attestWebsiteContact(request); err != nil || request.Header.Get(websiteContactClient) == "untrusted" {
		t.Fatal("same-origin request failed or retained an untrusted peer identity")
	}
	request.TLS = nil
	if err := a.attestWebsiteContact(request); err == nil {
		t.Fatal("unencrypted consultation request was accepted")
	}
	another := &App{Config: Config{Key: a.Config.Key, DeploymentID: "other deployment"}}
	if a.websiteContactCookieName() == another.websiteContactCookieName() {
		t.Fatal("website consultation cookies conflict between instances on the same host")
	}
}

func TestWebsiteContactPostgresRoundTrip(t *testing.T) {
	dsn := os.Getenv("JOBS_IM_TEST_WEBSITE_CONTACT_DATABASE_URL")
	if dsn == "" {
		t.Skip("Requires a new disposable PostgreSQL database via JOBS_IM_TEST_WEBSITE_CONTACT_DATABASE_URL")
	}
	dbAddress, err := url.Parse(dsn)
	if err != nil || !websiteContactTestDatabase(dbAddress) {
		t.Fatal("website contact test requires a dedicated loopback jobsim_contact_test_* database")
	}

	identity := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		var input map[string]string
		if r.URL.Path != "/internal/authorize" || json.NewDecoder(r.Body).Decode(&input) != nil {
			w.WriteHeader(http.StatusNotFound)
			return
		}
		switch input["token"] {
		case "administrator-test":
			if input["method"] == http.MethodPost && input["csrf"] != "test-verified" {
				writeError(w, r, fail(403, "CSRF_REQUIRED", "test browser CSRF missing"))
				return
			}
			respond(w, 200, User{ID: "00000000-0000-4000-8000-000000000001", Admin: true})
		case "basic-user-test":
			respond(w, 200, User{ID: "00000000-0000-4000-8000-000000000002"})
		default:
			writeError(w, r, fail(401, "UNAUTHORIZED", "sign in"))
		}
	}))
	defer identity.Close()
	ctx := context.Background()
	config, err := PrepareConfig(Config{StateDir: t.TempDir(), DatabaseURL: dsn, RoleURLs: map[string]string{"identity": identity.URL}})
	if err != nil {
		t.Fatal(err)
	}
	control, err := NewApp(ctx, config, "control")
	if err != nil {
		t.Fatal(err)
	}
	defer control.Close()
	controlServer := httptest.NewServer(control.Handler())
	defer controlServer.Close()
	untrusted, err := controlServer.Client().Get(controlServer.URL + websiteContactPath + "/history")
	if err != nil {
		t.Fatal(err)
	}
	untrusted.Body.Close()
	if untrusted.StatusCode != http.StatusForbidden {
		t.Fatal("Control accepted a consultation outside the verified HTTPS gateway")
	}
	config.RoleURLs["control"] = controlServer.URL
	gateway, err := NewApp(ctx, config, "gateway")
	if err != nil {
		t.Fatal(err)
	}
	defer gateway.Close()
	publicHandler := gateway.Handler()
	public := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if peer := r.Header.Get("X-Test-Peer"); peer != "" {
			r.RemoteAddr = peer
			r.Header.Del("X-Test-Peer")
		}
		publicHandler.ServeHTTP(w, r)
	}))
	defer public.Close()

	newBrowser := func() *http.Client {
		client := *public.Client()
		client.Jar, err = cookiejar.New(nil)
		if err != nil {
			t.Fatal(err)
		}
		return &client
	}
	visitorA, visitorB := newBrowser(), newBrowser()
	staff := newBrowser()
	adminCookie, err := url.Parse(public.URL)
	if err != nil {
		t.Fatal(err)
	}
	staff.Jar.SetCookies(adminCookie, []*http.Cookie{{Name: "__Host-jobsim_session", Value: "administrator-test", Path: "/", Secure: true}})
	basicUser := newBrowser()
	basicUser.Jar.SetCookies(adminCookie, []*http.Cookie{{Name: "__Host-jobsim_session", Value: "basic-user-test", Path: "/", Secure: true}})
	do := func(client *http.Client, request *http.Request, expected int) []byte {
		t.Helper()
		response, err := client.Do(request)
		if err != nil {
			t.Fatal(err)
		}
		defer response.Body.Close()
		data, err := io.ReadAll(response.Body)
		if err != nil || response.StatusCode != expected {
			t.Fatalf("%s %s: got %d, want %d, response %s (%v)", request.Method, request.URL.Path, response.StatusCode, expected, data, err)
		}
		return data
	}
	callFrom := func(client *http.Client, method, path string, body any, expected int, peer string) []byte {
		t.Helper()
		var payload io.Reader
		if body != nil {
			encoded, err := json.Marshal(body)
			if err != nil {
				t.Fatal(err)
			}
			payload = bytes.NewReader(encoded)
		}
		request, err := http.NewRequest(method, public.URL+path, payload)
		if err != nil {
			t.Fatal(err)
		}
		request.Header.Set("X-JobsIM-Website", "contact")
		request.Header.Set("X-CSRF-Token", "test-verified")
		if peer != "" {
			request.Header.Set("X-Test-Peer", peer)
		}
		if method != http.MethodGet {
			request.Header.Set("Origin", public.URL)
		}
		if body != nil {
			request.Header.Set("Content-Type", "application/json")
		}
		return do(client, request, expected)
	}
	call := func(client *http.Client, method, path string, body any, expected int) []byte {
		t.Helper()
		return callFrom(client, method, path, body, expected, "")
	}
	idFrom := func(data []byte) string {
		t.Helper()
		var result struct{ ID string }
		if err := json.Unmarshal(data, &result); err != nil || !validObjectID(result.ID) {
			t.Fatalf("invalid operation response: %s", data)
		}
		return result.ID
	}

	call(visitorB, "GET", websiteContactPath+"/history", nil, 404)
	// Establish the two cookies elsewhere, then upload through the same loopback peer.
	threadA := idFrom(callFrom(visitorA, "POST", websiteContactPath, struct{}{}, 201, "198.51.100.1:44321"))
	if idFrom(call(visitorA, "POST", websiteContactPath, struct{}{}, 200)) != threadA {
		t.Fatal("new session replaced a valid cookie")
	}
	threadB := idFrom(callFrom(visitorB, "POST", websiteContactPath, struct{}{}, 201, "203.0.113.1:44321"))
	if threadA == threadB {
		t.Fatal("distinct browsers shared a consultation")
	}
	call(basicUser, "GET", websiteAdminContactPath, nil, 403)
	call(visitorA, "GET", websiteAdminContactPath, nil, 401)
	call(staff, "GET", websiteAdminContactPath+"/"+threadB+"/history", nil, 404)

	fixture := websiteContactInput{ClientID: newID(), Text: "Synthetic website visitor message"}
	messageID := idFrom(call(visitorA, "POST", websiteContactPath+"/messages", fixture, 201))
	if idFrom(call(visitorA, "POST", websiteContactPath+"/messages", fixture, 200)) != messageID {
		t.Fatal("retry allocated another message")
	}
	conflicting := fixture
	conflicting.Text = "Changed message"
	call(visitorA, "POST", websiteContactPath+"/messages", conflicting, 409)
	inbox := call(staff, "GET", websiteAdminContactPath, nil, 200)
	if !bytes.Contains(inbox, []byte(threadA)) || bytes.Contains(inbox, []byte(threadB)) || !bytes.Contains(inbox, []byte(`"waiting":true`)) {
		t.Fatalf("administrator inbox has unexpected threads: %s", inbox)
	}
	if history := call(staff, "GET", websiteAdminContactPath+"/"+threadA+"/history", nil, 200); !bytes.Contains(history, []byte(fixture.Text)) || bytes.Contains(history, []byte(fixture.ClientID)) {
		t.Fatalf("administrator received an incorrect visitor message projection: %s", history)
	}
	reply := websiteContactInput{ClientID: newID(), Text: "Synthetic reply from website support"}
	call(basicUser, "POST", websiteAdminContactPath+"/"+threadA+"/reply", reply, 403)
	call(staff, "POST", websiteAdminContactPath+"/"+threadA+"/reply", reply, 201)
	var visitorHistory struct{ Items []websiteContactMessage }
	if err := json.Unmarshal(call(visitorA, "GET", websiteContactPath+"/history", nil, 200), &visitorHistory); err != nil {
		t.Fatal(err)
	}
	if len(visitorHistory.Items) != 2 || visitorHistory.Items[0].ID != messageID ||
		visitorHistory.Items[0].ClientID != fixture.ClientID || visitorHistory.Items[1].Text != reply.Text ||
		visitorHistory.Items[1].ClientID != "" {
		t.Fatalf("visitor history did not isolate the original client ID: %+v", visitorHistory.Items)
	}
	if history := call(visitorB, "GET", websiteContactPath+"/history?notAuthorized="+threadA, nil, 200); !bytes.Equal(bytes.TrimSpace(history), []byte(`{"items":[]}`)) {
		t.Fatalf("visitor received someone else's consultation: %s", history)
	}

	putChunk := func(client *http.Client, path, name string, index, size int, data []byte, expected int) []byte {
		t.Helper()
		query := url.Values{"name": {name}, "size": {fmt.Sprint(size)}}
		request, err := http.NewRequest(http.MethodPut, fmt.Sprintf("%s%s/chunks/%d?%s", public.URL, path, index, query.Encode()), bytes.NewReader(data))
		if err != nil {
			t.Fatal(err)
		}
		request.Header.Set("Origin", public.URL)
		request.Header.Set("X-JobsIM-Website", "contact")
		request.Header.Set("X-CSRF-Token", "test-verified")
		request.Header.Set("Content-Type", "application/octet-stream")
		return do(client, request, expected)
	}
	assertProgress := func(data []byte, id string, uploaded int) {
		t.Helper()
		var result struct {
			ID            string `json:"id"`
			UploadedBytes int    `json:"uploadedBytes"`
		}
		if err := json.Unmarshal(data, &result); err != nil || result.ID != id || result.UploadedBytes != uploaded {
			t.Fatalf("invalid upload progress: %s (%v)", data, err)
		}
	}
	guestDownload := func(client *http.Client, path string, expected int) []byte {
		t.Helper()
		request, err := http.NewRequest(http.MethodGet, public.URL+path, nil)
		if err != nil {
			t.Fatal(err)
		}
		request.Header.Set("Sec-Fetch-Site", "same-origin")
		return do(client, request, expected)
	}
	guestFiles := websiteContactPath + "/attachments/"
	adminFiles := websiteAdminContactPath + "/" + threadA + "/attachments/"
	fileID, filename := newID(), "咨询附件.bin"
	firstChunk := bytes.Repeat([]byte{'a'}, 1<<20)
	lastChunk := []byte("synthetic second chunk")
	fileSize := len(firstChunk) + len(lastChunk)
	filePath := guestFiles + fileID
	putChunk(visitorA, filePath, filename, 1, fileSize, lastChunk, 409)
	assertProgress(putChunk(visitorA, filePath, filename, 0, fileSize, firstChunk, 200), fileID, len(firstChunk))
	assertProgress(putChunk(visitorA, filePath, filename, 0, fileSize, firstChunk, 200), fileID, len(firstChunk))
	otherChunk := bytes.Repeat([]byte{'b'}, len(firstChunk))
	putChunk(visitorA, filePath, filename, 0, fileSize, otherChunk, 409)
	assertProgress(putChunk(visitorA, filePath, filename, 1, fileSize, lastChunk, 200), fileID, fileSize)
	guestDownload(visitorA, filePath, 404)
	fileMessage := websiteContactInput{ClientID: newID(), Attachments: []string{fileID, fileID}}
	call(visitorA, "POST", websiteContactPath+"/messages", fileMessage, 400)
	fileMessage.Attachments = []string{fileID}
	call(visitorB, "POST", websiteContactPath+"/messages", fileMessage, 409)
	guestFileMessage := idFrom(call(visitorA, "POST", websiteContactPath+"/messages", fileMessage, 201))
	if idFrom(call(visitorA, "POST", websiteContactPath+"/messages", fileMessage, 200)) != guestFileMessage {
		t.Fatal("attachment message retry allocated a second message")
	}
	fileData := append(bytes.Clone(firstChunk), lastChunk...)
	if download := guestDownload(visitorA, filePath, 200); !bytes.Equal(download, fileData) {
		t.Fatal("guest download did not preserve both chunks")
	}
	guestDownload(visitorB, filePath, 404)
	call(basicUser, "GET", adminFiles+fileID, nil, 403)
	if download := call(staff, "GET", adminFiles+fileID, nil, 200); !bytes.Equal(download, fileData) {
		t.Fatal("administrator download did not preserve both chunks")
	}
	if history := call(staff, "GET", websiteAdminContactPath+"/"+threadA+"/history", nil, 200); !bytes.Contains(history, []byte(filename)) {
		t.Fatalf("administrator history omitted attachment metadata: %s", history)
	}

	const peerLimit = 1_000_000_000
	reservationPath := guestFiles + newID()
	reserved := peerLimit - fileSize - 1
	putChunk(visitorA, reservationPath, "reservation.bin", 0, reserved, firstChunk, 200)
	putChunk(visitorB, guestFiles+newID(), "last-byte.bin", 0, 1, []byte{1}, 200)
	quotaPath := guestFiles + newID()
	if response := putChunk(visitorB, quotaPath, "over-quota.bin", 0, 1, []byte{2}, 413); !bytes.Contains(response, []byte("WEBSITE_CONTACT_ATTACHMENT_QUOTA")) {
		t.Fatalf("same-IP quota did not include both consultations: %s", response)
	}
	call(visitorA, "DELETE", reservationPath, nil, 200)
	putChunk(visitorB, quotaPath, "over-quota.bin", 0, 1, []byte{2}, 200)

	responseID := newID()
	responseFile := []byte("synthetic administrator file")
	putChunk(staff, adminFiles+responseID, "answer.bin", 0, len(responseFile), responseFile, 200)
	fileReply := websiteContactInput{ClientID: newID(), Attachments: []string{responseID}}
	call(staff, "POST", websiteAdminContactPath+"/"+threadA+"/reply", fileReply, 201)
	if download := guestDownload(visitorA, guestFiles+responseID, 200); !bytes.Equal(download, responseFile) {
		t.Fatal("visitor could not download the administrator attachment")
	}
	nineFiles := websiteContactInput{ClientID: newID(), Text: "Synthetic text with files"}
	for i := range 9 {
		id := newID()
		putChunk(visitorA, guestFiles+id, fmt.Sprintf("file-%d.bin", i), 0, 1, []byte{byte(i)}, 200)
		nineFiles.Attachments = append(nineFiles.Attachments, id)
	}
	tooMany := nineFiles
	tooMany.Attachments = append(append([]string(nil), nineFiles.Attachments...), newID())
	call(visitorA, "POST", websiteContactPath+"/messages", tooMany, 400)
	call(visitorA, "POST", websiteContactPath+"/messages", nineFiles, 201)

	var ciphertext []byte
	if err := control.DB.QueryRow(ctx, `SELECT body FROM control.website_contact_messages WHERE id=$1`, messageID).Scan(&ciphertext); err != nil || bytes.Contains(ciphertext, []byte(fixture.Text)) {
		t.Fatal("website consultation storage is not encrypted")
	}
	if err := control.DB.QueryRow(ctx, `SELECT data FROM control.website_contact_attachment_chunks WHERE attachment_id=$1 AND chunk_index=1`, fileID).Scan(&ciphertext); err != nil || bytes.Contains(ciphertext, lastChunk) {
		t.Fatal("website consultation attachment storage is not encrypted")
	}
	var correctExpiry bool
	if err := control.DB.QueryRow(ctx, `SELECT expires_at=updated_at+interval '168 hours' FROM control.website_contact_threads WHERE id=$1`, threadA).Scan(&correctExpiry); err != nil || !correctExpiry {
		t.Fatal("message did not renew the consultation for exactly 168 hours")
	}
	if _, err := control.DB.Exec(ctx, `UPDATE control.website_contact_threads SET expires_at=updated_at+interval '24 hours' WHERE id=$1`, threadA); err != nil {
		t.Fatal(err)
	}
	call(visitorA, "GET", websiteContactPath+"/history", nil, 200)
	putChunk(visitorA, guestFiles+newID(), "unsent.bin", 0, 1, []byte{1}, 200)
	if err := control.DB.QueryRow(ctx, `SELECT expires_at=updated_at+interval '24 hours' FROM control.website_contact_threads WHERE id=$1`, threadA).Scan(&correctExpiry); err != nil || !correctExpiry {
		t.Fatal("history or staging extended the consultation retention")
	}
	if _, err := control.DB.Exec(ctx, `UPDATE control.website_contact_threads SET expires_at=now() WHERE id=$1`, threadA); err != nil {
		t.Fatal(err)
	}
	guestDownload(visitorA, filePath, 404)
	call(staff, "GET", adminFiles+fileID, nil, 404)
	call(visitorA, "GET", websiteContactPath+"/history", nil, 404)
	remainingPath := guestFiles + newID()
	putChunk(visitorB, remainingPath, "remaining.bin", 0, peerLimit-2, firstChunk, 413)
	if err := control.cleanupWebsiteContact(ctx, 1, 1); err != nil {
		t.Fatal(err)
	}
	putChunk(visitorB, remainingPath, "remaining.bin", 0, peerLimit-2, firstChunk, 200)
	call(visitorB, "POST", websiteContactPath+"/messages", websiteContactInput{ClientID: newID(), Text: "Synthetic message before restore"}, 201)
	if _, err := control.DB.Exec(ctx, `UPDATE control.instance SET restore_epoch=restore_epoch+1 WHERE singleton`); err != nil {
		t.Fatal(err)
	}
	call(visitorB, "GET", websiteContactPath+"/history", nil, 404)
	call(staff, "GET", websiteAdminContactPath+"/"+threadB+"/history", nil, 404)
}

func websiteContactTestDatabase(address *url.URL) bool {
	return (address.Hostname() == "127.0.0.1" || address.Hostname() == "::1") &&
		strings.HasPrefix(address.Path, "/jobsim_contact_test_")
}
