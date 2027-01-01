package jobsim

import (
	"crypto/sha256"
	"net/http"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"
)

func TestContactVerificationOrderedMaterialInput(t *testing.T) {
	first := newID()
	second := newID()
	text := "  验证消息  "
	message, ids, err := (contactVerificationInput{Text: &text, Attachments: []string{strings.ToUpper(second), first}}).contents()
	if err != nil || message != "验证消息" || !slices.Equal(ids, []string{second, first}) {
		t.Fatal("verification input lost order, text or normalized IDs")
	}
	empty := ""
	_, ids, err = (contactVerificationInput{Text: &empty, Attachment: first}).contents()
	if err != nil || !slices.Equal(ids, []string{first}) {
		t.Fatal("legacy single attachment stopped working")
	}
	nine := make([]string, 9)
	for i := range nine {
		nine[i] = newID()
	}
	_, ids, err = (contactVerificationInput{Text: &empty, Attachments: nine}).contents()
	if err != nil || len(ids) != 9 {
		t.Fatal("nine materials should be accepted")
	}
	for _, optional := range []string{"", "  "} {
		if message, ids, err := (contactVerificationInput{Text: &optional}).contents(); err != nil || message != "" || len(ids) != 0 {
			t.Fatal("an empty verification application should be accepted")
		}
	}
	overlong := strings.Repeat("字", 501)
	for _, input := range []contactVerificationInput{
		{Text: &overlong},
		{Attachment: first, Attachments: []string{second}},
		{Attachments: []string{second, strings.ToUpper(second)}},
		{Attachments: []string{"malformed"}},
		{Attachments: append(nine, newID())},
	} {
		if _, _, err := input.contents(); err == nil {
			t.Fatal("invalid verification input escaped validation")
		}
	}
	if _, ids, err = (contactVerificationInput{}).contents(); err != nil || len(ids) != 0 {
		t.Fatal("legacy request without verification fields stopped working")
	}
}

func seedContactVerificationObject(t *testing.T, f *deletionPGFixture, owner, name, contentType string) string {
	t.Helper()
	media := f.nodes["media"]
	id := newID()
	raw := []byte("stationary isolated verification fixture " + name)
	digest := sha256.Sum256(raw)
	folder := filepath.Join(media.Config.StateDir, "Media")
	if err := os.MkdirAll(folder, 0700); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(folder, id), raw, 0600); err != nil {
		t.Fatal(err)
	}
	deletionExec(t, f.ctx, media, `INSERT INTO media.objects(id,owner_id,name,content_type,size_bytes,sha256,storage_key,purpose)
		VALUES($1,$2,$3,$4,$5,$6,$1::uuid::text,$7)`, id, owner, name, contentType, len(raw), digest[:], contactVerificationPurpose)
	return id
}

func getContactVerificationRequest(t *testing.T, f *deletionPGFixture, token, id string) map[string]any {
	t.Helper()
	out := deletionBody(t, uiRegressionCall(f.nodes["directory"], http.MethodGet, "/api/contacts", token, nil), 200)
	for _, entry := range out["requests"].([]any) {
		request := entry.(map[string]any)
		if request["id"] == id {
			return request
		}
	}
	return nil
}

func TestContactVerificationMultiMaterialPG(t *testing.T) {
	f := newDeletionPG(t, 7)
	directory := f.nodes["directory"]
	media := f.nodes["media"]
	recipient, recipientToken := uiRegressionPeer(t, f)
	other, otherToken := uiRegressionPeer(t, f)
	photo := seedContactVerificationObject(t, f, f.user.ID, "portrait.jpg", "image/jpeg")
	video := seedContactVerificationObject(t, f, f.user.ID, "clip.mp4", "video/mp4")
	more := seedContactVerificationObject(t, f, f.user.ID, "second.jpg", "image/jpeg")
	foreign := seedContactVerificationObject(t, f, other.ID, "foreign.jpg", "image/jpeg")
	body := map[string]any{
		"userId": recipient.ID, "requestId": newID(), "verificationText": "  你好  ",
		"verificationAttachmentIds": []string{video, photo, more},
	}
	created := deletionBody(t, uiRegressionCall(directory, http.MethodPost, "/api/contacts/requests", f.token, body), 200)
	id := created["id"].(string)
	prior := deletionBody(t, uiRegressionCall(directory, http.MethodPost, "/api/contacts/requests", f.token, body), 200)
	if prior["id"] != id {
		t.Fatal("same material created a different request")
	}
	body["verificationAttachmentIds"] = []string{photo, video, more}
	deletionBody(t, uiRegressionCall(directory, http.MethodPost, "/api/contacts/requests", f.token, body), 409)
	body["verificationAttachmentIds"] = []string{video, photo}
	deletionBody(t, uiRegressionCall(directory, http.MethodPost, "/api/contacts/requests", f.token, body), 409)

	for _, token := range []string{f.token, recipientToken} {
		projected := getContactVerificationRequest(t, f, token, id)
		if projected["verificationText"] != "你好" || projected["verificationAttachmentId"] != video ||
			projected["verificationAttachmentName"] != "clip.mp4" || projected["verificationAttachmentType"] != "video/mp4" {
			t.Fatal("legacy first attachment or verification text missing from projection")
		}
		attachments := projected["verificationAttachments"].([]any)
		want := []string{video, photo, more}
		if len(attachments) != len(want) {
			t.Fatal("attachment projection lost an item")
		}
		for i, entry := range attachments {
			if entry.(map[string]any)["id"] != want[i] {
				t.Fatal("attachment projection changed the original order")
			}
		}
	}
	for _, file := range []string{photo, video, more} {
		path := contactVerificationUploadPath + "/" + file
		if read := uiRegressionCall(media, http.MethodGet, path, recipientToken, nil); read.Code != 200 || read.Body.Len() == 0 {
			t.Fatal("recipient cannot read a bound verification file")
		}
		deletionBody(t, uiRegressionCall(media, http.MethodGet, path, otherToken, nil), 404)
	}

	next := seedContactVerificationObject(t, f, f.user.ID, "next.jpg", "image/jpeg")
	newRequest := map[string]any{"userId": other.ID, "requestId": newID(), "verificationAttachmentIds": []string{next, foreign}}
	deletionBody(t, uiRegressionCall(directory, http.MethodPost, "/api/contacts/requests", f.token, newRequest), 404)
	newRequest["verificationAttachmentIds"] = []string{next, photo}
	deletionBody(t, uiRegressionCall(directory, http.MethodPost, "/api/contacts/requests", f.token, newRequest), 409)
	if count := pcCount(t, f.ctx, directory, `SELECT count(*) FROM directory.contact_requests`); count != 1 {
		t.Fatal("an invalid attachment left a partial request")
	}
	delete(newRequest, "verificationAttachmentIds")
	newRequest["verificationAttachmentId"] = next
	legacy := deletionBody(t, uiRegressionCall(directory, http.MethodPost, "/api/contacts/requests", f.token, newRequest), 200)
	if projected := getContactVerificationRequest(t, f, otherToken, legacy["id"].(string)); projected["verificationAttachmentId"] != next ||
		len(projected["verificationAttachments"].([]any)) != 1 {
		t.Fatal("legacy singular request did not project as one ordered item")
	}
	deletionBody(t, uiRegressionCall(directory, http.MethodPut, "/api/blocks/"+f.user.ID, otherToken, nil), 200)
	if blocked := getContactVerificationRequest(t, f, otherToken, legacy["id"].(string)); blocked["verificationAttachments"] != nil {
		t.Fatal("a blocked recipient can see verification media")
	}
	deletionBody(t, uiRegressionCall(media, http.MethodGet, contactVerificationUploadPath+"/"+next, otherToken, nil), 404)

	deletionBody(t, uiRegressionCall(directory, http.MethodDelete, "/api/contacts/requests/"+id, recipientToken, nil), 200)
	if getContactVerificationRequest(t, f, recipientToken, id) != nil {
		t.Fatal("recipient can still see a deleted request")
	}
	for _, file := range []string{photo, video, more} {
		path := contactVerificationUploadPath + "/" + file
		deletionBody(t, uiRegressionCall(media, http.MethodGet, path, recipientToken, nil), 404)
		if read := uiRegressionCall(media, http.MethodGet, path, f.token, nil); read.Code != 200 {
			t.Fatal("recipient deletion incorrectly revoked the uploader's access")
		}
	}
	tx, err := directory.DB.Begin(f.ctx)
	if err != nil {
		t.Fatal(err)
	}
	defer tx.Rollback(f.ctx)
	if err = applyAccountOwnerErasure(f.ctx, tx, "directory", recipient.ID); err != nil {
		t.Fatal(err)
	}
	if err = tx.Commit(f.ctx); err != nil {
		t.Fatal(err)
	}
	if count := pcCount(t, f.ctx, directory, `SELECT count(*) FROM directory.contact_request_attachments`); count != 1 {
		t.Fatal("erasure left old verification materials or removed another request's media")
	}
	if removed := getContactVerificationRequest(t, f, f.token, id); removed["verificationAttachments"] != nil {
		t.Fatal("erasure still exposes a removed request's media")
	}
	deletionBody(t, uiRegressionCall(media, http.MethodGet, contactVerificationUploadPath+"/"+video, f.token, nil), 404)
}

func TestContactVerificationLegacyAttachmentBackfillPG(t *testing.T) {
	f := newDeletionPG(t, 7)
	directory := f.nodes["directory"]
	recipient, token := uiRegressionPeer(t, f)
	photo := seedContactVerificationObject(t, f, f.user.ID, "legacy.jpg", "image/jpeg")
	id, requestID := newID(), newID()
	deletionExec(t, f.ctx, directory, `INSERT INTO directory.contact_requests
		(id,request_id,requester_id,recipient_id,state,generation,verification_attachment,
		verification_attachment_name,verification_attachment_type)
		VALUES($1,$2,$3,$4,'pending',1,$5,'legacy.jpg','image/jpeg')`, id, requestID, f.user.ID, recipient.ID, photo)
	for range 2 {
		if err := directory.migrate(f.ctx); err != nil {
			t.Fatal(err)
		}
	}
	projected := getContactVerificationRequest(t, f, token, id)
	if projected["verificationAttachmentId"] != photo || len(projected["verificationAttachments"].([]any)) != 1 {
		t.Fatal("legacy stored attachment was omitted or migrated more than once")
	}
	body := map[string]any{"userId": recipient.ID, "requestId": requestID, "verificationAttachmentId": photo}
	if result := deletionBody(t, uiRegressionCall(directory, http.MethodPost, "/api/contacts/requests", f.token, body), 200); result["id"] != id {
		t.Fatal("legacy retry changed identity after migration")
	}
	read := uiRegressionCall(f.nodes["media"], http.MethodGet, contactVerificationUploadPath+"/"+photo, token, nil)
	if read.Code != 200 {
		t.Fatal("legacy recipient cannot access migrated media")
	}
}
