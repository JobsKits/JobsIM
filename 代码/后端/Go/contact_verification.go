package jobsim

import (
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"unicode/utf8"

	"github.com/jackc/pgx/v5"
)

const contactVerificationPurpose = "contact_verification"
const contactVerificationUploadPath = "/api/media/contact-verification"

func init() {
	migrations["directory"] += `
ALTER TABLE directory.contact_requests ADD COLUMN IF NOT EXISTS verification_text text NOT NULL DEFAULT '';
ALTER TABLE directory.contact_requests ADD COLUMN IF NOT EXISTS verification_attachment uuid;
ALTER TABLE directory.contact_requests ADD COLUMN IF NOT EXISTS verification_attachment_name text NOT NULL DEFAULT '';
ALTER TABLE directory.contact_requests ADD COLUMN IF NOT EXISTS verification_attachment_type text NOT NULL DEFAULT '';
CREATE UNIQUE INDEX IF NOT EXISTS contact_request_verification_attachment ON directory.contact_requests(verification_attachment)
 WHERE verification_attachment IS NOT NULL;`
}

type contactVerificationInput struct {
	Text       *string `json:"verificationText"`
	Attachment string  `json:"verificationAttachmentId"`
}

type contactVerificationMedia struct {
	Name        string `json:"name"`
	ContentType string `json:"contentType"`
}

func (v contactVerificationInput) text() (string, error) {
	text := ""
	if v.Text != nil {
		text = strings.TrimSpace(*v.Text)
		if text == "" && v.Attachment == "" {
			return "", fail(400, "CONTACT_VERIFICATION_REQUIRED", "Add a message, photo, or video")
		}
	}
	if utf8.RuneCountInString(text) > 500 || strings.ContainsRune(text, 0) || v.Attachment != "" && !validAssetID(v.Attachment) {
		return "", fail(400, "CONTACT_VERIFICATION_INVALID", "Use up to 500 characters and one valid photo or video")
	}
	return text, nil
}

func (a *App) contactVerificationMediaRoutes(h func(string, func(http.ResponseWriter, *http.Request) error), internal func(func(http.ResponseWriter, *http.Request) error) func(http.ResponseWriter, *http.Request) error) {
	h("POST "+contactVerificationUploadPath, func(w http.ResponseWriter, r *http.Request) error {
		return a.uploadForPurpose(w, r, contactVerificationPurpose)
	})
	h("GET "+contactVerificationUploadPath+"/{id}", a.downloadContactVerification)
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
		WHERE r.verification_attachment=$1 AND r.requester_id=$2 AND r.state<>'removed'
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

func (a *App) downloadContactVerification(w http.ResponseWriter, r *http.Request) error {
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
	return a.servePrivateMedia(w, r, id, name, ct, key, "")
}
