// membership.go
// JobsIM
// Created by Jobs on 2026年12月23日，星期三.

package jobsim

import (
	"bytes"
	"encoding/json"
	"errors"
	"net/http"
	"time"

	"github.com/jackc/pgx/v5"
)

type membershipLookup struct {
	UserID string `json:"userId"`
	Epoch  string `json:"restoreEpoch"`
}

func (a *App) membershipRoutes(h func(string, func(http.ResponseWriter, *http.Request) error), internal func(func(http.ResponseWriter, *http.Request) error) func(http.ResponseWriter, *http.Request) error) {
	h("GET /api/admin/membership", a.adminMembership)
	h("POST /api/admin/membership/preview", a.adminMembership)
	h("PUT /api/admin/membership", a.adminMembership)
	h("GET /api/me/membership", func(w http.ResponseWriter, r *http.Request) error {
		actor, err := a.current(r)
		if err != nil {
			return err
		}
		return a.writeMembership(w, r, membershipLookup{actor.ID, actor.RestoreEpoch})
	})
	h("POST /internal/membership", internal(func(w http.ResponseWriter, r *http.Request) error {
		var lookup membershipLookup
		if err := decode(r, &lookup); err != nil {
			return err
		}
		if r.Header.Get("X-JobsIM-Caller") != "message" || !membershipID(lookup.UserID) || lookup.Epoch == "" {
			return fail(403, "INVALID_PRINCIPAL", "Personal message service required")
		}
		return a.writeMembership(w, r, lookup)
	}))
}

func (a *App) writeMembership(w http.ResponseWriter, r *http.Request, q membershipLookup) error {
	status, err := a.membershipFor(r.Context(), q.UserID, q.Epoch)
	if err != nil {
		return err
	}
	w.Header().Set("Cache-Control", "no-store")
	respond(w, 200, status)
	return nil
}

func (a *App) adminMembership(w http.ResponseWriter, r *http.Request) error {
	ctx := r.Context()
	actor, err := a.current(r)
	if err != nil {
		return err
	}
	if !actor.Admin {
		return fail(403, "ADMIN_REQUIRED", "Administrator required")
	}
	w.Header().Set("Cache-Control", "no-store")
	if r.Method == http.MethodGet {
		tx, err := a.DB.BeginTx(ctx, pgx.TxOptions{IsoLevel: pgx.RepeatableRead, AccessMode: pgx.ReadOnly})
		if err != nil {
			return err
		}
		defer tx.Rollback(ctx)
		state, err := membershipState(ctx, tx, actor.RestoreEpoch, r.URL.Query().Get("version"), false)
		if err != nil {
			return err
		}
		rows, err := tx.Query(ctx, `SELECT policy_version::text,actor_id::text,activated_at FROM control.membership_policies
            WHERE restore_epoch=$1 ORDER BY policy_version DESC LIMIT 50`, actor.RestoreEpoch)
		if err != nil {
			return err
		}
		state.History, err = pgx.CollectRows(rows, pgx.RowToStructByPos[membershipRevision])
		if err != nil {
			return err
		}
		respond(w, 200, state)
		return nil
	}

	publishing := r.Method == http.MethodPut
	var draft membershipDraft
	raw, err := readAdminBody(r, &draft)
	if err != nil {
		return err
	}
	if !json.Valid(raw) || draft.ExpectedVersion == "" {
		return invalidMembership()
	}
	var digest []byte
	if publishing {
		if len(draft.RequestID) < 8 || len(draft.RequestID) > 128 || !membershipID(draft.StepUpID) {
			return invalidMembership()
		}
		canonical, err := canonicalAdminPayload(raw)
		if err != nil {
			return err
		}
		digest = keyedDigest(a.Config.Key, membershipAction, canonical)
	}
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	current, err := membershipState(ctx, tx, actor.RestoreEpoch, "", publishing)
	if err != nil {
		return err
	}
	if publishing {
		var original []byte
		var version, user, epoch string
		err = tx.QueryRow(ctx, `SELECT request_digest,policy_version::text,actor_id::text,restore_epoch::text
            FROM control.membership_policies WHERE request_id=$1`, draft.RequestID).Scan(&original, &version, &user, &epoch)
		if err == nil {
			if user != actor.ID || epoch != actor.RestoreEpoch || !bytes.Equal(original, digest) {
				return fail(409, "IDEMPOTENCY_CONFLICT", "Original operation differs")
			}
			respond(w, 200, map[string]string{"version": version})
			return nil
		}
		if !errors.Is(err, pgx.ErrNoRows) {
			return err
		}
	}
	if current.Version != draft.ExpectedVersion {
		return fail(409, "VERSION_CONFLICT", "Policy changed. Refresh and preview again")
	}
	var now time.Time
	if err = tx.QueryRow(ctx, "SELECT clock_timestamp()").Scan(&now); err != nil {
		return err
	}
	preview, verify, err := previewMembership(draft.membershipPolicy, current.membershipPolicy, current.Enabled, now)
	if err != nil {
		return err
	}
	if publishing && !a.validMembershipPreview(actor, draft, current.Enabled, now) {
		return fail(409, "MEMBERSHIP_PREVIEW_REQUIRED", "Preview this policy again")
	}
	// Verify only new or changed positive grants. Revocation must remain possible after account deletion.
	for len(verify) > 0 {
		n := min(len(verify), 200)
		var result struct {
			Items []User `json:"items"`
		}
		if err = a.rpc(ctx, "identity", "/internal/users", map[string]any{"ids": verify[:n]}, &result); err != nil {
			return err
		}
		if len(result.Items) != n {
			return invalidMembership()
		}
		verify = verify[n:]
	}
	if !publishing {
		preview.PreviewID = a.membershipPreviewID(actor, draft, current.Enabled, str(now.Add(10*time.Minute).Unix()))
		respond(w, 200, preview)
		return nil
	}
	if err = a.adminStepUp(r, actor, draft.StepUpID, membershipAction, "membership", draft.RequestID, raw); err != nil {
		return err
	}
	version, err := activateMembership(ctx, tx, actor, draft, digest)
	if err != nil {
		return err
	}
	if err = tx.Commit(ctx); err != nil {
		return err
	}
	respond(w, 200, map[string]string{"version": version})
	return nil
}
