// profile_code.go
// JobsIM
// Created by Jobs on 2026年11月27日，星期五.

package jobsim

import (
	"context"
	"encoding/base64"
	"encoding/json"
	"errors"
	"net/http"
	"time"

	"github.com/jackc/pgx/v5"
)

const profileCodePath = "/api/me/profile-code"
const profileTransferPath = "/api/media/profile-files"

const (
	profileTemporaryCodeLifetime         = 5 * time.Minute
	profileStandaloneContactCodeLifetime = 7 * 24 * time.Hour
)

type profileCode struct {
	ID      string `json:"id"`
	Owner   string `json:"owner"`
	Purpose string `json:"purpose"`
	Epoch   string `json:"epoch"`
	Expires int64  `json:"expires"`
}

func init() {
	migrations["media"] += `
CREATE TABLE IF NOT EXISTS media.profile_file_offers (
	id uuid PRIMARY KEY, owner_id uuid NOT NULL, sender_id uuid NOT NULL,
	object_id uuid NOT NULL UNIQUE, restore_epoch text NOT NULL, expires_at timestamptz NOT NULL,
	accepted boolean
);
CREATE INDEX IF NOT EXISTS profile_file_owner_expiry ON media.profile_file_offers(owner_id,expires_at);`
}

func (a *App) profileCodeAAD() string {
	return "profile-qr-v1:" + a.Config.DeploymentID
}

func (a *App) profileCodeRoutes(h func(string, func(http.ResponseWriter, *http.Request) error)) {
	h("POST "+profileCodePath, a.issueProfileCode)
	h("POST "+profileCodePath+"/resolve", a.inspectProfileCode)
}

func (a *App) issueProfileCode(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	var q struct {
		Purpose string `json:"purpose"`
	}
	if err = decode(r, &q); err != nil {
		return err
	}
	if q.Purpose != "contact" && q.Purpose != "file" {
		return fail(400, "PROFILE_CODE_PURPOSE", "Choose a supported QR purpose")
	}
	lifetime := profileTemporaryCodeLifetime
	if q.Purpose == "contact" {
		lifetime = profileStandaloneContactCodeLifetime
	}
	code, expires, err := a.makeProfileCode(u, q.Purpose, lifetime)
	if err != nil {
		return err
	}
	w.Header().Set("Cache-Control", "no-store")
	respond(w, 200, map[string]any{"code": code, "expiresAt": expires})
	return nil
}

func (a *App) makeProfileCode(u User, purpose string, lifetime time.Duration) (string, time.Time, error) {
	expires := time.Now().Add(lifetime).Unix()
	payload, err := json.Marshal(profileCode{newID(), u.ID, purpose, u.RestoreEpoch, expires})
	if err != nil {
		return "", time.Time{}, err
	}
	sealed, err := a.seal(string(payload), a.profileCodeAAD())
	if err != nil {
		return "", time.Time{}, err
	}
	return base64.RawURLEncoding.EncodeToString(sealed), time.Unix(expires, 0).UTC(), nil
}

func (a *App) openProfileCode(encoded, purpose, epoch string) (profileCode, error) {
	var code profileCode
	unavailable := fail(403, "PROFILE_CODE_UNAVAILABLE", "Invalid or expired profile QR code")
	if len(encoded) > 900 {
		return code, unavailable
	}
	wire, err := base64.RawURLEncoding.DecodeString(encoded)
	if err != nil {
		return code, unavailable
	}
	payload, err := a.unseal(wire, a.profileCodeAAD())
	if err != nil || json.Unmarshal([]byte(payload), &code) != nil || code.Purpose != purpose ||
		code.Epoch != epoch || !validAssetID(code.ID) || !validAssetID(code.Owner) {
		return profileCode{}, unavailable
	}
	if code.Expires <= time.Now().Unix() {
		return profileCode{}, fail(410, "PROFILE_CODE_EXPIRED", "Ask the QR code owner to generate and share a new code")
	}
	return code, nil
}

func (a *App) lookupCodeOwner(ctx context.Context, requester, owner string) (User, error) {
	var users struct {
		Items []User `json:"items"`
	}
	if owner == requester {
		return User{}, fail(400, "PROFILE_CODE_SELF", "Use the code on another signed-in account")
	}
	if err := a.rpc(ctx, "identity", "/internal/users", map[string]any{
		"ids": []string{owner}, "skipUnavailable": true,
	}, &users); err != nil {
		return User{}, err
	}
	if len(users.Items) != 1 || users.Items[0].ID != owner {
		return User{}, fail(403, "PROFILE_CODE_OWNER_UNAVAILABLE", "Profile QR owner unavailable")
	}
	blocked, _, err := a.relationship(ctx, requester, owner)
	if err != nil {
		return User{}, err
	}
	if blocked {
		return User{}, fail(403, "PROFILE_CODE_OWNER_UNAVAILABLE", "Profile QR owner unavailable")
	}
	return users.Items[0], nil
}

func (a *App) inspectProfileCode(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	var q struct {
		Code    string `json:"code"`
		Purpose string `json:"purpose"`
	}
	if err = decode(r, &q); err != nil {
		return err
	}
	if q.Purpose != "contact" && q.Purpose != "file" {
		return fail(400, "PROFILE_CODE_PURPOSE", "Choose a supported QR purpose")
	}
	code, err := a.openProfileCode(q.Code, q.Purpose, u.RestoreEpoch)
	if err != nil {
		return err
	}
	owner, err := a.lookupCodeOwner(r.Context(), u.ID, code.Owner)
	if err != nil {
		return err
	}
	w.Header().Set("Cache-Control", "no-store")
	respond(w, 200, map[string]string{"id": owner.ID, "username": owner.Username, "displayName": owner.DisplayName})
	return nil
}

func (a *App) profileFileRoutes(h func(string, func(http.ResponseWriter, *http.Request) error)) {
	h("POST "+profileTransferPath, a.offerProfileFile)
	h("GET "+profileTransferPath, a.listProfileFiles)
	h("PUT "+profileTransferPath+"/{id}", a.decideProfileFile)
	h("GET "+profileTransferPath+"/{id}", a.downloadProfileFile)
}

func (a *App) offerProfileFile(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	if err = a.requireFeature(r.Context(), "media"); err != nil {
		return err
	}
	var q struct {
		Code   string `json:"code"`
		Object string `json:"objectId"`
	}
	if err = decode(r, &q); err != nil {
		return err
	}
	if !validAssetID(q.Object) {
		return fail(400, "OBJECT_NOT_FOUND", "Choose a valid file")
	}
	code, err := a.openProfileCode(q.Code, "file", u.RestoreEpoch)
	if err != nil {
		return err
	}
	if _, err = a.lookupCodeOwner(r.Context(), u.ID, code.Owner); err != nil {
		return err
	}
	if err = a.requireMediaOwnerReadable(r.Context(), q.Object); err != nil {
		return err
	}
	var id string
	err = a.DB.QueryRow(r.Context(), `
INSERT INTO media.profile_file_offers(id,owner_id,sender_id,object_id,restore_epoch,expires_at)
SELECT $1,$2,$3,id,$5,now()+interval '1 day' FROM media.objects
WHERE id=$4 AND owner_id=$3 AND purpose='chat_attachment' AND message_id IS NULL AND size_bytes>0
ON CONFLICT(id) DO UPDATE SET id=EXCLUDED.id
WHERE media.profile_file_offers.sender_id=EXCLUDED.sender_id AND media.profile_file_offers.object_id=EXCLUDED.object_id
RETURNING id::text`, code.ID, code.Owner, u.ID, q.Object, u.RestoreEpoch).Scan(&id)
	if errors.Is(err, pgx.ErrNoRows) {
		return fail(409, "PROFILE_FILE_UNAVAILABLE", "File or receive code already used")
	}
	if err != nil {
		return err
	}
	w.Header().Set("Cache-Control", "no-store")
	respond(w, 200, map[string]string{"id": id})
	return nil
}

type profileFileOffer struct {
	ID       string `json:"id"`
	Sender   string `json:"senderId"`
	Name     string `json:"name"`
	Accepted *bool  `json:"accepted,omitempty"`
}

func (a *App) listProfileFiles(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	rows, err := a.DB.Query(r.Context(), `
SELECT o.id::text,o.sender_id::text,m.name,o.accepted
FROM media.profile_file_offers o JOIN media.objects m ON m.id=o.object_id AND m.owner_id=o.sender_id
WHERE o.owner_id=$1 AND o.restore_epoch=$2 AND o.expires_at>now() AND o.accepted IS DISTINCT FROM false
AND m.purpose='chat_attachment' AND m.message_id IS NULL AND m.size_bytes>0 ORDER BY o.expires_at DESC LIMIT 20`, u.ID, u.RestoreEpoch)
	if err != nil {
		return err
	}
	items := []profileFileOffer{}
	for rows.Next() {
		var p profileFileOffer
		if err = rows.Scan(&p.ID, &p.Sender, &p.Name, &p.Accepted); err != nil {
			rows.Close()
			return err
		}
		items = append(items, p)
	}
	rows.Close()
	if err = rows.Err(); err != nil {
		return err
	}
	visible := make([]profileFileOffer, 0, len(items))
	for _, item := range items {
		owner, ownerErr := a.lookupCodeOwner(r.Context(), u.ID, item.Sender)
		if ownerErr == nil {
			item.Sender = owner.Username
			visible = append(visible, item)
		}
	}
	w.Header().Set("Cache-Control", "no-store")
	respond(w, 200, map[string]any{"items": visible})
	return nil
}

func (a *App) decideProfileFile(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	id := r.PathValue("id")
	var q struct {
		Accepted *bool `json:"accepted"`
	}
	if err = decode(r, &q); err != nil {
		return err
	}
	if !validAssetID(id) || q.Accepted == nil {
		return fail(400, "PROFILE_FILE_DECISION", "Confirm or reject this file")
	}
	var sender string
	err = a.DB.QueryRow(r.Context(), `SELECT sender_id::text FROM media.profile_file_offers
		WHERE id=$1 AND owner_id=$2 AND restore_epoch=$3 AND expires_at>now()`, id, u.ID, u.RestoreEpoch).Scan(&sender)
	if errors.Is(err, pgx.ErrNoRows) {
		return fail(404, "PROFILE_FILE_UNAVAILABLE", "File offer unavailable")
	}
	if err != nil {
		return err
	}
	if *q.Accepted {
		if _, err = a.lookupCodeOwner(r.Context(), u.ID, sender); err != nil {
			return err
		}
	}
	tag, err := a.DB.Exec(r.Context(), `UPDATE media.profile_file_offers SET accepted=$4
		WHERE id=$1 AND owner_id=$2 AND restore_epoch=$3 AND expires_at>now() AND (accepted IS NULL OR accepted=$4)`,
		id, u.ID, u.RestoreEpoch, *q.Accepted)
	if err != nil {
		return err
	}
	if tag.RowsAffected() != 1 {
		return fail(409, "PROFILE_FILE_SETTLED", "File offer already settled")
	}
	w.Header().Set("Cache-Control", "no-store")
	respond(w, 200, map[string]bool{"accepted": *q.Accepted})
	return nil
}

func (a *App) downloadProfileFile(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	id := r.PathValue("id")
	if !validAssetID(id) {
		return fail(404, "PROFILE_FILE_UNAVAILABLE", "File offer unavailable")
	}
	var sender, object, name, contentType, key string
	err = a.DB.QueryRow(r.Context(), `
SELECT o.sender_id::text,m.id::text,m.name,m.content_type,m.storage_key
FROM media.profile_file_offers o JOIN media.objects m ON m.id=o.object_id AND m.owner_id=o.sender_id
WHERE o.id=$1 AND o.owner_id=$2 AND o.restore_epoch=$3 AND o.expires_at>now() AND o.accepted=true
AND m.purpose='chat_attachment' AND m.message_id IS NULL AND m.size_bytes>0`, id, u.ID, u.RestoreEpoch).Scan(&sender, &object, &name, &contentType, &key)
	if errors.Is(err, pgx.ErrNoRows) {
		return fail(404, "PROFILE_FILE_UNAVAILABLE", "File offer unavailable")
	}
	if err != nil {
		return err
	}
	if _, err = a.lookupCodeOwner(r.Context(), u.ID, sender); err != nil {
		return err
	}
	if err = a.requireMediaOwnerReadable(r.Context(), object); err != nil {
		return err
	}
	return a.servePrivateMedia(w, r, object, name, contentType, key, "")
}
