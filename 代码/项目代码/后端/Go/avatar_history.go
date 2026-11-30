package jobsim

import (
	"context"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
)

func init() {
	migrations["directory"] += `
CREATE TABLE IF NOT EXISTS directory.avatar_history_deletions(
	user_id uuid NOT NULL, avatar_id uuid NOT NULL, deleted_at timestamptz NOT NULL DEFAULT now(),
	PRIMARY KEY(user_id,avatar_id)
);`
}

const avatarHistoryCandidates = `WITH published AS (
	SELECT result->>'avatarId' id, COALESCE(result->>'thumbnailId','') thumb, created_at
	FROM directory.avatar_operations WHERE user_id=$1 AND state='completed' AND result->>'status'='applied'
), profile AS (
	SELECT avatar_object_id::text id, COALESCE(avatar_thumbnail_id::text,'') thumb, updated_at
	FROM directory.profiles WHERE user_id=$1 AND avatar_object_id IS NOT NULL
), candidates AS (
	SELECT published.*, EXISTS(SELECT 1 FROM profile WHERE profile.id=published.id) AS active FROM published
	UNION ALL SELECT profile.*, true FROM profile WHERE NOT EXISTS(SELECT 1 FROM published WHERE published.id=profile.id)
)`

type avatarHistoryItem struct {
	ID           string    `json:"id"`
	URL          string    `json:"avatarURL"`
	ThumbnailURL string    `json:"avatarThumbnailURL"`
	CreatedAt    time.Time `json:"createdAt"`
	Current      bool      `json:"current"`
	ContentType  string    `json:"contentType"`
	thumbnailID  string
}

func (a *App) avatarHistory(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	ctx := r.Context()
	rows, err := a.DB.Query(ctx, avatarHistoryCandidates+`
		SELECT id,thumb,created_at,active FROM candidates c WHERE id IS NOT NULL
		AND NOT EXISTS(SELECT 1 FROM directory.avatar_history_deletions d WHERE d.user_id=$1 AND d.avatar_id::text=c.id)
		ORDER BY active DESC, created_at DESC, id DESC`, u.ID)
	if err != nil {
		return err
	}
	candidates, err := pgx.CollectRows(rows, func(row pgx.CollectableRow) (avatarHistoryItem, error) {
		var item avatarHistoryItem
		err := row.Scan(&item.ID, &item.thumbnailID, &item.CreatedAt, &item.Current)
		return item, err
	})
	if err != nil {
		return err
	}
	items := make([]avatarHistoryItem, 0, len(candidates))
	for start := 0; start < len(candidates); start += 40 {
		batch := candidates[start:min(start+40, len(candidates))]
		ids := make([]string, 0, len(batch)*2)
		for _, item := range batch {
			if validAssetID(item.ID) {
				ids = append(ids, item.ID)
			}
			if validAssetID(item.thumbnailID) {
				ids = append(ids, item.thumbnailID)
			}
		}
		if len(ids) == 0 {
			continue
		}
		var present map[string]string
		if err = a.rpc(ctx, "media", "/internal/avatar/history-presence", map[string]any{"ownerId": u.ID, "ids": ids}, &present); err != nil {
			return err
		}
		for _, item := range batch {
			if present[item.ID] != "" {
				item.URL = "/api/avatars/" + item.ID
				item.ContentType = present[item.ID]
				if present[item.thumbnailID] != "" {
					item.ThumbnailURL = "/api/avatars/" + item.thumbnailID
				}
				items = append(items, item)
			}
		}
	}
	respond(w, 200, map[string]any{"items": items})
	return nil
}

func (a *App) avatarHistoryPresence(w http.ResponseWriter, r *http.Request) error {
	if r.Header.Get("X-JobsIM-Caller") != "directory" {
		return fail(403, "AVATAR_FORBIDDEN", "Avatar directory owner required")
	}
	var q struct {
		Owner string   `json:"ownerId"`
		IDs   []string `json:"ids"`
	}
	if err := decode(r, &q); err != nil {
		return err
	}
	if !validAssetID(q.Owner) || len(q.IDs) == 0 || len(q.IDs) > 80 {
		return fail(400, "INVALID_AVATAR_ID", "Invalid avatar history inputs")
	}
	for _, id := range q.IDs {
		if !validAssetID(id) {
			return fail(400, "INVALID_AVATAR_ID", "Invalid avatar history identity")
		}
	}
	rows, err := a.DB.Query(r.Context(), `SELECT id::text,size_bytes,content_type FROM media.objects
		WHERE owner_id=$1 AND id=ANY($2::uuid[]) AND storage_key=id::text AND purpose='profile_avatar'
		AND NOT EXISTS(SELECT 1 FROM media.account_erasure_floors WHERE user_id=$1)`, q.Owner, q.IDs)
	if err != nil {
		return err
	}
	defer rows.Close()
	present := make(map[string]string)
	for rows.Next() {
		var id, contentType string
		var size int64
		if err = rows.Scan(&id, &size, &contentType); err != nil {
			return err
		}
		info, statErr := os.Lstat(filepath.Join(a.Config.StateDir, "Media", id))
		if statErr == nil && info.Mode().IsRegular() && info.Size() == size {
			present[id] = contentType
		}
	}
	if err = rows.Err(); err != nil {
		return err
	}
	respond(w, 200, present)
	return nil
}

func (a *App) selectAvatarHistory(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	id := strings.ToLower(r.PathValue("id"))
	if !validAssetID(id) {
		return fail(404, "AVATAR_UNAVAILABLE", "Avatar unavailable")
	}
	var request struct {
		ExpectedVersion string `json:"expectedVersion"`
	}
	if err = decode(r, &request); err != nil {
		return err
	}
	if request.ExpectedVersion == "" {
		return fail(400, "AVATAR_OPERATION_REQUIRED", "Expected profile version required")
	}
	ctx := r.Context()
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	var current, pending *string
	var version int64
	if err = tx.QueryRow(ctx, `SELECT avatar_object_id::text,pending_avatar_operation_id,row_version
		FROM directory.profiles WHERE user_id=$1 FOR UPDATE`, u.ID).Scan(&current, &pending, &version); err != nil {
		if err == pgx.ErrNoRows {
			return fail(404, "AVATAR_UNAVAILABLE", "Avatar unavailable")
		}
		return err
	}
	if current != nil && *current == id {
		respond(w, 200, map[string]bool{"selected": true})
		return nil
	}
	if str(version) != request.ExpectedVersion {
		return fail(409, "VERSION_CONFLICT", "Reload the current profile")
	}
	var thumbnail string
	err = tx.QueryRow(ctx, avatarHistoryCandidates+`SELECT thumb FROM candidates c WHERE id=$2
		AND NOT EXISTS(SELECT 1 FROM directory.avatar_history_deletions d WHERE d.user_id=$1 AND d.avatar_id::text=c.id)
		ORDER BY created_at DESC LIMIT 1`, u.ID, id).Scan(&thumbnail)
	if err == pgx.ErrNoRows {
		return fail(404, "AVATAR_UNAVAILABLE", "Avatar unavailable")
	}
	if err != nil {
		return err
	}
	ids := []string{id}
	if validAssetID(thumbnail) {
		ids = append(ids, thumbnail)
	}
	var present map[string]string
	if err = a.rpc(ctx, "media", "/internal/avatar/history-presence", map[string]any{"ownerId": u.ID, "ids": ids}, &present); err != nil {
		return err
	}
	if present[id] == "" {
		return fail(404, "AVATAR_UNAVAILABLE", "Avatar unavailable")
	}
	if present[thumbnail] == "" {
		thumbnail = ""
	}
	if pending != nil {
		if _, err = tx.Exec(ctx, `UPDATE directory.avatar_operations SET state='superseded',
			result=jsonb_build_object('status','superseded','operationId',$2::text)
			WHERE user_id=$1 AND request_id=$2 AND state='prepared'`, u.ID, *pending); err != nil {
			return err
		}
	}
	if _, err = tx.Exec(ctx, `UPDATE directory.profiles SET avatar_object_id=$2,avatar_thumbnail_id=NULLIF($3,'')::uuid,
		pending_avatar_operation_id=NULL,row_version=row_version+1,updated_at=now() WHERE user_id=$1`, u.ID, id, thumbnail); err != nil {
		return err
	}
	if err = tx.Commit(ctx); err != nil {
		return err
	}
	respond(w, 200, map[string]bool{"selected": true})
	return nil
}

func (a *App) canReadOwnAvatarHistory(ctx context.Context, user, object string) (bool, error) {
	var allowed bool
	err := a.DB.QueryRow(ctx, avatarHistoryCandidates+`SELECT EXISTS(
		SELECT 1 FROM candidates c WHERE (id=$2 OR thumb=$2)
		AND NOT EXISTS(SELECT 1 FROM directory.avatar_history_deletions d WHERE d.user_id=$1 AND d.avatar_id::text=c.id)
	)`, user, object).Scan(&allowed)
	return allowed, err
}

func removeAvatarHistory(ctx context.Context, tx pgx.Tx, user, id string) error {
	if _, err := tx.Exec(ctx, `INSERT INTO directory.avatar_history_deletions(user_id,avatar_id)
		VALUES($1,$2) ON CONFLICT DO NOTHING`, user, id); err != nil {
		return err
	}
	_, err := tx.Exec(ctx, `UPDATE directory.profiles SET avatar_object_id=NULL,avatar_thumbnail_id=NULL,
		row_version=row_version+1,updated_at=now() WHERE user_id=$1 AND avatar_object_id=$2`, user, id)
	return err
}

func (a *App) deleteAvatarHistory(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	id := strings.ToLower(r.PathValue("id"))
	if !validAssetID(id) {
		return fail(404, "AVATAR_UNAVAILABLE", "Avatar unavailable")
	}
	ctx := r.Context()
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	if _, err = tx.Exec(ctx, `SELECT user_id FROM directory.profiles WHERE user_id=$1 FOR UPDATE`, u.ID); err != nil {
		return err
	}
	var owned bool
	if err = tx.QueryRow(ctx, avatarHistoryCandidates+`SELECT EXISTS(SELECT 1 FROM candidates WHERE id=$2)
		OR EXISTS(SELECT 1 FROM directory.avatar_history_deletions WHERE user_id=$1 AND avatar_id::text=$2)`, u.ID, id).Scan(&owned); err != nil {
		return err
	}
	if !owned {
		return fail(404, "AVATAR_UNAVAILABLE", "Avatar unavailable")
	}
	payload := map[string]any{"userId": u.ID, "avatarId": id}
	operation := "avatar-history-delete:" + u.ID + ":" + id
	const kind = "directory.avatar_history_delete"
	if err = a.protect(ctx, operation, "intent", kind, payload); err != nil {
		return err
	}
	if err = removeAvatarHistory(ctx, tx, u.ID, id); err != nil {
		return err
	}
	if err = tx.Commit(ctx); err != nil {
		return err
	}
	if err = a.protect(ctx, operation, "result", kind, payload); err != nil {
		return err
	}
	respond(w, 200, map[string]bool{"deleted": true})
	return nil
}
