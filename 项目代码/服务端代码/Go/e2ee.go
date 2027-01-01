// JobsIM · Admission for signed, multi-recipient JWE messages.
package jobsim

import (
	"bytes"
	"encoding/json"
	"io"
	"net/http"
	"strings"
)

const maxEnvelopeBytes = 900 << 10
const jweHeader = `{"alg":"RSA-OAEP-256","enc":"A256GCM"}`

type encryptedRecipient struct {
	Header struct {
		KID string `json:"kid"`
	} `json:"header"`
	Key string `json:"encrypted_key"`
}
type encryptedBody struct {
	Protected  string               `json:"protected"`
	Recipients []encryptedRecipient `json:"recipients"`
	IV         string               `json:"iv"`
	Ciphertext string               `json:"ciphertext"`
	Tag        string               `json:"tag"`
}
type signedHeader struct {
	Alg  string `json:"alg"`
	Type string `json:"typ"`
	KID  string `json:"kid"`
	CID  string `json:"cid"`
	UID  string `json:"uid"`
	MID  string `json:"mid"`
}

// A second parse disallows duplicate and case-aliased field names. Signed
// bytes must have a single interpretation across every JSON implementation.
func joseJSON(data []byte, out any) bool {
	if len(data) == 0 || json.Unmarshal(data, out) != nil {
		return false
	}
	normalized, err := json.Marshal(out)
	if err != nil {
		return false
	}
	// JSON objects may arrive with different property ordering.
	dec := json.NewDecoder(bytes.NewReader(data))
	if !uniqueObject(dec, 0) {
		return false
	}
	var raw any
	if json.Unmarshal(data, &raw) != nil {
		return false
	}
	a, _ := json.Marshal(raw)
	if json.Unmarshal(normalized, &raw) != nil {
		return false
	}
	b, _ := json.Marshal(raw)
	return bytes.Equal(a, b)
}
func uniqueObject(dec *json.Decoder, level int) bool {
	if level > 5 {
		return false
	}
	token, err := dec.Token()
	if err != nil {
		return false
	}
	switch token {
	case json.Delim('{'):
		seen := map[string]bool{}
		for dec.More() {
			t, err := dec.Token()
			k, ok := t.(string)
			if err != nil || !ok || seen[k] {
				return false
			}
			seen[k] = true
			if !uniqueObject(dec, level+1) {
				return false
			}
		}
	case json.Delim('['):
		for dec.More() {
			if !uniqueObject(dec, level+1) {
				return false
			}
		}
	default:
		_, ok := token.(string)
		return ok
	}
	_, err = dec.Token()
	return err == nil
}
func requireEncryptedChat() error {
	return fail(422, "E2EE_REQUIRED", "Chat requires an authenticated end-to-end encrypted message. No plaintext fallback.")
}
func rejectUnsealedWrite(_ http.ResponseWriter, _ *http.Request) error { return requireEncryptedChat() }
func encryptedInput(q sendPayload) bool {
	return q.Type == "text" && q.AttachmentID == "" && q.ContactCardDetails == nil && q.ForwardOfID == "" && q.ForwardSources == nil && q.ForwardAdmission == "" && q.ForwardSourceVersion == "" && len(q.Text) <= maxEnvelopeBytes && strings.HasPrefix(q.Text, "JIM1.")
}
func verifyEnvelope(text, cid, user, mid string, roster deviceRoster) error {
	if len(roster.Missing) != 0 {
		return fail(409, "E2EE_KEYS_MISSING", "All participants need an approved device")
	}
	if len(text) > maxEnvelopeBytes || strings.Count(text, ".") != 3 {
		return requireEncryptedChat()
	}
	parts := strings.Split(text, ".")
	var h signedHeader
	if parts[0] != "JIM1" || len(parts[1]) > 2048 || !joseJSON(joseBytes(parts[1], 0), &h) || h.Alg != "RS256" || h.Type != "JIM1" || h.CID != cid || h.UID != user || h.MID != mid {
		return requireEncryptedChat()
	}
	expected := make(map[string]bool, len(roster.Items))
	var signer string
	for _, d := range roster.Items {
		if d.Status != "active" {
			continue
		}
		if d.KID == h.KID && d.UserID == user {
			signer = d.SigningKey
		}
		expected[d.KID] = true
	}
	if signer == "" || !signedBy(signer, parts[1]+"."+parts[2], parts[3]) {
		return fail(403, "E2EE_SIGNATURE_INVALID", "Use an approved signing device")
	}
	var body encryptedBody
	if !joseJSON(joseBytes(parts[2], 0), &body) || !validProtection(body.Protected) || joseBytes(body.IV, 12) == nil || joseBytes(body.Tag, 16) == nil {
		return requireEncryptedChat()
	}
	if b := joseBytes(body.Ciphertext, 0); len(b) == 0 || len(b) > 384<<10 {
		return requireEncryptedChat()
	}
	for _, r := range body.Recipients {
		if !expected[r.Header.KID] || joseBytes(r.Key, 256) == nil {
			return fail(409, "E2EE_ROSTER_CHANGED", "Recipient keys changed. Verify the current devices before sending.")
		}
		delete(expected, r.Header.KID)
	}
	if len(expected) != 0 {
		return fail(409, "E2EE_ROSTER_CHANGED", "The envelope must include every approved device")
	}
	return nil
}
func validProtection(encoded string) bool {
	return encoded == joseEncoding.EncodeToString([]byte(jweHeader))
}
func (a *App) admitEnvelope(r *http.Request, u User, q sendPayload) error {
	roster, err := a.currentDevices(r.Context(), u.ID, r.PathValue("id"))
	if err != nil {
		return err
	}
	return verifyEnvelope(q.Text, r.PathValue("id"), u.ID, q.ClientMsgID, roster)
}
func decodeChatRequest(r *http.Request, q *sendPayload) error {
	d := json.NewDecoder(http.MaxBytesReader(nil, r.Body, 1<<20))
	d.DisallowUnknownFields()
	if d.Decode(q) != nil || d.Decode(new(any)) != io.EOF {
		return fail(400, "INVALID_JSON", "Expected one bounded message")
	}
	return nil
}
