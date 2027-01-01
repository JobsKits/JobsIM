// admin_registrations.go
// JobsIM
// Created by Jobs on 2026年12月19日，星期六.

package jobsim

import (
	"net/http"
	"strconv"
	"strings"
	"time"
	"unicode/utf8"

	"github.com/jackc/pgx/v5"
)

type registeredAccount struct {
	ID           string    `json:"id"`
	Username     string    `json:"username"`
	DisplayName  string    `json:"displayName"`
	RegisteredAt time.Time `json:"registeredAt"`
	Online       bool      `json:"online"`
}

func (a *App) adminRegisteredUsers(w http.ResponseWriter, r *http.Request) error {
	w.Header().Set("Cache-Control", "no-store")
	actor, err := a.current(r)
	if err != nil {
		return err
	}
	if !actor.Admin {
		return fail(403, "ADMIN_REQUIRED", "Administrator required")
	}

	params := r.URL.Query()
	page, limit := int64(1), int64(20)
	if params.Has("page") {
		page, err = strconv.ParseInt(params.Get("page"), 10, 32)
		if err != nil || page < 1 {
			return fail(400, "INVALID_PAGE", "Page must be a positive integer")
		}
	}
	if params.Has("limit") {
		limit, err = strconv.ParseInt(params.Get("limit"), 10, 32)
		if err != nil || limit < 1 || limit > 100 {
			return fail(400, "INVALID_LIMIT", "Limit must be between 1 and 100")
		}
	}
	q := strings.TrimPrefix(strings.TrimSpace(params.Get("q")), "@")
	if !utf8.ValidString(q) || strings.ContainsRune(q, 0) {
		return fail(400, "INVALID_QUERY", "Invalid search text")
	}

	// Count and page use one identity snapshot, including when the page is empty.
	ctx := r.Context()
	tx, err := a.DB.BeginTx(ctx, pgx.TxOptions{IsoLevel: pgx.RepeatableRead, AccessMode: pgx.ReadOnly})
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	const filter = `FROM auth.users u WHERE ` + registeredMonitorUser + `
		AND ($1 = '' OR strpos(lower(u.username), $1) > 0 OR strpos(u.id::text, $1) > 0)`
	q = strings.ToLower(q)
	var total int64
	if err = tx.QueryRow(ctx, "SELECT count(*) "+filter, q).Scan(&total); err != nil {
		return err
	}
	const query = `SELECT u.id::text, u.username, u.display_name, u.created_at, EXISTS(
		SELECT 1 FROM auth.sessions s
		JOIN auth.presence_leases p ON p.session_id = s.id
		CROSS JOIN auth.instance i
		WHERE i.singleton AND s.user_id = u.id AND ` + onlineMonitorUser + `
	) ` + filter + ` ORDER BY u.created_at DESC, u.id DESC LIMIT $2 OFFSET $3`
	rows, err := tx.Query(ctx, query, q, limit, (page-1)*limit)
	if err != nil {
		return err
	}
	items, err := pgx.CollectRows(rows, pgx.RowToStructByPos[registeredAccount])
	if err != nil {
		return err
	}
	if err = tx.Commit(ctx); err != nil {
		return err
	}

	// Directory owns edited nicknames. Fetch this page in one batch and never
	// expose profile metadata or the account-management fields to the table.
	profiles := make([]User, len(items))
	for i, item := range items {
		profiles[i] = User{ID: item.ID, DisplayName: item.DisplayName}
	}
	if err = a.hydrateProfiles(ctx, profiles); err != nil {
		return err
	}
	for i := range items {
		items[i].DisplayName = profiles[i].DisplayName
		items[i].RegisteredAt = items[i].RegisteredAt.UTC()
	}
	respond(w, http.StatusOK, map[string]any{"items": items, "total": total})
	return nil
}
