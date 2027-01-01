// JobsIM · Device public keys. Private keys never enter the message service.
package jobsim

import (
	"context"
	"crypto"
	"crypto/rsa"
	"crypto/sha256"
	"crypto/x509"
	"encoding/base64"
	"errors"
	"net/http"

	"github.com/jackc/pgx/v5"
)

func init() {
	migrations["message"] += `CREATE TABLE IF NOT EXISTS message.e2ee_devices(
 kid text PRIMARY KEY, user_id uuid NOT NULL, encryption_key text UNIQUE NOT NULL,
 signing_key text UNIQUE NOT NULL, proof text NOT NULL, status text NOT NULL CHECK(status IN ('active','pending','revoked')),
 created_at timestamptz NOT NULL DEFAULT now(), changed_at timestamptz NOT NULL DEFAULT now());
 CREATE INDEX IF NOT EXISTS e2ee_by_user ON message.e2ee_devices(user_id,status);`
}

var joseEncoding = base64.RawURLEncoding.Strict()

type publicDevice struct {
	UserID        string `json:"userId"`
	KID           string `json:"kid"`
	EncryptionKey string `json:"encryptionKey"`
	SigningKey    string `json:"signingKey"`
	Proof         string `json:"proof"`
	Status        string `json:"status"`
}
type deviceRoster struct {
	Items   []publicDevice `json:"items"`
	Missing []string       `json:"missing"`
}

const deviceColumns = "user_id::text,kid,encryption_key,signing_key,proof,status"

func (a *App) e2eeRoutes(h func(string, func(http.ResponseWriter, *http.Request) error)) {
	h("POST /api/e2ee/devices", a.registerPublicDevice)
	h("POST /api/e2ee/authorize", a.authorizeDevice)
	h("GET /api/e2ee/devices", a.deviceRoster)
	h("GET /api/conversations/{id}/e2ee", a.deviceRoster)
	h("GET /api/e2ee/keys/{kid}", a.deviceSigningKey)
}

func joseBytes(value string, size int) []byte {
	if size > 0 && len(value) != joseEncoding.EncodedLen(size) {
		return nil
	}
	b, err := joseEncoding.DecodeString(value)
	if err != nil || len(b) == 0 || joseEncoding.EncodeToString(b) != value {
		return nil
	}
	return b
}
func deviceRSA(encoded string) *rsa.PublicKey {
	if len(encoded) > 512 {
		return nil
	}
	p, err := x509.ParsePKIXPublicKey(joseBytes(encoded, 0))
	k, ok := p.(*rsa.PublicKey)
	if err != nil || !ok || k.E != 65537 || k.N.BitLen() != 2048 || k.N.Bit(0) != 1 {
		return nil
	}
	return k
}
func signedBy(key, input, signature string) bool {
	pub := deviceRSA(key)
	digest := sha256.Sum256([]byte(input))
	return pub != nil && rsa.VerifyPKCS1v15(pub, crypto.SHA256, digest[:], joseBytes(signature, 256)) == nil
}
func (d publicDevice) validRegistration() bool {
	return deviceRSA(d.EncryptionKey) != nil && d.EncryptionKey != d.SigningKey &&
		signedBy(d.SigningKey, "JobsIM-device-v1\n"+d.UserID+"\n"+d.EncryptionKey+"\n"+d.SigningKey, d.Proof)
}
func scanDevice(row pgx.Row) (publicDevice, error) {
	var d publicDevice
	err := row.Scan(&d.UserID, &d.KID, &d.EncryptionKey, &d.SigningKey, &d.Proof, &d.Status)
	if errors.Is(err, pgx.ErrNoRows) {
		return d, fail(404, "E2EE_KEY_UNKNOWN", "Unknown device key")
	}
	return d, err
}

// Device enrollment and revocation run under the same exclusive admission fence
// as membership changes. Only the first key may bootstrap an account.
func (a *App) registerPublicDevice(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	var q struct {
		EncryptionKey string `json:"encryptionKey"`
		SigningKey    string `json:"signingKey"`
		Proof         string `json:"proof"`
	}
	if err = decode(r, &q); err != nil {
		return err
	}
	d := publicDevice{UserID: u.ID, EncryptionKey: q.EncryptionKey, SigningKey: q.SigningKey, Proof: q.Proof}
	if !d.validRegistration() {
		return fail(400, "E2EE_REGISTRATION_INVALID", "Invalid device keys or ownership proof")
	}
	sum := sha256.Sum256(joseBytes(d.SigningKey, 0))
	d.KID = joseEncoding.EncodeToString(sum[:])
	ctx := r.Context()
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	if _, err = tx.Exec(ctx, "SELECT pg_advisory_xact_lock(hashtextextended($1,0))", "jobsim-device:"+u.ID); err != nil {
		return err
	}
	var count int
	if err = tx.QueryRow(ctx, "SELECT count(*) FROM message.e2ee_devices WHERE user_id=$1 AND status <> 'revoked'", u.ID).Scan(&count); err != nil {
		return err
	}
	if count < 32 {
		_, err = tx.Exec(ctx, `INSERT INTO message.e2ee_devices(user_id,kid,encryption_key,signing_key,proof,status)
   SELECT $1::uuid,$2,$3,$4,$5, CASE WHEN EXISTS(SELECT 1 FROM message.e2ee_devices WHERE user_id=$1) THEN 'pending' ELSE 'active' END
   WHERE NOT EXISTS(SELECT 1 FROM message.e2ee_devices WHERE signing_key=$3 OR encryption_key=$4) ON CONFLICT DO NOTHING`, u.ID, d.KID, d.EncryptionKey, d.SigningKey, d.Proof)
		if err != nil {
			return err
		}
	}
	stored, err := scanDevice(tx.QueryRow(ctx, "SELECT "+deviceColumns+" FROM message.e2ee_devices WHERE kid=$1", d.KID))
	if err != nil || stored.UserID != d.UserID || stored.EncryptionKey != d.EncryptionKey || stored.SigningKey != d.SigningKey {
		return fail(409, "E2EE_DEVICE_CONFLICT", "Device quota exceeded or public key already bound")
	}
	if err = tx.Commit(ctx); err != nil {
		return err
	}
	w.Header().Set("Cache-Control", "no-store")
	respond(w, 200, stored)
	return nil
}

func (a *App) authorizeDevice(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	var q struct {
		KID    string `json:"kid"`
		Target string `json:"target"`
		Action string `json:"action"`
		Proof  string `json:"proof"`
	}
	if err = decode(r, &q); err != nil {
		return err
	}
	if q.KID == q.Target || (q.Action != "approve" && q.Action != "revoke") {
		return fail(400, "E2EE_DEVICE_ACTION", "Invalid authorization action")
	}
	ctx := r.Context()
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	var signer, targetKey, state string
	err = tx.QueryRow(ctx, `SELECT a.signing_key,b.encryption_key,b.status FROM message.e2ee_devices a JOIN message.e2ee_devices b ON a.user_id=b.user_id
 WHERE a.user_id=$1 AND a.kid=$2 AND a.status='active' AND b.kid=$3 FOR UPDATE OF a,b`, u.ID, q.KID, q.Target).Scan(&signer, &targetKey, &state)
	if err != nil || !signedBy(signer, "JobsIM-authorize-v1\n"+u.ID+"\n"+q.KID+"\n"+q.Target+"\n"+q.Action+"\n"+targetKey, q.Proof) {
		return fail(403, "E2EE_DEVICE_PROOF_REQUIRED", "Approval requires an active device on this account")
	}
	status := "revoked"
	if q.Action == "approve" {
		if state == "revoked" {
			return fail(409, "E2EE_DEVICE_REVOKED", "A revoked device cannot return")
		}
		status = "active"
	}
	if _, err = tx.Exec(ctx, "UPDATE message.e2ee_devices SET status=$1,changed_at=now() WHERE kid=$2 AND status<>$1", status, q.Target); err != nil {
		return err
	}
	if err = tx.Commit(ctx); err != nil {
		return err
	}
	respond(w, 200, map[string]bool{"ok": true})
	return nil
}
func (a *App) deviceSigningKey(w http.ResponseWriter, r *http.Request) error {
	if _, err := a.current(r); err != nil {
		return err
	}
	d, err := scanDevice(a.DB.QueryRow(r.Context(), "SELECT "+deviceColumns+" FROM message.e2ee_devices WHERE kid=$1 AND status <> 'pending'", r.PathValue("kid")))
	if err != nil {
		return err
	}
	w.Header().Set("Cache-Control", "no-store")
	respond(w, 200, d)
	return nil
}
func (a *App) deviceRoster(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	roster, err := a.currentDevices(r.Context(), u.ID, r.PathValue("id"))
	if err != nil {
		return err
	}
	w.Header().Set("Cache-Control", "no-store")
	respond(w, 200, roster)
	return nil
}
func (a *App) currentDevices(ctx context.Context, user, cid string) (deviceRoster, error) {
	roster := deviceRoster{Items: []publicDevice{}, Missing: []string{}}
	ids := []string{user}
	if cid != "" {
		var audience struct {
			Users []receiptAudienceUser `json:"users"`
		}
		if err := a.rpc(ctx, "conversation", "/internal/receipts/audience", map[string]string{"conversationId": cid, "userId": user}, &audience); err != nil {
			return roster, err
		}
		ids = nil
		found := false
		for _, m := range audience.Users {
			ids = append(ids, m.User)
			found = found || m.User == user
		}
		if !found {
			return roster, fail(403, "E2EE_NOT_MEMBER", "Active membership required")
		}
	}
	rows, err := a.DB.Query(ctx, "SELECT "+deviceColumns+" FROM message.e2ee_devices WHERE user_id=ANY($1::uuid[]) AND ($2 OR status='active') ORDER BY user_id,created_at,kid", ids, cid == "")
	if err != nil {
		return roster, err
	}
	defer rows.Close()
	seen := map[string]bool{}
	for rows.Next() {
		d, err := scanDevice(rows)
		if err != nil {
			return roster, err
		}
		if d.Status == "active" {
			seen[d.UserID] = true
		}
		roster.Items = append(roster.Items, d)
	}
	for _, id := range ids {
		if !seen[id] {
			roster.Missing = append(roster.Missing, id)
		}
	}
	return roster, rows.Err()
}
