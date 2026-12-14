package jobsim

import (
	"bytes"
	"encoding/json"
	"image"
	"image/png"
	"mime/multipart"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func uiRegressionCall(a *App, method, path, token string, body any) *httptest.ResponseRecorder {
	raw, _ := json.Marshal(body)
	if body == nil {
		raw = nil
	}
	r := httptest.NewRequest(method, path, bytes.NewReader(raw))
	r.Header.Set("Content-Type", "application/json")
	r.Header.Set("Authorization", "Bearer "+token)
	w := httptest.NewRecorder()
	a.Handler().ServeHTTP(w, r)
	return w
}

func uiRegressionPeer(t *testing.T, f *deletionPGFixture) (User, string) {
	t.Helper()
	a := f.nodes["identity"]
	u := User{ID: newID(), Username: "ui_" + strings.ReplaceAll(newID(), "-", "")[:20], DisplayName: "UI isolated peer"}
	deletionExec(t, f.ctx, a, `INSERT INTO auth.users(id,username,display_name,password_hash) VALUES($1,$2,$3,'fixture-not-a-login-hash')`, u.ID, u.Username, u.DisplayName)
	deletionExec(t, f.ctx, a, `INSERT INTO directory.profiles(user_id,display_name) VALUES($1,$2),($3,$4) ON CONFLICT DO NOTHING`, u.ID, u.DisplayName, f.user.ID, f.user.DisplayName)
	tx, err := a.DB.Begin(f.ctx)
	if err != nil {
		t.Fatal(err)
	}
	d, err := a.issueSession(f.ctx, tx, u, "ui-isolated-native", 1, 1, 1, false)
	if err != nil {
		tx.Rollback(f.ctx)
		t.Fatal("fixture family unavailable")
	}
	if err = tx.Commit(f.ctx); err != nil {
		t.Fatal(err)
	}
	u.DeviceID, u.RestoreEpoch = d.Result.DeviceID, d.Result.RestoreEpoch
	return u, d.Result.Token
}

func uiRegressionFriend(t *testing.T, f *deletionPGFixture, peer User, token string) string {
	t.Helper()
	q := map[string]string{"userId": peer.ID, "requestId": newID()}
	v := deletionBody(t, uiRegressionCall(f.nodes["directory"], "POST", "/api/contacts/requests", f.token, q), 200)
	id := v["id"].(string)
	deletionBody(t, uiRegressionCall(f.nodes["directory"], "POST", "/api/contacts/requests/"+id+"/accept", token, map[string]any{}), 200)
	return id
}

func uiRegressionDirect(t *testing.T, f *deletionPGFixture, peer User) map[string]any {
	t.Helper()
	return deletionBody(t, uiRegressionCall(f.nodes["conversation"], "POST", "/api/conversations", f.token, map[string]any{"kind": "direct", "memberIds": []string{peer.ID}}), 200)
}

func uiRegressionConversation(t *testing.T, f *deletionPGFixture, user, token, id string) Conversation {
	t.Helper()
	v, err := f.nodes["conversation"].conversationByID(httptest.NewRequest("GET", "/api/conversations", nil), id, user)
	if err != nil {
		t.Fatal("current conversation unavailable")
	}
	return v
}

func uiRegressionSend(t *testing.T, f *deletionPGFixture, user, token, id, text string) map[string]any {
	t.Helper()
	c := uiRegressionConversation(t, f, user, token, id)
	q := sendPayload{ClientMsgID: newID(), Type: "text", Text: text, RestoreEpoch: "1", SendAdmission: c.SendAdmission}
	return deletionBody(t, uiRegressionCall(f.nodes["message"], "POST", "/api/conversations/"+id+"/messages", token, q), 200)
}

func TestUIReportSelectionAndUploadPurpose(t *testing.T) {
	id := newID()
	report := reportCreateRequest{TargetType: "user", TargetID: id, Reason: "original reason", RequestID: newID()}
	legacyReport, _ := json.Marshal(struct {
		TargetType string `json:"targetType"`
		TargetID   string `json:"targetId"`
		Reason     string `json:"reason"`
		RequestID  string `json:"requestId"`
	}{report.TargetType, report.TargetID, report.Reason, report.RequestID})
	currentReport, _ := json.Marshal(report)
	if !bytes.Equal(legacyReport, currentReport) {
		t.Fatal("existing four-field report digest changed")
	}
	if !validReportSelection([]string{id}, reportFileLimit) || validReportSelection([]string{id, id}, reportFileLimit) || validReportSelection([]string{"foreign"}, reportFileLimit) {
		t.Fatal("selection identity bounds failed")
	}
	q := mediaUploadRequest{RequestID: newID(), UserID: newID(), DeviceID: newID(), FamilyID: newID(), Epoch: "1", Name: "image.png", Size: "1", Digest: strings.Repeat("a", 64)}
	p := mediaUploadPrincipal{Security: "1", SourceGeneration: "1"}
	a := &App{Config: Config{Key: bytes.Repeat([]byte{5}, 32), DeploymentID: newID()}}
	legacy, _ := json.Marshal(struct {
		Request  mediaUploadRequest
		Security string
		Source   string
	}{q, p.Security, p.SourceGeneration})
	chat := a.mediaUploadBinding(q, p)
	if !bytes.Equal(chat, keyedDigest(a.Config.Key, "stable-media-upload:"+a.Config.DeploymentID, legacy)) {
		t.Fatal("existing chat upload digest changed")
	}
	q.purpose = "report_evidence"
	if bytes.Equal(chat, a.mediaUploadBinding(q, p)) {
		t.Fatal("report upload borrowed chat responsibility")
	}
	if mediaUploadPublic(mediaUploadRecord{Purpose: "report_evidence", ObjectID: id, State: "committed"}).URL != "/api/reports/evidence/"+id {
		t.Fatal("report upload escaped its dedicated route")
	}
	for _, path := range []string{"/api/reports/evidence", "/api/reports/evidence/" + id, "/api/admin/reports/" + id + "/messages/" + newID() + "/attachment"} {
		if !reportMediaPath(path) {
			t.Fatal("report media routing missing")
		}
	}
	if reportMediaPath("/api/admin/reports/" + id) {
		t.Fatal("metadata detail routed to media")
	}
}

func TestUIOptionalRetractionSnapshot(t *testing.T) {
	for _, body := range []string{"", "{}", `{"requestId":"original-request","expectedVersion":"9007199254740993"}`} {
		if _, err := decodeRetractionRequest(httptest.NewRequest("DELETE", "/api/messages/id", strings.NewReader(body))); err != nil {
			t.Fatal("valid optional snapshot rejected")
		}
	}
	for _, body := range []string{`{"expectedVersion":"1"}`, `{"requestId":"original-request","expectedVersion":"01"}`, `{"requestId":"original-request","expectedVersion":"0"}`, `{"requestId":"original-request","expectedVersion":1}`, `{"unknown":true}`, `{} {}`} {
		if _, err := decodeRetractionRequest(httptest.NewRequest("DELETE", "/api/messages/id", strings.NewReader(body))); err == nil {
			t.Fatal("malformed original snapshot accepted")
		}
	}
}

func TestUIContactDeletionNewRoundsAndPendingPG(t *testing.T) {
	f := newDeletionPG(t, 7)
	peer, token := uiRegressionPeer(t, f)
	accepted := uiRegressionFriend(t, f, peer, token)
	d := f.nodes["directory"]
	deletionBody(t, uiRegressionCall(d, "DELETE", "/api/contacts/"+peer.ID, f.token, nil), 200)
	if pcCount(t, f.ctx, d, `SELECT count(*) FROM directory.contacts WHERE state='friend'`) != 0 {
		t.Fatal("deletion left a one-sided friendship")
	}
	deletionBody(t, uiRegressionCall(d, "POST", "/api/contacts/requests/"+accepted+"/accept", token, map[string]any{}), 409)
	q := map[string]string{"userId": peer.ID, "requestId": newID()}
	first := deletionBody(t, uiRegressionCall(d, "POST", "/api/contacts/requests", f.token, q), 200)
	deletionBody(t, uiRegressionCall(d, "POST", "/api/contacts/requests", f.token, q), 200)
	deletionBody(t, uiRegressionCall(d, "POST", "/api/contacts/requests/"+first["id"].(string)+"/reject", token, map[string]any{}), 200)
	deletionBody(t, uiRegressionCall(d, "POST", "/api/contacts/requests", f.token, q), 409)
	uiRegressionFriend(t, f, peer, token)
	if pcCount(t, f.ctx, d, `SELECT count(*) FROM directory.contacts WHERE state='friend'`) != 2 {
		t.Fatal("new explicit round still required permanent reopening")
	}
}

func TestUIContactConcurrentRequestsKeepSeparateRecipientEntriesPG(t *testing.T) {
	f := newDeletionPG(t, 7)
	firstRecipient, firstToken := uiRegressionPeer(t, f)
	secondRecipient, secondToken := uiRegressionPeer(t, f)
	directory := f.nodes["directory"]
	send := func(token, recipient, request, text string) *httptest.ResponseRecorder {
		return uiRegressionCall(directory, "POST", "/api/contacts/requests", token, map[string]string{
			"userId": recipient, "requestId": request, "verificationText": text,
		})
	}
	pending := func(token, recipient string) map[string]string {
		t.Helper()
		body := deletionBody(t, uiRegressionCall(directory, "GET", "/api/contacts", token, nil), 200)
		rows, _ := body["requests"].([]any)
		result := make(map[string]string)
		for _, value := range rows {
			row, _ := value.(map[string]any)
			if stringValue(row, "recipientId") == recipient && stringValue(row, "state") == "pending" {
				result[stringValue(row, "id")] = stringValue(row, "verificationText")
			}
		}
		return result
	}
	requestIDs := []string{newID(), newID(), newID()}
	responses := make(chan *httptest.ResponseRecorder, 3)
	for _, requestID := range requestIDs {
		go func() { responses <- send(f.token, firstRecipient.ID, requestID, requestID) }()
	}
	ids := make(map[string]bool)
	for range requestIDs {
		body := deletionBody(t, <-responses, 200)
		if stringValue(body, "state") != "pending" {
			t.Fatal("distinct explicit request did not enter pending")
		}
		ids[stringValue(body, "id")] = true
	}
	if len(ids) != 3 || ids[""] {
		t.Fatal("concurrent new request IDs did not produce three distinct receipts")
	}
	second := deletionBody(t, send(f.token, secondRecipient.ID, newID(), "Second recipient"), 200)
	reciprocal := deletionBody(t, send(firstToken, f.user.ID, newID(), "Reciprocal request"), 200)
	deletionExec(t, f.ctx, directory, `INSERT INTO directory.contact_requests
		(id,request_id,requester_id,recipient_id,state,generation,created_at)
		SELECT gen_random_uuid(), 'history-' || i, $1, $2, 'rejected', 1, clock_timestamp() + interval '1 minute'
		FROM generate_series(1, 100) AS i`, firstRecipient.ID, secondRecipient.ID)
	inbox := pending(firstToken, firstRecipient.ID)
	otherInbox := pending(secondToken, secondRecipient.ID)
	if len(inbox) != 3 || len(otherInbox) != 1 || otherInbox[stringValue(second, "id")] != "Second recipient" {
		t.Fatal("a recipient lost pending requests behind history or saw a different inbox")
	}
	replay := deletionBody(t, send(f.token, firstRecipient.ID, requestIDs[0], requestIDs[0]), 200)
	firstID := stringValue(replay, "id")
	if !ids[firstID] || inbox[firstID] != requestIDs[0] {
		t.Fatal("retry changed the original receipt or the original payload")
	}
	var secondID, thirdID string
	for id, original := range inbox {
		switch original {
		case requestIDs[1]:
			secondID = id
		case requestIDs[2]:
			thirdID = id
		}
	}
	if secondID == "" || thirdID == "" {
		t.Fatal("distinct submissions lost their own verification text")
	}
	deletionBody(t, uiRegressionCall(directory, "POST", "/api/contacts/requests/"+firstID+"/reject", firstToken, nil), 200)
	deletionBody(t, uiRegressionCall(directory, "DELETE", "/api/contacts/requests/"+secondID, firstToken, nil), 200)
	inbox = pending(firstToken, firstRecipient.ID)
	if len(inbox) != 1 || inbox[thirdID] != requestIDs[2] ||
		pending(f.token, f.user.ID)[stringValue(reciprocal, "id")] != "Reciprocal request" {
		t.Fatal("rejecting/removing one incoming request retired other pending requests")
	}
	sibling := deletionBody(t, send(f.token, firstRecipient.ID, newID(), "Pending sibling"), 200)
	deletionBody(t, uiRegressionCall(directory, "POST", "/api/contacts/requests/"+thirdID+"/accept", firstToken, nil), 200)
	deletionBody(t, uiRegressionCall(directory, "POST", "/api/contacts/requests/"+stringValue(sibling, "id")+"/accept", firstToken, nil), 409)
	if len(pending(firstToken, firstRecipient.ID)) != 0 || len(pending(f.token, f.user.ID)) != 0 ||
		len(pending(secondToken, secondRecipient.ID)) != 1 ||
		pcCount(t, f.ctx, directory, `SELECT count(*) FROM directory.contacts WHERE state='friend'`) != 2 {
		t.Fatal("accept did not atomically settle the pair while preserving the second recipient")
	}
}

func TestUIContactListReturnsUniqueProfilesAfterMutualAddsPG(t *testing.T) {
	f := newDeletionPG(t, 7)
	directory := f.nodes["directory"]
	peers := map[string]User{}
	for _, nickname := range []string{"JobsGo", "JobsMe", "JobsOK"} {
		peer, token := uiRegressionPeer(t, f)
		peer.DisplayName = nickname
		deletionExec(t, f.ctx, directory, `UPDATE directory.profiles SET display_name=$1 WHERE user_id=$2`, nickname, peer.ID)
		peers[peer.ID] = peer
		uiRegressionFriend(t, f, peer, token)

		reverse := deletionBody(t, uiRegressionCall(directory, "GET", "/api/contacts", token, nil), 200)
		items := reverse["items"].([]any)
		if len(items) != 1 || items[0].(map[string]any)["id"] != f.user.ID || items[0].(map[string]any)["username"] != f.user.Username {
			t.Fatal("reciprocal contacts did not return the original account's profile")
		}
		deletionBody(t, uiRegressionCall(directory, "DELETE", "/api/contacts/"+peer.ID, f.token, nil), 200)
		request := deletionBody(t, uiRegressionCall(directory, "POST", "/api/contacts/requests", token, map[string]string{
			"userId": f.user.ID, "requestId": newID(),
		}), 200)
		deletionBody(t, uiRegressionCall(directory, "POST", "/api/contacts/requests/"+request["id"].(string)+"/accept", f.token, map[string]any{}), 200)
	}
	for range 2 {
		response := deletionBody(t, uiRegressionCall(directory, "GET", "/api/contacts", f.token, nil), 200)
		items := response["items"].([]any)
		if len(items) != len(peers) {
			t.Fatalf("expected %d friends, got %d", len(peers), len(items))
		}
		seen := map[string]bool{}
		for _, item := range items {
			profile := item.(map[string]any)
			id := profile["id"].(string)
			peer, found := peers[id]
			if !found || seen[id] || profile["username"] != peer.Username || profile["displayName"] != peer.DisplayName {
				t.Fatal("contact list included a duplicate, blank or unrelated profile")
			}
			seen[id] = true
		}
	}
}

func TestUIBlockKeepsFriendGroupAndRejectsOldDirectGrantPG(t *testing.T) {
	f := newDeletionPG(t, 7)
	peer, token := uiRegressionPeer(t, f)
	uiRegressionFriend(t, f, peer, token)
	c := uiRegressionDirect(t, f, peer)
	id := c["id"].(string)
	old := c["sendAdmission"].(string)
	m := uiRegressionSend(t, f, f.user.ID, f.token, id, "legal committed history")
	group := deletionBody(t, uiRegressionCall(f.nodes["conversation"], "POST", "/api/conversations", f.token, map[string]any{"kind": "group", "title": "isolated shared group", "memberIds": []string{peer.ID}, "requestId": newID()}), 200)
	d := f.nodes["directory"]
	deletionBody(t, uiRegressionCall(d, "PUT", "/api/blocks/"+peer.ID, f.token, map[string]any{}), 200)
	if pcCount(t, f.ctx, d, `SELECT count(*) FROM directory.contacts WHERE state='friend'`) != 2 {
		t.Fatal("block deleted friendship")
	}
	blocked := uiRegressionDirect(t, f, peer)
	if blocked["id"] != id || blocked["sendAdmission"] != "" {
		t.Fatal("blocked friend could not open settings or received send admission")
	}
	if pcCount(t, f.ctx, d, `SELECT count(*) FROM conversation.members WHERE conversation_id=$1 AND state='active'`, group["id"]) != 2 {
		t.Fatal("block removed shared group qualification")
	}
	uiRegressionSend(t, f, peer.ID, token, group["id"].(string), "shared group remains independent")
	private := deletionBody(t, mediaUploadPGCall(t, f.nodes["media"], f.token, nil, "owned.txt", []byte("owned pending attachment")), 200)
	attachment := sendPayload{ClientMsgID: newID(), Type: "file", AttachmentID: private["id"].(string), RestoreEpoch: "1", SendAdmission: old}
	deletionBody(t, uiRegressionCall(f.nodes["message"], "POST", "/api/conversations/"+id+"/messages", f.token, attachment), 409)
	if pcCount(t, f.ctx, d, `SELECT count(*) FROM media.objects WHERE id=$1 AND message_id IS NULL`, private["id"]) != 1 {
		t.Fatal("blocked direct bound a new attachment before admission")
	}
	for _, actor := range []struct{ user, token string }{{f.user.ID, f.token}, {peer.ID, token}} {
		q := sendPayload{ClientMsgID: newID(), Type: "text", Text: "must not commit", RestoreEpoch: "1", SendAdmission: old}
		deletionBody(t, uiRegressionCall(f.nodes["message"], "POST", "/api/conversations/"+id+"/messages", actor.token, q), 409)
	}
	deletionBody(t, uiRegressionCall(d, "DELETE", "/api/blocks/"+peer.ID, f.token, nil), 200)
	fresh := uiRegressionConversation(t, f, f.user.ID, f.token, id)
	if fresh.SendAdmission == "" || fresh.SendAdmission == old {
		t.Fatal("unblock revived old admission or lost existing friendship")
	}
	deletionBody(t, uiRegressionCall(f.nodes["message"], "POST", "/api/conversations/"+id+"/messages", f.token, sendPayload{ClientMsgID: newID(), Type: "text", Text: "stale queue", RestoreEpoch: "1", SendAdmission: old}), 409)
	uiRegressionSend(t, f, f.user.ID, f.token, id, "new explicit allowed message")
	if pcCount(t, f.ctx, d, `SELECT count(*) FROM message.messages WHERE id=$1 AND NOT deleted AND text='legal committed history'`, m["id"]) != 1 {
		t.Fatal("block removed legal committed history")
	}
	other, otherToken := uiRegressionPeer(t, f)
	uiRegressionFriend(t, f, other, otherToken)
	deletionBody(t, uiRegressionCall(d, "PUT", "/api/blocks/"+other.ID, f.token, map[string]any{}), 200)
	if uiRegressionDirect(t, f, other)["sendAdmission"] != "" {
		t.Fatal("first blocked direct settings granted sends")
	}
}

func TestUIContactRateResetsWithoutPermanentGatePG(t *testing.T) {
	f := newDeletionPG(t, 7)
	peer, token := uiRegressionPeer(t, f)
	d := f.nodes["directory"]
	for round := 0; round < 5; round++ {
		q := map[string]string{"userId": peer.ID, "requestId": newID()}
		v := deletionBody(t, uiRegressionCall(d, "POST", "/api/contacts/requests", f.token, q), 200)
		if round == 0 {
			for duplicate := 0; duplicate < 8; duplicate++ {
				retry := deletionBody(t, uiRegressionCall(d, "POST", "/api/contacts/requests", f.token, q), 200)
				if stringValue(retry, "id") != stringValue(v, "id") {
					t.Fatal("retry changed original request ID")
				}
			}
		}
		deletionBody(t, uiRegressionCall(d, "POST", "/api/contacts/requests/"+v["id"].(string)+"/reject", token, map[string]any{}), 200)
	}
	deletionBody(t, uiRegressionCall(d, "POST", "/api/contacts/requests", f.token, map[string]string{"userId": peer.ID, "requestId": newID()}), 429)
	// Move only this isolated fixture's rate window into the past; no wall-clock or service setting changes.
	deletionExec(t, f.ctx, d, `UPDATE directory.contact_rate_windows SET window_start=window_start-interval '2 minutes'`)
	deletionBody(t, uiRegressionCall(d, "POST", "/api/contacts/requests", f.token, map[string]string{"userId": peer.ID, "requestId": newID()}), 200)
	if pcCount(t, f.ctx, d, `SELECT count(*) FROM directory.contact_requests WHERE state='pending'`) != 1 {
		t.Fatal("new round did not yield exactly one pending request after earlier rounds were rejected")
	}
}

func uiRegressionEvidenceUpload(t *testing.T, f *deletionPGFixture, data []byte, q mediaUploadRequest) *httptest.ResponseRecorder {
	t.Helper()
	var raw bytes.Buffer
	form := multipart.NewWriter(&raw)
	for k, v := range map[string]string{"requestId": q.RequestID, "userId": q.UserID, "deviceId": q.DeviceID, "familyId": q.FamilyID, "restoreEpoch": q.Epoch, "name": q.Name, "size": q.Size, "sha256": q.Digest} {
		if err := form.WriteField(k, v); err != nil {
			t.Fatal(err)
		}
	}
	part, err := form.CreateFormFile("file", q.Name)
	if err != nil {
		t.Fatal(err)
	}
	if _, err = part.Write(data); err != nil {
		t.Fatal(err)
	}
	if err = form.Close(); err != nil {
		t.Fatal(err)
	}
	r := httptest.NewRequest("POST", "/api/reports/evidence", bytes.NewReader(raw.Bytes()))
	r.Header.Set("Content-Type", form.FormDataContentType())
	r.Header.Set("Authorization", "Bearer "+f.token)
	w := httptest.NewRecorder()
	f.nodes["media"].Handler().ServeHTTP(w, r)
	return w
}

func TestUIReportEvidenceOwnershipSelectedRefsAndRevocationPG(t *testing.T) {
	f := newDeletionPG(t, 7)
	peer, token := uiRegressionPeer(t, f)
	uiRegressionFriend(t, f, peer, token)
	admin, adminToken := uiRegressionPeer(t, f)
	deletionExec(t, f.ctx, f.nodes["identity"], `UPDATE auth.users SET admin=true WHERE id=$1`, admin.ID)
	c := uiRegressionDirect(t, f, peer)
	message := uiRegressionSend(t, f, peer.ID, token, c["id"].(string), "selected current source")
	var imageBytes bytes.Buffer
	if err := png.Encode(&imageBytes, image.NewRGBA(image.Rect(0, 0, 4, 4))); err != nil {
		t.Fatal(err)
	}
	q, _ := mediaUploadPGRequest(t, f, imageBytes.Bytes())
	q.Name = "chosen.png"
	file := deletionBody(t, uiRegressionEvidenceUpload(t, f, imageBytes.Bytes(), q), 200)
	object := file["id"].(string)
	if file["url"] != "/api/reports/evidence/"+object {
		t.Fatal("evidence upload used chat delivery")
	}
	deletionBody(t, uiRegressionCall(f.nodes["media"], "GET", "/api/media/"+object, f.token, nil), 404)
	deletionBody(t, uiRegressionCall(f.nodes["media"], "GET", "/api/reports/evidence/"+object, token, nil), 404)
	deletionBody(t, uiRegressionCall(f.nodes["media"], "POST", "/api/media/upload-results", f.token, q), 409)
	deletionBody(t, uiRegressionCall(f.nodes["media"], "POST", "/api/reports/evidence/upload-results", f.token, q), 200)
	bad := reportCreateRequest{TargetType: "user", TargetID: f.user.ID, Reason: "explicit selected evidence", RequestID: newID(), EvidenceIDs: []string{object}}
	deletionBody(t, uiRegressionCall(f.nodes["governance"], "POST", "/api/reports", token, bad), 404)
	if pcCount(t, f.ctx, f.nodes["governance"], `SELECT count(*) FROM governance.reports`) != 0 {
		t.Fatal("foreign upload partially created a report")
	}
	request := reportCreateRequest{TargetType: "user", TargetID: peer.ID, Reason: "explicit selected evidence", RequestID: newID(), EvidenceIDs: []string{object}, SelectedMessageIDs: []string{message["id"].(string)}}
	created := deletionBody(t, uiRegressionCall(f.nodes["governance"], "POST", "/api/reports", f.token, request), 200)
	report := created["id"].(string)
	deletionBody(t, uiRegressionCall(f.nodes["governance"], "GET", "/api/reports/"+report, token, nil), 404)
	deletionBody(t, uiRegressionCall(f.nodes["governance"], "GET", "/api/admin/reports/"+report, token, nil), 403)
	view := deletionBody(t, uiRegressionCall(f.nodes["governance"], "GET", "/api/admin/reports/"+report, adminToken, nil), 200)
	if len(view["evidence"].([]any)) != 1 || len(view["selectedMessages"].([]any)) != 1 || view["selectedMessages"].([]any)[0].(map[string]any)["text"] != "selected current source" {
		t.Fatal("explicit materials missing or automatic whole chat supplied")
	}
	for _, filter := range []string{"reporterId=" + f.user.ID, "targetUserId=" + peer.ID} {
		list := deletionBody(t, uiRegressionCall(f.nodes["governance"], "GET", "/api/admin/reports?"+filter, adminToken, nil), 200)
		if len(list["items"].([]any)) != 1 {
			t.Fatal("official report filter lost matching case")
		}
	}
	deletionBody(t, uiRegressionCall(f.nodes["media"], "GET", "/api/reports/evidence/"+object, adminToken, nil), 404)
	download := uiRegressionCall(f.nodes["media"], "GET", "/api/reports/evidence/"+object+"?reportId="+report, adminToken, nil)
	if download.Code != 200 || !bytes.Equal(download.Body.Bytes(), imageBytes.Bytes()) {
		t.Fatal("report-bound official evidence read failed")
	}
	edit := map[string]string{"text": "new text not silently adopted", "expectedVersion": message["version"].(string), "requestId": newID()}
	deletionBody(t, uiRegressionCall(f.nodes["message"], "PATCH", "/api/messages/"+message["id"].(string), token, edit), 200)
	view = deletionBody(t, uiRegressionCall(f.nodes["governance"], "GET", "/api/admin/reports/"+report, adminToken, nil), 200)
	selected := view["selectedMessages"].([]any)[0].(map[string]any)
	if selected["available"] != false || selected["text"] != nil {
		t.Fatal("source edit revived or silently replaced selected content")
	}
}

func TestUIUsernameCurrentIdentityAndSnapshotRetractionPG(t *testing.T) {
	f := newDeletionPG(t, 7)
	peer, token := uiRegressionPeer(t, f)
	uiRegressionFriend(t, f, peer, token)
	identity := f.nodes["identity"]
	old := f.user.Username
	deletionExec(t, f.ctx, identity, `ALTER TABLE auth.users DROP CONSTRAINT users_username_check;
ALTER TABLE auth.users ADD CONSTRAINT users_username_check CHECK(username~'^[a-z0-9_]{3,32}$')`)
	if err := identity.migrate(f.ctx); err != nil {
		t.Fatal("existing username constraint was not migrated", err)
	}
	next := "Rename_" + strings.ReplaceAll(newID(), "-", "")[:18]
	q := usernameChangeRequest{Username: next, ExpectedUsername: old, RequestID: newID()}
	first := deletionBody(t, uiRegressionCall(identity, "PATCH", "/api/me/username", f.token, q), 200)
	if first["current"] != true || first["user"].(map[string]any)["id"] != f.user.ID || first["user"].(map[string]any)["username"] != next {
		t.Fatal("rename changed identity or lacked authoritative current user")
	}
	deletionBody(t, uiRegressionCall(identity, "PATCH", "/api/me/username", f.token, q), 200)
	if pcCount(t, f.ctx, identity, `SELECT count(*) FROM auth.sessions WHERE user_id=$1 AND revoked_at IS NULL`, f.user.ID) != 2 {
		t.Fatal("rename retired existing families")
	}
	if pcCount(t, f.ctx, identity, `SELECT count(*) FROM auth.identity_reservations WHERE username=$1 AND user_id=$2`, old, f.user.ID) != 1 {
		t.Fatal("old username became reusable by another identity")
	}
	bad := q
	bad.RequestID = newID()
	bad.Username = peer.Username
	bad.ExpectedUsername = next
	deletionBody(t, uiRegressionCall(identity, "PATCH", "/api/me/username", f.token, bad), 409)
	newer := usernameChangeRequest{Username: "new_" + strings.ReplaceAll(newID(), "-", "")[:20], ExpectedUsername: next, RequestID: newID()}
	deletionBody(t, uiRegressionCall(identity, "PATCH", "/api/me/username", f.token, newer), 200)
	prior := deletionBody(t, uiRegressionCall(identity, "PATCH", "/api/me/username", f.token, q), 200)
	if prior["current"] != false || prior["user"].(map[string]any)["username"] != newer.Username {
		t.Fatal("old original response rolled current username back")
	}
	c := uiRegressionDirect(t, f, peer)
	m := uiRegressionSend(t, f, f.user.ID, f.token, c["id"].(string), "original selected text")
	edit := deletionBody(t, uiRegressionCall(f.nodes["message"], "PATCH", "/api/messages/"+m["id"].(string), f.token, map[string]string{"text": "other-device edit", "expectedVersion": m["version"].(string), "requestId": newID()}), 200)
	retract := messageRetractionRequest{ExpectedVersion: m["version"].(string), RequestID: newID()}
	deletionBody(t, uiRegressionCall(f.nodes["message"], "DELETE", "/api/messages/"+m["id"].(string), f.token, retract), 409)
	retract.ExpectedVersion = edit["version"].(string)
	deletionBody(t, uiRegressionCall(f.nodes["message"], "DELETE", "/api/messages/"+m["id"].(string), f.token, retract), 200)
	deletionExec(t, f.ctx, f.nodes["message"], `UPDATE message.messages SET created_at=clock_timestamp()-interval '301 seconds' WHERE id=$1`, m["id"])
	retract.ExpectedVersion = m["version"].(string)
	deleted := deletionBody(t, uiRegressionCall(f.nodes["message"], "DELETE", "/api/messages/"+m["id"].(string), f.token, retract), 200)
	if deleted["deleted"] != true || deleted["text"] != "" {
		t.Fatal("original retraction replay revived selected text")
	}

	expired := uiRegressionSend(t, f, f.user.ID, f.token, c["id"].(string), "expired recall")
	expiredID := expired["id"].(string)
	deletionExec(t, f.ctx, f.nodes["message"], `UPDATE message.messages SET created_at=clock_timestamp()-interval '301 seconds' WHERE id=$1`, expiredID)
	path := "/api/messages/" + expiredID
	input := messageRetractionRequest{ExpectedVersion: expired["version"].(string), RequestID: newID()}
	for _, body := range []any{input, nil} {
		rejected := deletionBody(t, uiRegressionCall(f.nodes["message"], "DELETE", path, f.token, body), 409)
		if rejected["error"].(map[string]any)["code"] != "RECALL_WINDOW_EXPIRED" {
			t.Fatalf("unexpected expired retraction response: %v", rejected)
		}
	}
	if pcCount(t, f.ctx, f.nodes["message"], `SELECT count(*) FROM message.messages WHERE id=$1 AND NOT deleted AND export_pending_operation_id IS NULL`, expiredID) != 1 {
		t.Fatal("expired request altered or froze the message")
	}

	admitted := uiRegressionSend(t, f, f.user.ID, f.token, c["id"].(string), "admitted recall")
	admittedID := admitted["id"].(string)
	deletionExec(t, f.ctx, f.nodes["message"], `UPDATE message.messages SET created_at=clock_timestamp()-interval '301 seconds',export_pending_operation_id=$2 WHERE id=$1`, admittedID, "retract:"+admittedID)
	input = messageRetractionRequest{ExpectedVersion: admitted["version"].(string), RequestID: newID()}
	replayed := deletionBody(t, uiRegressionCall(f.nodes["message"], "DELETE", "/api/messages/"+admittedID, f.token, input), 200)
	if replayed["deleted"] != true {
		t.Fatal("previously admitted retraction did not complete past its deadline")
	}
}

func TestUIExactUsernameAndRemoteDeviceRevocationPG(t *testing.T) {
	f := newDeletionPG(t, 7)
	identity := f.nodes["identity"]
	name := "Case_" + strings.ReplaceAll(newID(), "-", "")[:12]
	password := "Native case-sensitive fixture 42"
	credentials := func(username, password, device string) registerRequest {
		return registerRequest{Username: username, Password: password, RequestID: newID(), DeviceName: device}
	}
	first := deletionBody(t, uiRegressionCall(identity, "POST", "/api/auth/register", "", credentials(name, password, "First device")), 200)
	secondCase := deletionBody(t, uiRegressionCall(identity, "POST", "/api/auth/register", "", credentials(strings.ToLower(name), "Different lowercase fixture 42", "Lowercase account")), 200)
	firstUser := first["user"].(map[string]any)
	secondUser := secondCase["user"].(map[string]any)
	if firstUser["username"] != name || firstUser["displayName"] != name || secondUser["id"] == firstUser["id"] {
		t.Fatal("case variants did not retain exact usernames and distinct identities")
	}
	duplicate := deletionBody(t, uiRegressionCall(identity, "POST", "/api/auth/register", "", credentials(name, password, "Duplicate")), 409)
	if duplicate["error"].(map[string]any)["code"] != "USERNAME_TAKEN" {
		t.Fatal("duplicate registration did not return an explicit username conflict")
	}
	deletionBody(t, uiRegressionCall(identity, "POST", "/api/auth/register", "", credentials("AdMiN", password, "Reserved")), 400)
	deletionBody(t, uiRegressionCall(identity, "POST", "/api/auth/login", "", credentials(strings.ToLower(name), password, "Wrong case")), 401)
	second := deletionBody(t, uiRegressionCall(identity, "POST", "/api/auth/login", "", credentials(name, password, "Second device")), 200)
	secondToken := second["token"].(string)
	remoteID := first["deviceId"].(string)
	sessions := deletionBody(t, uiRegressionCall(identity, "GET", "/api/auth/sessions", secondToken, nil), 200)
	devices := sessions["items"].([]any)
	if sessions["currentDeviceId"] != second["deviceId"] || len(devices) != 2 ||
		devices[0].(map[string]any)["deviceId"] != second["deviceId"] ||
		devices[1].(map[string]any)["deviceId"] != remoteID || devices[1].(map[string]any)["createdAt"] == "" {
		t.Fatal("current or remote active device metadata is missing")
	}
	deletionBody(t, uiRegressionCall(identity, "DELETE", "/api/auth/sessions/"+remoteID, secondToken, nil), 200)
	deletionBody(t, uiRegressionCall(identity, "GET", "/api/me", first["token"].(string), nil), 401)
	refresh := map[string]any{"requestId": newID(), "refreshToken": first["refreshToken"], "familyId": first["familyId"], "refreshGeneration": first["refreshGeneration"]}
	deletionBody(t, uiRegressionCall(identity, "POST", "/api/auth/refresh", "", refresh), 401)
	after := deletionBody(t, uiRegressionCall(identity, "GET", "/api/auth/sessions", secondToken, nil), 200)
	if len(after["items"].([]any)) != 1 {
		t.Fatal("revocation did not remove only the remote device")
	}
}

func TestUIInitialLoginFieldFeedbackPG(t *testing.T) {
	f := newDeletionPG(t, 7)
	a := f.nodes["identity"]
	identity := func(prefix string) string {
		return prefix + strings.ReplaceAll(newID(), "-", "")[:12]
	}
	credentials := func(username, password string) registerRequest {
		return registerRequest{Username: username, Password: password, RequestID: newID(), DeviceName: "Field feedback fixture"}
	}
	call := func(operation string, q registerRequest, feedback, web bool) *httptest.ResponseRecorder {
		t.Helper()
		raw, err := json.Marshal(q)
		if err != nil {
			t.Fatal("fixture credential request could not be encoded")
		}
		r := httptest.NewRequest("POST", "/api/auth/"+operation, bytes.NewReader(raw))
		r.Header.Set("Content-Type", "application/json")
		if web {
			r.Header.Set("Origin", a.Config.PublicURL)
			r.Header.Set("X-JobsIM-Client", "web")
		}
		if feedback {
			r.Header.Set("X-JobsIM-Auth-Feedback", "fields-v1")
		}
		w := httptest.NewRecorder()
		a.Handler().ServeHTTP(w, r)
		return w
	}
	checkCode := func(check string, response *httptest.ResponseRecorder, status int, code string) {
		t.Helper()
		result := deletionBody(t, response, status)
		err, _ := result["error"].(map[string]any)
		if err["code"] != code {
			t.Fatalf("%s: expected %s, received %v", check, code, err["code"])
		}
	}
	missing := identity("missing_")
	wrongPassword := "Wrong passphrase accepted by input policy"
	checkCode("absent", call("login", credentials(missing, wrongPassword), true, false), 401, "USERNAME_NOT_FOUND")
	checkCode("absent with short input", call("login", credentials(missing, "bad"), true, false), 401, "USERNAME_NOT_FOUND")
	checkCode("absent with oversized input", call("login", credentials(missing, strings.Repeat("p", 513)), true, false), 401, "USERNAME_NOT_FOUND")
	checkCode("legacy absent", call("login", credentials(missing, wrongPassword), false, false), 401, "INVALID_CREDENTIALS")
	previous := credentials(missing, wrongPassword)
	previous.PreviousRequestID = newID()
	checkCode("controlled reauthentication", call("reauthenticate", previous, true, false), 401, "INVALID_CREDENTIALS")
	checkCode("wrong", call("login", credentials(f.user.Username, wrongPassword), true, false), 401, "INCORRECT_PASSWORD")
	checkCode("short", call("login", credentials(f.user.Username, "bad"), true, false), 401, "INCORRECT_PASSWORD")
	checkCode("legacy wrong", call("login", credentials(f.user.Username, wrongPassword), false, false), 401, "INVALID_CREDENTIALS")
	checkCode("legacy short", call("login", credentials(f.user.Username, "bad"), false, false), 400, "INVALID_PASSWORD")
	checkCode("Web opt-in ignored", call("login", credentials(f.user.Username, wrongPassword), true, true), 401, "INVALID_CREDENTIALS")

	password := "Fixture initial authentication passphrase 81"
	replay := credentials(identity("Replay_"), password)
	registration := deletionBody(t, call("register", replay, false, false), 200)
	checkCode("case-sensitive absent", call("login", credentials(strings.ToLower(replay.Username), password), true, false), 401, "USERNAME_NOT_FOUND")
	checkCode("duplicate registration", call("register", credentials(replay.Username, password), true, false), 409, "USERNAME_TAKEN")
	loginRequest := credentials(replay.Username, password)
	first := deletionBody(t, call("login", loginRequest, false, false), 200)
	second := deletionBody(t, call("login", loginRequest, true, false), 200)
	if first["familyId"] == nil || first["familyId"] != second["familyId"] {
		t.Fatal("feedback header changed successful authentication replay")
	}
	uid := registration["user"].(map[string]any)["id"]
	deletionExec(t, f.ctx, a, `DELETE FROM auth.rate_windows WHERE subject=$1`, "user:"+strings.ToLower(replay.Username))
	deletionExec(t, f.ctx, a, `UPDATE auth.users SET state='suspended' WHERE id=$1`, uid)
	checkCode("suspended account", call("login", credentials(replay.Username, password), true, false), 401, "INVALID_CREDENTIALS")
	deletionExec(t, f.ctx, a, `UPDATE auth.users SET state='active',deletion_state='requested' WHERE id=$1`, uid)
	checkCode("deletion pending", call("login", credentials(replay.Username, password), true, false), 401, "INVALID_CREDENTIALS")
	deletionExec(t, f.ctx, a, `UPDATE auth.users SET state='tombstoned',deletion_state='completed',password_hash='' WHERE id=$1`, uid)
	checkCode("deletion completed", call("login", credentials(replay.Username, "bad"), true, false), 401, "INVALID_CREDENTIALS")

	deletionExec(t, f.ctx, a, `INSERT INTO auth.rate_windows(subject,window_start,count)
VALUES($1,date_trunc('minute',now()),5) ON CONFLICT(subject,window_start) DO UPDATE SET count=5`, "user:"+missing)
	checkCode("limit before lookup", call("login", credentials(missing, "bad"), true, false), 429, "RATE_LIMITED")
}

func TestUIReportSelectedAttachmentAndMissingEvidencePG(t *testing.T) {
	f := newDeletionPG(t, 7)
	peer, token := uiRegressionPeer(t, f)
	uiRegressionFriend(t, f, peer, token)
	admin, adminToken := uiRegressionPeer(t, f)
	deletionExec(t, f.ctx, f.nodes["identity"], `UPDATE auth.users SET admin=true WHERE id=$1`, admin.ID)
	c := uiRegressionDirect(t, f, peer)
	conversation := c["id"].(string)
	var imageBytes bytes.Buffer
	if err := png.Encode(&imageBytes, image.NewRGBA(image.Rect(0, 0, 4, 4))); err != nil {
		t.Fatal(err)
	}
	q, _ := mediaUploadPGRequest(t, f, imageBytes.Bytes())
	q.Name = "selected-chat.png"
	chat := deletionBody(t, mediaUploadPGCall(t, f.nodes["media"], f.token, &q, q.Name, imageBytes.Bytes()), 200)
	send := sendPayload{ClientMsgID: newID(), Type: "image", AttachmentID: chat["id"].(string), RestoreEpoch: "1", SendAdmission: c["sendAdmission"].(string)}
	message := deletionBody(t, uiRegressionCall(f.nodes["message"], "POST", "/api/conversations/"+conversation+"/messages", f.token, send), 200)
	// This fixture verifies the existing container classifier and real upload bytes,
	// not encoded-video playback or a camera capture.
	video := webmTestFile(false, webmTestElement(webmTracksID, webmTestTrack(1, 1, "V_VP8")), webmTestElement(webmCluster, webmTestUint(0xe7, 0)))
	videoRequest, _ := mediaUploadPGRequest(t, f, video)
	videoRequest.Name = "explicit-selected.webm"
	evidence := deletionBody(t, uiRegressionEvidenceUpload(t, f, video, videoRequest), 200)
	if evidence["contentType"] != "video/webm" {
		t.Fatal("video evidence bypassed actual container classification")
	}
	report := deletionBody(t, uiRegressionCall(f.nodes["governance"], "POST", "/api/reports", f.token, reportCreateRequest{TargetType: "user", TargetID: peer.ID, Reason: "selected attachment only", RequestID: newID(), EvidenceIDs: []string{evidence["id"].(string)}, SelectedMessageIDs: []string{message["id"].(string)}}), 200)
	path := "/api/admin/reports/" + report["id"].(string)
	view := deletionBody(t, uiRegressionCall(f.nodes["governance"], "GET", path, adminToken, nil), 200)
	selected := view["selectedMessages"].([]any)[0].(map[string]any)
	attachment := selected["attachmentURL"].(string)
	deletionBody(t, uiRegressionCall(f.nodes["media"], "GET", attachment, token, nil), 403)
	read := uiRegressionCall(f.nodes["media"], "GET", attachment, adminToken, nil)
	if read.Code != 200 || !bytes.Equal(read.Body.Bytes(), imageBytes.Bytes()) || read.Header().Get("Cache-Control") != "private,no-store" {
		t.Fatalf("selected report attachment status=%d actualBytes=%d expectedBytes=%d cache=%q", read.Code, read.Body.Len(), imageBytes.Len(), read.Header().Get("Cache-Control"))
	}
	deletionBody(t, uiRegressionCall(f.nodes["message"], "DELETE", "/api/messages/"+message["id"].(string), f.token, nil), 200)
	deletionBody(t, uiRegressionCall(f.nodes["media"], "GET", attachment, adminToken, nil), 410)
	if err := os.Remove(filepath.Join(f.nodes["media"].Config.StateDir, "Media", evidence["id"].(string))); err != nil {
		t.Fatal(err)
	}
	view = deletionBody(t, uiRegressionCall(f.nodes["governance"], "GET", path, adminToken, nil), 200)
	file := view["evidence"].([]any)[0].(map[string]any)
	selected = view["selectedMessages"].([]any)[0].(map[string]any)
	if file["available"] != false || file["url"] != nil || selected["available"] != false || selected["attachmentURL"] != nil || selected["createdAt"] != nil {
		t.Fatal("missing bytes or retracted source was presented as available")
	}
}
