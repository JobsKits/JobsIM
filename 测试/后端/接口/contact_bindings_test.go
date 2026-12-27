// contact_bindings_test.go
// JobsIM
// Created by Jobs on 2026年11月27日，星期五.
package jobsim

import (
	"context"
	"encoding/json"
	"encoding/pem"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"sync"
	"testing"
	"time"
)

func TestContactBindingDeliveryChecksTLSAndRefusesRedirect(t *testing.T) {
	deliveries := make(chan contactBindingTestDelivery, 1)
	const token = "owned-test-provider-token"
	provider := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/redirect" {
			http.Redirect(w, r, "/send", http.StatusTemporaryRedirect)
			return
		}
		var received contactBindingTestDelivery
		if r.URL.Path != "/send" || r.Header.Get("Authorization") != "Bearer "+token || json.NewDecoder(r.Body).Decode(&received) != nil ||
			r.Header.Get("Idempotency-Key") != received.ChallengeID {
			w.WriteHeader(http.StatusBadRequest)
			return
		}
		deliveries <- received
		w.WriteHeader(http.StatusAccepted)
	}))
	defer provider.Close()
	configFile := filepath.Join(t.TempDir(), "delivery.json")
	ca := pem.EncodeToMemory(&pem.Block{Type: "CERTIFICATE", Bytes: provider.Certificate().Raw})
	write := func(endpoint string) {
		t.Helper()
		raw, _ := json.Marshal(ContactBindingDelivery{Email: &contactBindingProvider{Endpoint: endpoint, Token: token, CAPEM: string(ca)}})
		if err := os.WriteFile(configFile, raw, 0600); err != nil {
			t.Fatal(err)
		}
	}
	write(provider.URL + "/send")
	config, err := LoadContactBindingDelivery(configFile)
	if err != nil {
		t.Fatal(err)
	}
	id, expiry := newID(), time.Now().UTC().Add(time.Minute)
	if err = config.provider("email").send(context.Background(), "email", "First@example.invalid", id, "041627", expiry); err != nil {
		t.Fatal(err)
	}
	received := <-deliveries
	if received.Destination != "First@example.invalid" || received.Code != "041627" ||
		received.ChallengeID != id || received.Purpose != "profile_contact_binding" || !received.ExpiresAt.Equal(expiry) {
		t.Fatal("delivery did not contain the exact private binding challenge")
	}
	write(provider.URL + "/redirect")
	config, err = LoadContactBindingDelivery(configFile)
	if err != nil {
		t.Fatal(err)
	}
	if config.provider("email").send(context.Background(), "email", "First@example.invalid", id, "041627", expiry) == nil {
		t.Fatal("configured provider redirect was followed")
	}
}

type contactBindingTestDelivery struct {
	ChallengeID string    `json:"challengeId"`
	Destination string    `json:"destination"`
	Code        string    `json:"code"`
	Purpose     string    `json:"purpose"`
	ExpiresAt   time.Time `json:"expiresAt"`
}

func TestContactBindingsPreserveLegacyPrimaryAndVerifyOwnerInPG(t *testing.T) {
	f := newDeletionPG(t, 7)
	a := f.nodes["identity"]
	deletionExec(t, f.ctx, a, `UPDATE control.capabilities SET enabled=true WHERE name IN ('email_otp','sms_otp')`)
	peer, peerToken := uiRegressionPeer(t, f)
	legacy := "Owner@example.invalid"
	sealed, err := a.seal(legacy, "profile-contact:"+a.Config.DeploymentID+":"+f.user.ID+":email")
	if err != nil {
		t.Fatal(err)
	}
	deletionExec(t, f.ctx, a, `INSERT INTO auth.contact_bindings(user_id,kind,value_ciphertext,verified_at) VALUES($1,'email',$2,now())`, f.user.ID, sealed)
	var codes sync.Map
	provider := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		var delivered contactBindingTestDelivery
		if json.NewDecoder(r.Body).Decode(&delivered) != nil {
			w.WriteHeader(http.StatusBadRequest)
			return
		}
		codes.Store(delivered.ChallengeID, delivered.Code)
		w.WriteHeader(http.StatusAccepted)
	}))
	defer provider.Close()
	channel := &contactBindingProvider{Endpoint: provider.URL, Token: "owned-test-provider-token", client: provider.Client()}
	a.Config.ContactBindingDelivery = &ContactBindingDelivery{Email: channel, Phone: channel}
	const endpoint = "/api/me/contact-bindings"
	issue := func(token, kind, value string) map[string]string {
		t.Helper()
		advanceContactCooldown(t, a)
		out := deletionBody(t, uiRegressionCall(a, "POST", endpoint+"/challenges", token, map[string]string{"kind": kind, "value": value}), 201)
		id := out["challengeId"].(string)
		code, ok := codes.Load(id)
		if !ok || len(out) != 2 {
			t.Fatal("challenge proof escaped or provider did not receive it")
		}
		return map[string]string{"challengeId": id, "code": code.(string)}
	}
	results := func(token string, proof map[string]string, status int) map[string]any {
		t.Helper()
		return deletionBody(t, uiRegressionCall(a, "POST", endpoint+"/verify", token, proof), status)
	}
	additional := issue(f.token, "email", "second@example.invalid")
	before := deletionBody(t, uiRegressionCall(a, "GET", endpoint, f.token, nil), 200)["email"].([]any)
	if len(before) != 1 || before[0].(map[string]any)["value"] != legacy {
		t.Fatal("legacy item lost or unverified value exposed")
	}
	results(peerToken, additional, 400)
	after := results(f.token, additional, 200)["email"].([]any)
	if len(after) != 2 || after[0].(map[string]any)["isPrimary"] != true || after[1].(map[string]any)["isPrimary"] != false {
		t.Fatal("confirmed addition replaced the original primary")
	}
	results(f.token, additional, 200)
	duplicate := issue(peerToken, "email", "owner@example.invalid")
	results(peerToken, duplicate, 409)
	if got := deletionBody(t, uiRegressionCall(a, "GET", endpoint, peerToken, nil), 200)["email"].([]any); len(got) != 0 {
		t.Fatal("verified duplicate created a binding for another owner")
	}
	remove := func(token, kind, value string) {
		t.Helper()
		deletionBody(t, uiRegressionCall(a, "PUT", "/api/me/profile-contact-details", token,
			map[string]string{"operation": "remove", "kind": kind, "value": value}), 200)
	}
	remove(f.token, "email", legacy)
	promoted := deletionBody(t, uiRegressionCall(a, "GET", endpoint, f.token, nil), 200)["email"].([]any)
	if len(promoted) != 1 || promoted[0].(map[string]any)["value"] != "second@example.invalid" || promoted[0].(map[string]any)["isPrimary"] != true {
		t.Fatal("removing the primary address did not preserve the next verified item")
	}
	remove(f.token, "email", "second@example.invalid")
	results(f.token, additional, 400)
	if got := deletionBody(t, uiRegressionCall(a, "GET", endpoint, f.token, nil), 200)["email"].([]any); len(got) != 0 {
		t.Fatal("removed email was restored by replay")
	}
	phone := issue(peerToken, "phone", "+16505550190")
	if got := results(peerToken, phone, 200)["phone"].([]any); len(got) != 1 {
		t.Fatal("phone confirmation didn't create its own verified entry")
	}
	concurrentTarget := "concurrent@example.invalid"
	first := issue(f.token, "email", concurrentTarget)
	second := issue(peerToken, "email", concurrentTarget)
	statuses := make(chan int, 2)
	for token, proof := range map[string]map[string]string{f.token: first, peerToken: second} {
		go func() {
			statuses <- uiRegressionCall(a, "POST", endpoint+"/verify", token, proof).Code
		}()
	}
	statusCounts := map[int]int{<-statuses: 1}
	statusCounts[<-statuses]++
	if statusCounts[http.StatusOK] != 1 || statusCounts[http.StatusConflict] != 1 {
		t.Fatalf("concurrent confirmation assigned the same target more than once: %v", statusCounts)
	}
	tx, err := a.DB.Begin(f.ctx)
	if err != nil {
		t.Fatal(err)
	}
	defer tx.Rollback(f.ctx)
	if err = clearAccountContactBindings(f.ctx, tx, peer.ID); err != nil {
		t.Fatal(err)
	}
	if err = tx.Commit(f.ctx); err != nil {
		t.Fatal(err)
	}
	if got := deletionBody(t, uiRegressionCall(a, "GET", endpoint, peerToken, nil), 200)["phone"].([]any); len(got) != 0 {
		t.Fatal("erasure retained a contact method")
	}
}
