package jobsim

import (
	"bytes"
	"crypto"
	"crypto/aes"
	"crypto/cipher"
	"crypto/rand"
	"crypto/rsa"
	"crypto/sha256"
	"crypto/x509"
	"encoding/json"
	"net/http"
	"strings"
	"testing"
)

type testEndpoint struct {
	publicDevice
	encryption, signing *rsa.PrivateKey
}

func (p testEndpoint) sign(t *testing.T, s string) string {
	digest := sha256.Sum256([]byte(s))
	sig, e := rsa.SignPKCS1v15(rand.Reader, p.signing, crypto.SHA256, digest[:])
	if e != nil {
		t.Fatal(e)
	}
	return joseEncoding.EncodeToString(sig)
}
func makeEndpoint(t *testing.T, user string) testEndpoint {
	gen := func() (*rsa.PrivateKey, string) {
		k, err := rsa.GenerateKey(rand.Reader, 2048)
		if err != nil {
			t.Fatal(err)
		}
		der, err := x509.MarshalPKIXPublicKey(&k.PublicKey)
		if err != nil {
			t.Fatal(err)
		}
		return k, joseEncoding.EncodeToString(der)
	}
	p := testEndpoint{}
	p.encryption, p.EncryptionKey = gen()
	p.signing, p.SigningKey = gen()
	p.UserID = user
	p.Status = "active"
	hash := sha256.Sum256(joseBytes(p.SigningKey, 0))
	p.KID = joseEncoding.EncodeToString(hash[:])
	p.Proof = p.sign(t, "JobsIM-device-v1\n"+user+"\n"+p.EncryptionKey+"\n"+p.SigningKey)
	return p
}
func (p testEndpoint) seal(t *testing.T, cid, mid, plain string, devices ...testEndpoint) string {
	b64 := joseEncoding.EncodeToString
	cek, iv := make([]byte, 32), make([]byte, 12)
	rand.Read(cek)
	rand.Read(iv)
	b, _ := aes.NewCipher(cek)
	g, _ := cipher.NewGCM(b)
	body := encryptedBody{Protected: b64([]byte(jweHeader)), IV: b64(iv)}
	sealed := g.Seal(nil, iv, []byte(plain), []byte(body.Protected))
	body.Ciphertext, body.Tag = b64(sealed[:len(plain)]), b64(sealed[len(plain):])
	for _, target := range devices {
		key, err := rsa.EncryptOAEP(sha256.New(), rand.Reader, &target.encryption.PublicKey, cek, nil)
		if err != nil {
			t.Fatal(err)
		}
		r := encryptedRecipient{Key: b64(key)}
		r.Header.KID = target.KID
		body.Recipients = append(body.Recipients, r)
	}
	h, _ := json.Marshal(signedHeader{"RS256", "JIM1", p.KID, cid, p.UserID, mid})
	v, _ := json.Marshal(body)
	signed := b64(h) + "." + b64(v)
	return "JIM1." + signed + "." + p.sign(t, signed)
}
func (p testEndpoint) open(t *testing.T, wire string) string {
	var body encryptedBody
	if !joseJSON(joseBytes(strings.Split(wire, ".")[2], 0), &body) {
		t.Fatal("missing envelope")
	}
	for _, r := range body.Recipients {
		if r.Header.KID != p.KID {
			continue
		}
		cek, err := rsa.DecryptOAEP(sha256.New(), rand.Reader, p.encryption, joseBytes(r.Key, 256), nil)
		if err != nil {
			t.Fatal(err)
		}
		b, _ := aes.NewCipher(cek)
		g, _ := cipher.NewGCM(b)
		plain, err := g.Open(nil, joseBytes(body.IV, 12), append(joseBytes(body.Ciphertext, 0), joseBytes(body.Tag, 16)...), []byte(body.Protected))
		if err != nil {
			t.Fatal(err)
		}
		return string(plain)
	}
	return ""
}
func TestE2EEEnvelope(t *testing.T) {
	a, b, c := makeEndpoint(t, newID()), makeEndpoint(t, newID()), makeEndpoint(t, newID())
	cid, mid := newID(), newID()
	body := "私聊与群聊测试 🔐"
	roster := deviceRoster{Items: []publicDevice{a.publicDevice, b.publicDevice, c.publicDevice}}
	wire := a.seal(t, cid, mid, body, a, b, c)
	if err := verifyEnvelope(wire, cid, a.UserID, mid, roster); err != nil {
		t.Fatal(err)
	}
	if b.open(t, wire) != body || c.open(t, wire) != body || a.open(t, wire) != body {
		t.Fatal("device round trip")
	}
	for _, s := range []string{body, "JIM1." + body, wire + "!", a.seal(t, cid, mid, body, a, b), a.seal(t, cid, mid, body, a, b, c, b), a.seal(t, newID(), mid, body, a, b, c), a.seal(t, cid, newID(), body, a, b, c), b.seal(t, cid, mid, body, a, b, c)} {
		if verifyEnvelope(s, cid, a.UserID, mid, roster) == nil {
			t.Fatal("accepted an invalid envelope")
		}
	}
	// Even an otherwise valid, signed envelope must have one unambiguous interpretation.
	parts := strings.Split(wire, ".")
	header := string(joseBytes(parts[1], 0))
	for _, invalid := range []string{strings.Replace(header, "{", "{\"alg\":\"RS256\",", 1), strings.Replace(header, "\"alg\"", "\"ALG\"", 1), strings.Replace(header, "{", "{\"extra\":\"x\",", 1)} {
		input := joseEncoding.EncodeToString([]byte(invalid)) + "." + parts[2]
		if verifyEnvelope("JIM1."+input+"."+a.sign(t, input), cid, a.UserID, mid, roster) == nil {
			t.Fatal("ambiguous signed header")
		}
	}
	if !initialFeatures["e2ee"] || editableCapabilities["e2ee"] {
		t.Fatal("mandatory policy")
	}
}
func TestE2EEPGDirectAndGroup(t *testing.T) {
	f := newDeletionPG(t, 7)
	peer, pt := uiRegressionPeer(t, f)
	other, ot := uiRegressionPeer(t, f)
	uiRegressionFriend(t, f, peer, pt)
	uiRegressionFriend(t, f, other, ot)
	chat := f.nodes["message"]
	a, b, c, second := makeEndpoint(t, f.user.ID), makeEndpoint(t, peer.ID), makeEndpoint(t, other.ID), makeEndpoint(t, f.user.ID)
	post := func(token, path string, v any, status int) map[string]any {
		t.Helper()
		res := uiRegressionCall(chat, http.MethodPost, path, token, v)
		if res.Code != status {
			t.Fatalf("POST %s got %d want %d: %.190s", path, res.Code, status, res.Body.String())
		}
		if status != 200 {
			return nil
		}
		return deletionBody(t, res, 200)
	}
	register := func(p testEndpoint, token, state string) {
		t.Helper()
		d := post(token, "/api/e2ee/devices", map[string]string{"encryptionKey": p.EncryptionKey, "signingKey": p.SigningKey, "proof": p.Proof}, 200)
		if d["status"] != state || d["kid"] != p.KID {
			t.Fatal("unexpected enrollment state")
		}
	}
	register(a, f.token, "active")
	register(a, f.token, "active")
	register(second, f.token, "pending")
	register(b, pt, "active")
	auth := func(action string, key testEndpoint, status int) {
		s := "JobsIM-authorize-v1\n" + a.UserID + "\n" + a.KID + "\n" + second.KID + "\n" + action + "\n" + second.EncryptionKey
		post(f.token, "/api/e2ee/authorize", map[string]string{"kid": a.KID, "target": second.KID, "action": action, "proof": key.sign(t, s)}, status)
	}
	auth("approve", second, 403)
	auth("approve", a, 200)
	register(second, f.token, "active")
	direct := uiRegressionDirect(t, f, peer)["id"].(string)
	group := deletionBody(t, uiRegressionCall(f.nodes["conversation"], "POST", "/api/conversations", f.token, map[string]any{"kind": "group", "contactSelection": true, "requestId": newID(), "memberIds": []string{peer.ID, other.ID}}), 200)["id"].(string)
	for _, cid := range []string{direct, group} {
		path := "/api/conversations/" + cid
		devices := []testEndpoint{a, b, second}
		q := sendPayload{ClientMsgID: newID(), Type: "text", Text: "only endpoints read this sentence", RestoreEpoch: "1", SendAdmission: uiRegressionConversation(t, f, a.UserID, f.token, cid).SendAdmission}
		post(f.token, path+"/messages", q, 422)
		post(f.token, path+"/message-results", q, 422)
		original := q.Text
		if cid == group {
			q.Text = a.seal(t, cid, q.ClientMsgID, original, devices...)
			post(f.token, path+"/messages", q, 409)
			register(c, ot, "active")
			devices = append(devices, c)
		}
		roster := deletionBody(t, uiRegressionCall(chat, "GET", path+"/e2ee", f.token, nil), 200)
		if len(roster["items"].([]any)) != len(devices) {
			t.Fatal("missing public device")
		}
		q.Text = a.seal(t, cid, q.ClientMsgID, original, devices...)
		sent := post(f.token, path+"/messages", q, 200)
		if post(f.token, path+"/message-results", q, 200)["id"] != sent["id"] {
			t.Fatal("wrong replay result")
		}
		if post(f.token, path+"/messages", q, 200)["id"] != sent["id"] {
			t.Fatal("duplicate retry")
		}
		favorite := "/api/messages/" + sent["id"].(string) + "/favorite"
		deletionBody(t, uiRegressionCall(chat, "PUT", favorite, pt, nil), 200)
		favorites := uiRegressionCall(chat, "GET", "/api/favorites?conversationId="+cid, pt, nil)
		if favorites.Code != 200 || !bytes.Contains(favorites.Body.Bytes(), []byte(q.Text)) || bytes.Contains(favorites.Body.Bytes(), []byte(original)) {
			t.Fatal("favorite must carry original ciphertext only")
		}
		var stored string
		if err := chat.DB.QueryRow(f.ctx, "SELECT text FROM message.messages WHERE id=$1", sent["id"]).Scan(&stored); err != nil || stored != q.Text || strings.Contains(stored, original) {
			t.Fatal("database did not preserve only envelope")
		}
		history := uiRegressionCall(chat, "GET", path+"/messages", pt, nil)
		if history.Code != 200 || bytes.Contains(history.Body.Bytes(), []byte(original)) || !strings.Contains(history.Body.String(), stored) {
			t.Fatal("history projection")
		}
		for _, d := range devices {
			if d.open(t, stored) != original {
				t.Fatal("unreadable")
			}
		}
		if uiRegressionCall(chat, "PATCH", "/api/messages/"+sent["id"].(string), f.token, map[string]string{"text": original, "expectedVersion": "1", "requestId": newID()}).Code != 422 {
			t.Fatal("accepted unsealed edit")
		}
	}
	// A member who leaves loses both discovery and the next content key.
	groupPath := "/api/conversations/" + group
	deletionBody(t, uiRegressionCall(f.nodes["conversation"], "DELETE", groupPath+"/members/"+other.ID+"?membershipGeneration=1", ot, nil), 200)
	if uiRegressionCall(chat, "GET", groupPath+"/e2ee", ot, nil).Code == 200 {
		t.Fatal("former member still has access to key directory")
	}
	next := sendPayload{ClientMsgID: newID(), Type: "text", RestoreEpoch: "1", SendAdmission: uiRegressionConversation(t, f, a.UserID, f.token, group).SendAdmission}
	next.Text = a.seal(t, group, next.ClientMsgID, "members only", a, b, c, second)
	post(f.token, groupPath+"/messages", next, 409)
	next.Text = a.seal(t, group, next.ClientMsgID, "members only", a, b, second)
	post(f.token, groupPath+"/messages", next, 200)
	if c.open(t, next.Text) != "" {
		t.Fatal("former member received new group key")
	}
	if uiRegressionCall(chat, "GET", "/api/search?q=private", f.token, nil).Code != 422 {
		t.Fatal("server-side message search still enabled")
	}
	auth("revoke", a, 200)
	register(second, f.token, "revoked")
	auth("approve", a, 409)
	uid := newID()
	q := sendPayload{ClientMsgID: uid, Type: "text", RestoreEpoch: "1", SendAdmission: uiRegressionConversation(t, f, a.UserID, f.token, direct).SendAdmission}
	q.Text = a.seal(t, direct, uid, "new", a, b, second)
	post(f.token, "/api/conversations/"+direct+"/messages", q, 409)
	q.Text = a.seal(t, direct, uid, "new", a, b)
	post(f.token, "/api/conversations/"+direct+"/messages", q, 200)
	if second.open(t, q.Text) != "" {
		t.Fatal("revoked device received a new key")
	}
	for _, path := range []string{"/api/media", "/api/media/video-uploads"} {
		if uiRegressionCall(f.nodes["media"], "POST", path, f.token, nil).Code != 422 {
			t.Fatal("unsealed upload accepted")
		}
	}
}
