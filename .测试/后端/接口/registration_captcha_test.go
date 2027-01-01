package jobsim

import (
	"bytes"
	"encoding/base64"
	"encoding/json"
	"image/png"
	"net/http"
	"net/http/httptest"
	"testing"
)

func advanceContactCooldown(t *testing.T, a *App) {
	t.Helper()
	deletionExec(t, t.Context(), a, `UPDATE auth.contact_send_deadlines SET retry_at=retry_at-interval '61 seconds'`)
}

func TestContactRegistrationCaptchaPG(t *testing.T) {
	f := newDeletionPG(t, 7)
	a := f.nodes["identity"]
	const path = "/api/auth/captcha"
	issue := func(previous string) string {
		t.Helper()
		result := deletionBody(t, deletionCall(a, path, "", map[string]string{"previousId": previous}), 201)
		data, err := base64.StdEncoding.DecodeString(result["imageBase64"].(string))
		if err != nil || len(result) != 3 {
			t.Fatal("unexpected image contract")
		}
		config, err := png.DecodeConfig(bytes.NewReader(data))
		if err != nil || config.Width != 176 || config.Height != 60 {
			t.Fatal("unreadable captcha")
		}
		id := result["captchaId"].(string)
		// Use a known answer only in this isolated DB. The API never returns it.
		deletionExec(t, f.ctx, a, `UPDATE auth.registration_captchas SET code_digest=$1 WHERE id=$2`, keyedDigest(a.Config.Key, "registration-captcha:"+id, []byte("01357")), id)
		return id
	}
	if deletionCall(a, path, "", map[string]string{}).Code != 403 {
		t.Fatal("captcha should be off")
	}
	deletionExec(t, f.ctx, a, `UPDATE control.capabilities SET enabled=true WHERE name='registration_captcha'`)
	register := func(name, id, value, req string) int {
		t.Helper()
		return deletionCall(a, "/api/auth/register", "", registerRequest{Username: name, RequestID: req, Password: "fixture-account-password", DeviceName: "Test", CaptchaID: id, CaptchaCode: value}).Code
	}
	old := issue("")
	next := issue(old)
	if register("missing_code", "", "", newID()) != 400 || register("old_code", old, "01357", newID()) != 400 {
		t.Fatal("missing or refreshed code passed")
	}
	if register("test_bad", next, "invalid", newID()) != 400 || register("test_bad", next, "01357", newID()) != 400 {
		t.Fatal("wrong code reusable")
	}
	expired := issue("")
	deletionExec(t, f.ctx, a, `UPDATE auth.registration_captchas SET expires_at=clock_timestamp()-interval '1 second' WHERE id=$1`, expired)
	if register("test_expired", expired, "01357", newID()) != 400 {
		t.Fatal("expired code accepted")
	}
	id, req := issue(""), newID()
	for range 2 {
		if status := register("valid_code", id, "01357", req); status != 200 && status != 201 {
			t.Fatalf("registration/retry: %d", status)
		}
	}
	if register("other_test", id, "01357", newID()) != 400 {
		t.Fatal("captcha replay accepted")
	}
}

func TestContactCaptchaConcurrentPG(t *testing.T) {
	f := newDeletionPG(t, 7)
	a := f.nodes["identity"]
	deletionExec(t, f.ctx, a, `UPDATE control.capabilities SET enabled=true WHERE name IN ('registration_captcha','email_otp')`)
	legacy := map[string]string{"username": "old_client", "kind": "email", "value": "owner@example.com", "purpose": "register"}
	if deletionCall(a, "/api/auth/contact/send", "", legacy).Code != 403 {
		t.Fatal("legacy pre-registration delivery should be disabled with captcha")
	}
	challenge := deletionBody(t, deletionCall(a, "/api/auth/captcha", "", map[string]string{}), 201)
	id := challenge["captchaId"].(string)
	deletionExec(t, f.ctx, a, `UPDATE auth.registration_captchas SET code_digest=$1 WHERE id=$2`, keyedDigest(a.Config.Key, "registration-captcha:"+id, []byte("04231")), id)
	results := make(chan int, 2)
	for _, username := range []string{"first_user", "second_user"} {
		go func() {
			q := registerRequest{Username: username, Password: "fixture-account-password", RequestID: newID(), DeviceName: "Test", CaptchaID: id, CaptchaCode: "04231"}
			results <- deletionCall(a, "/api/auth/register", "", q).Code
		}()
	}
	first, second := <-results, <-results
	if first == 400 {
		first, second = second, first
	}
	if (first != 200 && first != 201) || second != 400 {
		t.Fatal("expected a single registration", first, second)
	}
}

func TestContactRecoveryChannelPG(t *testing.T) {
	f := newDeletionPG(t, 7)
	control := f.nodes["control"]
	check := func(want bool) {
		t.Helper()
		data := deletionBody(t, uiRegressionCall(control, "GET", "/api/bootstrap", "", nil), 200)
		if data["features"].(map[string]any)["sms_recovery"] != want {
			t.Fatal("SMS recovery must require both the switch and a real provider")
		}
	}
	check(false)
	deletionExec(t, f.ctx, control, `UPDATE control.capabilities SET enabled=true WHERE name='sms_otp'`)
	check(false)
	control.Config.ContactBindingDelivery = &ContactBindingDelivery{Phone: &contactBindingProvider{Endpoint: "https://sms.example.invalid"}}
	check(true)
	deletionExec(t, f.ctx, control, `UPDATE control.capabilities SET enabled=false WHERE name='sms_otp'`)
	check(false)
}

func TestContactSMSOnlyPG(t *testing.T) {
	f := newDeletionPG(t, 7)
	a := f.nodes["identity"]
	deletionExec(t, f.ctx, a, `UPDATE control.capabilities SET enabled=true WHERE name='sms_otp'`)
	sms := make(chan contactBindingTestDelivery, 4)
	server := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		var d contactBindingTestDelivery
		if json.NewDecoder(r.Body).Decode(&d) != nil {
			w.WriteHeader(400)
			return
		}
		sms <- d
		w.WriteHeader(202)
	}))
	defer server.Close()
	a.Config.ContactBindingDelivery = &ContactBindingDelivery{Phone: &contactBindingProvider{Endpoint: server.URL, client: server.Client()}}
	const path = "/api/me/contact-bindings"
	const phone = "+12025550172"
	value := map[string]string{"kind": "phone", "value": phone}
	responses := make(chan *httptest.ResponseRecorder, 2)
	for range 2 {
		go func() { responses <- uiRegressionCall(a, "POST", path+"/challenges", f.token, value) }()
	}
	first, second := <-responses, <-responses
	if first.Code == 429 {
		first, second = second, first
	}
	if first.Code != 201 || second.Code != 429 || len(sms) != 1 {
		t.Fatal("non-atomic send", first.Code, second.Code, len(sms))
	}
	receipt := <-sms
	verify := map[string]string{"challengeId": receipt.ChallengeID, "code": "arbitrary"}
	if uiRegressionCall(a, "POST", path+"/verify", f.token, verify).Code != 400 {
		t.Fatal("non-code accepted by real adapter")
	}
	verify["code"] = receipt.Code
	deletionBody(t, uiRegressionCall(a, "POST", path+"/verify", f.token, verify), 200)
	recovery := map[string]string{"username": f.user.Username, "kind": "phone", "value": phone, "purpose": "recover"}
	options := deletionBody(t, deletionCall(a, "/api/auth/contact/options", "", map[string]string{"username": f.user.Username}), 200)
	if len(options["phone"].([]any)) != 1 || len(options["email"].([]any)) != 0 {
		t.Fatal("SMS-only options missing")
	}
	if deletionCall(a, "/api/auth/contact/send", "", recovery).Code != 429 {
		t.Fatal("binding cooldown bypassed by recovery")
	}
	advanceContactCooldown(t, a)
	deletionBody(t, deletionCall(a, "/api/auth/contact/send", "", recovery), 201)
	receipt = <-sms
	verify = map[string]string{"challengeId": receipt.ChallengeID, "code": receipt.Code}
	proof := deletionBody(t, deletionCall(a, "/api/auth/contact/verify", "", verify), 200)["proof"]
	reset := map[string]any{"proof": proof, "newPassword": "SMS-fixture-new-password"}
	deletionExec(t, f.ctx, a, `UPDATE control.capabilities SET enabled=(name='email_otp') WHERE name IN ('email_otp','sms_otp')`)
	if deletionCall(a, "/api/auth/contact/reset", "", reset).Code != 400 {
		t.Fatal("disabled channel used")
	}
	deletionExec(t, f.ctx, a, `UPDATE control.capabilities SET enabled=true WHERE name='sms_otp'`)
	deletionBody(t, deletionCall(a, "/api/auth/contact/reset", "", reset), 200)
}

func TestContactSMSPreviewAndLimitsPG(t *testing.T) {
	f := newDeletionPG(t, 7)
	a := f.nodes["identity"]
	const root = "/api/me/contact-bindings"
	const phone = "+12025550131"
	value := map[string]string{"kind": "phone", "value": phone}
	send := func() int { return uiRegressionCall(a, "POST", root+"/challenges", f.token, value).Code }
	if send() != 403 {
		t.Fatal("SMS should start disabled")
	}
	deletionExec(t, f.ctx, a, `UPDATE control.capabilities SET enabled=true WHERE name='sms_otp'`)
	challenge := deletionBody(t, uiRegressionCall(a, "POST", root+"/challenges", f.token, value), 201)
	if challenge["simulated"] != true {
		t.Fatal("missing simulation label")
	}
	retry := uiRegressionCall(a, "POST", root+"/challenges", f.token, map[string]string{"kind": "phone", "value": "+12025550132"})
	if retry.Code != 429 || retry.Header().Get("Retry-After") == "" {
		t.Fatal("owner cooldown missing", retry.Code)
	}
	verify := map[string]any{"challengeId": challenge["challengeId"], "code": "测试xyz#"}
	got := deletionBody(t, uiRegressionCall(a, "POST", root+"/verify", f.token, verify), 200)
	if got["simulated"] != true || len(got["phone"].([]any)) != 0 {
		t.Fatal("simulation granted identity")
	}
	if uiRegressionCall(a, "POST", root+"/verify", f.token, verify).Code != 400 {
		t.Fatal("simulation replay")
	}
	profile := deletionBody(t, uiRegressionCall(a, "GET", "/api/me/profile-contact-details", f.token, nil), 200)
	if profile["phones"].([]any)[0] != phone {
		t.Fatal("missing private phone")
	}
	options := deletionBody(t, deletionCall(a, "/api/auth/contact/options", "", map[string]string{"username": f.user.Username}), 200)
	if len(options["phone"].([]any)) != 0 {
		t.Fatal("unverified phone exposed for recovery")
	}
	advanceContactCooldown(t, a)
	if send() != 201 {
		t.Fatal("cooldown did not expire")
	}
}
