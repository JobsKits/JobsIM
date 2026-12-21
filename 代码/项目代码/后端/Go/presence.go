package jobsim

import (
	"context"
	"net/http"
	"strings"
)

const ownPresencePath = "/api/me/presence"
const contactsPresencePath = "/api/contacts/presence"
const directoryPresenceLookupPath = "/internal/presence/status"
const presenceBatchLimit = 100

func init() {
	migrations["identity"] += `
CREATE UNLOGGED TABLE IF NOT EXISTS auth.presence_leases(
	session_id uuid PRIMARY KEY REFERENCES auth.sessions(id) ON DELETE CASCADE,
	expires_at timestamptz NOT NULL
);
CREATE INDEX IF NOT EXISTS presence_expiration ON auth.presence_leases(expires_at);
CREATE INDEX IF NOT EXISTS presence_session_user ON auth.sessions(user_id) WHERE revoked_at IS NULL;
`
}

type presenceItem struct {
	UserID string `json:"userId"`
	Online bool   `json:"online"`
}

type presenceBatch struct {
	Items []presenceItem `json:"items"`
}

type presenceRequest struct {
	UserIDs []string `json:"userIds"`
}

const validPresenceSession = `s.family_id IS NOT NULL
	AND s.revoked_at IS NULL
	AND NOT s.web_pending
	AND s.export_pending_operation_id IS NULL
	AND s.access_expires_at > statement_timestamp()
	AND s.expires_at > statement_timestamp()
	AND s.generation = u.credential_generation
	AND s.security_version = u.security_version
	AND s.restore_epoch = i.restore_epoch
	AND s.source_context_id = 'personal'
	AND s.source_generation = i.personal_source_generation`

const availablePresenceUser = `u.state = 'active'
	AND u.recovery_state = 'normal'
	AND u.deletion_state = 'none'
	AND u.pending_operation_id IS NULL`

func (a *App) updateOwnPresence(w http.ResponseWriter, r *http.Request) error {
	user, err := a.current(r)
	if err != nil {
		return err
	}
	var request struct {
		Online *bool `json:"online"`
	}
	if err = decode(r, &request); err != nil {
		return err
	}
	if request.Online == nil {
		return fail(400, "INVALID_PRESENCE", "An online boolean is required")
	}
	token := bearer(r)
	if !strings.HasPrefix(r.Header.Get("Authorization"), "Bearer ") {
		browser, browserErr := a.browserSession(r.Context(), token)
		if browserErr != nil {
			return browserErr
		}
		token = browser.Credentials.Token
	}
	if err = a.setPresenceLease(r.Context(), user, tokenDigest(token), *request.Online); err != nil {
		return err
	}
	respond(w, http.StatusNoContent, nil)
	return nil
}

func (a *App) setPresenceLease(ctx context.Context, user User, digest []byte, online bool) error {
	session := `SELECT s.id FROM auth.sessions s
	JOIN auth.users u ON u.id = s.user_id
	CROSS JOIN auth.instance i
	WHERE i.singleton AND u.id = $1 AND s.device_id = $2 AND s.token_digest = $3
	AND ` + availablePresenceUser + " AND " + validPresenceSession
	if !online {
		_, err := a.DB.Exec(ctx, "DELETE FROM auth.presence_leases WHERE session_id IN ("+session+")", user.ID, user.DeviceID, digest)
		return err
	}
	tag, err := a.DB.Exec(ctx, `INSERT INTO auth.presence_leases(session_id, expires_at)
	SELECT current_session.id, statement_timestamp() + INTERVAL '90 seconds' FROM (`+session+`) current_session
	ON CONFLICT (session_id) DO UPDATE SET expires_at = GREATEST(auth.presence_leases.expires_at, EXCLUDED.expires_at)`,
		user.ID, user.DeviceID, digest)
	if err == nil && tag.RowsAffected() == 0 {
		return fail(401, "UNAUTHORIZED", "Sign in again")
	}
	return err
}

func readPresenceRequest(r *http.Request) (presenceRequest, error) {
	var request presenceRequest
	if err := decode(r, &request); err != nil {
		return request, err
	}
	if request.UserIDs == nil || len(request.UserIDs) > presenceBatchLimit {
		return request, fail(400, "INVALID_PRESENCE", "Supply up to 100 user IDs")
	}
	for _, id := range request.UserIDs {
		if !validAssetID(id) {
			return request, fail(400, "INVALID_PRESENCE", "Invalid user ID")
		}
	}
	return request, nil
}

func (a *App) readContactsPresence(w http.ResponseWriter, r *http.Request) error {
	user, err := a.current(r)
	if err != nil {
		return err
	}
	request, err := readPresenceRequest(r)
	if err != nil {
		return err
	}
	visible, err := a.presenceContactIDs(r.Context(), user.ID, request.UserIDs)
	if err != nil {
		return err
	}
	result := presenceBatch{Items: []presenceItem{}}
	if len(visible) != 0 {
		if err = a.rpc(r.Context(), "identity", directoryPresenceLookupPath, presenceRequest{UserIDs: visible}, &result); err != nil {
			return err
		}
	}
	respond(w, http.StatusOK, result)
	return nil
}

func (a *App) presenceContactIDs(ctx context.Context, userID string, candidates []string) ([]string, error) {
	rows, err := a.DB.Query(ctx, `SELECT DISTINCT peer.id::text FROM unnest($2::uuid[]) AS peer(id)
	WHERE peer.id = $1::uuid OR (
		EXISTS (SELECT 1 FROM directory.contacts c WHERE c.owner_id = $1 AND c.peer_id = peer.id AND c.state = 'friend')
		AND EXISTS (SELECT 1 FROM directory.contacts c WHERE c.owner_id = peer.id AND c.peer_id = $1 AND c.state = 'friend')
		AND NOT EXISTS (SELECT 1 FROM directory.blocks b WHERE
			(b.owner_id = $1 AND b.peer_id = peer.id) OR (b.owner_id = peer.id AND b.peer_id = $1))
	)
	ORDER BY 1`, userID, candidates)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var ids []string
	for rows.Next() {
		var id string
		if err = rows.Scan(&id); err != nil {
			return nil, err
		}
		ids = append(ids, id)
	}
	return ids, rows.Err()
}

func (a *App) readDirectoryPresence(w http.ResponseWriter, r *http.Request) error {
	if r.Header.Get("X-JobsIM-Caller") != "directory" {
		return fail(403, "PRESENCE_OWNER_REQUIRED", "Only directory may project contact presence")
	}
	request, err := readPresenceRequest(r)
	if err != nil {
		return err
	}
	result, err := a.readPresenceLeases(r.Context(), request.UserIDs)
	if err != nil {
		return err
	}
	respond(w, http.StatusOK, result)
	return nil
}

func (a *App) readPresenceLeases(ctx context.Context, userIDs []string) (presenceBatch, error) {
	result := presenceBatch{Items: []presenceItem{}}
	rows, err := a.DB.Query(ctx, `SELECT u.id::text, EXISTS(
		SELECT 1 FROM auth.sessions s JOIN auth.presence_leases p ON p.session_id = s.id
		WHERE s.user_id = u.id AND p.expires_at > statement_timestamp() AND `+validPresenceSession+`
	) FROM auth.users u CROSS JOIN auth.instance i
	WHERE i.singleton AND u.id = ANY($1::uuid[]) AND `+availablePresenceUser+" ORDER BY u.id", userIDs)
	if err != nil {
		return result, err
	}
	defer rows.Close()
	for rows.Next() {
		var item presenceItem
		if err = rows.Scan(&item.UserID, &item.Online); err != nil {
			return result, err
		}
		result.Items = append(result.Items, item)
	}
	return result, rows.Err()
}
