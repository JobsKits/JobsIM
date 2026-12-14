package jobsim

import (
	"bytes"
	"context"
	"crypto/sha256"
	"encoding"
	"encoding/json"
	"errors"
	"image/jpeg"
	"io"
	"mime"
	"net/http"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"syscall"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
)

const (
	chatVideoUploadPath      = "/api/media/video-uploads"
	chatVideoReadPath        = "/api/media/{id}/{operation}"
	chatVideoChunkLimit      = 2 << 20
	chatVideoPosterLimit     = 512 << 10
	chatVideoPosterDimension = 480
)

const chatVideoPosterMigration = `
CREATE TABLE IF NOT EXISTS media.chat_video_posters(
 object_id uuid PRIMARY KEY REFERENCES media.objects(id) ON DELETE CASCADE,
 jpeg bytea NOT NULL CHECK(octet_length(jpeg) BETWEEN 1 AND 524288)
);`

func init() {
	migrations["media"] += chatVideoPosterMigration
}

type chatVideoUploadRequest struct {
	RequestID    string `json:"requestId"`
	Name         string `json:"name"`
	Size         string `json:"size"`
	Conversation string `json:"conversationId"`
}

type chatVideoUpload struct {
	mediaUploadRecord
	Conversation, Admission string
	Received                int64
	HashState, Poster       []byte
}

func (d chatVideoUpload) response() map[string]any {
	value := map[string]any{
		"requestId": d.RequestID, "state": d.State, "received": str(d.Received),
		"size": str(d.Size), "name": d.Name,
	}
	if d.State == "committed" {
		value["id"], value["contentType"] = d.ObjectID, d.ContentType
	}
	return value
}

func (a *App) chatVideoUploadRoutes(h func(string, func(http.ResponseWriter, *http.Request) error)) {
	h("POST "+chatVideoUploadPath, a.beginChatVideoUpload)
	h("GET "+chatVideoReadPath, a.readChatVideo)
	h("PUT "+chatVideoUploadPath+"/{requestId}", a.appendChatVideoUpload)
	h("POST "+chatVideoUploadPath+"/{requestId}/poster", a.stageChatVideoPoster)
	h("POST "+chatVideoUploadPath+"/{requestId}/finish", a.finishChatVideoUpload)
}

func (a *App) readChatVideo(w http.ResponseWriter, r *http.Request) error {
	part := r.PathValue("operation")
	if r.PathValue("id") == "video-uploads" {
		r.SetPathValue("requestId", part)
		return a.chatVideoUploadStatus(w, r)
	}
	if part == "poster" {
		return a.downloadChatVideoPoster(w, r)
	}
	return fail(404, "OBJECT_NOT_FOUND", "Video resource unavailable")
}

func chatVideoUploadRequestID(value string) bool {
	return validReceiptNonce(value) && !strings.ContainsAny(value, "/\\?#%")
}

func (a *App) chatVideoPrincipal(r *http.Request) (mediaUploadPrincipal, error) {
	p, err := a.mediaUploadPrincipal(r)
	if err == nil {
		q := mediaUploadRequest{UserID: p.UserID, DeviceID: p.DeviceID, FamilyID: p.FamilyID, Epoch: p.Epoch}
		err = a.validateMediaUploadContext(r.Context(), q, p)
	}
	if err == nil {
		err = a.requireFeature(r.Context(), "media")
	}
	return p, err
}

func (a *App) chatVideoAdmission(ctx context.Context, user, conversation string) (string, error) {
	var view struct {
		Admission string `json:"sendAdmission"`
	}
	err := a.rpc(ctx, "conversation", "/internal/member",
		map[string]string{"userId": user, "conversationId": conversation, "action": "send"}, &view)
	if err == nil && view.Admission == "" {
		err = fail(403, "VIDEO_UPLOAD_PERMISSION_REQUIRED", "Current conversation send permission is required")
	}
	return view.Admission, err
}

func (a *App) lockChatVideoUpload(ctx context.Context, tx pgx.Tx, request string) (chatVideoUpload, error) {
	var d chatVideoUpload
	args := append(d.scanTargets(), &d.Conversation, &d.Admission, &d.Received, &d.HashState, &d.Poster)
	err := tx.QueryRow(ctx, `SELECT `+mediaUploadColumns+`,COALESCE(video_conversation_id::text,''),
COALESCE(video_admission,''),video_received,video_hash_state,video_poster
FROM media.upload_requests WHERE scope_id=$1 AND request_id=$2 FOR UPDATE`, a.Config.DeploymentID, request).Scan(args...)
	if err == pgx.ErrNoRows {
		err = fail(404, "UPLOAD_NOT_FOUND", "Original upload was not found")
	}
	return d, err
}

func (a *App) beginChatVideoUpload(w http.ResponseWriter, r *http.Request) error {
	var q chatVideoUploadRequest
	if err := decodeReceiptRequest(r, &q); err != nil {
		return err
	}
	size, err := strconv.ParseInt(q.Size, 10, 64)
	if err != nil || size <= 0 || str(size) != q.Size || !chatVideoUploadRequestID(q.RequestID) ||
		!validMediaUploadName(q.Name) || !validObjectID(q.Conversation) {
		return fail(400, "INVALID_VIDEO_UPLOAD", "Original video request, filename, byte count and conversation are required")
	}
	p, err := a.chatVideoPrincipal(r)
	if err != nil {
		return err
	}
	ctx := r.Context()
	admission, err := a.chatVideoAdmission(ctx, p.UserID, q.Conversation)
	if err != nil {
		return err
	}
	raw, err := json.Marshal(struct {
		Request   chatVideoUploadRequest
		Principal mediaUploadPrincipal
		Admission string
	}{q, p, admission})
	if err != nil {
		return err
	}
	object := a.avatarObjectID(p.UserID, q.RequestID, "chat-album-video")
	binding := keyedDigest(a.Config.Key, "chat-album-video:"+a.Config.DeploymentID, raw)
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	if err = a.mediaUploadGate(ctx, tx, mediaUploadRecord{ObjectID: object, UserID: p.UserID}); err != nil {
		return err
	}
	_, err = tx.Exec(ctx, `INSERT INTO media.upload_requests(scope_id,request_id,user_id,device_id,family_id,
restore_epoch,security_version,source_generation,object_id,name,content_type,size_bytes,sha256,request_digest,
state,video_conversation_id,video_admission)
VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,'application/octet-stream',$11,decode('','hex'),$12,'prepared',$13,$14)
ON CONFLICT DO NOTHING`, a.Config.DeploymentID, q.RequestID, p.UserID, p.DeviceID, p.FamilyID, p.Epoch,
		p.Security, p.SourceGeneration, object, q.Name, size, binding, q.Conversation, admission)
	if err != nil {
		return err
	}
	d, err := a.lockChatVideoUpload(ctx, tx, q.RequestID)
	if err != nil {
		return err
	}
	if !bytes.Equal(binding, d.Binding) {
		return fail(409, "IDEMPOTENCY_CONFLICT", "The video's original upload metadata or authority differs")
	}
	if d.State == "retired" {
		return fail(410, "UPLOAD_RETIRED", "The original video upload is retired")
	}
	if err = tx.Commit(ctx); err != nil {
		return err
	}
	respond(w, 200, d.response())
	return nil
}

func (a *App) withChatVideoUpload(w http.ResponseWriter, r *http.Request, update func(pgx.Tx, *chatVideoUpload) error) error {
	request := r.PathValue("requestId")
	if !chatVideoUploadRequestID(request) {
		return fail(400, "INVALID_VIDEO_UPLOAD", "Original video request identity is required")
	}
	p, err := a.chatVideoPrincipal(r)
	if err != nil {
		return err
	}
	ctx := r.Context()
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	d, err := a.lockChatVideoUpload(ctx, tx, request)
	if err != nil {
		return err
	}
	if d.UserID != p.UserID || d.DeviceID != p.DeviceID || d.FamilyID != p.FamilyID ||
		d.Epoch != p.Epoch || d.Security != p.Security || d.SourceGeneration != p.SourceGeneration {
		return fail(409, "UPLOAD_CONTEXT_CHANGED", "The original video upload family must remain current")
	}
	if d.State == "retired" {
		return fail(410, "UPLOAD_RETIRED", "The original video upload is retired")
	}
	if d.Conversation == "" {
		return fail(409, "IDEMPOTENCY_CONFLICT", "This request does not identify a chat video upload")
	}
	admission, err := a.chatVideoAdmission(ctx, p.UserID, d.Conversation)
	if err != nil {
		return err
	}
	if admission != d.Admission {
		return fail(409, "VIDEO_UPLOAD_PERMISSION_CHANGED", "The original conversation permission changed")
	}
	if err = a.mediaUploadGate(ctx, tx, d.mediaUploadRecord); err != nil {
		return err
	}
	if d.State == "committed" {
		if err = a.checkRegisteredMediaUpload(ctx, d.mediaUploadRecord); err != nil {
			return err
		}
	}
	if err = update(tx, &d); err != nil {
		return videoStorageError(err)
	}
	if err = tx.Commit(ctx); err != nil {
		return videoStorageError(err)
	}
	if d.State == "committed" {
		// A lost commit response keeps this hard link until the confirmed retry.
		if err = clearMediaUploadPaths(a.Config.StateDir, d.ObjectID, false); err != nil {
			return videoStorageError(err)
		}
	}
	respond(w, 200, d.response())
	return nil
}

func videoStorageError(err error) error {
	var postgres *pgconn.PgError
	if errors.Is(err, syscall.ENOSPC) || errors.Is(err, syscall.EDQUOT) ||
		errors.As(err, &postgres) && postgres.Code == "53100" {
		return fail(507, "VIDEO_STORAGE_FULL", "The server has insufficient storage for this video")
	}
	return err
}

func (a *App) chatVideoUploadStatus(w http.ResponseWriter, r *http.Request) error {
	return a.withChatVideoUpload(w, r, func(pgx.Tx, *chatVideoUpload) error { return nil })
}

func readChatVideoBody(w http.ResponseWriter, r *http.Request, contentType string, limit int64) ([]byte, error) {
	mimeType, _, err := mime.ParseMediaType(r.Header.Get("Content-Type"))
	if err != nil || mimeType != contentType {
		return nil, fail(415, "VIDEO_UPLOAD_CONTENT_TYPE", "Unexpected video upload content type")
	}
	if r.ContentLength > limit {
		return nil, fail(413, "VIDEO_UPLOAD_PART_LIMIT", "Video upload part exceeds its HTTP byte allowance")
	}
	data, err := io.ReadAll(http.MaxBytesReader(w, r.Body, limit))
	var exceeded *http.MaxBytesError
	if errors.As(err, &exceeded) {
		return nil, fail(413, "VIDEO_UPLOAD_PART_LIMIT", "Video upload part exceeds its HTTP byte allowance")
	}
	if err != nil || len(data) == 0 {
		return nil, fail(400, "VIDEO_UPLOAD_PART_INVALID", "A complete non-empty video upload part is required")
	}
	return data, nil
}

func (a *App) openChatVideoPart(d *chatVideoUpload) (*os.File, error) {
	path := a.mediaUploadStagingPath(d.ObjectID)
	flag := os.O_RDWR
	if d.State == "committed" {
		path = filepath.Join(a.Config.StateDir, "Media", d.ObjectID)
		flag = os.O_RDONLY
	}
	before, err := os.Lstat(path)
	if os.IsNotExist(err) && d.State == "prepared" && d.Received == 0 {
		if err = os.MkdirAll(filepath.Dir(path), 0700); err != nil {
			return nil, err
		}
		f, err := os.OpenFile(path, os.O_CREATE|os.O_EXCL|flag, 0600)
		if err != nil {
			return nil, err
		}
		if err = syncDirectory(filepath.Dir(path)); err != nil {
			f.Close()
			return nil, err
		}
		return f, nil
	}
	if err != nil || !before.Mode().IsRegular() || before.Size() < d.Received {
		return nil, fail(409, "VIDEO_UPLOAD_STORAGE_CONFLICT", "The exact durably acknowledged video bytes are unavailable")
	}
	f, err := os.OpenFile(path, flag, 0600)
	if err != nil {
		return nil, err
	}
	opened, err := f.Stat()
	if err != nil || !os.SameFile(before, opened) {
		f.Close()
		return nil, fail(503, "UPLOAD_STORAGE_INTEGRITY", "The staged video changed while opening")
	}
	return f, nil
}

func (a *App) appendChatVideoUpload(w http.ResponseWriter, r *http.Request) error {
	offsetText := r.URL.Query().Get("offset")
	offset, err := strconv.ParseInt(offsetText, 10, 64)
	if err != nil || offset < 0 || str(offset) != offsetText {
		return fail(400, "VIDEO_UPLOAD_OFFSET_INVALID", "A canonical byte offset is required")
	}
	return a.withChatVideoUpload(w, r, func(tx pgx.Tx, d *chatVideoUpload) error {
		part, err := readChatVideoBody(w, r, "application/octet-stream", chatVideoChunkLimit)
		if err != nil {
			return err
		}
		n := int64(len(part))
		if offset > d.Received || n > d.Size-offset ||
			offset < d.Received && n > d.Received-offset {
			return fail(409, "VIDEO_UPLOAD_OFFSET_MISMATCH", "Use the server's last acknowledged offset")
		}
		f, err := a.openChatVideoPart(d)
		if err != nil {
			return err
		}
		defer f.Close()
		if offset < d.Received {
			existing := make([]byte, len(part))
			if _, err = f.ReadAt(existing, offset); err != nil || !bytes.Equal(part, existing) {
				return fail(409, "VIDEO_UPLOAD_PART_CONFLICT", "Previously acknowledged video bytes differ")
			}
			return nil
		}
		// A crash between fsync and the SQL commit may leave an unacknowledged tail.
		if err = f.Truncate(offset); err != nil {
			return err
		}
		if _, err = f.WriteAt(part, offset); err != nil {
			return err
		}
		if err = f.Sync(); err != nil {
			return err
		}
		h := sha256.New()
		if d.Received != 0 {
			if err = h.(encoding.BinaryUnmarshaler).UnmarshalBinary(d.HashState); err != nil {
				return err
			}
		}
		_, _ = h.Write(part)
		state, err := h.(encoding.BinaryMarshaler).MarshalBinary()
		if err != nil {
			return err
		}
		d.Received += n
		_, err = tx.Exec(r.Context(), `UPDATE media.upload_requests SET video_received=$3,video_hash_state=$4,
updated_at=now() WHERE scope_id=$1 AND request_id=$2`, a.Config.DeploymentID, d.RequestID, d.Received, state)
		return err
	})
}

func (a *App) stageChatVideoPoster(w http.ResponseWriter, r *http.Request) error {
	return a.withChatVideoUpload(w, r, func(tx pgx.Tx, d *chatVideoUpload) error {
		poster, err := readChatVideoBody(w, r, "image/jpeg", chatVideoPosterLimit)
		if err != nil {
			return err
		}
		cfg, err := jpeg.DecodeConfig(bytes.NewReader(poster))
		if err != nil || !bytes.HasSuffix(poster, []byte{0xff, 0xd9}) ||
			cfg.Width > chatVideoPosterDimension || cfg.Height > chatVideoPosterDimension {
			return fail(400, "VIDEO_POSTER_INVALID", "Use a valid JPEG up to 480 pixels per side")
		}
		if _, err = jpeg.Decode(bytes.NewReader(poster)); err != nil {
			return fail(400, "VIDEO_POSTER_INVALID", "The video poster JPEG is incomplete")
		}
		if d.State == "committed" {
			err = tx.QueryRow(r.Context(), `SELECT jpeg FROM media.chat_video_posters WHERE object_id=$1`, d.ObjectID).Scan(&d.Poster)
			if err != nil && err != pgx.ErrNoRows {
				return err
			}
		}
		if len(d.Poster) != 0 || d.State == "committed" {
			if !bytes.Equal(d.Poster, poster) {
				return fail(409, "VIDEO_POSTER_CONFLICT", "Original video poster bytes cannot change")
			}
			return nil
		}
		_, err = tx.Exec(r.Context(), `UPDATE media.upload_requests SET video_poster=$3,updated_at=now()
WHERE scope_id=$1 AND request_id=$2`, a.Config.DeploymentID, d.RequestID, poster)
		return err
	})
}

func (a *App) finishChatVideoUpload(w http.ResponseWriter, r *http.Request) error {
	return a.withChatVideoUpload(w, r, func(tx pgx.Tx, d *chatVideoUpload) error {
		if d.State == "committed" {
			return nil
		}
		if d.Received != d.Size {
			return fail(409, "VIDEO_UPLOAD_INCOMPLETE", "All video bytes must be acknowledged before finish")
		}
		f, err := a.openChatVideoPart(d)
		if err != nil {
			return err
		}
		defer f.Close()
		info, err := f.Stat()
		if err != nil {
			return err
		}
		if info.Size() != d.Size {
			return fail(409, "VIDEO_UPLOAD_STORAGE_CONFLICT", "The staged video differs from the acknowledged length")
		}
		ctx := r.Context()
		contentType, err := classifyStoredMedia(f.Name(), "application/octet-stream")
		if err != nil {
			return err
		}
		if !strings.HasPrefix(contentType, "video/") {
			return fail(400, "VIDEO_UPLOAD_INVALID_FORMAT", "A verified video track is required for chat album video")
		}
		h := sha256.New()
		if err = h.(encoding.BinaryUnmarshaler).UnmarshalBinary(d.HashState); err != nil {
			return err
		}
		d.Digest = h.Sum(nil)
		d.ContentType = contentType
		if err = a.protect(ctx, mediaUploadOperation(d.RequestID), "intent", "media.upload", mediaUploadSafety(d.mediaUploadRecord)); err != nil {
			return err
		}
		final := filepath.Join(a.Config.StateDir, "Media", d.ObjectID)
		if err = os.Link(f.Name(), final); err != nil {
			if !os.IsExist(err) {
				return err
			}
			linked, statErr := os.Lstat(final)
			if statErr != nil || !os.SameFile(info, linked) {
				return fail(409, "UPLOAD_OBJECT_CONFLICT", "An existing video object differs from the staged original")
			}
		}
		if err = syncDirectory(filepath.Dir(final)); err != nil {
			return err
		}
		_, err = tx.Exec(ctx, `INSERT INTO media.objects(id,owner_id,name,content_type,size_bytes,
sha256,storage_key,purpose,conversation_id) VALUES($1,$2,$3,$4,$5,$6,$1::uuid::text,'chat_attachment',$7)`,
			d.ObjectID, d.UserID, d.Name, d.ContentType, d.Size, d.Digest, d.Conversation)
		if err != nil {
			return err
		}
		if len(d.Poster) != 0 {
			if _, err = tx.Exec(ctx, `INSERT INTO media.chat_video_posters(object_id,jpeg) VALUES($1,$2)`, d.ObjectID, d.Poster); err != nil {
				return err
			}
		}
		_, err = tx.Exec(ctx, `UPDATE media.upload_requests SET state='committed',content_type=$3,
sha256=$4,video_hash_state=NULL,video_poster=NULL,updated_at=now()
WHERE scope_id=$1 AND request_id=$2`, a.Config.DeploymentID, d.RequestID, d.ContentType, d.Digest)
		d.State = "committed"
		return err
	})
}

func (a *App) downloadChatVideoPoster(w http.ResponseWriter, r *http.Request) error {
	d, err := a.authorizeChatMediaDownload(r)
	if err != nil {
		return err
	}
	id := r.PathValue("id")
	var data []byte
	err = a.DB.QueryRow(r.Context(), `SELECT jpeg FROM media.chat_video_posters WHERE object_id=$1`, id).Scan(&data)
	if err == pgx.ErrNoRows {
		return fail(404, "VIDEO_POSTER_UNAVAILABLE", "The original video has no uploaded poster")
	}
	if err != nil {
		return err
	}
	if d.messageID != "" {
		due, err := a.mediaReadDeadline(r.Context(), d.messageID, id)
		if err != nil {
			return err
		}
		if !due.IsZero() && !time.Now().Before(due) {
			return fail(410, "OBJECT_RETIRED", "The original video's download deadline has elapsed")
		}
	}
	w.Header().Set("Cache-Control", "private,no-store")
	w.Header().Set("X-Content-Type-Options", "nosniff")
	w.Header().Set("Content-Type", "image/jpeg")
	http.ServeContent(w, r, "", time.Time{}, bytes.NewReader(data))
	return nil
}
