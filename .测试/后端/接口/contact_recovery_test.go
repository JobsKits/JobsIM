package jobsim

import (
	"encoding/base32"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"testing"
	"time"
)

func TestContactRecoveryMask(t *testing.T) {
	for input, expected := range map[string]string{"test@example.invalid": "t***@example.invalid", "t@example.invalid": "*@example.invalid", "ab@example.invalid": "a*@example.invalid"} {
		if got := maskedContact("email", input); got != expected || len(input) != len(got) {
			t.Fatal("mask must preserve length and hide the address")
		}
	}
}

func TestContactRecoveryCyclePG(t *testing.T) {
	for _, mode := range []string{"debug", "online"} {
		t.Run(mode, func(t *testing.T) { checkContactRecoveryCycle(t, mode) })
	}
}

func checkContactRecoveryCycle(t *testing.T, mode string) {
	f := newDeletionPG(t, 7)
	a := f.nodes["identity"]
	a.Config.DeploymentMode = mode
	var mu sync.Mutex
	type item struct{ address, purpose, state string }
	sent := map[string]item{}
	count := func() int { mu.Lock(); defer mu.Unlock(); return len(sent) }
	server := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		defer mu.Unlock()
		var body map[string]string
		if r.Header.Get("X-App-Id") != "mock-im" || r.Header.Get("Authorization") != "Bearer synthetic-only" || json.NewDecoder(r.Body).Decode(&body) != nil {
			w.WriteHeader(403)
			return
		}
		id := body["requestId"]
		row := sent[id]
		status := 200
		switch r.URL.Path {
		case "/v1/email/send":
			if body["method"] != "code" || r.Header.Get("Idempotency-Key") == "" {
				w.WriteHeader(400)
				return
			}
			id = newID()
			row = item{body["email"], body["purpose"], "pending"}
			status = 202
		case "/v1/email/verify":
			if row.state != "pending" || body["code"] != "000129" {
				w.WriteHeader(400)
				return
			}
			row.state = "verified"
		case "/v1/email/consume":
			if row.state != "verified" || row.address != body["email"] || row.purpose != body["purpose"] {
				w.WriteHeader(409)
				return
			}
			row.state = "consumed"
		default:
			w.WriteHeader(404)
			return
		}
		sent[id] = row
		respond(w, status, emailChallenge{id, row.purpose, "code", row.state, time.Now().Add(3 * time.Minute)})
	}))
	defer server.Close()
	a.Config.ContactBindingDelivery = &ContactBindingDelivery{JEV: &contactBindingProvider{AppID: "mock-im", Endpoint: server.URL, Token: "synthetic-only", client: server.Client()}}
	const addr = "owner@example.invalid"
	const root = "/api/auth/contact/"
	const binding = "/api/me/contact-bindings"
	post := func(path, token string, data any, status int) map[string]any {
		t.Helper()
		return deletionBody(t, deletionCall(a, path, token, data), status)
	}
	send := map[string]string{"purpose": "recover", "username": f.user.Username, "kind": "email", "value": addr}
	post(root+"send", "", send, 403)
	deletionExec(t, f.ctx, a, `UPDATE control.capabilities SET enabled=true WHERE name='email_otp'`)
	post(root+"send", "", send, 400)
	if count() != 0 {
		t.Fatal("delivered to an unbound address")
	}
	result := post(binding+"/challenges", f.token, map[string]string{"kind": "email", "value": addr}, 201)
	check := map[string]any{"challengeId": result["challengeId"], "code": "000129"}
	post(binding+"/verify", f.token, check, 200)
	options := post(root+"options", "", map[string]string{"username": f.user.Username}, 200)
	if list := options["email"].([]any); len(list) != 1 || list[0] != "o****@example.invalid" {
		t.Fatalf("incorrect hints %#v", options)
	}
	send["value"] = "other@example.invalid"
	post(root+"send", "", send, 400)
	if count() != 1 {
		t.Fatal("mismatched address triggered a delivery")
	}
	send["value"] = addr
	post(root+"send", "", send, 429)
	if count() != 1 {
		t.Fatal("cooldown allowed cross-purpose delivery")
	}
	advanceContactCooldown(t, a)
	result = post(root+"send", "", send, 201)
	check["challengeId"] = result["challengeId"]
	check["code"] = "000123"
	post(root+"verify", "", check, 400)
	check["code"] = "000129"
	proof := post(root+"verify", "", check, 200)["proof"]
	post(root+"verify", "", check, 400)
	reset := map[string]any{"proof": proof, "newPassword": "123"}
	post(root+"reset", "", reset, 400)
	reset["newPassword"] = "1234"
	if mode == "online" {
		post(root+"reset", "", reset, 400)
		reset["newPassword"] = "synthetic-new-password"
	}
	post(root+"reset", "", reset, 200)
	post(root+"reset", "", reset, 400)
	if !verifyPassword(pcHash(t, f.ctx, a, f.user.ID), reset["newPassword"].(string)) {
		t.Fatal("verified contact reset did not install the replacement password")
	}
	if got := uiRegressionCall(a, "GET", binding, f.token, nil); got.Code != 401 {
		t.Fatalf("session not revoked: %d", got.Code)
	}
}

func TestContactProofUnbindPG(t *testing.T) {
	f := newDeletionPG(t, 7)
	a := f.nodes["identity"]
	deletionExec(t, f.ctx, a, `UPDATE control.capabilities SET enabled=true WHERE name='email_otp'`)
	codes := make(chan string, 1)
	server := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		var d contactBindingTestDelivery
		if json.NewDecoder(r.Body).Decode(&d) != nil {
			w.WriteHeader(400)
			return
		}
		codes <- d.Code
		w.WriteHeader(202)
	}))
	defer server.Close()
	a.Config.ContactBindingDelivery = &ContactBindingDelivery{Email: &contactBindingProvider{Endpoint: server.URL, client: server.Client()}}
	verify := func(purpose, name, value string) string {
		t.Helper()
		out := deletionBody(t, deletionCall(a, "/api/auth/contact/send", "", contactIntent{name, purpose, "email", value}), 201)
		return deletionBody(t, deletionCall(a, "/api/auth/contact/verify", "", map[string]any{"challengeId": out["challengeId"], "code": <-codes}), 200)["proof"].(string)
	}
	const name = "verified_user"
	const address = "mail@example.invalid"
	proof := verify("register", name, address)
	register := func(name, proof string) string {
		t.Helper()
		w := deletionCall(a, "/api/auth/register", "", registerRequest{Username: name, EmailProof: proof, DeviceName: "fixture", RequestID: newID(), Password: "a-test-registration-password"})
		if w.Code != 200 && w.Code != 201 {
			t.Fatalf("register %d %s", w.Code, w.Body.String())
		}
		return deletionBody(t, w, w.Code)["token"].(string)
	}
	register("skip_user", "")
	wrong := deletionCall(a, "/api/auth/register", "", registerRequest{Username: "wrong_user", EmailProof: proof, RequestID: newID(), Password: "a-test-registration-password"})
	if wrong.Code < 400 {
		t.Fatal("cross-user proof accepted")
	}
	token := register(name, proof)
	unchanged := map[string]string{"kind": "email", "previousValue": address, "value": "mail@EXAMPLE.invalid", "operation": "replace"}
	deletionBody(t, uiRegressionCall(a, "PUT", "/api/me/profile-contact-details", token, unchanged), 200)
	advanceContactCooldown(t, a)
	pending := verify("recover", name, address)
	bad := map[string]string{"kind": "email", "previousValue": address, "value": "not-an-email", "operation": "replace"}
	deletionBody(t, uiRegressionCall(a, "PUT", "/api/me/profile-contact-details", token, bad), 400)
	if got := deletionCall(a, "/api/auth/contact/options", "", map[string]string{"username": name}); got.Code != 200 || !strings.Contains(got.Body.String(), "m***@example.invalid") {
		t.Fatal("invalid edit must roll back without losing the binding")
	}
	edit := map[string]string{"kind": "email", "previousValue": address, "value": "new@example.invalid", "operation": "replace"}
	deletionBody(t, uiRegressionCall(a, "PUT", "/api/me/profile-contact-details", token, edit), 200)
	w := deletionCall(a, "/api/auth/contact/reset", "", map[string]string{"proof": pending, "newPassword": "an-unrelated-fixture-password"})
	if w.Code < 400 {
		t.Fatal("edited address still usable")
	}
	w = deletionCall(a, "/api/auth/contact/options", "", map[string]string{"username": name})
	if w.Code != 200 || strings.Contains(w.Body.String(), "@") {
		t.Fatal("private data still considered verified")
	}
}

func TestContactSessionPasswordPG(t *testing.T) {
	f := newDeletionPG(t, 7)
	a := f.nodes["identity"]
	q := passwordChangeRequest{RequestID: newID(), DeviceID: f.q.DeviceID, RestoreEpoch: f.q.RestoreEpoch, Username: f.q.Username, NewPassword: "synthetic-password-new"}
	if deletionCall(a, "/api/auth/password-change", "", q).Code < 400 {
		t.Fatal("missing session accepted")
	}
	deletionBody(t, deletionCall(a, "/api/auth/password-change", f.token, q), 200)
}

func TestUserPasswordLifecyclePG(t *testing.T) {
	for _, mode := range []string{"debug", "online"} {
		t.Run(mode, func(t *testing.T) {
			f := newDeletionPG(t, 7)
			for _, node := range f.nodes {
				node.Config.DeploymentMode = mode
			}
			a := f.nodes["identity"]
			minimum := 15
			if mode == "debug" {
				minimum = 4
			}
			bootstrap := deletionBody(t, uiRegressionCall(f.nodes["control"], "GET", "/api/bootstrap", "", nil), 200)
			if bootstrap["registrationPasswordMinimum"] != float64(minimum) {
				t.Fatal("published password minimum differs from deployment mode")
			}
			post := func(path, token string, q any, want int) map[string]any {
				t.Helper()
				w := deletionCall(a, "/api/auth/"+path, token, q)
				if w.Code != want || (want == 400 && !strings.Contains(w.Body.String(), "INVALID_PASSWORD")) {
					t.Fatalf("%s got %d, expected %d and the appropriate password policy", path, w.Code, want)
				}
				return deletionBody(t, w, want)
			}
			login := func(password string) string {
				t.Helper()
				result := post("login", "", registerRequest{Username: f.user.Username, RequestID: newID(), DeviceName: "fixture", Password: password}, 200)
				return result["token"].(string)
			}
			short := strings.Repeat("界", minimum-1)
			q := passwordChangeRequest{RequestID: newID(), Username: f.user.Username, DeviceID: f.q.DeviceID, RestoreEpoch: f.q.RestoreEpoch, NewPassword: short}
			post("password-change", f.token, q, 400)
			q.NewPassword = short + "改"
			post("password-change", f.token, q, 200)
			if post("password-change-results", "", q, 200)["current"] != true {
				t.Fatal("original change could not be confirmed with the new password")
			}
			token := login(q.NewPassword)
			batch := post("recovery-codes", token, map[string]string{"requestId": newID(), "password": q.NewPassword}, 200)
			code := batch["codes"].([]any)[0].(string)
			recovery := map[string]string{"requestId": newID(), "username": f.user.Username, "code": code, "password": short}
			post("recover", "", recovery, 400)
			recovery["password"] = short + "找"
			post("recover", "", recovery, 200)
			recovery["requestId"] = newID()
			post("recover", "", recovery, 403)
			login(recovery["password"])

			grant := newID()
			pcExec(t, f.ctx, a, `INSERT INTO auth.reset_grants(id,user_id,purpose,credential_digest,issued_security_version,restore_epoch,expires_at,state,issue_request_id)
SELECT $1,id,'password_reset',$2,security_version,1,now()+interval '5 minutes','active',$3 FROM auth.users WHERE id=$4`, newID(), keyedDigest(a.Config.Key, "password-reset-grant", []byte(grant)), newID(), f.user.ID)
			reset := map[string]string{"requestId": newID(), "username": f.user.Username, "grant": grant, "password": short}
			post("reset-password", "", reset, 400)
			reset["password"] = short + "重"
			post("reset-password", "", reset, 200)
			reset["requestId"] = newID()
			post("reset-password", "", reset, 403)
			login(reset["password"])
		})
	}
}

func TestDebugManagedPasswordMinimumPG(t *testing.T) {
	for _, role := range []string{"admin", "teacher"} {
		t.Run(role, func(t *testing.T) {
			f := newDeletionPG(t, 7)
			a := f.nodes["identity"]
			a.Config.DeploymentMode = "debug"
			if role == "admin" {
				pcExec(t, f.ctx, a, `UPDATE auth.users SET admin=true WHERE id=$1`, f.user.ID)
			} else {
				pcExec(t, f.ctx, a, `UPDATE auth.users SET host_teacher_id=$2 WHERE id=$1`, f.user.ID, newID())
			}
			change := passwordChangeRequest{RequestID: newID(), Username: f.user.Username, DeviceID: f.q.DeviceID, RestoreEpoch: f.q.RestoreEpoch, NewPassword: "1234"}
			deletionBody(t, deletionCall(a, "/api/auth/password-change", f.token, change), 400)
			batch := deletionBody(t, deletionCall(a, "/api/auth/recovery-codes", f.token, map[string]string{"requestId": newID(), "password": f.q.Password}), 200)
			recover := map[string]string{"requestId": newID(), "username": f.user.Username, "code": "wrong", "password": "1234"}
			deletionBody(t, deletionCall(a, "/api/auth/recover", "", recover), 403)
			recover["code"] = batch["codes"].([]any)[0].(string)
			deletionBody(t, deletionCall(a, "/api/auth/recover", "", recover), 400)
			if !verifyPassword(pcHash(t, f.ctx, a, f.user.ID), f.q.Password) {
				t.Fatal("short password replaced the managed account credential")
			}
		})
	}
}

// Exercises expiry, five-attempt limits and concurrent proof redemption against
// the same production SQL used by the identity service, without a mail sender.
func TestContactChallengeLimitsPG(t *testing.T) {
	f := newDeletionPG(t, 7)
	a := f.nodes["identity"]
	deletionExec(t, f.ctx, a, `UPDATE control.capabilities SET enabled=true WHERE name='email_otp'`)
	const endpoint = "/api/auth/contact/verify"
	const code = "012345"
	issue := func() string {
		t.Helper()
		id := newID()
		target, err := a.seal("fixture@example.invalid", "contact-proof:"+id)
		if err != nil {
			t.Fatal(err)
		}
		deletionExec(t, f.ctx, a, `INSERT INTO auth.contact_proofs(id,purpose,name_digest,kind,destination,restore_epoch,remote_id,code_digest,expires_at) VALUES($1,'register',$2,'email',$3,$4,'',$5,now()+interval '5 minutes')`, id, a.proofName(f.user.Username), target, f.q.RestoreEpoch, keyedDigest(a.Config.Key, "contact-proof:"+id, []byte(code)))
		return id
	}
	verify := func(id, value string) int {
		return deletionCall(a, endpoint, "", map[string]string{"challengeId": id, "code": value}).Code
	}
	expired := issue()
	deletionExec(t, f.ctx, a, `UPDATE auth.contact_proofs SET expires_at=now()-interval '1 second' WHERE id=$1`, expired)
	if verify(expired, code) != 400 {
		t.Fatal("expired code accepted")
	}
	locked := issue()
	for i := 0; i < 5; i++ {
		if verify(locked, "012346") != 400 {
			t.Fatal("invalid code accepted")
		}
	}
	if verify(locked, code) != 400 {
		t.Fatal("locked challenge still active")
	}
	active := issue()
	deletionExec(t, f.ctx, a, `UPDATE control.capabilities SET enabled=false WHERE name='email_otp'`)
	if verify(active, code) != 403 {
		t.Fatal("verification succeeded while disabled")
	}
	deletionExec(t, f.ctx, a, `UPDATE control.capabilities SET enabled=true WHERE name='email_otp'`)
	results := make(chan int, 2)
	for i := 0; i < 2; i++ {
		go func() { results <- verify(active, code) }()
	}
	first, second := <-results, <-results
	if !(first == 200 && second == 400 || first == 400 && second == 200) {
		t.Fatalf("expected exactly one proof issuance: %d %d", first, second)
	}
}

func TestContactProviderContract(t *testing.T) {
	for _, status := range []int{429, 200, 202, 302} {
		provider := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			respond(w, status, emailChallenge{newID(), "unrelated", "code", "pending", time.Now().Add(3 * time.Minute)})
		}))
		p := contactBindingProvider{AppID: "test", Endpoint: provider.URL, client: provider.Client()}
		_, err := p.emailOperation(t.Context(), "send", newID(), "jobsim_bind", map[string]string{"email": "fixture@example.invalid"})
		provider.Close()
		if err == nil {
			t.Fatalf("unexpected response accepted: %d", status)
		}
		if status == 429 && err.(*apiError).Status != 429 {
			t.Fatal("lost upstream rate limit")
		}
	}
}

func TestContactAdminSwitchPG(t *testing.T) {
	for _, capability := range []string{"email_otp", "sms_otp", "registration_captcha"} {
		t.Run(capability, func(t *testing.T) { checkContactAdminSwitch(t, capability) })
	}
}
func checkContactAdminSwitch(t *testing.T, capability string) {
	f := newDeletionPG(t, 7)
	identity, control := f.nodes["identity"], f.nodes["control"]
	endpoint := "/api/capabilities/" + capability
	assertEnabled := func(enabled bool) {
		t.Helper()
		data := deletionBody(t, uiRegressionCall(control, http.MethodGet, "/api/bootstrap", "", nil), 200)
		if data["features"].(map[string]any)[capability] != enabled {
			t.Fatal("bootstrap switch out of sync")
		}
	}
	assertEnabled(false)
	id := newID()
	body := map[string]any{"requestId": id, "enabled": true, "expectedVersion": "1"}
	update := func() int { return uiRegressionCall(control, http.MethodPut, endpoint, f.token, body).Code }
	if update() != 403 {
		t.Fatal("non-admin updated capability")
	}
	deletionExec(t, f.ctx, identity, `UPDATE auth.users SET admin=true WHERE id=$1`, f.user.ID)
	factor := newID()
	secret := []byte(randomToken(24))
	ciphertext, err := identity.seal(base32.StdEncoding.WithPadding(base32.NoPadding).EncodeToString(secret), "mfa:"+factor+":"+f.user.ID)
	if err != nil {
		t.Fatal(err)
	}
	deletionExec(t, f.ctx, identity, `INSERT INTO auth.mfa_factors(id,user_id,secret_ciphertext,last_accepted_step) VALUES($1,$2,$3,-1)`, factor, f.user.ID, ciphertext)
	if update() != 403 {
		t.Fatal("authorization missing")
	}
	step := map[string]any{"action": "capability.update", "targetId": capability, "requestId": id, "payload": body}
	deletionBody(t, deletionCall(identity, "/api/auth/step-up", f.token, step), 403)
	step["otp"] = totpCode(secret, time.Now().Unix()/30)
	body["stepUpId"] = deletionBody(t, deletionCall(identity, "/api/auth/step-up", f.token, step), 200)["authorizationId"]
	deletionBody(t, uiRegressionCall(control, http.MethodPut, endpoint, f.token, body), 200)
	assertEnabled(true)
	caps := deletionBody(t, uiRegressionCall(control, http.MethodGet, "/api/capabilities", f.token, nil), 200)
	if caps["versions"].(map[string]any)[capability] != "2" || caps["features"].(map[string]any)[capability] != true {
		t.Fatal("admin view missing active switch")
	}
	if update() != 200 {
		t.Fatal("non-idempotent capability result")
	}
}
