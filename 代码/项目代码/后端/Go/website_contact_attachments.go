// Created by Jobs on 2026年12月11日，星期五.

package jobsim

import (
	"context"
	"encoding/base64"
	"errors"
	"io"
	"mime"
	"net/http"
	"strconv"
	"strings"
	"time"
	"unicode"
	"unicode/utf8"

	"github.com/jackc/pgx/v5"
)

const (
	websiteContactUploadLimit   = 1_000_000_000
	websiteContactMaxFiles      = 9
	websiteContactChunkSize     = 1 << 20
	websiteContactDownloadLimit = 2 * time.Hour
)

type websiteContactAttachment struct {
	ID   string `json:"id"`
	Name string `json:"name"`
	Size int64  `json:"size"`
}

type websiteContactFileHandler func(http.ResponseWriter, *http.Request, string, bool) error

// Use the visitor cookie or the existing administrator authorization for every file operation.
func (a *App) websiteContactAttachmentRoutes(handle func(string, func(http.ResponseWriter, *http.Request) error)) {
	routes := []struct {
		method  string
		suffix  string
		handler websiteContactFileHandler
	}{
		{"PUT", "/{attachment}/chunks/{chunk}", a.putWebsiteContactChunk},
		{"DELETE", "/{attachment}", a.discardWebsiteContactAttachment},
		{"GET", "/{attachment}", a.downloadWebsiteContactAttachment},
	}
	for _, route := range routes {
		handle(route.method+" "+websiteContactPath+"/attachments"+route.suffix,
			a.verifiedWebsiteContact(func(w http.ResponseWriter, r *http.Request) error {
				thread, err := a.websiteContactSession(r.Context(), r)
				if err != nil {
					return err
				}
				return route.handler(w, r, thread, false)
			}))
		handle(route.method+" "+websiteAdminContactPath+"/{id}/attachments"+route.suffix,
			a.adminWebsiteContact(func(w http.ResponseWriter, r *http.Request, _ User) error {
				thread := strings.ToLower(r.PathValue("id"))
				if !validObjectID(thread) {
					return websiteContactUnavailable()
				}
				if route.method != "GET" {
					features, err := a.features(r.Context())
					if err != nil {
						return err
					}
					if !features["admin_writes"] {
						return fail(403, "FEATURE_DISABLED", "Administrative writes are unavailable")
					}
				}
				return route.handler(w, r, thread, true)
			}))
	}
}

func websiteContactDownloadPath(path string) bool {
	if id, ok := strings.CutPrefix(path, websiteContactPath+"/attachments/"); ok {
		return validObjectID(id)
	}
	if suffix, ok := strings.CutPrefix(path, websiteAdminContactPath+"/"); ok {
		thread, file, found := strings.Cut(suffix, "/attachments/")
		return found && validObjectID(thread) && validObjectID(file)
	}
	return false
}

func validateWebsiteContactAttachments(ids []string) error {
	if len(ids) > websiteContactMaxFiles {
		return fail(400, "WEBSITE_CONTACT_ATTACHMENT_COUNT", "At most nine files may be attached to one message")
	}
	seen := make(map[string]bool, len(ids))
	for i, id := range ids {
		id = strings.ToLower(id)
		if !validObjectID(id) || seen[id] {
			return fail(400, "WEBSITE_CONTACT_ATTACHMENT_INVALID", "Use distinct valid attachment identifiers")
		}
		seen[id] = true
		ids[i] = id
	}
	return nil
}

// Associate fully uploaded files with the message in the same transaction as the text.
func bindWebsiteContactAttachments(ctx context.Context, tx pgx.Tx, thread, message string, staff bool, ids []string) error {
	for i, id := range ids {
		result, err := tx.Exec(ctx, `UPDATE control.website_contact_attachments
			SET message_id=$1,position=$2
			WHERE id=$3 AND thread_id=$4 AND staff=$5 AND message_id IS NULL AND uploaded_bytes=size_bytes`,
			message, i+1, id, thread, staff)
		if err != nil {
			return err
		}
		if result.RowsAffected() != 1 {
			return fail(409, "WEBSITE_CONTACT_ATTACHMENT_INCOMPLETE", "An attachment is missing or its upload is incomplete")
		}
	}
	return nil
}

func websiteContactFilename(name string) string {
	name = strings.TrimSpace(name)
	if !utf8.ValidString(name) || len(name) > 255 || name == "" || name == "." || name == ".." ||
		strings.ContainsAny(name, "/\\") || strings.ContainsFunc(name, unicode.IsControl) {
		return ""
	}
	return name
}

func (a *App) websiteContactChunkAAD(thread, id string, index int) string {
	return a.Config.DeploymentID + ":website-contact-file:" + thread + ":" + id + ":" + strconv.Itoa(index)
}

// Reserve the declared bytes once per file. An IP lock prevents parallel conversations
// with the same origin key from racing the aggregate limit.
func reserveWebsiteContactFile(ctx context.Context, tx pgx.Tx, file websiteContactAttachment, thread string, staff bool, sourceKey []byte) error {
	if _, err := tx.Exec(ctx, `SELECT pg_advisory_xact_lock(hashtextextended('jobsim:website-contact-bytes:'||encode($1,'hex'),0))`, sourceKey); err != nil {
		return err
	}
	var used int64
	var staged int
	err := tx.QueryRow(ctx, `SELECT
		(SELECT COALESCE(sum(size_bytes),0)::bigint FROM control.website_contact_attachments WHERE source_key=$1),
		(SELECT count(*) FROM control.website_contact_attachments WHERE thread_id=$2 AND staff=$3 AND message_id IS NULL)`,
		sourceKey, thread, staff).Scan(&used, &staged)
	if err != nil {
		return err
	}
	if file.Size > websiteContactUploadLimit-used {
		return fail(413, "WEBSITE_CONTACT_ATTACHMENT_QUOTA", "Files for this source would exceed the 1 GB consultation quota")
	}
	if staged >= websiteContactMaxFiles {
		return fail(409, "WEBSITE_CONTACT_ATTACHMENT_COUNT", "Complete or discard pending files before uploading more")
	}
	tag, err := tx.Exec(ctx, `INSERT INTO control.website_contact_attachments(id,thread_id,staff,filename,size_bytes,source_key)
		VALUES($1,$2,$3,$4,$5,$6) ON CONFLICT(id) DO NOTHING`, file.ID, thread, staff, file.Name, file.Size, sourceKey)
	if err != nil {
		return err
	}
	if tag.RowsAffected() != 1 {
		return websiteContactUnavailable()
	}
	return nil
}

// Save one bounded, sequential chunk. Retrying a committed chunk is safe and cannot replace its bytes.
func (a *App) putWebsiteContactChunk(w http.ResponseWriter, r *http.Request, thread string, staff bool) error {
	id := strings.ToLower(r.PathValue("attachment"))
	if !validObjectID(id) {
		return websiteContactUnavailable()
	}
	if r.Header.Get("Content-Type") != "application/octet-stream" {
		return fail(415, "WEBSITE_CONTACT_ATTACHMENT_TYPE", "Send attachment chunks as application/octet-stream")
	}
	name := websiteContactFilename(r.URL.Query().Get("name"))
	size, sizeErr := strconv.ParseInt(r.URL.Query().Get("size"), 10, 64)
	if sizeErr != nil || size <= 0 || name == "" {
		return fail(400, "WEBSITE_CONTACT_ATTACHMENT_INVALID", "A file name and positive size are required")
	}
	if size > websiteContactUploadLimit {
		return fail(413, "WEBSITE_CONTACT_ATTACHMENT_QUOTA", "A file cannot exceed the 1 GB consultation quota")
	}
	index, indexErr := strconv.Atoi(r.PathValue("chunk"))
	if indexErr != nil || index < 0 || int64(index) > (size-1)/websiteContactChunkSize {
		return fail(400, "WEBSITE_CONTACT_ATTACHMENT_INVALID", "Invalid attachment chunk index")
	}
	offset := int64(index) * websiteContactChunkSize
	expected := min(int64(websiteContactChunkSize), size-offset)
	data, err := io.ReadAll(http.MaxBytesReader(w, r.Body, expected))
	if err != nil || int64(len(data)) != expected {
		return fail(400, "WEBSITE_CONTACT_ATTACHMENT_INVALID", "Attachment chunk has an unexpected size")
	}
	ctx := r.Context()
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	var rateKey []byte
	err = tx.QueryRow(ctx, `SELECT rate_key FROM control.website_contact_threads
		WHERE id=$1 AND expires_at>now() AND (NOT $2 OR visitor_count>0)
		AND restore_epoch=(SELECT restore_epoch FROM control.instance WHERE singleton) FOR UPDATE`, thread, staff).Scan(&rateKey)
	if errors.Is(err, pgx.ErrNoRows) {
		return websiteContactUnavailable()
	}
	if err != nil {
		return err
	}
	var storedName string
	var storedSize, uploaded int64
	err = tx.QueryRow(ctx, `SELECT filename,size_bytes,uploaded_bytes FROM control.website_contact_attachments
		WHERE id=$1 AND thread_id=$2 AND staff=$3 FOR UPDATE`, id, thread, staff).Scan(&storedName, &storedSize, &uploaded)
	switch {
	case errors.Is(err, pgx.ErrNoRows):
		if index != 0 {
			return fail(409, "WEBSITE_CONTACT_ATTACHMENT_ORDER", "Upload the first chunk before later chunks")
		}
		// Bind the reservation to the first upload connection, even if the browser opened the thread on another network.
		if !staff {
			rateKey, _ = base64.RawURLEncoding.DecodeString(r.Header.Get(websiteContactClient))
		}
		if err := reserveWebsiteContactFile(ctx, tx, websiteContactAttachment{ID: id, Name: name, Size: size}, thread, staff, rateKey); err != nil {
			return err
		}
	case err != nil:
		return err
	case storedName != name || storedSize != size:
		return fail(409, "WEBSITE_CONTACT_ATTACHMENT_CONFLICT", "Attachment metadata differs from the original upload")
	}
	if uploaded < offset {
		return fail(409, "WEBSITE_CONTACT_ATTACHMENT_ORDER", "Upload each chunk in order")
	}
	aad := a.websiteContactChunkAAD(thread, id, index)
	if uploaded > offset {
		var original []byte
		if err := tx.QueryRow(ctx, `SELECT data FROM control.website_contact_attachment_chunks
			WHERE attachment_id=$1 AND chunk_index=$2`, id, index).Scan(&original); err != nil {
			return err
		}
		plain, err := a.unseal(original, aad)
		if err != nil {
			return err
		}
		if plain != string(data) {
			return fail(409, "WEBSITE_CONTACT_ATTACHMENT_CONFLICT", "Attachment chunk differs from the original upload")
		}
	} else {
		sealed, err := a.seal(string(data), aad)
		if err != nil {
			return err
		}
		uploaded = offset + expected
		if _, err := tx.Exec(ctx, `INSERT INTO control.website_contact_attachment_chunks(attachment_id,chunk_index,data)
			VALUES($1,$2,$3)`, id, index, sealed); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `UPDATE control.website_contact_attachments SET uploaded_bytes=$2,updated_at=now() WHERE id=$1`, id, uploaded); err != nil {
			return err
		}
	}
	if err := tx.Commit(ctx); err != nil {
		return err
	}
	respond(w, 200, map[string]any{"id": id, "uploadedBytes": uploaded})
	return nil
}

func (a *App) discardWebsiteContactAttachment(w http.ResponseWriter, r *http.Request, thread string, staff bool) error {
	id := r.PathValue("attachment")
	if !validObjectID(id) {
		return websiteContactUnavailable()
	}
	if _, err := a.DB.Exec(r.Context(), `DELETE FROM control.website_contact_attachments f USING control.website_contact_threads t
		WHERE f.id=$1 AND f.thread_id=$2 AND f.staff=$3 AND f.message_id IS NULL AND t.id=f.thread_id
		AND t.expires_at>now() AND t.restore_epoch=(SELECT restore_epoch FROM control.instance WHERE singleton)`, id, thread, staff); err != nil {
		return err
	}
	respond(w, 200, map[string]any{})
	return nil
}

// Return files only after message commit. Fetch each chunk independently so a slow
// connection does not hold a database slot or prevent a consultation from expiring.
func (a *App) downloadWebsiteContactAttachment(w http.ResponseWriter, r *http.Request, thread string, _ bool) error {
	id := strings.ToLower(r.PathValue("attachment"))
	if !validObjectID(id) {
		return websiteContactUnavailable()
	}
	ctx := r.Context()
	var name string
	var size int64
	err := a.DB.QueryRow(ctx, `SELECT f.filename,f.size_bytes FROM control.website_contact_attachments f
		JOIN control.website_contact_threads t ON t.id=f.thread_id
		WHERE f.id=$1 AND f.thread_id=$2 AND f.message_id IS NOT NULL AND f.uploaded_bytes=f.size_bytes
		AND t.expires_at>now() AND t.restore_epoch=(SELECT restore_epoch FROM control.instance WHERE singleton)`, id, thread).Scan(&name, &size)
	if errors.Is(err, pgx.ErrNoRows) {
		return websiteContactUnavailable()
	}
	if err != nil {
		return err
	}
	_ = http.NewResponseController(w).SetWriteDeadline(time.Now().Add(websiteContactDownloadLimit))
	for index, offset := 0, int64(0); offset < size; index, offset = index+1, offset+websiteContactChunkSize {
		var block []byte
		err := a.DB.QueryRow(ctx, `SELECT c.data FROM control.website_contact_attachment_chunks c
			JOIN control.website_contact_attachments f ON f.id=c.attachment_id
			JOIN control.website_contact_threads t ON t.id=f.thread_id
			WHERE c.attachment_id=$1 AND c.chunk_index=$2 AND t.expires_at>now()
			AND t.restore_epoch=(SELECT restore_epoch FROM control.instance WHERE singleton)`, id, index).Scan(&block)
		if err != nil {
			if index > 0 {
				return nil
			}
			if errors.Is(err, pgx.ErrNoRows) {
				return websiteContactUnavailable()
			}
			return err
		}
		data, err := a.unseal(block, a.websiteContactChunkAAD(thread, id, index))
		if err != nil || int64(len(data)) != min(int64(websiteContactChunkSize), size-offset) {
			if index > 0 {
				return nil
			}
			return fail(500, "WEBSITE_CONTACT_ATTACHMENT_INVALID", "Attachment cannot be read")
		}
		if index == 0 {
			w.Header().Set("Content-Type", "application/octet-stream")
			w.Header().Set("Content-Disposition", mime.FormatMediaType("attachment", map[string]string{"filename": name}))
			w.Header().Set("Content-Length", strconv.FormatInt(size, 10))
			w.Header().Set("Cache-Control", "private, no-store")
			w.Header().Set("X-Content-Type-Options", "nosniff")
			w.Header().Set("Cross-Origin-Resource-Policy", "same-origin")
		}
		if _, err := io.WriteString(w, data); err != nil {
			return nil
		}
	}
	return nil
}

const websiteContactAttachmentSchema = `
CREATE TABLE IF NOT EXISTS control.website_contact_attachments(
	id uuid PRIMARY KEY,
	thread_id uuid NOT NULL REFERENCES control.website_contact_threads(id) ON DELETE CASCADE,
	source_key bytea NOT NULL CHECK(octet_length(source_key)=32),
	staff boolean NOT NULL,
	message_id uuid REFERENCES control.website_contact_messages(id) ON DELETE CASCADE,
	position smallint CHECK(position BETWEEN 1 AND 9),
	filename text NOT NULL,
	size_bytes bigint NOT NULL CHECK(size_bytes BETWEEN 1 AND 1000000000),
	uploaded_bytes bigint NOT NULL DEFAULT 0 CHECK(uploaded_bytes BETWEEN 0 AND size_bytes),
	updated_at timestamptz NOT NULL DEFAULT now(),
	CHECK((message_id IS NULL) = (position IS NULL)),
	UNIQUE(message_id,position)
);
CREATE INDEX IF NOT EXISTS website_contact_attachment_thread ON control.website_contact_attachments(thread_id);
CREATE INDEX IF NOT EXISTS website_contact_attachment_source ON control.website_contact_attachments(source_key);
CREATE INDEX IF NOT EXISTS website_contact_attachment_staged ON control.website_contact_attachments(updated_at) WHERE message_id IS NULL;
CREATE TABLE IF NOT EXISTS control.website_contact_attachment_chunks(
	attachment_id uuid NOT NULL REFERENCES control.website_contact_attachments(id) ON DELETE CASCADE,
	chunk_index integer NOT NULL CHECK(chunk_index>=0),
	data bytea NOT NULL,
	PRIMARY KEY(attachment_id,chunk_index)
);
`
