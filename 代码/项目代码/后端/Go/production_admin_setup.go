// Created by Jobs on 2026年12月7日，星期一.

package jobsim

import (
	"context"
	"crypto/hmac"
	"crypto/rand"
	"encoding/base32"
	"encoding/base64"
	"errors"
	"fmt"
	"math/big"
	"net/http"
	"net/url"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
)

const productionAdminSetupPath = "/api/auth/administrator-setup"

func init() {
	migrations["identity"] += `
CREATE TABLE IF NOT EXISTS auth.production_admin_setup(
	singleton boolean PRIMARY KEY CHECK(singleton), operation_id uuid NOT NULL,
	origin text NOT NULL, token_digest bytea NOT NULL, seed_ciphertext bytea NOT NULL,
	restore_epoch bigint NOT NULL, expires_at timestamptz NOT NULL);
CREATE TABLE IF NOT EXISTS auth.production_admin_setup_email(
	id uuid PRIMARY KEY, token_digest bytea NOT NULL, email_digest bytea NOT NULL, code_digest bytea NOT NULL,
	expires_at timestamptz NOT NULL, delivered_at timestamptz,
	attempts smallint NOT NULL DEFAULT 0 CHECK(attempts BETWEEN 0 AND 5));
`
}

// ProductionAdminSetupReceipt is local operator material, never a public HTTP response.
type ProductionAdminSetupReceipt struct {
	Status        string `json:"status"`
	Username      string `json:"username,omitempty"`
	SetupToken    string `json:"setupToken,omitempty"`
	TOTPSecret    string `json:"totpSecret,omitempty"`
	EmailDelivery bool   `json:"emailDelivery"`
}

func productionAdminBrowserOrigin(value string) (string, error) {
	supplied, err := url.Parse(value)
	if err != nil || supplied.Scheme != "https" || supplied.Hostname() == "" ||
		supplied.User != nil || supplied.RawQuery != "" || supplied.ForceQuery || supplied.Fragment != "" ||
		(supplied.Path != "" && supplied.Path != "/") {
		return "", errors.New("production administrator setup requires one explicit HTTPS origin")
	}
	host := strings.ToLower(supplied.Host)
	if supplied.Port() == "443" {
		host = strings.TrimSuffix(host, ":443")
	}
	return "https://" + host, nil
}

// PrepareProductionAdminSetup issues a new operator link for an uninitialized local instance.
// The TOTP seed remains stable across reissues before setup completes.
func PrepareProductionAdminSetup(ctx context.Context, c Config, publicOrigin string) (ProductionAdminSetupReceipt, error) {
	var receipt ProductionAdminSetupReceipt
	origin, err := productionAdminBrowserOrigin(publicOrigin)
	if err != nil {
		return receipt, err
	}
	if !c.adminTOTPRequired() {
		return receipt, errors.New("administrator setup is available only for production")
	}
	a, err := NewApp(ctx, c, "identity")
	if err != nil {
		return receipt, err
	}
	defer a.Close()
	epoch, err := a.currentIdentityEpoch(ctx)
	if err != nil {
		return receipt, err
	}
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return receipt, err
	}
	defer tx.Rollback(ctx)
	if err = lockProductionAdminSetup(ctx, tx); err != nil {
		return receipt, err
	}
	var operation string
	var seedCiphertext []byte
	err = tx.QueryRow(ctx, `SELECT operation_id::text,seed_ciphertext FROM auth.production_admin_setup WHERE singleton AND restore_epoch=$1`, epoch).Scan(&operation, &seedCiphertext)
	if err != nil && !errors.Is(err, pgx.ErrNoRows) {
		return receipt, err
	}
	var configured bool
	err = tx.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM auth.users WHERE admin) AND
		NOT EXISTS(SELECT 1 FROM auth.admin_operations WHERE action='bootstrap' AND state='prepared' AND request_id=$1)`, operation).Scan(&configured)
	if err != nil {
		return receipt, err
	}
	receipt.EmailDelivery = c.ContactBindingDelivery.provider("email") != nil
	if configured {
		receipt.Status = "configured"
		return receipt, nil
	}
	var seed string
	if len(seedCiphertext) == 0 {
		operation = newID()
		material := make([]byte, 20)
		if _, err = rand.Read(material); err != nil {
			return receipt, err
		}
		seed = base32.StdEncoding.WithPadding(base32.NoPadding).EncodeToString(material)
		seedCiphertext, err = a.seal(seed, "production-admin-setup:"+operation)
		if err != nil {
			return receipt, err
		}
	} else if seed, err = a.unseal(seedCiphertext, "production-admin-setup:"+operation); err != nil {
		return receipt, err
	}
	token := randomToken(32)
	if _, err = tx.Exec(ctx, `INSERT INTO auth.production_admin_setup(singleton,operation_id,origin,token_digest,seed_ciphertext,restore_epoch,expires_at)
		VALUES(true,$1,$2,$3,$4,$5,clock_timestamp()+interval '30 minutes')
		ON CONFLICT(singleton) DO UPDATE SET operation_id=EXCLUDED.operation_id,origin=EXCLUDED.origin,
			token_digest=EXCLUDED.token_digest,seed_ciphertext=EXCLUDED.seed_ciphertext,restore_epoch=EXCLUDED.restore_epoch,expires_at=EXCLUDED.expires_at`,
		operation, origin, tokenDigest(token), seedCiphertext, epoch); err != nil {
		return receipt, err
	}
	if _, err = tx.Exec(ctx, `DELETE FROM auth.production_admin_setup_email`); err != nil {
		return receipt, err
	}
	if err = tx.Commit(ctx); err != nil {
		return receipt, err
	}
	receipt.Status, receipt.Username, receipt.SetupToken, receipt.TOTPSecret = "setup-required", "production_admin", token, seed
	return receipt, nil
}

func lockProductionAdminSetup(ctx context.Context, tx pgx.Tx) error {
	_, err := tx.Exec(ctx, `SELECT pg_advisory_xact_lock(hashtext('jobsim-admin-bootstrap'))`)
	return err
}

func (a *App) productionAdminSetupRoutes(h func(string, func(http.ResponseWriter, *http.Request) error)) {
	h("POST "+productionAdminSetupPath+"/status", a.productionAdminSetupStatus)
	h("POST "+productionAdminSetupPath+"/email", a.issueProductionAdminEmail)
	h("POST "+productionAdminSetupPath, a.finishProductionAdminSetup)
}

func (a *App) checkProductionAdminRequest(w http.ResponseWriter, r *http.Request) error {
	w.Header().Set("Cache-Control", "no-store")
	if !a.Config.adminTOTPRequired() {
		return fail(404, "NOT_FOUND", "Administrator setup unavailable")
	}
	origin, err := productionAdminBrowserOrigin(a.Config.PublicURL)
	if err != nil || r.Header.Get("Origin") != origin || r.Header.Get("X-JobsIM-Client") != "web" {
		return fail(403, "ORIGIN_REJECTED", "Administrator setup requires the deployment origin")
	}
	if !strings.HasPrefix(strings.ToLower(r.Header.Get("Content-Type")), "application/json") {
		return fail(415, "JSON_REQUIRED", "Administrator setup requires application/json")
	}
	return nil
}

func productionAdminSetupUnavailable() error {
	return fail(403, "ADMIN_SETUP_UNAVAILABLE", "Open a current administrator setup link from the deployment terminal")
}

func (a *App) readProductionAdminSetup(ctx context.Context, tx pgx.Tx, origin, token string, epoch int64) (string, []byte, error) {
	raw, err := base64.RawURLEncoding.DecodeString(token)
	if err != nil || len(raw) != 32 || len(token) != 43 {
		return "", nil, productionAdminSetupUnavailable()
	}
	var operation string
	var stored, sealed []byte
	err = tx.QueryRow(ctx, `SELECT operation_id::text,token_digest,seed_ciphertext FROM auth.production_admin_setup
		WHERE singleton AND origin=$1 AND expires_at>clock_timestamp() AND restore_epoch=$2 FOR UPDATE`, origin, epoch).Scan(&operation, &stored, &sealed)
	if errors.Is(err, pgx.ErrNoRows) || err == nil && !hmac.Equal(stored, tokenDigest(token)) {
		return "", nil, productionAdminSetupUnavailable()
	}
	return operation, sealed, err
}

func (a *App) productionAdminSetupStatus(w http.ResponseWriter, r *http.Request) error {
	if err := a.checkProductionAdminRequest(w, r); err != nil {
		return err
	}
	var q struct {
		Token string `json:"token"`
	}
	if err := decode(r, &q); err != nil {
		return err
	}
	ctx := r.Context()
	epoch, err := a.currentIdentityEpoch(ctx)
	if err != nil {
		return err
	}
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	if _, _, err := a.readProductionAdminSetup(ctx, tx, r.Header.Get("Origin"), q.Token, epoch); err != nil {
		return err
	}
	w.WriteHeader(http.StatusNoContent)
	return nil
}

func (a *App) issueProductionAdminEmail(w http.ResponseWriter, r *http.Request) error {
	if err := a.checkProductionAdminRequest(w, r); err != nil {
		return err
	}
	var q struct {
		Token string `json:"token"`
		Email string `json:"email"`
	}
	if err := decode(r, &q); err != nil {
		return err
	}
	email, ok := normalizeContactBinding("email", q.Email)
	if !ok {
		return fail(400, "INVALID_CONTACT_BINDING", "Enter a valid email address")
	}
	provider := a.Config.ContactBindingDelivery.provider("email")
	if provider == nil {
		return contactBindingDeliveryUnavailable()
	}
	ctx := r.Context()
	epoch, err := a.currentIdentityEpoch(ctx)
	if err != nil {
		return err
	}
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	if _, _, err = a.readProductionAdminSetup(ctx, tx, r.Header.Get("Origin"), q.Token, epoch); err != nil {
		return err
	}
	digest := tokenDigest(q.Token)
	var recentlyIssued int
	if err = tx.QueryRow(ctx, `SELECT count(*) FROM auth.production_admin_setup_email
		WHERE token_digest=$1 AND expires_at>clock_timestamp()`, digest).Scan(&recentlyIssued); err != nil {
		return err
	}
	if recentlyIssued >= 4 {
		return fail(429, "RATE_LIMIT", "Too many setup email requests; wait for a code to expire")
	}
	sample, err := rand.Int(rand.Reader, big.NewInt(1000000))
	if err != nil {
		return err
	}
	id, code := newID(), fmt.Sprintf("%06d", sample.Int64())
	expires := time.Now().UTC().Add(contactBindingChallengeLifetime)
	if _, err = tx.Exec(ctx, `INSERT INTO auth.production_admin_setup_email(id,token_digest,email_digest,code_digest,expires_at)
		VALUES($1,$2,$3,$4,$5)`, id, digest, a.contactBindingDigest("email", email),
		keyedDigest(a.Config.Key, "production-admin-email:"+id, []byte(code)), expires); err != nil {
		return err
	}
	if err = tx.Commit(ctx); err != nil {
		return err
	}
	if err = provider.send(ctx, "email", email, id, code, expires); err != nil {
		return contactBindingDeliveryUnavailable()
	}
	tag, err := a.DB.Exec(ctx, `UPDATE auth.production_admin_setup_email SET delivered_at=clock_timestamp()
		WHERE id=$1 AND token_digest=$2 AND expires_at>clock_timestamp()`, id, digest)
	if err != nil {
		return err
	}
	if tag.RowsAffected() != 1 {
		return productionAdminSetupUnavailable()
	}
	respond(w, 201, map[string]string{"challengeId": id})
	return nil
}

func (a *App) finishProductionAdminSetup(w http.ResponseWriter, r *http.Request) error {
	if err := a.checkProductionAdminRequest(w, r); err != nil {
		return err
	}
	var q struct {
		Token         string `json:"token"`
		Username      string `json:"username"`
		Password      string `json:"password"`
		PasswordAgain string `json:"passwordAgain"`
		Email         string `json:"email"`
		ChallengeID   string `json:"challengeId"`
		EmailCode     string `json:"emailCode"`
		OTP           string `json:"otp"`
	}
	if err := decode(r, &q); err != nil {
		return err
	}
	name, err := normalizeUsername(strings.TrimSpace(q.Username))
	if err != nil {
		return err
	}
	password, err := normalizePassword(q.Password)
	if err != nil {
		return err
	}
	confirmation, err := normalizePassword(q.PasswordAgain)
	if err != nil || password != confirmation {
		return fail(400, "PASSWORD_CONFIRMATION", "Passwords do not match")
	}
	email, ok := normalizeContactBinding("email", q.Email)
	if !ok || !validObjectID(q.ChallengeID) || !contactCode.MatchString(q.EmailCode) {
		return invalidContactBindingCode()
	}
	ctx := r.Context()
	epoch, err := a.currentIdentityEpoch(ctx)
	if err != nil {
		return err
	}
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	if err = lockProductionAdminSetup(ctx, tx); err != nil {
		return err
	}
	operation, sealed, err := a.readProductionAdminSetup(ctx, tx, r.Header.Get("Origin"), q.Token, epoch)
	if err != nil {
		return err
	}
	var emailDigest, codeDigest []byte
	var attempts int
	err = tx.QueryRow(ctx, `SELECT email_digest,code_digest,attempts FROM auth.production_admin_setup_email
		WHERE id=$1 AND token_digest=$2 AND delivered_at IS NOT NULL AND expires_at>clock_timestamp() FOR UPDATE`,
		q.ChallengeID, tokenDigest(q.Token)).Scan(&emailDigest, &codeDigest, &attempts)
	if errors.Is(err, pgx.ErrNoRows) || attempts >= 5 {
		return invalidContactBindingCode()
	}
	if err != nil {
		return err
	}
	if !hmac.Equal(emailDigest, a.contactBindingDigest("email", email)) ||
		!hmac.Equal(codeDigest, keyedDigest(a.Config.Key, "production-admin-email:"+q.ChallengeID, []byte(q.EmailCode))) {
		if _, err = tx.Exec(ctx, `UPDATE auth.production_admin_setup_email SET attempts=attempts+1 WHERE id=$1`, q.ChallengeID); err != nil {
			return err
		}
		if err = tx.Commit(ctx); err != nil {
			return err
		}
		return invalidContactBindingCode()
	}
	seed, err := a.unseal(sealed, "production-admin-setup:"+operation)
	if err != nil {
		return err
	}
	raw, err := base32.StdEncoding.WithPadding(base32.NoPadding).DecodeString(seed)
	if err != nil {
		return err
	}
	if !matchesProductionAdminOTP(raw, q.OTP, time.Now()) {
		if _, err = tx.Exec(ctx, `UPDATE auth.production_admin_setup_email SET attempts=attempts+1 WHERE id=$1`, q.ChallengeID); err != nil {
			return err
		}
		if err = tx.Commit(ctx); err != nil {
			return err
		}
		return fail(403, "MFA_INVALID", "Authenticator code rejected")
	}
	user, completed, err := a.prepareAdministratorBootstrap(ctx, tx, name, password, seed, operation, email, false)
	if err != nil {
		return err
	}
	if err = tx.Commit(ctx); err != nil {
		return err
	}
	if !completed {
		if err = a.finishAdministratorBootstrap(ctx, user, name, operation, "bootstrap:"+operation); err != nil {
			return err
		}
	}
	_, err = a.DB.Exec(ctx, `DELETE FROM auth.production_admin_setup WHERE operation_id=$1 AND token_digest=$2`, operation, tokenDigest(q.Token))
	if err != nil {
		return err
	}
	w.WriteHeader(http.StatusNoContent)
	return nil
}

func matchesProductionAdminOTP(secret []byte, code string, now time.Time) bool {
	if !contactCode.MatchString(code) {
		return false
	}
	step := now.Unix() / 30
	for _, offset := range []int64{0, -1, 1} {
		if hmac.Equal([]byte(totpCode(secret, step+offset)), []byte(code)) {
			return true
		}
	}
	return false
}
