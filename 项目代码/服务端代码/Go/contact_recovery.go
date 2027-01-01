// JobsIM contact verification. Anonymous challenges never become login sessions.
package jobsim

import (
	"context"
	"crypto/hmac"
	"crypto/rand"
	"fmt"
	"math/big"
	"net"
	"net/http"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
)

func init() {
	migrations["identity"] += `
 CREATE TABLE IF NOT EXISTS auth.contact_proofs(
 id uuid PRIMARY KEY, purpose text NOT NULL CHECK(purpose IN('register','recover')),
 name_digest bytea NOT NULL, user_id uuid, binding_id uuid, security_version bigint,
 kind text NOT NULL, destination bytea NOT NULL, restore_epoch bigint NOT NULL,
 remote_id text NOT NULL, code_digest bytea NOT NULL, attempts smallint NOT NULL DEFAULT 0,
 expires_at timestamptz NOT NULL, proof_digest bytea UNIQUE);
 CREATE INDEX IF NOT EXISTS contact_proof_expiry ON auth.contact_proofs(expires_at);
 `
}

type contactIntent struct {
	Username string `json:"username"`
	Purpose  string `json:"purpose"`
	Kind     string `json:"kind"`
	Value    string `json:"value"`
}

type contactAction func(http.ResponseWriter, *http.Request, bindingSwitches) error

func (a *App) contactAuthRoutes(h func(string, func(http.ResponseWriter, *http.Request) error)) {
	for path, action := range map[string]contactAction{
		"options": a.recoveryOptions, "send": a.sendContactProof, "verify": a.verifyContactProof, "reset": a.resetByContact,
	} {
		h("POST /api/auth/contact/"+path, func(w http.ResponseWriter, r *http.Request) error {
			w.Header().Set("Cache-Control", "no-store")
			if err := a.anonymousAuthOrigin(r); err != nil {
				return err
			}
			host, _, _ := net.SplitHostPort(r.RemoteAddr)
			if err := a.rate(r.Context(), "contact:"+path+":"+host, 12); err != nil {
				return err
			}
			switches, err := a.bindingSwitches(r.Context())
			if err != nil {
				return err
			}
			if !switches.Email && !switches.SMS {
				return fail(403, "FEATURE_DISABLED", "Contact verification disabled")
			}
			return action(w, r, switches)
		})
	}
}

func maskedContact(kind, value string) string {
	if kind == "phone" {
		return value[:2] + strings.Repeat("*", len(value)-4) + value[len(value)-2:]
	}
	name, domain, _ := strings.Cut(value, "@")
	if len(name) <= 1 {
		return "*@" + domain
	}
	return name[:1] + strings.Repeat("*", len(name)-1) + "@" + domain
}

type recoveryTarget struct {
	User, Binding, Kind, Address string
	Security                     int64
}

func (a *App) recoveryTargets(ctx context.Context, name string) ([]recoveryTarget, error) {
	rows, err := a.DB.Query(ctx, `SELECT u.id::text,u.security_version,b.binding_id::text,b.kind,b.value_ciphertext,b.first_binding
 FROM auth.users u JOIN (
 SELECT user_id,binding_id,kind,value_ciphertext,true AS first_binding FROM auth.contact_bindings
 UNION ALL SELECT user_id,binding_id,kind,value_ciphertext,false FROM auth.contact_binding_items
 ) b ON b.user_id=u.id WHERE u.username=$1 AND NOT u.admin AND u.state='active' AND u.deletion_state='none'
 AND u.pending_operation_id IS NULL AND u.recovery_state='normal' ORDER BY b.first_binding DESC,b.binding_id`, name)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var targets []recoveryTarget
	for rows.Next() {
		var t recoveryTarget
		var encrypted []byte
		var primary bool
		if err = rows.Scan(&t.User, &t.Security, &t.Binding, &t.Kind, &encrypted, &primary); err != nil {
			return nil, err
		}
		if a.Config.ContactBindingDelivery.verifier(t.Kind) == nil {
			continue
		}
		aad := a.contactBindingAAD("profile-contact-item", t.User, t.Kind, t.Binding)
		if primary {
			aad = "profile-contact:" + a.Config.DeploymentID + ":" + t.User + ":" + t.Kind
		}
		value, err := a.unseal(encrypted, aad)
		if err != nil {
			continue
		}
		var ok bool
		if t.Address, ok = normalizeContactBinding(t.Kind, value); ok {
			targets = append(targets, t)
		}
	}
	return targets, rows.Err()
}

func (a *App) recoveryOptions(w http.ResponseWriter, r *http.Request, switches bindingSwitches) error {
	var q struct {
		Username string `json:"username"`
	}
	if err := decode(r, &q); err != nil {
		return err
	}
	result := map[string][]string{"email": {}, "phone": {}}
	if name, err := normalizeUsername(q.Username); err == nil {
		if _, err = a.currentIdentityEpoch(r.Context()); err != nil {
			return err
		}
		targets, err := a.recoveryTargets(r.Context(), name)
		if err != nil {
			return err
		}
		for _, t := range targets {
			if !switches.enabled(t.Kind) {
				continue
			}
			result[t.Kind] = append(result[t.Kind], maskedContact(t.Kind, t.Address))
		}
	}
	respond(w, 200, result)
	return nil
}

func (a *App) proofName(name string) []byte {
	return keyedDigest(a.Config.Key, "contact-proof-name", []byte(name))
}

func (a *App) sendContactProof(w http.ResponseWriter, r *http.Request, switches bindingSwitches) error {
	var q contactIntent
	if err := decode(r, &q); err != nil {
		return err
	}
	ctx := r.Context()
	name, err := normalizeUsername(q.Username)
	if err != nil {
		return err
	}
	if !switches.enabled(q.Kind) {
		return fail(403, "FEATURE_DISABLED", "Contact verification disabled")
	}
	value, ok := normalizeContactBinding(q.Kind, q.Value)
	if !ok {
		return fail(400, "INVALID_CONTACT_BINDING", "Invalid address")
	}
	epoch, err := a.currentIdentityEpoch(ctx)
	if err != nil {
		return err
	}
	if err = a.rate(ctx, "contact-account:"+stringBase64(a.proofName(name)), 5); err != nil {
		return err
	}
	var target recoveryTarget
	switch q.Purpose {
	case "register":
		if q.Kind != "email" || reservedSystemUsername(name) {
			return invalidContactBindingCode()
		}
		if active, e := a.featureEnabled(ctx, "registration_captcha"); e != nil {
			return e
		} else if active {
			return fail(403, "FEATURE_DISABLED", "Bind a contact after registration")
		}
		if err = a.requireFeature(ctx, "registration"); err != nil {
			return err
		}
	case "recover":
		targets, err := a.recoveryTargets(ctx, name)
		if err != nil {
			return err
		}
		for _, t := range targets {
			if t.Kind == q.Kind && strings.EqualFold(t.Address, value) {
				target = t
				break
			}
		}
		if target.Binding == "" {
			return fail(400, "CONTACT_MISMATCH", "Enter the bound contact")
		}
		// Never let a user-supplied variation change where a recovery code goes.
		value = target.Address
	default:
		return invalidContactBindingCode()
	}
	provider := a.Config.ContactBindingDelivery.verifier(q.Kind)
	if provider == nil {
		return contactBindingDeliveryUnavailable()
	}
	if err = a.rate(ctx, "contact-destination:"+stringBase64(a.contactBindingDigest(q.Kind, value)), 2); err != nil {
		return err
	}
	owner := target.User
	if owner == "" {
		owner = "signup:" + name
	}
	if err = a.reserveContactSend(w, r, q.Kind, owner, value); err != nil {
		return err
	}
	id := newID()
	encrypted, err := a.seal(value, "contact-proof:"+id)
	if err != nil {
		return err
	}
	expires := time.Now().UTC().Add(5 * time.Minute)
	remote := ""
	digest := []byte{}
	purpose := "jobsim_" + q.Purpose
	if provider.AppID != "" {
		receipt, e := provider.emailOperation(ctx, "send", id, purpose, map[string]string{"email": value, "method": "code", "purpose": purpose})
		if e != nil {
			return e
		}
		remote = receipt.RequestID
		if receipt.ExpiresAt.Before(expires) {
			expires = receipt.ExpiresAt
		}
	} else {
		number, e := rand.Int(rand.Reader, big.NewInt(1000000))
		if e != nil {
			return e
		}
		code := fmt.Sprintf("%06d", number.Int64())
		digest = keyedDigest(a.Config.Key, "contact-proof:"+id, []byte(code))
		if e = provider.sendPurpose(ctx, q.Kind, value, id, code, expires, purpose); e != nil {
			return contactBindingDeliveryUnavailable()
		}
	}
	_, err = a.DB.Exec(ctx, `WITH expired AS (DELETE FROM auth.contact_proofs WHERE expires_at<=clock_timestamp())
 INSERT INTO auth.contact_proofs(id,purpose,name_digest,user_id,binding_id,security_version,kind,destination,restore_epoch,remote_id,code_digest,expires_at)
 VALUES($1,$2,$3,NULLIF($4,'')::uuid,NULLIF($5,'')::uuid,$6,$7,$8,$9,$10,$11,$12)`, id, q.Purpose, a.proofName(name), target.User, target.Binding, target.Security, q.Kind, encrypted, epoch, remote, digest, expires)
	if err != nil {
		return err
	}
	respond(w, 201, map[string]any{"challengeId": id, "expiresAt": expires})
	return nil
}

func (a *App) verifyContactProof(w http.ResponseWriter, r *http.Request, switches bindingSwitches) error {
	var q struct {
		ChallengeID string `json:"challengeId"`
		Code        string `json:"code"`
	}
	if err := decode(r, &q); err != nil {
		return err
	}
	if !validAssetID(q.ChallengeID) || !contactCode.MatchString(q.Code) {
		return invalidContactBindingCode()
	}
	ctx := r.Context()
	epoch, err := a.currentIdentityEpoch(ctx)
	if err != nil {
		return err
	}
	var remote, purpose, kind string
	var ciphertext, digest []byte
	err = a.DB.QueryRow(ctx, `UPDATE auth.contact_proofs SET attempts=attempts+1 WHERE id=$1 AND attempts<5 AND ((kind='email' AND $3) OR (kind='phone' AND $4))
 AND restore_epoch=$2 AND proof_digest IS NULL AND expires_at>clock_timestamp()
 RETURNING purpose,remote_id,kind,destination,code_digest`, q.ChallengeID, epoch, switches.Email, switches.SMS).Scan(&purpose, &remote, &kind, &ciphertext, &digest)
	if err != nil {
		return invalidContactBindingCode()
	}
	if remote != "" {
		provider := a.Config.ContactBindingDelivery.verifier(kind)
		if provider == nil || provider.AppID == "" {
			return contactBindingDeliveryUnavailable()
		}
		address, err := a.unseal(ciphertext, "contact-proof:"+q.ChallengeID)
		if err != nil {
			return invalidContactBindingCode()
		}
		if err = provider.verifyEmail(ctx, remote, "jobsim_"+purpose, address, q.Code); err != nil {
			return err
		}
	} else if !hmac.Equal(digest, keyedDigest(a.Config.Key, "contact-proof:"+q.ChallengeID, []byte(q.Code))) {
		return invalidContactBindingCode()
	}
	proof := randomToken(32)
	result, err := a.DB.Exec(ctx, `UPDATE auth.contact_proofs SET proof_digest=$2,expires_at=clock_timestamp()+interval '5 minutes'
 WHERE id=$1 AND proof_digest IS NULL AND expires_at>clock_timestamp()`, q.ChallengeID, tokenDigest(proof))
	if err != nil {
		return err
	}
	if result.RowsAffected() != 1 {
		return invalidContactBindingCode()
	}
	respond(w, 200, map[string]string{"proof": proof})
	return nil
}

func (a *App) bindRegistrationProof(ctx context.Context, tx pgx.Tx, proof, name, user string, epoch int64) error {
	var id string
	var ciphertext []byte
	err := tx.QueryRow(ctx, `DELETE FROM auth.contact_proofs WHERE purpose='register' AND kind='email' AND proof_digest=$1
 AND name_digest=$2 AND restore_epoch=$3 AND expires_at>clock_timestamp() RETURNING id::text,destination`, tokenDigest(proof), a.proofName(name), epoch).Scan(&id, &ciphertext)
	if err != nil {
		return invalidContactBindingCode()
	}
	value, err := a.unseal(ciphertext, "contact-proof:"+id)
	if err != nil {
		return err
	}
	conflict, err := a.installContactBinding(ctx, tx, user, "email", value, a.contactBindingDigest("email", value))
	if err != nil {
		return err
	}
	if conflict {
		return fail(409, "CONTACT_BINDING_UNAVAILABLE", "Register without this address or use a different one")
	}
	return nil
}

// Restoring an account uses the same journal, export barriers and token revocation as a signed-in change.
func (a *App) resetByContact(w http.ResponseWriter, r *http.Request, switches bindingSwitches) error {
	var q struct {
		Proof       string `json:"proof"`
		NewPassword string `json:"newPassword"`
	}
	if err := decode(r, &q); err != nil {
		return err
	}
	password, err := a.Config.normalizeUserPassword(q.NewPassword)
	if err != nil {
		return err
	}
	ctx := r.Context()
	epoch, err := a.currentIdentityEpoch(ctx)
	if err != nil {
		return err
	}
	var v passwordChangeRecord
	var old string
	var managedTeacher bool
	digest := tokenDigest(q.Proof)
	err = a.DB.QueryRow(ctx, `SELECT u.id::text,u.password_hash,u.credential_generation,u.security_version,u.host_teacher_id IS NOT NULL FROM auth.users u
 JOIN auth.contact_proofs p ON p.user_id=u.id AND p.security_version=u.security_version
 WHERE p.purpose='recover' AND ((p.kind='email' AND $3) OR (p.kind='phone' AND $4)) AND p.proof_digest=$1 AND p.restore_epoch=$2 AND p.expires_at>clock_timestamp()
 AND NOT u.admin AND u.state='active' AND u.pending_operation_id IS NULL AND u.recovery_state='normal' AND u.deletion_state='none'`, digest, epoch, switches.Email, switches.SMS).Scan(&v.User, &old, &v.ExpectedGeneration, &v.ExpectedSecurity, &managedTeacher)
	if err != nil {
		return invalidContactBindingCode()
	}
	if managedTeacher {
		if _, err = normalizePassword(password); err != nil {
			return err
		}
	}
	if err = a.passwordSlot(ctx); err != nil {
		return err
	}
	replacement := ""
	if !verifyPassword(old, password) {
		replacement = hashPassword(password)
	}
	<-a.hashSlots
	if replacement == "" {
		return fail(400, "PASSWORD_REUSED", "Choose a different password")
	}
	v.Request = newID()
	v.Device = newID()
	v.Operation = "contact-reset:" + v.Request
	v.Epoch = str(epoch)
	v.Digest = keyedDigest(a.Config.Key, "contact-reset:"+v.Request, digest)
	v.contactProof = digest
	v, err = a.stagePasswordChange(ctx, v, old, replacement)
	if err != nil {
		return err
	}
	if err = a.finishPasswordChange(ctx, v); err != nil {
		return err
	}
	var completed bool
	if err = a.DB.QueryRow(ctx, `SELECT state='completed' FROM auth.password_changes WHERE user_id=$1 AND request_id=$2`, v.User, v.Request).Scan(&completed); err != nil {
		return err
	}
	if !completed {
		return invalidContactBindingCode()
	}
	respond(w, 200, map[string]string{"status": "changed"})
	return nil
}
