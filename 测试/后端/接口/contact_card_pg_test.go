// contact_card_pg_test.go
// JobsIM
// Created by Jobs on 2026年11月28日，星期六.

package jobsim

import (
	"net/http"
	"strings"
	"testing"
	"time"
)

func TestContactCardPGSharesOnlyWithinOriginalConversation(t *testing.T) {
	f := newDeletionPG(t, 7)
	peer, peerToken := uiRegressionPeer(t, f)
	outsider, outsiderToken := uiRegressionPeer(t, f)
	uiRegressionFriend(t, f, peer, peerToken)
	direct := uiRegressionDirect(t, f, peer)["id"].(string)
	chat := f.nodes["message"]
	identity := f.nodes["identity"]
	ownerAdmission := uiRegressionConversation(t, f, f.user.ID, f.token, direct).SendAdmission
	sendPath := "/api/conversations/" + direct + "/messages"
	const email = "card-fixture@example.test"
	const phone = "+8615500008838"
	const address = "Contact card test address"
	for kind, value := range map[string]string{"email": email, "phone": phone} {
		deletionBody(t, uiRegressionCall(identity, http.MethodPut, "/api/me/profile-contact-details", f.token,
			profileContactDetailChange{Kind: kind, Value: value, Operation: "add"}), http.StatusOK)
	}
	deletionExec(t, f.ctx, f.nodes["directory"], `INSERT INTO directory.profile_extras(user_id,address) VALUES($1,$2)`, f.user.ID, address)

	basic := false
	full := true
	q := sendPayload{ClientMsgID: newID(), Type: "text", Text: "client-provided preview",
		RestoreEpoch: "1", SendAdmission: ownerAdmission, ContactCardDetails: &basic}
	sent := deletionBody(t, uiRegressionCall(chat, http.MethodPost, sendPath, f.token, q), http.StatusOK)
	basicPath := "/api/messages/" + sent["id"].(string) + "/contact-card"
	record := deletionBody(t, uiRegressionCall(chat, http.MethodGet, basicPath, peerToken, nil), http.StatusOK)
	if record["id"] != f.user.ID || record["username"] != f.user.Username || record["createdAt"] == nil ||
		record["emails"] != nil || record["phones"] != nil || record["address"] != nil || record["qrCode"] != nil {
		t.Fatal("the basic card did not preserve the sender's selected scope")
	}
	q.ClientMsgID, q.ContactCardDetails = newID(), &full
	result := uiRegressionCall(chat, http.MethodPost, sendPath, f.token, q)
	sent = deletionBody(t, result, http.StatusOK)
	id := sent["id"].(string)
	summary := f.user.DisplayName + "\n@" + f.user.Username
	if sent["senderId"] != f.user.ID || sent["contactCard"] != true || sent["text"] != summary ||
		strings.Contains(result.Body.String(), email) || strings.Contains(result.Body.String(), address) {
		t.Fatal("timeline did not expose the sender-bound public summary")
	}
	cardPath := "/api/messages/" + id + "/contact-card"
	for _, token := range []string{f.token, peerToken} {
		result = uiRegressionCall(chat, http.MethodGet, cardPath, token, nil)
		record = deletionBody(t, result, http.StatusOK)
		qr, _ := record["qrCode"].(string)
		code, err := f.nodes["directory"].openProfileCode(qr, "contact", "1")
		remaining := time.Until(time.Unix(code.Expires, 0))
		if record["id"] != f.user.ID || record["address"] != address || !strings.Contains(result.Body.String(), email) ||
			!strings.Contains(result.Body.String(), phone) || err != nil || code.Owner != f.user.ID ||
			remaining < 4*time.Minute || remaining > 5*time.Minute ||
			result.Header().Get("Cache-Control") != "no-store" {
			t.Fatal("original member did not receive the sender-authorized details")
		}
	}
	if denied := uiRegressionCall(chat, http.MethodGet, cardPath, outsiderToken, nil); denied.Code != 403 && denied.Code != 404 {
		t.Fatalf("outsider obtained the original contact card: HTTP %d", denied.Code)
	}
	source := deletionBody(t, uiRegressionCall(chat, http.MethodGet, "/api/messages/"+id, peerToken, nil), http.StatusOK)
	forwarder := *f
	forwarder.user, forwarder.token = peer, peerToken
	uiRegressionFriend(t, &forwarder, outsider, outsiderToken)
	destination := uiRegressionDirect(t, &forwarder, outsider)["id"].(string)
	admission := uiRegressionConversation(t, f, peer.ID, peerToken, destination).SendAdmission
	forward := sendPayload{ClientMsgID: newID(), Type: "forward", ForwardOfID: id,
		ForwardSourceVersion: source["contentVersion"].(string), ForwardAdmission: source["forwardAdmission"].(string),
		RestoreEpoch: "1", SendAdmission: admission}
	output := deletionBody(t, uiRegressionCall(chat, http.MethodPost, "/api/conversations/"+destination+"/messages",
		peerToken, forward), http.StatusOK)
	forwardID := output["id"].(string)
	result = uiRegressionCall(chat, http.MethodGet, "/api/messages/"+forwardID, outsiderToken, nil)
	output = deletionBody(t, result, http.StatusOK)
	if output["text"] != summary || output["contactCard"] != nil || output["forwarded"] != true ||
		strings.Contains(result.Body.String(), email) || strings.Contains(result.Body.String(), address) {
		t.Fatal("forward did not strip the original card grant")
	}
	deletionBody(t, uiRegressionCall(chat, http.MethodGet, "/api/messages/"+forwardID+"/contact-card", outsiderToken, nil), http.StatusNotFound)
	q.ClientMsgID, q.ContactCardDetails, q.Text = newID(), nil, contactCardPrefix+"forged\n@another"
	deletionBody(t, uiRegressionCall(chat, http.MethodPost, sendPath, f.token, q), http.StatusBadRequest)
	deletionBody(t, uiRegressionCall(chat, http.MethodDelete, "/api/messages/"+id, f.token, nil), http.StatusOK)
	deletionBody(t, uiRegressionCall(chat, http.MethodGet, cardPath, peerToken, nil), http.StatusNotFound)
}
