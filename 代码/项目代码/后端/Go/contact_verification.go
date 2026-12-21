package jobsim

import (
	"bytes"
	"encoding/base64"
	"image/jpeg"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"unicode/utf8"

	"github.com/jackc/pgx/v5"
)

const contactVerificationPurpose = "contact_verification"
const contactVerificationUploadPath = "/api/media/contact-verification"
const contactVerificationAttachmentLimit = 9
const contactVerificationPosterLimit = 128 << 10
const contactVerificationPosterDimension = 360

func init() {
	migrations["media"] += `
CREATE TABLE IF NOT EXISTS media.contact_verification_posters(
 object_id uuid PRIMARY KEY REFERENCES media.objects(id) ON DELETE CASCADE,
 jpeg bytea NOT NULL CHECK(octet_length(jpeg) BETWEEN 1 AND 131072)
);`
	migrations["directory"] += `
ALTER TABLE directory.contact_requests ADD COLUMN IF NOT EXISTS verification_text text NOT NULL DEFAULT '';
ALTER TABLE directory.contact_requests ADD COLUMN IF NOT EXISTS verification_attachment uuid;
ALTER TABLE directory.contact_requests ADD COLUMN IF NOT EXISTS verification_attachment_name text NOT NULL DEFAULT '';
ALTER TABLE directory.contact_requests ADD COLUMN IF NOT EXISTS verification_attachment_type text NOT NULL DEFAULT '';
CREATE UNIQUE INDEX IF NOT EXISTS contact_request_verification_attachment ON directory.contact_requests(verification_attachment)
 WHERE verification_attachment IS NOT NULL;
CREATE TABLE IF NOT EXISTS directory.contact_request_attachments(
 object_id uuid PRIMARY KEY,
 request_id uuid NOT NULL REFERENCES directory.contact_requests(id) ON DELETE CASCADE,
 position smallint NOT NULL CHECK(position BETWEEN 1 AND 9),
 name text NOT NULL,
 content_type text NOT NULL,
 UNIQUE(request_id,position)
);
INSERT INTO directory.contact_request_attachments(object_id,request_id,position,name,content_type)
 SELECT verification_attachment,id,1,verification_attachment_name,verification_attachment_type
 FROM directory.contact_requests WHERE verification_attachment IS NOT NULL
 ON CONFLICT DO NOTHING;`
}

type contactVerificationInput struct {
	Text        *string  `json:"verificationText"`
	Attachment  string   `json:"verificationAttachmentId"`
	Attachments []string `json:"verificationAttachmentIds"`
}

type contactVerificationMedia struct {
	ID          string `json:"id,omitempty"`
	Name        string `json:"name"`
	ContentType string `json:"contentType"`
}

func (v contactVerificationInput) contents() (string, []string, error) {
	ids := v.Attachments
	if v.Attachment != "" {
		if ids != nil {
			return "", nil, fail(400, "CONTACT_VERIFICATION_INVALID", "Use one attachment field per request")
		}
		ids = []string{v.Attachment}
	}
	if len(ids) > contactVerificationAttachmentLimit {
		return "", nil, fail(400, "CONTACT_VERIFICATION_INVALID", "Use up to nine photos or videos")
	}
	normalized := make([]string, 0, len(ids))
	seen := make(map[string]bool, len(ids))
	for _, id := range ids {
		id = strings.ToLower(id)
		if !validAssetID(id) || seen[id] {
			return "", nil, fail(400, "CONTACT_VERIFICATION_INVALID", "Use distinct, valid photo or video identities")
		}
		seen[id] = true
		normalized = append(normalized, id)
	}
	text := ""
	if v.Text != nil {
		text = strings.TrimSpace(*v.Text)
	}
	if utf8.RuneCountInString(text) > 500 || strings.ContainsRune(text, 0) {
		return "", nil, fail(400, "CONTACT_VERIFICATION_INVALID", "Use up to 500 characters")
	}
	return text, normalized, nil
}

func (a *App) contactVerificationMediaRoutes(h func(string, func(http.ResponseWriter, *http.Request) error), internal func(func(http.ResponseWriter, *http.Request) error) func(http.ResponseWriter, *http.Request) error) {
	h("POST "+contactVerificationUploadPath, func(w http.ResponseWriter, r *http.Request) error {
		return a.uploadForPurpose(w, r, contactVerificationPurpose)
	})
	h("GET "+contactVerificationUploadPath+"/{id}", func(w http.ResponseWriter, r *http.Request) error {
		return a.downloadContactVerification(w, r, false)
	})
	h("GET "+contactVerificationUploadPath+"/{id}/poster", func(w http.ResponseWriter, r *http.Request) error {
		return a.downloadContactVerification(w, r, true)
	})
	h("PUT "+contactVerificationUploadPath+"/{id}/poster", a.saveContactVerificationPoster)
	h("POST /internal/contact-verification/object", internal(a.contactVerificationObject))
}

func (a *App) contactVerificationObject(w http.ResponseWriter, r *http.Request) error {
	if r.Header.Get("X-JobsIM-Caller") != "directory" {
		return fail(403, "CONTACT_VERIFICATION_OWNER_REQUIRED", "Only the directory owner can validate verification media")
	}
	var q struct {
		ObjectID string `json:"objectId"`
		OwnerID  string `json:"ownerId"`
	}
	if err := decode(r, &q); err != nil {
		return err
	}
	if !validAssetID(q.ObjectID) || !validAssetID(q.OwnerID) {
		return fail(400, "CONTACT_VERIFICATION_INVALID", "Invalid photo or video identity")
	}
	var media contactVerificationMedia
	var size int64
	err := a.DB.QueryRow(r.Context(), `SELECT name,content_type,size_bytes FROM media.objects
		WHERE id=$1 AND owner_id=$2 AND purpose=$3 AND storage_key=$1::uuid::text AND message_id IS NULL`,
		q.ObjectID, q.OwnerID, contactVerificationPurpose).Scan(&media.Name, &media.ContentType, &size)
	if err == pgx.ErrNoRows {
		return fail(404, "CONTACT_VERIFICATION_UNAVAILABLE", "Verification media unavailable")
	}
	if err != nil {
		return err
	}
	if err = a.requireMediaOwnerReadable(r.Context(), q.ObjectID); err != nil {
		return err
	}
	info, err := os.Lstat(filepath.Join(a.Config.StateDir, "Media", q.ObjectID))
	if err != nil || !info.Mode().IsRegular() || info.Size() != size {
		return fail(404, "CONTACT_VERIFICATION_UNAVAILABLE", "Verification media unavailable")
	}
	respond(w, 200, media)
	return nil
}

func (a *App) contactVerificationAccess(w http.ResponseWriter, r *http.Request) error {
	if r.Header.Get("X-JobsIM-Caller") != "media" {
		return fail(403, "CONTACT_VERIFICATION_OWNER_REQUIRED", "Only media can verify file access")
	}
	var q struct {
		ObjectID string `json:"objectId"`
		OwnerID  string `json:"ownerId"`
		UserID   string `json:"userId"`
	}
	if err := decode(r, &q); err != nil {
		return err
	}
	if !validAssetID(q.ObjectID) || !validAssetID(q.OwnerID) || !validAssetID(q.UserID) {
		return fail(404, "CONTACT_VERIFICATION_UNAVAILABLE", "Verification media unavailable")
	}
	var allowed bool
	err := a.DB.QueryRow(r.Context(), `SELECT EXISTS(
		SELECT 1 FROM directory.contact_requests r
		WHERE r.id IN (SELECT request_id FROM directory.contact_request_attachments WHERE object_id=$1)
		AND r.requester_id=$2 AND r.state<>'removed'
		AND (r.requester_id=$3 OR (r.recipient_id=$3 AND r.recipient_deleted_at IS NULL AND NOT EXISTS(
			SELECT 1 FROM directory.blocks b WHERE (b.owner_id=$3 AND b.peer_id=$2) OR (b.owner_id=$2 AND b.peer_id=$3)
		)))
	)`, q.ObjectID, q.OwnerID, q.UserID).Scan(&allowed)
	if err != nil {
		return err
	}
	if !allowed {
		return fail(404, "CONTACT_VERIFICATION_UNAVAILABLE", "Verification media unavailable")
	}
	respond(w, 200, map[string]bool{"allowed": true})
	return nil
}

func (a *App) saveContactVerificationPoster(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	id := r.PathValue("id")
	if !validAssetID(id) {
		return fail(404, "CONTACT_VERIFICATION_UNAVAILABLE", "Verification media unavailable")
	}
	r.Body = http.MaxBytesReader(w, r.Body, int64(base64.StdEncoding.EncodedLen(contactVerificationPosterLimit)+128))
	var q struct {
		JPEG string `json:"jpeg"`
	}
	if err = decode(r, &q); err != nil {
		return err
	}
	poster, err := decodeContactVerificationPoster(q.JPEG)
	if err != nil {
		return err
	}
	tag, err := a.DB.Exec(r.Context(), `INSERT INTO media.contact_verification_posters(object_id,jpeg)
		SELECT o.id,$3 FROM media.objects o WHERE o.id=$1 AND o.owner_id=$2
		AND o.purpose=$4 AND o.message_id IS NULL AND o.content_type LIKE 'video/%'
		AND NOT EXISTS(SELECT 1 FROM media.account_erasure_floors f WHERE f.user_id=o.owner_id)
		ON CONFLICT(object_id) DO UPDATE SET jpeg=media.contact_verification_posters.jpeg`,
		id, u.ID, poster, contactVerificationPurpose)
	if err != nil {
		return err
	}
	if tag.RowsAffected() != 1 {
		return fail(404, "CONTACT_VERIFICATION_UNAVAILABLE", "Verification media unavailable")
	}
	respond(w, 200, map[string]bool{"stored": true})
	return nil
}

func decodeContactVerificationPoster(encoded string) ([]byte, error) {
	invalid := fail(400, "CONTACT_VERIFICATION_POSTER_INVALID", "Use a JPEG video poster no larger than 360 pixels or 128 KiB")
	data, err := base64.StdEncoding.DecodeString(encoded)
	if err != nil || len(data) > contactVerificationPosterLimit ||
		len(data) < 4 || !bytes.HasSuffix(data, []byte{0xff, 0xd9}) {
		return nil, invalid
	}
	config, err := jpeg.DecodeConfig(bytes.NewReader(data))
	if err != nil || config.Width > contactVerificationPosterDimension || config.Height > contactVerificationPosterDimension {
		return nil, invalid
	}
	if _, err = jpeg.Decode(bytes.NewReader(data)); err != nil {
		return nil, invalid
	}
	return data, nil
}

func (a *App) downloadContactVerification(w http.ResponseWriter, r *http.Request, poster bool) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	id := r.PathValue("id")
	if !validAssetID(id) {
		return fail(404, "CONTACT_VERIFICATION_UNAVAILABLE", "Verification media unavailable")
	}
	var owner, name, ct, key string
	err = a.DB.QueryRow(r.Context(), `SELECT owner_id::text,name,content_type,storage_key FROM media.objects
		WHERE id=$1 AND purpose=$2 AND message_id IS NULL`, id, contactVerificationPurpose).Scan(&owner, &name, &ct, &key)
	if err == pgx.ErrNoRows {
		return fail(404, "CONTACT_VERIFICATION_UNAVAILABLE", "Verification media unavailable")
	}
	if err != nil {
		return err
	}
	if err = a.rpc(r.Context(), "directory", "/internal/contact-verification/access", map[string]string{
		"objectId": id, "ownerId": owner, "userId": u.ID,
	}, nil); err != nil {
		return err
	}
	if err = a.requireMediaOwnerReadable(r.Context(), id); err != nil {
		return err
	}
	if poster {
		var data []byte
		err = a.DB.QueryRow(r.Context(), `SELECT jpeg FROM media.contact_verification_posters WHERE object_id=$1`, id).Scan(&data)
		if err == pgx.ErrNoRows {
			return fail(404, "CONTACT_VERIFICATION_POSTER_UNAVAILABLE", "Video poster unavailable")
		}
		if err != nil {
			return err
		}
		w.Header().Set("Cache-Control", "private,no-store")
		respond(w, 200, map[string]string{"jpeg": base64.StdEncoding.EncodeToString(data)})
		return nil
	}
	return a.servePrivateMedia(w, r, id, name, ct, key, "")
}
