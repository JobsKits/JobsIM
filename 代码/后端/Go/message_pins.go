package jobsim

import (
	"context"
	"net/http"
	"time"

	"github.com/jackc/pgx/v5"
)

func init() {
	migrations["message"] += `
ALTER TABLE message.pins ADD COLUMN IF NOT EXISTS pinned_at timestamptz;
ALTER TABLE message.pins ALTER COLUMN pinned_at SET DEFAULT clock_timestamp();
CREATE TABLE IF NOT EXISTS message.personal_pins(
	message_id uuid NOT NULL REFERENCES message.messages(id),
	user_id uuid NOT NULL,
	pinned_at timestamptz NOT NULL DEFAULT clock_timestamp(),
	PRIMARY KEY(message_id,user_id)
);
CREATE INDEX IF NOT EXISTS personal_pins_owner ON message.personal_pins(user_id,message_id);
`
}

func (a *App) setPersonalMessagePin(ctx context.Context, user, message string, add bool) error {
	if !add {
		_, err := a.DB.Exec(ctx, `DELETE FROM message.personal_pins WHERE message_id=$1 AND user_id=$2`, message, user)
		return err
	}
	// A private pin is separate from the shared version and its public event stream.
	_, err := a.DB.Exec(ctx, `INSERT INTO message.personal_pins(message_id,user_id)
		VALUES($1,$2) ON CONFLICT DO NOTHING`, message, user)
	return err
}

func (a *App) listMessagePins(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	conversation := r.PathValue("id")
	if !validObjectID(conversation) {
		return fail(400, "INVALID_CONVERSATION_ID", "A conversation ID is required")
	}
	ctx := r.Context()
	meta, err := a.member(ctx, u.ID, conversation)
	if err != nil {
		return err
	}
	var joined time.Time
	if meta["kind"] == "group" {
		value, _ := meta["joinedAt"].(string)
		joined, err = time.Parse(time.RFC3339Nano, value)
		if err != nil {
			return fail(503, "MEMBERSHIP_UNAVAILABLE", "Could not read the current group membership start")
		}
	}
	rows, err := a.DB.Query(ctx, `SELECT `+messageColumns+`
		FROM message.messages m
		LEFT JOIN message.pins shared ON shared.message_id=m.id
		LEFT JOIN message.personal_pins personal ON personal.message_id=m.id AND personal.user_id=$2
		WHERE m.conversation_id=$1 AND m.created_at >= $3 AND NOT m.deleted AND NOT m.content_unavailable
			AND (personal.user_id IS NOT NULL OR shared.actor_id IS NOT NULL)
		ORDER BY GREATEST(personal.pinned_at, COALESCE(shared.pinned_at,m.created_at)) DESC, m.id DESC`,
		conversation, u.ID, joined)
	if err != nil {
		return err
	}
	candidates, err := pgx.CollectRows(rows, func(row pgx.CollectableRow) (Message, error) {
		return scanMessage(row)
	})
	if err != nil {
		return err
	}
	items := make([]Message, 0, len(candidates))
	for _, m := range candidates {
		if err = a.retentionReadState(ctx, &m); err != nil {
			return err
		}
		if m.Deleted || m.ContentUnavailable {
			continue
		}
		if err = a.enrich(ctx, &m, u.ID); err != nil {
			return err
		}
		if !m.PinnedSelf && !m.PinnedShared {
			continue
		}
		a.projectMessage(ctx, &m, u.ID, meta)
		if !m.ForwardUnavailable {
			items = append(items, m)
		}
	}
	respond(w, 200, map[string]any{"items": items})
	return nil
}
