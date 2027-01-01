// contact_bindings.go
// JobsIM
// Created by Jobs on 2026年11月27日，星期五.
package jobsim

import (
	"context"
	"crypto/hmac"
	"crypto/rand"
	"fmt"
	"math/big"
	"net/http"
	"regexp"
	"strings"
	"time"
	"unicode/utf8"

	"github.com/jackc/pgx/v5"
)

const contactBindingChallengeLifetime = 10 * time.Minute

var (
	contactEmailLocal = regexp.MustCompile(`^[A-Za-z0-9!#$%&'*+/=?^_{}|~.-]{1,64}$`)
	contactDomainPart = regexp.MustCompile(`^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$`)
	contactPhone      = regexp.MustCompile(`^\+[1-9][0-9]{6,14}$`)
	contactCode       = regexp.MustCompile(`^[0-9]{6}$`)
)

func init() {
	migrations["identity"] += `
CREATE TABLE IF NOT EXISTS auth.contact_bindings(user_id uuid NOT NULL REFERENCES auth.users(id),kind text NOT NULL CHECK(kind IN('email','phone')),value_ciphertext bytea NOT NULL,verified_at timestamptz NOT NULL,PRIMARY KEY(user_id,kind));
ALTER TABLE auth.contact_bindings ADD COLUMN IF NOT EXISTS binding_id uuid NOT NULL DEFAULT gen_random_uuid();
ALTER TABLE auth.contact_bindings ADD COLUMN IF NOT EXISTS claim_projected boolean NOT NULL DEFAULT false;
CREATE INDEX IF NOT EXISTS contact_bindings_pending_claim ON auth.contact_bindings(user_id,kind) WHERE NOT claim_projected;
CREATE TABLE IF NOT EXISTS auth.contact_binding_claims(
	kind text NOT NULL CHECK(kind IN('email','phone')), value_digest bytea NOT NULL,
	user_id uuid NOT NULL REFERENCES auth.users(id), PRIMARY KEY(kind,value_digest,user_id));
CREATE INDEX IF NOT EXISTS contact_binding_claims_owner ON auth.contact_binding_claims(user_id);
CREATE TABLE IF NOT EXISTS auth.contact_binding_items(
	binding_id uuid PRIMARY KEY,user_id uuid NOT NULL REFERENCES auth.users(id),
	kind text NOT NULL CHECK(kind IN('email','phone')),value_ciphertext bytea NOT NULL,verified_at timestamptz NOT NULL);
CREATE INDEX IF NOT EXISTS contact_binding_items_owner ON auth.contact_binding_items(user_id,kind,verified_at);
CREATE TABLE IF NOT EXISTS auth.contact_binding_challenges(
	id uuid PRIMARY KEY,user_id uuid NOT NULL REFERENCES auth.users(id),family_id uuid NOT NULL,
	restore_epoch bigint NOT NULL,kind text NOT NULL CHECK(kind IN('email','phone')),
	value_digest bytea NOT NULL,value_ciphertext bytea NOT NULL,code_digest bytea NOT NULL,
	expires_at timestamptz NOT NULL,created_at timestamptz NOT NULL DEFAULT now(),delivered_at timestamptz,
	attempts smallint NOT NULL DEFAULT 0 CHECK(attempts BETWEEN 0 AND 5),confirmed_at timestamptz);
ALTER TABLE auth.contact_binding_challenges ADD COLUMN IF NOT EXISTS simulated boolean NOT NULL DEFAULT false;
ALTER TABLE auth.contact_binding_challenges ADD COLUMN IF NOT EXISTS remote_id text NOT NULL DEFAULT '';
CREATE INDEX IF NOT EXISTS contact_binding_challenges_owner ON auth.contact_binding_challenges(user_id,created_at);
CREATE INDEX IF NOT EXISTS contact_binding_challenges_expiry ON auth.contact_binding_challenges(expires_at);
`
}

type verifiedContactBinding struct {
	ID         string    `json:"id"`
	Kind       string    `json:"kind"`
	Value      string    `json:"value"`
	VerifiedAt time.Time `json:"verifiedAt"`
	IsPrimary  bool      `json:"isPrimary"`
}

type verifiedContactBindings struct {
	Simulated bool                     `json:"simulated,omitempty"`
	Email     []verifiedContactBinding `json:"email"`
	Phone     []verifiedContactBinding `json:"phone"`
	Delivery  map[string]bool          `json:"delivery"`
}

func normalizeContactBinding(kind, supplied string) (string, bool) {
	value := strings.TrimSpace(supplied)
	switch kind {
	case "phone":
		return value, contactPhone.MatchString(value)
	case "email":
		local, domain, ok := strings.Cut(value, "@")
		domain = strings.ToLower(domain)
		if !ok || len(value) > 254 || !contactEmailLocal.MatchString(local) ||
			strings.HasPrefix(local, ".") || strings.HasSuffix(local, ".") || strings.Contains(local, "..") ||
			!strings.Contains(domain, ".") {
			return "", false
		}
		for _, part := range strings.Split(domain, ".") {
			if !contactDomainPart.MatchString(part) {
				return "", false
			}
		}
		return local + "@" + domain, true
	default:
		return "", false
	}
}

func (a *App) contactBindingDigest(kind, value string) []byte {
	return keyedDigest(a.Config.Key, "contact-binding-value:"+kind, []byte(strings.ToLower(value)))
}

func (a *App) contactBindingAAD(purpose, user, kind, id string) string {
	return purpose + ":" + a.Config.DeploymentID + ":" + user + ":" + kind + ":" + id
}

func (a *App) contactBindingRoutes(h func(string, func(http.ResponseWriter, *http.Request) error)) {
	h("GET /api/me/contact-bindings", a.listContactBindings)
	h("POST /api/me/contact-bindings/challenges", a.issueContactBindingChallenge)
	h("POST /api/me/contact-bindings/verify", a.verifyContactBindingChallenge)
}

func (a *App) listContactBindings(w http.ResponseWriter, r *http.Request) error {
	user, err := a.current(r)
	if err != nil {
		return err
	}
	return a.respondContactBindingList(w, r, user.ID, false)
}

func (a *App) respondContactBindingList(w http.ResponseWriter, r *http.Request, user string, simulated bool) error {
	switches, err := a.bindingSwitches(r.Context())
	if err != nil {
		return err
	}
	mailEnabled := switches.Email && a.Config.ContactBindingDelivery.verifier("email") != nil
	list := verifiedContactBindings{
		Simulated: simulated,
		Email:     []verifiedContactBinding{},
		Phone:     []verifiedContactBinding{},
		Delivery: map[string]bool{
			"email": mailEnabled,
			"phone": switches.SMS && a.Config.ContactBindingDelivery.provider("phone") != nil,
		},
	}
	rows, err := a.DB.Query(r.Context(), `
		SELECT binding_id::text,kind,value_ciphertext,verified_at,true AS is_primary
		FROM auth.contact_bindings WHERE user_id=$1
		UNION ALL
		SELECT binding_id::text,kind,value_ciphertext,verified_at,false AS is_primary
		FROM auth.contact_binding_items WHERE user_id=$1
		ORDER BY is_primary DESC,verified_at,binding_id
	`, user)
	if err != nil {
		return err
	}
	defer rows.Close()
	for rows.Next() {
		var item verifiedContactBinding
		var encrypted []byte
		if err = rows.Scan(&item.ID, &item.Kind, &encrypted, &item.VerifiedAt, &item.IsPrimary); err != nil {
			return err
		}
		aad := a.contactBindingAAD("profile-contact-item", user, item.Kind, item.ID)
		if item.IsPrimary {
			aad = "profile-contact:" + a.Config.DeploymentID + ":" + user + ":" + item.Kind
		}
		item.Value, err = a.unseal(encrypted, aad)
		if err != nil || item.Value == "" || !utf8.ValidString(item.Value) {
			continue
		}
		if item.Kind == "email" {
			list.Email = append(list.Email, item)
		} else {
			list.Phone = append(list.Phone, item)
		}
	}
	if err = rows.Err(); err != nil {
		return err
	}
	respond(w, http.StatusOK, list)
	return nil
}

func (a *App) issueContactBindingChallenge(w http.ResponseWriter, r *http.Request) error {
	user, token, err := a.profileOwnerSession(r)
	if err != nil {
		return err
	}
	var request struct {
		Kind  string `json:"kind"`
		Value string `json:"value"`
	}
	if err = decode(r, &request); err != nil {
		return err
	}
	value, valid := normalizeContactBinding(request.Kind, request.Value)
	if !valid {
		return fail(http.StatusBadRequest, "INVALID_CONTACT_BINDING", "Enter a valid email or international phone number")
	}
	if err = a.requireFeature(r.Context(), contactCapability(request.Kind)); err != nil {
		return err
	}
	provider := a.Config.ContactBindingDelivery.verifier(request.Kind)
	simulated := request.Kind == "phone" && provider == nil
	if provider == nil && !simulated {
		return contactBindingDeliveryUnavailable()
	}
	valueDigest := a.contactBindingDigest(request.Kind, value)
	if err = a.rate(r.Context(), "profile-contact-issue-user:"+user.ID, 4); err != nil {
		return err
	}
	if err = a.rate(r.Context(), "profile-contact-issue-value:"+request.Kind+":"+stringBase64(valueDigest), 2); err != nil {
		return err
	}
	if err = a.reserveContactSend(w, r, request.Kind, user.ID, value); err != nil {
		return err
	}
	random, err := rand.Int(rand.Reader, big.NewInt(1000000))
	if err != nil {
		return err
	}
	challengeID, code := newID(), fmt.Sprintf("%06d", random.Int64())
	encrypted, err := a.seal(value, a.contactBindingAAD("profile-contact-challenge", user.ID, request.Kind, challengeID))
	if err != nil {
		return err
	}
	codeDigest := keyedDigest(a.Config.Key, "contact-binding-code:"+challengeID, []byte(code))
	expiresAt, err := a.storeContactBindingChallenge(r.Context(), user, token, request.Kind, challengeID, valueDigest, encrypted, codeDigest)
	if err != nil {
		return err
	}
	remote := ""
	if !simulated {
		if provider.AppID != "" {
			receipt, e := provider.emailOperation(r.Context(), "send", challengeID, "jobsim_bind", map[string]string{"email": value, "method": "code", "purpose": "jobsim_bind"})
			if e != nil {
				return e
			}
			remote = receipt.RequestID
			if receipt.ExpiresAt.Before(expiresAt) {
				expiresAt = receipt.ExpiresAt
			}
		} else if err = provider.send(r.Context(), request.Kind, value, challengeID, code, expiresAt); err != nil {
			// The pending challenge cannot be used when delivery was not acknowledged.
			return contactBindingDeliveryUnavailable()
		}
	}
	tag, err := a.DB.Exec(r.Context(), `UPDATE auth.contact_binding_challenges SET delivered_at=clock_timestamp(),remote_id=$2,expires_at=$3,simulated=$4
  WHERE id=$1 AND expires_at>clock_timestamp()`, challengeID, remote, expiresAt, simulated)
	if err != nil {
		return err
	}
	if tag.RowsAffected() != 1 {
		return contactBindingDeliveryUnavailable()
	}
	out := map[string]any{"challengeId": challengeID, "expiresAt": expiresAt}
	if simulated {
		out["simulated"] = true
	}
	respond(w, http.StatusCreated, out)
	return nil
}

func (a *App) storeContactBindingChallenge(ctx context.Context, user User, token, kind, id string, valueDigest, encrypted, codeDigest []byte) (time.Time, error) {
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return time.Time{}, err
	}
	defer tx.Rollback(ctx)
	family, err := lockProfileOwnerSession(ctx, tx, user, token)
	if err != nil {
		return time.Time{}, err
	}
	if _, err = tx.Exec(ctx, `DELETE FROM auth.contact_binding_challenges WHERE id IN (
		SELECT id FROM auth.contact_binding_challenges WHERE expires_at<=clock_timestamp()
		ORDER BY expires_at LIMIT 64 FOR UPDATE SKIP LOCKED)`); err != nil {
		return time.Time{}, err
	}
	var expiresAt time.Time
	err = tx.QueryRow(ctx, `INSERT INTO auth.contact_binding_challenges(
		id,user_id,family_id,restore_epoch,kind,value_digest,value_ciphertext,code_digest,expires_at)
		VALUES($1,$2,$3,$4,$5,$6,$7,$8,clock_timestamp()+$9::bigint*interval '1 second') RETURNING expires_at`,
		id, user.ID, family, user.RestoreEpoch, kind, valueDigest, encrypted, codeDigest,
		int64(contactBindingChallengeLifetime/time.Second)).Scan(&expiresAt)
	if err != nil {
		return time.Time{}, err
	}
	return expiresAt.UTC(), tx.Commit(ctx)
}

func contactBindingDeliveryUnavailable() error {
	return fail(http.StatusServiceUnavailable, "CONTACT_BINDING_DELIVERY_UNAVAILABLE", "Verification delivery is unavailable")
}

func invalidContactBindingCode() error {
	return fail(http.StatusBadRequest, "CONTACT_BINDING_CODE_INVALID", "Verification code is invalid or expired")
}

func (a *App) verifyContactBindingChallenge(w http.ResponseWriter, r *http.Request) error {
	user, token, err := a.profileOwnerSession(r)
	if err != nil {
		return err
	}
	var request struct {
		ChallengeID string `json:"challengeId"`
		Code        string `json:"code"`
	}
	if err = decode(r, &request); err != nil {
		return err
	}
	if !validAssetID(request.ChallengeID) || strings.TrimSpace(request.Code) == "" || utf8.RuneCountInString(request.Code) > 128 {
		return invalidContactBindingCode()
	}
	if err = a.rate(r.Context(), "profile-contact-verify:"+user.ID, 24); err != nil {
		return err
	}
	delivery, err := a.verifyBindingDelivery(r.Context(), user, token, request.ChallengeID, request.Code)
	if err != nil {
		return err
	}
	if delivery.simulated {
		if err = a.acknowledgeSMS(r.Context(), user, token, request.ChallengeID); err != nil {
			return err
		}
		return a.respondContactBindingList(w, r, user.ID, true)
	}
	if err = a.confirmContactBinding(r.Context(), user, token, request.ChallengeID, request.Code, delivery.remoteID); err != nil {
		return err
	}
	return a.respondContactBindingList(w, r, user.ID, false)
}

type bindingDelivery struct {
	remoteID  string
	simulated bool
}

// Reserve one attempt before calling the mail service. Do not hold SQL locks over HTTPS.
func (a *App) verifyBindingDelivery(ctx context.Context, user User, token, id, code string) (bindingDelivery, error) {
	var kind, remote string
	var simulated bool
	var encrypted []byte
	err := a.DB.QueryRow(ctx, `SELECT c.kind,c.remote_id,c.value_ciphertext,c.simulated FROM auth.contact_binding_challenges c
 JOIN auth.sessions s ON c.user_id=s.user_id AND c.family_id=s.family_id AND c.restore_epoch=s.restore_epoch
 WHERE c.id=$1 AND c.user_id=$2 AND s.token_digest=$3 AND c.delivered_at IS NOT NULL AND c.expires_at>clock_timestamp()`, id, user.ID, tokenDigest(token)).Scan(&kind, &remote, &encrypted, &simulated)
	if err != nil {
		return bindingDelivery{}, invalidContactBindingCode()
	}
	if err = a.requireFeature(ctx, contactCapability(kind)); err != nil {
		return bindingDelivery{}, err
	}
	if simulated && kind == "phone" {
		return bindingDelivery{simulated: true}, nil
	}
	if !contactCode.MatchString(code) {
		return bindingDelivery{}, invalidContactBindingCode()
	}
	if remote == "" {
		return bindingDelivery{}, nil
	}
	p := a.Config.ContactBindingDelivery.verifier(kind)
	if p == nil || p.AppID == "" {
		return bindingDelivery{}, contactBindingDeliveryUnavailable()
	}
	address, err := a.unseal(encrypted, a.contactBindingAAD("profile-contact-challenge", user.ID, kind, id))
	if err != nil {
		return bindingDelivery{}, invalidContactBindingCode()
	}
	result, err := a.DB.Exec(ctx, `UPDATE auth.contact_binding_challenges SET attempts=attempts+1
 WHERE id=$1 AND attempts<5 AND confirmed_at IS NULL AND expires_at>clock_timestamp()`, id)
	if err != nil || result.RowsAffected() != 1 {
		return bindingDelivery{}, invalidContactBindingCode()
	}
	return bindingDelivery{remoteID: remote}, p.verifyEmail(ctx, remote, "jobsim_bind", address, code)
}

func (a *App) confirmContactBinding(ctx context.Context, user User, token, id, code string, verifiedRemote ...string) error {
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	family, err := lockProfileOwnerSession(ctx, tx, user, token)
	if err != nil {
		return err
	}
	var kind string
	var encrypted, valueDigest, codeDigest []byte
	var remote string
	var attempts int
	var confirmed bool
	err = tx.QueryRow(ctx, `SELECT kind,value_ciphertext,value_digest,code_digest,attempts,confirmed_at IS NOT NULL,remote_id
		FROM auth.contact_binding_challenges WHERE id=$1 AND user_id=$2 AND family_id=$3 AND restore_epoch=$4
		AND NOT simulated AND delivered_at IS NOT NULL AND expires_at>clock_timestamp() FOR UPDATE`, id, user.ID, family, user.RestoreEpoch).
		Scan(&kind, &encrypted, &valueDigest, &codeDigest, &attempts, &confirmed, &remote)
	if err == pgx.ErrNoRows || (remote == "" && attempts >= 5) || (remote != "" && (len(verifiedRemote) != 1 || remote != verifiedRemote[0] || confirmed)) {
		return invalidContactBindingCode()
	}
	if err != nil {
		return err
	}
	if remote == "" && !hmac.Equal(codeDigest, keyedDigest(a.Config.Key, "contact-binding-code:"+id, []byte(code))) {
		if !confirmed {
			if _, err = tx.Exec(ctx, `UPDATE auth.contact_binding_challenges SET attempts=attempts+1 WHERE id=$1`, id); err != nil {
				return err
			}
			if err = tx.Commit(ctx); err != nil {
				return err
			}
		}
		return invalidContactBindingCode()
	}
	if confirmed {
		return tx.Commit(ctx)
	}
	value, err := a.unseal(encrypted, a.contactBindingAAD("profile-contact-challenge", user.ID, kind, id))
	if err != nil || !hmac.Equal(valueDigest, a.contactBindingDigest(kind, value)) {
		return invalidContactBindingCode()
	}
	conflict, err := a.installContactBinding(ctx, tx, user.ID, kind, value, valueDigest)
	if err != nil {
		return err
	}
	if conflict {
		// Proof of target control is required before returning a generic conflict.
		if _, err = tx.Exec(ctx, `UPDATE auth.contact_binding_challenges SET attempts=5 WHERE id=$1`, id); err != nil {
			return err
		}
		if err = tx.Commit(ctx); err != nil {
			return err
		}
		return fail(http.StatusConflict, "CONTACT_BINDING_UNAVAILABLE", "This contact method cannot be added")
	}
	if _, err = tx.Exec(ctx, `UPDATE auth.contact_binding_challenges SET confirmed_at=clock_timestamp(),
		value_ciphertext=decode('','hex') WHERE id=$1`, id); err != nil {
		return err
	}
	return tx.Commit(ctx)
}

func (a *App) installContactBinding(ctx context.Context, tx pgx.Tx, user, kind, value string, digest []byte) (bool, error) {
	if err := a.projectLegacyContactClaims(ctx, tx); err != nil {
		return false, err
	}
	var owned, other bool
	err := tx.QueryRow(ctx, `SELECT COALESCE(bool_or(user_id=$3),false),COALESCE(bool_or(user_id<>$3),false)
		FROM auth.contact_binding_claims WHERE kind=$1 AND value_digest=$2`, kind, digest, user).Scan(&owned, &other)
	if err != nil || other || owned {
		return other, err
	}
	if _, err = tx.Exec(ctx, `INSERT INTO auth.contact_binding_claims(kind,value_digest,user_id) VALUES($1,$2,$3)`, kind, digest, user); err != nil {
		return false, err
	}
	id := newID()
	legacyValue, err := a.seal(value, "profile-contact:"+a.Config.DeploymentID+":"+user+":"+kind)
	if err != nil {
		return false, err
	}
	primary, err := tx.Exec(ctx, `INSERT INTO auth.contact_bindings(user_id,kind,value_ciphertext,verified_at,binding_id,claim_projected)
		VALUES($1,$2,$3,clock_timestamp(),$4,true) ON CONFLICT(user_id,kind) DO NOTHING`, user, kind, legacyValue, id)
	if err != nil || primary.RowsAffected() == 1 {
		return false, err
	}
	encrypted, err := a.seal(value, a.contactBindingAAD("profile-contact-item", user, kind, id))
	if err != nil {
		return false, err
	}
	_, err = tx.Exec(ctx, `INSERT INTO auth.contact_binding_items(binding_id,user_id,kind,value_ciphertext,verified_at)
		VALUES($1,$2,$3,$4,clock_timestamp())`, id, user, kind, encrypted)
	return false, err
}

func (a *App) projectLegacyContactClaims(ctx context.Context, tx pgx.Tx) error {
	// One transaction owns the uniqueness check, including valid legacy bindings.
	if _, err := tx.Exec(ctx, `SELECT pg_advisory_xact_lock(hashtext('jobsim:profile-contact-claims'))`); err != nil {
		return err
	}
	type legacyBinding struct {
		user, kind string
		encrypted  []byte
	}
	rows, err := tx.Query(ctx, `SELECT user_id::text,kind,value_ciphertext FROM auth.contact_bindings
		WHERE NOT claim_projected ORDER BY user_id,kind FOR UPDATE`)
	if err != nil {
		return err
	}
	var values []legacyBinding
	for rows.Next() {
		var row legacyBinding
		if err = rows.Scan(&row.user, &row.kind, &row.encrypted); err != nil {
			rows.Close()
			return err
		}
		values = append(values, row)
	}
	rows.Close()
	if err = rows.Err(); err != nil {
		return err
	}
	for _, row := range values {
		value, openErr := a.unseal(row.encrypted, "profile-contact:"+a.Config.DeploymentID+":"+row.user+":"+row.kind)
		if normalized, valid := normalizeContactBinding(row.kind, value); openErr == nil && valid {
			if _, err = tx.Exec(ctx, `INSERT INTO auth.contact_binding_claims(kind,value_digest,user_id)
				VALUES($1,$2,$3) ON CONFLICT DO NOTHING`, row.kind, a.contactBindingDigest(row.kind, normalized), row.user); err != nil {
				return err
			}
		}
		if _, err = tx.Exec(ctx, `UPDATE auth.contact_bindings SET claim_projected=true WHERE user_id=$1 AND kind=$2`, row.user, row.kind); err != nil {
			return err
		}
	}
	return nil
}

func clearAccountContactBindings(ctx context.Context, tx pgx.Tx, user string) error {
	for _, table := range []string{"contact_bindings", "contact_binding_items", "contact_binding_claims", "contact_binding_challenges", "contact_proofs"} {
		var exists bool
		if err := tx.QueryRow(ctx, `SELECT to_regclass($1) IS NOT NULL`, "auth."+table).Scan(&exists); err != nil {
			return err
		}
		if exists {
			if _, err := tx.Exec(ctx, `DELETE FROM `+pgx.Identifier{"auth", table}.Sanitize()+` WHERE user_id=$1`, user); err != nil {
				return err
			}
		}
	}
	return nil
}
