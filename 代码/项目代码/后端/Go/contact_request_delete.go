package jobsim

import (
	"net/http"
	"strings"

	"github.com/jackc/pgx/v5"
)

func init() {
	migrations["directory"] += `ALTER TABLE directory.contact_requests ADD COLUMN IF NOT EXISTS recipient_deleted_at timestamptz;`
}

func (a *App) deleteIncomingContactRequest(w http.ResponseWriter, r *http.Request) error {
	recipient, err := a.current(r)
	if err != nil {
		return err
	}
	id := strings.ToLower(r.PathValue("id"))
	if !validAssetID(id) {
		return fail(404, "REQUEST_NOT_FOUND", "Request unavailable")
	}
	ctx := r.Context()
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	var requester string
	err = tx.QueryRow(ctx, `SELECT requester_id::text FROM directory.contact_requests WHERE id=$1 AND recipient_id=$2`, id, recipient.ID).Scan(&requester)
	if err == pgx.ErrNoRows {
		return fail(404, "REQUEST_NOT_FOUND", "Request unavailable")
	}
	if err != nil {
		return err
	}
	if err = relationLock(ctx, tx, requester, recipient.ID); err != nil {
		return err
	}
	var state string
	var deleted bool
	err = tx.QueryRow(ctx, `SELECT state,recipient_deleted_at IS NOT NULL
		FROM directory.contact_requests WHERE id=$1 AND recipient_id=$2 FOR UPDATE`, id, recipient.ID).Scan(&state, &deleted)
	if err != nil {
		return err
	}
	if !deleted {
		if state == "pending" {
			state = "rejected"
		}
		if _, err = tx.Exec(ctx, `UPDATE directory.contact_requests SET state=$3,recipient_deleted_at=clock_timestamp()
			WHERE id=$1 AND recipient_id=$2`, id, recipient.ID, state); err != nil {
			return err
		}
	}
	if err = tx.Commit(ctx); err != nil {
		return err
	}
	respond(w, http.StatusOK, map[string]any{"id": id, "deleted": true})
	return nil
}
