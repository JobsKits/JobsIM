// JobsIM CLI · Only wire envelopes enter the Outbox. A device keeps two
// independent RSA keys in separate system vault slots, including on WinCred.
package main

import (
	"crypto"
	"crypto/aes"
	"crypto/cipher"
	"crypto/rand"
	"crypto/rsa"
	"crypto/sha256"
	"crypto/x509"
	"database/sql"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"net/url"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"unicode/utf8"
)

var wire64 = base64.RawURLEncoding.Strict()

const protectedHeader = `{"alg":"RSA-OAEP-256","enc":"A256GCM"}`
const fileMark = "\x00JIMFILE1."

type chatDevice struct {
	User   string `json:"userId"`
	ID     string `json:"kid"`
	Enc    string `json:"encryptionKey"`
	Sign   string `json:"signingKey"`
	Proof  string `json:"proof"`
	Status string `json:"status"`
}
type chatIdentity struct {
	chatDevice
	box, sign *rsa.PrivateKey
	verified  map[string]verifiedRoster
}
type verifiedRoster struct {
	store    *localStore
	snapshot string
	devices  []chatDevice
}
type chatHeader struct {
	Alg  string `json:"alg"`
	Type string `json:"typ"`
	Kid  string `json:"kid"`
	CID  string `json:"cid"`
	UID  string `json:"uid"`
	MID  string `json:"mid"`
}
type chatRecipient struct {
	Header struct {
		Kid string `json:"kid"`
	} `json:"header"`
	Key string `json:"encrypted_key"`
}
type chatBody struct {
	Protected  string          `json:"protected"`
	Recipients []chatRecipient `json:"recipients"`
	IV         string          `json:"iv"`
	Content    string          `json:"ciphertext"`
	Tag        string          `json:"tag"`
}

func un64(s string) []byte {
	b, err := wire64.DecodeString(s)
	if err != nil || wire64.EncodeToString(b) != s {
		return nil
	}
	return b
}
func chatSign(k *rsa.PrivateKey, s string) (string, error) {
	hash := sha256.Sum256([]byte(s))
	v, err := rsa.SignPKCS1v15(rand.Reader, k, crypto.SHA256, hash[:])
	return wire64.EncodeToString(v), err
}
func chatPublic(value string) *rsa.PublicKey {
	raw, err := x509.ParsePKIXPublicKey(un64(value))
	k, ok := raw.(*rsa.PublicKey)
	if err != nil || !ok || k.N.BitLen() != 2048 || k.E != 65537 {
		return nil
	}
	return k
}
func (d chatDevice) verify(text, proof string) bool {
	k := chatPublic(d.Sign)
	h := sha256.Sum256([]byte(text))
	return k != nil && rsa.VerifyPKCS1v15(k, crypto.SHA256, h[:], un64(proof)) == nil
}
func (d chatDevice) registration() string {
	return "JobsIM-device-v1\n" + d.User + "\n" + d.Enc + "\n" + d.Sign
}
func (d chatDevice) valid() bool {
	h := sha256.Sum256(un64(d.Sign))
	return d.ID == wire64.EncodeToString(h[:]) && d.Enc != d.Sign && chatPublic(d.Enc) != nil && d.verify(d.registration(), d.Proof)
}
func deviceKey(slot string) (*rsa.PrivateKey, error) {
	v, err := openCredentialVault(fingerprint(slot))
	if err != nil {
		return nil, err
	}
	raw, err := v.Read()
	if errors.Is(err, errVaultNotFound) {
		k, e := rsa.GenerateKey(rand.Reader, 2048)
		if e != nil {
			return nil, e
		}
		encoded := wire64.EncodeToString(x509.MarshalPKCS1PrivateKey(k))
		if e = v.Write([]byte(encoded)); e != nil {
			return nil, e
		}
		raw, err = v.Read()
	}
	if err != nil {
		return nil, err
	}
	return x509.ParsePKCS1PrivateKey(un64(string(raw)))
}
func identityFor(user string, box, sign *rsa.PrivateKey) (*chatIdentity, error) {
	pub, err := x509.MarshalPKIXPublicKey(&box.PublicKey)
	if err != nil {
		return nil, err
	}
	signer, err := x509.MarshalPKIXPublicKey(&sign.PublicKey)
	if err != nil {
		return nil, err
	}
	h := sha256.Sum256(signer)
	d := chatDevice{User: user, Enc: wire64.EncodeToString(pub), Sign: wire64.EncodeToString(signer), ID: wire64.EncodeToString(h[:])}
	d.Proof, err = chatSign(sign, d.registration())
	return &chatIdentity{chatDevice: d, box: box, sign: sign, verified: make(map[string]verifiedRoster)}, err
}
func (c *client) registerChat() error {
	if c.store == nil || c.user == "" {
		return errors.New("E2EE: sign in first")
	}
	if c.keys == nil || c.keys.User != c.user {
		slot := "JobsIM/CLI/JIM1/" + c.store.identity.ConnectionProfile + "/" + c.deployment + "/" + c.user
		box, err := deviceKey(slot + "/box")
		if err != nil {
			return err
		}
		sign, err := deviceKey(slot + "/sign")
		if err != nil {
			return err
		}
		if c.keys, err = identityFor(c.user, box, sign); err != nil {
			return err
		}
	}
	d := c.keys
	var ack chatDevice
	if err := c.call("POST", "/api/e2ee/devices", map[string]string{"encryptionKey": d.Enc, "signingKey": d.Sign, "proof": d.Proof}, &ack); err != nil {
		return err
	}
	if ack.User != d.User || ack.ID != d.ID || ack.Enc != d.Enc || !ack.valid() {
		return errors.New("E2EE: inconsistent registration")
	}
	d.Status = ack.Status
	if ack.Status != "active" {
		return fmt.Errorf("E2EE: %s · %s", terminalText(d.Status), d.ID)
	}
	return nil
}

func (c *client) chatDevices(cmd, args string) error {
	if err := c.registerChat(); err != nil {
		return err
	}
	var list struct {
		Items []chatDevice `json:"items"`
	}
	if err := c.call("GET", "/api/e2ee/devices", nil, &list); err != nil {
		return err
	}
	for _, d := range list.Items {
		if d.User != c.user || !d.valid() {
			return errors.New("E2EE: invalid device")
		}
		if cmd == "devices" {
			fmt.Println(d.ID, terminalText(d.Status), map[bool]string{true: "(local)"}[d.ID == c.keys.ID])
			continue
		}
		if d.ID == strings.TrimSpace(args) && d.ID != c.keys.ID {
			action := strings.TrimSuffix(cmd, "-device")
			proof, err := chatSign(c.keys.sign, "JobsIM-authorize-v1\n"+c.user+"\n"+c.keys.ID+"\n"+d.ID+"\n"+action+"\n"+d.Enc)
			if err != nil {
				return err
			}
			clear(c.keys.verified)
			return c.call("POST", "/api/e2ee/authorize", map[string]string{"kid": c.keys.ID, "target": d.ID, "action": action, "proof": proof}, nil)
		}
	}
	if cmd != "devices" {
		return errors.New("E2EE: supply the exact fingerprint of another device")
	}
	return nil
}
func (c *client) chatRoster(cid, verified string) (targets []chatDevice, failure error) {
	// A rejected or changed directory invalidates offline eligibility. A failed
	// connection may only preserve the last list in this signed-in session.
	defer func() {
		var transport *url.Error
		if failure != nil && c.keys != nil && !errors.As(failure, &transport) {
			delete(c.keys.verified, cid)
		}
	}()
	if err := c.registerChat(); err != nil {
		return nil, err
	}
	var roster struct {
		Items   []chatDevice `json:"items"`
		Missing []string     `json:"missing"`
	}
	if err := c.call("GET", "/api/conversations/"+url.PathEscape(cid)+"/e2ee", nil, &roster); err != nil {
		return nil, err
	}
	if len(roster.Missing) > 0 {
		return nil, errors.New("E2EE: a participant has no approved device")
	}
	var room struct {
		ID      string   `json:"id"`
		Members []string `json:"memberIds"`
	}
	var raw string
	if err := c.store.db.QueryRow("SELECT payload FROM conversations WHERE epoch=? AND id=?", c.epoch, cid).Scan(&raw); err != nil || json.Unmarshal([]byte(raw), &room) != nil || room.ID != cid {
		return nil, errors.New("E2EE: sync membership first")
	}
	members := map[string]bool{}
	for _, m := range room.Members {
		members[m] = false
	}
	ids := []string{}
	seen := map[string]bool{}
	for _, d := range roster.Items {
		if _, ok := members[d.User]; !ok || d.Status != "active" || !d.valid() || seen[d.ID] {
			return nil, errors.New("E2EE: invalid recipient list")
		}
		members[d.User] = true
		seen[d.ID] = true
		ids = append(ids, d.User+"="+d.ID)
	}
	for _, found := range members {
		if !found {
			return nil, errors.New("E2EE: incomplete device list")
		}
	}
	if !seen[c.keys.ID] {
		return nil, errors.New("E2EE: local key missing")
	}
	sort.Strings(ids)
	code := fingerprint(strings.Join(ids, "\n"))
	var old string
	key := "jim1.roster." + cid
	err := c.store.db.QueryRow("SELECT value FROM metadata WHERE key=?", key).Scan(&old)
	if err != nil && err != sql.ErrNoRows {
		return nil, err
	}
	if (old != "" && old != code || verified != "") && verified != code {
		return nil, fmt.Errorf("E2EE: %s · %s · verify-devices %s %s", tr("请与参与者核对指纹", "verify fingerprints with participants"), strings.Join(ids, ", "), cid, code)
	}
	if old != code {
		if _, err = c.store.db.Exec("INSERT INTO metadata(key,value) VALUES(?,?) ON CONFLICT(key) DO UPDATE SET value=excluded.value", key, code); err != nil {
			return nil, err
		}
	}
	for _, d := range roster.Items {
		if err := c.keepSigningDevice(d); err != nil {
			return nil, err
		}
	}
	c.keys.verified[cid] = verifiedRoster{store: c.store, snapshot: fingerprint(raw), devices: roster.Items}
	return roster.Items, nil
}

func (c *client) offlineTargets(cid string, cause error) []chatDevice {
	var transport *url.Error
	if !errors.As(cause, &transport) || c.keys == nil || c.keys.Status != "active" || c.keys.User != c.user ||
		c.store.epoch != c.epoch || c.store.identity.DeploymentID != c.deployment || c.store.identity.UserID != c.user {
		return nil
	}
	last, ok := c.keys.verified[cid]
	if !ok || last.store != c.store || c.store.syncReady() != nil {
		return nil
	}
	var raw string
	err := c.store.db.QueryRow("SELECT payload FROM conversations WHERE epoch=? AND id=?", c.epoch, cid).Scan(&raw)
	if err != nil || fingerprint(raw) != last.snapshot {
		return nil
	}
	return last.devices
}

// Recheck the signed, immutable recipient list before any new POST on retry.
func (c *client) verifyRetryTargets(p pending) error {
	targets, err := c.chatRoster(p.ConversationID, "")
	if err != nil {
		return err
	}
	parts := strings.Split(p.Text, ".")
	var body chatBody
	if len(parts) != 4 || json.Unmarshal(un64(parts[2]), &body) != nil || len(body.Recipients) != len(targets) {
		return errors.New("E2EE: recipient list changed, original retained")
	}
	ids := map[string]bool{}
	for _, target := range targets {
		ids[target.ID] = true
	}
	for _, target := range body.Recipients {
		if !ids[target.Header.Kid] {
			return errors.New("E2EE: recipient list changed, original retained")
		}
		delete(ids, target.Header.Kid)
	}
	return nil
}
func (c *client) keepSigningDevice(d chatDevice) error {
	raw, _ := json.Marshal(d)
	_, err := c.store.db.Exec("INSERT INTO metadata(key,value) VALUES(?,?) ON CONFLICT(key) DO NOTHING", "jim1.sign."+d.ID, string(raw))
	return err
}
func (k *chatIdentity) seal(cid, mid, text string, roster []chatDevice) (string, error) {
	if len(text) == 0 || !utf8.ValidString(text) || len(text) > 384<<10 || len(roster) == 0 {
		return "", errors.New("E2EE: invalid payload")
	}
	encode := wire64.EncodeToString
	cek, iv := make([]byte, 32), make([]byte, 12)
	rand.Read(cek)
	rand.Read(iv)
	b, err := aes.NewCipher(cek)
	if err != nil {
		return "", err
	}
	g, err := cipher.NewGCM(b)
	if err != nil {
		return "", err
	}
	body := chatBody{Protected: encode([]byte(protectedHeader)), IV: encode(iv)}
	sealed := g.Seal(nil, iv, []byte(text), []byte(body.Protected))
	body.Content, body.Tag = encode(sealed[:len(text)]), encode(sealed[len(text):])
	for _, d := range roster {
		if !d.valid() || d.Status != "active" {
			return "", errors.New("E2EE: invalid target")
		}
		wrapped, err := rsa.EncryptOAEP(sha256.New(), rand.Reader, chatPublic(d.Enc), cek, nil)
		if err != nil {
			return "", err
		}
		recipient := chatRecipient{Key: encode(wrapped)}
		recipient.Header.Kid = d.ID
		body.Recipients = append(body.Recipients, recipient)
	}
	head, _ := json.Marshal(chatHeader{"RS256", "JIM1", k.ID, cid, k.User, mid})
	payload, _ := json.Marshal(body)
	token := encode(head) + "." + encode(payload)
	sig, err := chatSign(k.sign, token)
	wire := "JIM1." + token + "." + sig
	if len(wire) > 900<<10 {
		return "", errors.New("E2EE: envelope too large")
	}
	return wire, err
}
func (c *client) signer(kid string) (d chatDevice) {
	if c.keys != nil && kid == c.keys.ID {
		return c.keys.chatDevice
	}
	if c.store == nil || len(un64(kid)) != 32 {
		return
	}
	var raw string
	if err := c.store.db.QueryRow("SELECT value FROM metadata WHERE key=?", "jim1.sign."+kid).Scan(&raw); err == nil {
		if json.Unmarshal([]byte(raw), &d) == nil && d.ID == kid && d.valid() {
			return d
		}
		return chatDevice{}
	}
	if c.call("GET", "/api/e2ee/keys/"+url.PathEscape(kid), nil, &d) != nil || d.ID != kid || !d.valid() {
		return chatDevice{}
	}
	if c.keepSigningDevice(d) != nil {
		return chatDevice{}
	}
	return d
}
func (c *client) openChat(m cacheMessage, wire string) (string, bool) {
	if c.keys == nil || c.keys.User != c.user || len(wire) > 900<<10 || strings.Count(wire, ".") != 3 {
		return "", false
	}
	parts := strings.Split(wire, ".")
	var h chatHeader
	var b chatBody
	if parts[0] != "JIM1" || json.Unmarshal(un64(parts[1]), &h) != nil || h.Alg != "RS256" || h.Type != "JIM1" || h.CID != m.ConversationID || h.UID != m.SenderID || h.MID != m.ClientMsgID {
		return "", false
	}
	d := c.signer(h.Kid)
	if d.User != h.UID || !d.verify(parts[1]+"."+parts[2], parts[3]) || json.Unmarshal(un64(parts[2]), &b) != nil {
		return "", false
	}
	var header struct{ Alg, Enc string }
	nonce, tag := un64(b.IV), un64(b.Tag)
	if json.Unmarshal(un64(b.Protected), &header) != nil || header.Alg != "RSA-OAEP-256" || header.Enc != "A256GCM" || len(nonce) != 12 || len(tag) != 16 {
		return "", false
	}
	for _, r := range b.Recipients {
		if r.Header.Kid != c.keys.ID {
			continue
		}
		key, err := rsa.DecryptOAEP(sha256.New(), rand.Reader, c.keys.box, un64(r.Key), nil)
		if err != nil || len(key) != 32 {
			return "", false
		}
		block, err := aes.NewCipher(key)
		if err != nil {
			return "", false
		}
		g, err := cipher.NewGCM(block)
		if err != nil {
			return "", false
		}
		p, err := g.Open(nil, nonce, append(un64(b.Content), tag...), []byte(b.Protected))
		return string(p), err == nil && utf8.Valid(p)
	}
	return "", false
}
func (c *client) visibleChat(items []json.RawMessage) []json.RawMessage {
	out := make([]json.RawMessage, 0, len(items))
	for _, raw := range items {
		var m cacheMessage
		var obj map[string]json.RawMessage
		var body string
		if json.Unmarshal(raw, &m) != nil || json.Unmarshal(raw, &obj) != nil || json.Unmarshal(obj["text"], &body) != nil || body == "" {
			out = append(out, raw)
			continue
		}
		if strings.HasPrefix(body, "JIM1.") {
			plain, ok := c.openChat(m, body)
			if !ok {
				body = tr("[此设备无法验证或解密]", "[Not verified or unavailable on this device]")
			} else if strings.HasPrefix(plain, fileMark) {
				var file struct{ Name, Caption string }
				_ = json.Unmarshal([]byte(plain[len(fileMark):]), &file)
				body = "[🔒 " + terminalText(file.Name) + "] " + terminalText(file.Caption)
			} else {
				body = plain
			}
		} else if !strings.HasPrefix(m.ClientMsgID, "jobsim-call:") {
			body = tr("[未加密旧记录] ", "[Legacy] ") + body
		}
		obj["text"], _ = json.Marshal(body)
		v, _ := json.Marshal(obj)
		out = append(out, v)
	}
	return out
}
func (c *client) searchLocal(q, cid string) error {
	c.lookup = nil
	if c.store == nil || c.store.identity.UserID != c.user || c.store.identity.DeploymentID != c.deployment || c.store.epoch != c.epoch {
		return errors.New("E2EE: no matching local account")
	}
	if q == "" || len(q) > 256 || !utf8.ValidString(q) {
		return errors.New("search TEXT [ | CONVERSATION_ID]")
	}
	if err := c.store.syncReady(); err != nil {
		return err
	}
	rows, err := c.store.db.Query("SELECT id FROM conversations WHERE epoch=? AND (?='' OR id=?)", c.epoch, cid, cid)
	if err != nil {
		return err
	}
	var ids []string
	for rows.Next() {
		var v string
		if err = rows.Scan(&v); err != nil {
			rows.Close()
			return err
		}
		ids = append(ids, v)
	}
	rows.Close()
	if err = rows.Err(); err != nil {
		return err
	}
	var hits []json.RawMessage
	for _, id := range ids {
		records, err := c.store.history(id)
		if err != nil {
			return err
		}
		for _, raw := range c.visibleChat(records) {
			var item struct {
				Text                        string
				Deleted, ContentUnavailable bool
			}
			if json.Unmarshal(raw, &item) == nil && !item.Deleted && !item.ContentUnavailable && strings.Contains(strings.ToLower(item.Text), strings.ToLower(q)) {
				hits = append(hits, raw)
			}
		}
	}
	return printJSON(map[string]any{"source": "local", "items": hits})
}
func (c *client) sealedFile(args string) error {
	cid, path, ok := strings.Cut(args, " | ")
	if !ok {
		return errors.New("send-file CONVERSATION_ID | PATH")
	}
	f, err := os.Open(path)
	if err != nil {
		return err
	}
	defer f.Close()
	b, err := readLimited(f, 256<<10)
	if err != nil {
		return err
	}
	if len(b) == 0 {
		return errors.New("empty attachment")
	}
	raw, err := json.Marshal(map[string]string{"name": filepath.Base(path), "mime": "application/octet-stream", "data": wire64.EncodeToString(b), "caption": ""})
	if err != nil {
		return err
	}
	return c.queueAndSend(pending{ConversationID: cid, Text: fileMark + string(raw), Type: "text"})
}

func (c *client) isSealedIntent(p pending) bool {
	if c.keys == nil || p.Type != "text" || p.AttachmentID != "" || p.ForwardOfID != "" || !strings.HasPrefix(p.Text, "JIM1.") {
		return false
	}
	_, valid := c.openChat(cacheMessage{ConversationID: p.ConversationID, ClientMsgID: p.ClientMsgID, SenderID: p.UserID}, p.Text)
	return valid
}

func (c *client) saveSealedFile(args string) error {
	mid, path, ok := strings.Cut(args, " | ")
	if !ok || !syncUUIDPattern.MatchString(mid) {
		return errors.New("save-file MESSAGE_ID | PATH")
	}
	var item struct {
		cacheMessage
		Text                        string
		Deleted, ContentUnavailable bool
	}
	if err := c.call("GET", "/api/messages/"+mid, nil, &item); err != nil {
		return err
	}
	if item.ID != mid || item.Deleted || item.ContentUnavailable {
		return errors.New("file unavailable")
	}
	plain, ok := c.openChat(item.cacheMessage, item.Text)
	var file struct{ Data string }
	if !ok || !strings.HasPrefix(plain, fileMark) || json.Unmarshal([]byte(plain[len(fileMark):]), &file) != nil {
		return errors.New("invalid encrypted file")
	}
	data := un64(file.Data)
	if len(data) == 0 || len(data) > 256<<10 {
		return errors.New("invalid file length")
	}
	dest, err := os.OpenFile(path, os.O_CREATE|os.O_EXCL|os.O_WRONLY, 0600)
	if err != nil {
		return err
	}
	_, err = dest.Write(data)
	return errors.Join(err, dest.Close())
}
