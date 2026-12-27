// voip_tokens.go
// JobsIM
// Created by Jobs on 2026年12月25日，星期五.

package jobsim

import (
	"context"
	"net/http"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
)

const (
	voipTokenPath   = "/api/me/voip-token"
	voipNotifyPath  = "/internal/rtc/voip"
	voipTokenSchema = `
CREATE TABLE IF NOT EXISTS auth.voip_tokens (
    session_id uuid PRIMARY KEY,
    family_id uuid NOT NULL,
    binding_id uuid UNIQUE NOT NULL,
    environment text NOT NULL CHECK (environment IN ('sandbox','production')),
    bundle_id text NOT NULL,
    token_digest bytea NOT NULL UNIQUE,
    token_ciphertext bytea NOT NULL,
    registered_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    last_call_id uuid,
    FOREIGN KEY(session_id,family_id) REFERENCES auth.sessions(id,family_id) ON DELETE CASCADE
);
`
	// Background wake-up follows the refresh family, not a 15-minute access token.
	voipSession = `s.auth_kind='native' AND NOT s.web_pending AND s.family_id IS NOT NULL
        AND s.revoked_at IS NULL AND s.export_pending_operation_id IS NULL
        AND s.expires_at>clock_timestamp() AND s.absolute_expires_at>clock_timestamp()
        AND s.generation=u.credential_generation AND s.security_version=u.security_version
        AND s.restore_epoch=i.restore_epoch AND s.source_context_id='personal'
        AND s.source_generation=i.personal_source_generation AND u.state='active'
        AND u.deletion_state='none' AND u.recovery_state='normal' AND u.pending_operation_id IS NULL`
)

func (a *App) voipToken(w http.ResponseWriter, r *http.Request) error {
	w.Header().Set("Cache-Control", "no-store")
	if !strings.HasPrefix(r.Header.Get("Authorization"), "Bearer ") {
		return fail(401, "VOIP_NATIVE_REQUIRED", "A native session is required")
	}
	revoke := r.URL.Path == voipTokenPath+"/revoke"
	provider := a.Config.voip
	user, err := a.current(r)
	if err != nil {
		return err
	}
	if r.Method == http.MethodGet {
		status := map[string]any{"enabled": provider.ready()}
		if provider.ready() {
			status["environment"], status["bundleId"] = provider.environment, provider.bundle
		}
		respond(w, http.StatusOK, status)
		return nil
	}
	if !revoke && !provider.ready() {
		return fail(503, "VOIP_PUSH_DISABLED", "VoIP push is not configured")
	}
	var q voipRegistration
	r.Body = http.MaxBytesReader(w, r.Body, 2048)
	if err = decode(r, &q); err != nil {
		return err
	}
	if !q.valid() || !revoke && (q.Environment != provider.environment || q.Bundle != provider.bundle) {
		return fail(400, "VOIP_TOKEN_INVALID", "Invalid VoIP token, environment or bundle identifier")
	}
	if err = a.bindVoIP(r.Context(), user, bearer(r), q, revoke); err != nil {
		return err
	}
	respond(w, 200, map[string]bool{"registered": !revoke})
	return nil
}

func (a *App) bindVoIP(ctx context.Context, user User, access string, q voipRegistration, revoke bool) error {
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	var session, family string
	err = tx.QueryRow(ctx, `SELECT s.id::text,s.family_id::text FROM auth.sessions s
        JOIN auth.users u ON u.id=s.user_id JOIN auth.instance i ON i.singleton
        WHERE s.token_digest=$1 AND s.user_id=$2 AND s.device_id=$3 AND s.restore_epoch::text=$4
        AND s.access_expires_at>clock_timestamp() AND `+voipSession+` FOR UPDATE OF s`,
		tokenDigest(access), user.ID, user.DeviceID, user.RestoreEpoch).Scan(&session, &family)
	if err == pgx.ErrNoRows {
		return fail(401, "VOIP_SESSION_CHANGED", "Native session is no longer current")
	}
	if err != nil {
		return err
	}
	digest := keyedDigest(a.Config.Key, "voip-token-v1", []byte(q.Environment+"|"+q.Bundle+"|"+q.Token))
	if revoke {
		_, err = tx.Exec(ctx, `DELETE FROM auth.voip_tokens WHERE session_id=$1 AND token_digest=$2`, session, digest)
	} else {
		id := newID()
		ciphertext, sealErr := a.seal(q.Token, voipAAD(a.Config.DeploymentID, user, family, id, q.Environment, q.Bundle))
		if sealErr != nil {
			return sealErr
		}
		// One installation token has one active account. A late revoke can only remove its own binding.
		if _, err = tx.Exec(ctx, `DELETE FROM auth.voip_tokens WHERE session_id=$1 AND token_digest<>$2`, session, digest); err != nil {
			return err
		}
		_, err = tx.Exec(ctx, `INSERT INTO auth.voip_tokens(session_id,family_id,binding_id,environment,bundle_id,token_digest,token_ciphertext)
            VALUES($1,$2,$3,$4,$5,$6,$7)
            ON CONFLICT(token_digest) DO UPDATE SET session_id=EXCLUDED.session_id,family_id=EXCLUDED.family_id,
            binding_id=EXCLUDED.binding_id,token_ciphertext=EXCLUDED.token_ciphertext,registered_at=clock_timestamp()`,
			session, family, id, q.Environment, q.Bundle, digest, ciphertext)
	}
	if err != nil {
		return err
	}
	return tx.Commit(ctx)
}

func voipAAD(deployment string, user User, family, id, environment, bundle string) string {
	return strings.Join([]string{"voip-v1", deployment, user.RestoreEpoch, user.ID, user.DeviceID, family, id, environment, bundle}, "|")
}

func (a *App) notifyVoIP(ctx context.Context, call rtcCall, status int) {
	if !a.Config.voipNotify || status != http.StatusCreated || call.State != "ringing" || call.publishing != nil {
		return
	}
	invite := voipInvite{call.ID, call.Mode, call.Callee, call.Epoch, call.Deadline.Unix()}
	if !invite.valid(time.Now()) {
		return
	}
	// Keep the admission proof alive only for the local handoff. Never wait for APNs here.
	limited, cancel := context.WithTimeout(ctx, 750*time.Millisecond)
	defer cancel()
	_ = a.rpc(limited, "identity", voipNotifyPath, invite, nil)
}

func (a *App) receiveVoIP(w http.ResponseWriter, r *http.Request) error {
	if r.Header.Get("X-JobsIM-Caller") != "conversation" || !(a.hasGatewayProjectionFence(r, false) || a.hasGatewayProjectionFence(r, true)) {
		return fail(403, "VIDEO_CALL_FORBIDDEN", "Call owner required")
	}
	var invite voipInvite
	if err := decode(r, &invite); err != nil {
		return err
	}
	if !invite.valid(time.Now()) {
		return fail(400, "VOIP_INVITE_INVALID", "Invalid or expired call")
	}
	if a.Config.voip != nil {
		if err := a.dispatchVoIP(r.Context(), invite); err != nil {
			return err
		}
	}
	w.WriteHeader(http.StatusNoContent)
	return nil
}

type voipTarget struct {
	binding, family, device string
	ciphertext              []byte
	registered              time.Time
}

func (a *App) dispatchVoIP(ctx context.Context, v voipInvite) error {
	p := a.Config.voip
	if !v.valid(time.Now()) || !p.ready() {
		return nil
	}
	// Claim each still-authorised device once. Rechecking the original family keeps a
	// re-login, restore or concurrent token rotation out of an earlier invitation.
	rows, err := a.DB.Query(ctx, `UPDATE auth.voip_tokens t SET last_call_id=$1
        FROM auth.sessions s JOIN auth.users u ON u.id=s.user_id JOIN auth.instance i ON i.singleton
        WHERE t.session_id=s.id AND t.family_id=s.family_id AND t.last_call_id IS DISTINCT FROM $1
        AND s.user_id=$2 AND i.restore_epoch::text=$3 AND t.environment=$4 AND t.bundle_id=$5
        AND (NOT s.debug_admin_auth OR ($6 AND u.admin)) AND `+voipSession+`
        RETURNING t.binding_id::text,s.family_id::text,s.device_id::text,t.token_ciphertext,t.registered_at`,
		v.CallID, v.CalleeID, v.Epoch, p.environment, p.bundle, !a.Config.adminTOTPRequired())
	if err != nil {
		return err
	}
	defer rows.Close()
	var targets []voipTarget
	for rows.Next() {
		var t voipTarget
		if err = rows.Scan(&t.binding, &t.family, &t.device, &t.ciphertext, &t.registered); err != nil {
			return err
		}
		targets = append(targets, t)
	}
	if err = rows.Err(); err != nil {
		return err
	}
	for _, target := range targets {
		select {
		case p.slots <- struct{}{}:
			go func() {
				defer func() { <-p.slots }()
				a.sendVoIP(v, target)
			}()
		default:
			return nil
		}
	}
	return nil
}

func (a *App) sendVoIP(v voipInvite, t voipTarget) {
	p := a.Config.voip
	user := User{ID: v.CalleeID, DeviceID: t.device, RestoreEpoch: v.Epoch}
	token, err := a.unseal(t.ciphertext, voipAAD(a.Config.DeploymentID, user, t.family, t.binding, p.environment, p.bundle))
	if err != nil {
		return
	}
	ctx, cancel := context.WithDeadline(context.Background(), time.Unix(v.ExpiresAt, 0))
	defer cancel()
	payload := voipPayload{voipInvite: v, DeploymentID: a.Config.DeploymentID, DeviceID: t.device, FamilyID: t.family}
	if p.invalidDevice(ctx, token, payload, t.registered) {
		// Even re-registering the same token creates a new binding.
		_, _ = a.DB.Exec(ctx, `DELETE FROM auth.voip_tokens WHERE binding_id=$1`, t.binding)
	}
}
