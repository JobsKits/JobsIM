package jobsim

import (
	"bytes"
	"crypto/sha256"
	"encoding/binary"
	"encoding/json"
	"errors"
	"fmt"
	"image"
	"image/color"
	"image/jpeg"
	_ "image/png"
	"net/http"
	"os"
	"path/filepath"

	"github.com/jackc/pgx/v5"
)

type avatarProcessRequest struct {
	UserID       string `json:"userId"`
	OperationID  string `json:"operationId"`
	Generation   string `json:"generation"`
	RestoreEpoch string `json:"restoreEpoch"`
	SourceDigest []byte `json:"sourceDigest"`
	Content      []byte `json:"content,omitempty"`
}

var avatarProcessingSlots = make(chan struct{}, 2)

func (a *App) avatarMediaRoutes(h func(string, func(http.ResponseWriter, *http.Request) error), internal func(func(http.ResponseWriter, *http.Request) error) func(http.ResponseWriter, *http.Request) error) {
	h("POST /internal/avatar/process", internal(a.processAvatar))
	h("POST /internal/avatar/history-presence", internal(a.avatarHistoryPresence))
	h("GET /api/avatars/{id}", a.downloadAvatar)
}
func (a *App) avatarObjectID(user, operation, kind string) string {
	b := keyedDigest(a.Config.Key, "avatar-object", []byte(user+":"+operation+":"+kind))[:16]
	b[6] = (b[6] & 15) | 64
	b[8] = (b[8] & 63) | 128
	return fmt.Sprintf("%x-%x-%x-%x-%x", b[:4], b[4:6], b[6:8], b[8:10], b[10:])
}
func (a *App) processAvatar(w http.ResponseWriter, r *http.Request) error {
	select {
	case avatarProcessingSlots <- struct{}{}:
		defer func() { <-avatarProcessingSlots }()
	case <-r.Context().Done():
		return r.Context().Err()
	}
	// Internal JSON carries the same bytes as base64.
	const jsonLimit = (mediaUploadFileLimit+2)/3*4 + (64 << 10)
	var q avatarProcessRequest
	d := json.NewDecoder(http.MaxBytesReader(w, r.Body, jsonLimit))
	d.DisallowUnknownFields()
	if e := d.Decode(&q); e != nil {
		return fail(400, "INVALID_AVATAR_PROCESS", "Invalid avatar processing request")
	}
	if _, e := avatarUploadLimit(q.Content, int64(len(q.Content))); e != nil {
		return e
	}
	digest := sha256.Sum256(q.Content)
	if !bytes.Equal(digest[:], q.SourceDigest) {
		return fail(400, "AVATAR_DIGEST_MISMATCH", "Avatar source digest differs")
	}
	proof := q
	proof.Content = nil
	root, thumb := a.avatarObjectID(q.UserID, q.OperationID, "root"), a.avatarObjectID(q.UserID, q.OperationID, "thumbnail")
	outputs := map[string]string{"crop_512": root, "thumbnail_128": thumb}
	playback := ""
	processingProfile := "static-jpeg-1"
	if bytes.HasPrefix(q.Content, []byte(avatarVideoWithPlaybackPrefix)) {
		processingProfile = "owner-audio-mp4-1"
		playback = a.avatarObjectID(q.UserID, q.OperationID, "owner-playback")
		outputs["owner_playback"] = playback
	} else if bytes.HasPrefix(q.Content, []byte(avatarVideoPrefix)) {
		processingProfile = "silent-mp4-1"
	} else if isGIFAvatar(q.Content) {
		processingProfile = "animated-gif-1"
	}
	var state string
	reserve := a.withAdmissionFence(avatarMediaPublicationFence, func(_ http.ResponseWriter, r *http.Request) error {
		if e := a.rpc(r.Context(), "directory", "/internal/avatar/prepared", proof, nil); e != nil {
			return e
		}
		_, e := a.DB.Exec(r.Context(), `INSERT INTO media.avatar_jobs(owner_id,operation_id,source_digest,restore_epoch,generation,root_id,thumbnail_id,state) VALUES($1,$2,$3,$4::bigint,$5::bigint,$6,$7,'prepared') ON CONFLICT DO NOTHING`, q.UserID, q.OperationID, digest[:], q.RestoreEpoch, q.Generation, root, thumb)
		if e != nil {
			return e
		}
		var original []byte
		var epoch, generation int64
		e = a.DB.QueryRow(r.Context(), `SELECT source_digest,restore_epoch,generation,state FROM media.avatar_jobs WHERE owner_id=$1 AND operation_id=$2`, q.UserID, q.OperationID).Scan(&original, &epoch, &generation, &state)
		if e != nil {
			return e
		}
		if !bytes.Equal(original, digest[:]) || str(epoch) != q.RestoreEpoch || str(generation) != q.Generation {
			return fail(409, "IDEMPOTENCY_CONFLICT", "Original avatar process differs")
		}
		for kind, id := range outputs {
			// Each output has its own stable processing identity; neither consumes the publication operation as a job ID.
			job := a.avatarObjectID(q.UserID, q.OperationID, "job:"+kind+":"+processingProfile)
			if _, e = a.DB.Exec(r.Context(), `INSERT INTO media.avatar_processing_items(job_id,owner_id,publication_operation_id,kind,profile_version,output_id,state) VALUES($1,$2,$3,$4,$5,$6,'prepared') ON CONFLICT DO NOTHING`, job, q.UserID, q.OperationID, kind, processingProfile, id); e != nil {
				return e
			}
		}
		return nil
	})
	if e := reserve(w, r); e != nil {
		return e
	}
	if state == "completed" {
		complete := true
		for _, id := range outputs {
			var expected []byte
			if e := a.DB.QueryRow(r.Context(), `SELECT sha256 FROM media.objects WHERE id=$1 AND owner_id=$2 AND purpose=$3`, id, q.UserID, avatarOutputPurpose(id, playback)).Scan(&expected); e != nil {
				return e
			}
			data, re := os.ReadFile(filepath.Join(a.Config.StateDir, "Media", id))
			if re != nil {
				if os.IsNotExist(re) {
					complete = false
					continue
				}
				return re
			}
			actual := sha256.Sum256(data)
			if !bytes.Equal(expected, actual[:]) {
				return fail(500, "AVATAR_STORAGE_INTEGRITY", "Avatar output bytes do not match their stored digest")
			}
		}
		if complete {
			return a.withAdmissionFence(avatarMediaPublicationFence, func(w http.ResponseWriter, r *http.Request) error {
				if err := a.rpc(r.Context(), "directory", "/internal/avatar/prepared", proof, nil); err != nil {
					return err
				}
				if _, err := a.DB.Exec(r.Context(), `UPDATE media.avatar_processing_items SET state='completed' WHERE owner_id=$1 AND publication_operation_id=$2 AND profile_version=$3`, q.UserID, q.OperationID, processingProfile); err != nil {
					return err
				}
				respond(w, 200, map[string]string{"rootId": root, "thumbnailId": thumb})
				return nil
			})(w, r)
		}
	}
	var rootBytes, thumbBytes, playbackBytes []byte
	var e error
	rootType, rootName := "image/jpeg", "avatar.jpg"
	if playback != "" {
		rootBytes, thumbBytes, playbackBytes, e = decodeAvatarVideoPlayback(q.Content)
		rootType, rootName = "video/mp4", "avatar.mp4"
	} else if processingProfile == "silent-mp4-1" {
		rootBytes, thumbBytes, e = decodeVideoAvatar(q.Content)
		rootType, rootName = "video/mp4", "avatar.mp4"
	} else if processingProfile == "animated-gif-1" {
		rootBytes, thumbBytes, e = encodeAnimatedAvatar(q.Content)
		rootType, rootName = "image/gif", "avatar.gif"
	} else {
		var src image.Image
		src, e = decodeStaticAvatar(q.Content)
		if e == nil {
			rootBytes, e = encodeAvatarSquare(src, 512)
		}
		if e == nil {
			thumbBytes, e = encodeAvatarSquare(src, 128)
		}
	}
	if e != nil {
		return e
	}

	files := map[string][]byte{root: rootBytes, thumb: thumbBytes}
	if playback != "" {
		files[playback] = playbackBytes
	}
	return a.withAdmissionFence(avatarMediaPublicationFence, func(w http.ResponseWriter, r *http.Request) error {
		// A prepared operation may be superseded while CPU work runs. Its outputs stay private.
		if e := a.rpc(r.Context(), "directory", "/internal/avatar/prepared", proof, nil); e != nil {
			return e
		}
		for id, data := range files {
			if e := a.writeAvatarFile(id, data); e != nil {
				return e
			}
		}
		tx, e := a.DB.Begin(r.Context())
		if e != nil {
			return e
		}
		defer tx.Rollback(r.Context())
		for id, data := range files {
			hash := sha256.Sum256(data)
			var parent *string
			if id != root {
				parent = &root
			}
			name, contentType := rootName, rootType
			if id == thumb {
				name, contentType = "avatar.jpg", "image/jpeg"
			} else if id == playback {
				name = "avatar-playback.mp4"
			}
			purpose := avatarOutputPurpose(id, playback)
			_, e = tx.Exec(r.Context(), `INSERT INTO media.objects(id,owner_id,name,content_type,size_bytes,sha256,storage_key,purpose,owner_reference_id,owner_generation,parent_object_id) VALUES($1,$2,$8,$9,$3,$4,$7,$10,$2,$5::bigint,$6) ON CONFLICT(id) DO NOTHING`, id, q.UserID, len(data), hash[:], q.Generation, parent, id, name, contentType, purpose)
			if e != nil {
				return e
			}
			var valid bool
			if e = tx.QueryRow(r.Context(), `SELECT owner_id=$2 AND purpose=$5 AND owner_reference_id=$2 AND owner_generation=$3::bigint AND sha256=$4 AND parent_object_id IS NOT DISTINCT FROM $6::uuid FROM media.objects WHERE id=$1`, id, q.UserID, q.Generation, hash[:], purpose, parent).Scan(&valid); e != nil {
				return e
			}
			if !valid {
				return fail(409, "AVATAR_OUTPUT_CONFLICT", "Avatar output identity conflict")
			}
		}
		_, e = tx.Exec(r.Context(), `UPDATE media.avatar_jobs SET state='completed' WHERE owner_id=$1 AND operation_id=$2`, q.UserID, q.OperationID)
		if e != nil {
			return e
		}
		if _, e = tx.Exec(r.Context(), `UPDATE media.avatar_processing_items SET state='completed' WHERE owner_id=$1 AND publication_operation_id=$2 AND profile_version=$4 AND output_id=ANY($3::uuid[])`, q.UserID, q.OperationID, []string{root, thumb}, processingProfile); e != nil {
			return e
		}
		if e = tx.Commit(r.Context()); e != nil {
			return e
		}
		respond(w, 200, map[string]string{"rootId": root, "thumbnailId": thumb})
		return nil
	})(w, r)
}

const avatarVideoPrefix = "JIMV1"
const avatarVideoWithPlaybackPrefix = "JIMV2"

func avatarOutputPurpose(id, playback string) string {
	if id == playback {
		return "profile_avatar_playback"
	}
	return "profile_avatar"
}

func decodeAvatarVideoPlayback(content []byte) ([]byte, []byte, []byte, error) {
	const prefix = len(avatarVideoWithPlaybackPrefix)
	const header = prefix + 8
	invalid := fail(400, "INVALID_AVATAR_VIDEO", "A silent avatar, poster and a bounded private playback MP4 are required")
	if len(content) <= header || !bytes.HasPrefix(content, []byte(avatarVideoWithPlaybackPrefix)) {
		return nil, nil, nil, invalid
	}
	posterSize := int(binary.BigEndian.Uint32(content[prefix : prefix+4]))
	silentSize := int(binary.BigEndian.Uint32(content[prefix+4 : header]))
	if posterSize <= 0 || posterSize > 256<<10 || posterSize >= len(content)-header ||
		silentSize <= 0 || silentSize >= len(content)-header-posterSize {
		return nil, nil, nil, invalid
	}
	silentEnd := header + posterSize + silentSize
	silent, playback := content[header+posterSize:silentEnd], content[silentEnd:]
	if !validateAvatarVideo(silent) || !validateAvatarPlaybackVideo(playback) {
		return nil, nil, nil, invalid
	}
	poster, err := decodeStaticAvatar(content[header : header+posterSize])
	if err != nil {
		return nil, nil, nil, err
	}
	thumbnail, err := encodeAvatarSquare(poster, 128)
	return silent, thumbnail, playback, err
}

func validateAvatarPlaybackVideo(content []byte) bool {
	type track struct {
		handler       string
		width, height uint32
		validDuration bool
	}
	tracks := make([]track, 0, 2)
	invalid := fmt.Errorf("invalid avatar playback box")
	media := false
	audio, video, err := inspectBMFF(bytes.NewReader(content), int64(len(content)), func(path string, offset, length int64) error {
		data := content[offset : offset+length]
		switch path {
		case "/mdat":
			media = media || len(data) > 0
		case "/moov/trak":
			if len(tracks) == 2 {
				return invalid
			}
			tracks = append(tracks, track{})
		case "/moov/trak/tkhd":
			if len(data) < 8 {
				return invalid
			}
			tracks[len(tracks)-1].width = binary.BigEndian.Uint32(data[len(data)-8:]) >> 16
			tracks[len(tracks)-1].height = binary.BigEndian.Uint32(data[len(data)-4:]) >> 16
		case "/moov/trak/mdia/mdhd":
			timescale, duration := avatarTrackDuration(data)
			tracks[len(tracks)-1].validDuration = timescale > 0 && duration > 0 && duration <= timescale*60
		case "/moov/trak/mdia/hdlr":
			if len(data) < 12 || tracks[len(tracks)-1].handler != "" {
				return invalid
			}
			tracks[len(tracks)-1].handler = string(data[8:12])
		case "/moof":
			return invalid
		}
		return nil
	})
	if err != nil || !audio || !video || !media || len(tracks) != 2 {
		return false
	}
	for _, item := range tracks {
		if !item.validDuration || (item.handler != "soun" && item.handler != "vide") {
			return false
		}
		if item.handler == "vide" && (item.width == 0 || item.width > 720 || item.height == 0 || item.height > 720) {
			return false
		}
	}
	return true
}

func avatarTrackDuration(data []byte) (timescale, duration uint64) {
	if len(data) >= 20 && data[0] == 0 {
		return uint64(binary.BigEndian.Uint32(data[12:16])), uint64(binary.BigEndian.Uint32(data[16:20]))
	}
	if len(data) >= 32 && data[0] == 1 {
		return uint64(binary.BigEndian.Uint32(data[20:24])), binary.BigEndian.Uint64(data[24:32])
	}
	return 0, 0
}

func decodeVideoAvatar(content []byte) ([]byte, []byte, error) {
	invalid := fail(400, "INVALID_AVATAR_VIDEO", "A bounded, silent MP4 and its poster are required")
	const header = len(avatarVideoPrefix) + 4
	if len(content) <= header || !bytes.HasPrefix(content, []byte(avatarVideoPrefix)) {
		return nil, nil, invalid
	}
	posterSize := int(binary.BigEndian.Uint32(content[len(avatarVideoPrefix):header]))
	if posterSize <= 0 || posterSize > 256<<10 || posterSize >= len(content)-header {
		return nil, nil, invalid
	}
	video := content[header+posterSize:]
	if !validateAvatarVideo(video) {
		return nil, nil, invalid
	}
	poster, err := decodeStaticAvatar(content[header : header+posterSize])
	if err != nil {
		return nil, nil, err
	}
	thumbnail, err := encodeAvatarSquare(poster, 128)
	return video, thumbnail, err
}

func validateAvatarVideo(content []byte) bool {
	invalid := fmt.Errorf("invalid video box")
	tracks, validDuration, validSize, media := 0, false, false, false
	reader := bytes.NewReader(content)
	audio, video, err := inspectBMFF(reader, int64(len(content)), func(path string, offset, length int64) error {
		data := content[offset : offset+length]
		switch path {
		case "/mdat":
			media = media || len(data) > 0
		case "/moov/trak":
			tracks++
		case "/moov/trak/tkhd":
			if len(data) < 8 {
				return invalid
			}
			width := binary.BigEndian.Uint32(data[len(data)-8:]) >> 16
			height := binary.BigEndian.Uint32(data[len(data)-4:]) >> 16
			validSize = width > 0 && width <= 720 && height > 0 && height <= 720
		case "/moov/trak/mdia/mdhd":
			timescale, duration := avatarTrackDuration(data)
			validDuration = timescale > 0 && duration > 0 && duration <= timescale*60
		case "/moof":
			return invalid
		}
		return nil
	})
	return err == nil && video && !audio && tracks == 1 && validDuration && validSize && media
}
func decodeStaticAvatar(content []byte) (image.Image, error) {
	cfg, format, e := image.DecodeConfig(bytes.NewReader(content))
	if e != nil || (format != "jpeg" && format != "png") {
		return nil, fail(400, "AVATAR_FORMAT", "Only static JPEG and PNG avatars are supported")
	}
	if cfg.Width < 1 || cfg.Height < 1 || int64(cfg.Width)*int64(cfg.Height) > 16000000 {
		return nil, fail(413, "AVATAR_PIXELS", "Avatar pixel limit is 16 megapixels")
	}
	if format == "png" {
		for p := 8; p+12 <= len(content); {
			n := uint64(binary.BigEndian.Uint32(content[p : p+4]))
			if n > uint64(len(content)-p-12) {
				return nil, fail(400, "AVATAR_FORMAT", "Malformed PNG avatar")
			}
			if string(content[p+4:p+8]) == "acTL" {
				return nil, fail(400, "AVATAR_FORMAT", "Animated avatars are not enabled")
			}
			p += int(n) + 12
		}
	}
	img, _, e := image.Decode(bytes.NewReader(content))
	if e != nil {
		return nil, fail(400, "AVATAR_DECODE", "Avatar image cannot be decoded")
	}
	return img, nil
}
func encodeAvatarSquare(src image.Image, size int) ([]byte, error) {
	b := src.Bounds()
	edge := b.Dx()
	if b.Dy() < edge {
		edge = b.Dy()
	}
	ox, oy := b.Min.X+(b.Dx()-edge)/2, b.Min.Y+(b.Dy()-edge)/2
	dst := image.NewRGBA(image.Rect(0, 0, size, size))
	for y := 0; y < size; y++ {
		for x := 0; x < size; x++ {
			// Center crop is resampled into a bounded canonical image; re-encoding strips source metadata.
			sx, sy := ox+(2*x+1)*edge/(2*size), oy+(2*y+1)*edge/(2*size)
			r, g, blue, alpha := src.At(sx, sy).RGBA()
			dst.SetRGBA(x, y, color.RGBA{uint8((r + 65535 - alpha) >> 8), uint8((g + 65535 - alpha) >> 8), uint8((blue + 65535 - alpha) >> 8), 255})
		}
	}
	var out bytes.Buffer
	e := jpeg.Encode(&out, dst, &jpeg.Options{Quality: 88})
	return out.Bytes(), e
}
func (a *App) writeAvatarFile(id string, data []byte) error {
	dir := filepath.Join(a.Config.StateDir, "Media")
	if e := os.MkdirAll(dir, 0700); e != nil {
		return e
	}
	path := filepath.Join(dir, id)
	if existing, e := os.ReadFile(path); e == nil {
		if !bytes.Equal(existing, data) {
			return fail(409, "AVATAR_STORAGE_CONFLICT", "Avatar output bytes differ")
		}
		return nil
	} else if !os.IsNotExist(e) {
		return e
	}
	f, e := os.CreateTemp(dir, ".avatar-")
	if e != nil {
		return e
	}
	name := f.Name()
	defer os.Remove(name)
	_, e = f.Write(data)
	if e == nil {
		e = f.Sync()
	}
	ce := f.Close()
	if e != nil {
		return e
	}
	if ce != nil {
		return ce
	}
	// Link publishes a complete file without ever overwriting a prior successful writer.
	if e = os.Link(name, path); e != nil {
		if !os.IsExist(e) {
			return e
		}
		existing, re := os.ReadFile(path)
		if re != nil {
			return re
		}
		if !bytes.Equal(existing, data) {
			return fail(409, "AVATAR_STORAGE_CONFLICT", "Avatar output bytes differ")
		}
	}
	d, e := os.Open(dir)
	if e != nil {
		return e
	}
	e = d.Sync()
	d.Close()
	return e
}
func (a *App) downloadAvatar(w http.ResponseWriter, r *http.Request) error {
	u, e := a.current(r)
	if e != nil {
		return e
	}
	id := r.PathValue("id")
	if e = a.requireMediaOwnerReadable(r.Context(), id); e != nil {
		return e
	}
	if e = a.rpc(r.Context(), "directory", "/internal/avatar/access", map[string]string{"userId": u.ID, "objectId": id}, nil); e != nil {
		return e
	}
	var key, ct, name, owner string
	if e = a.DB.QueryRow(r.Context(), `SELECT storage_key,content_type,name,owner_id::text FROM media.objects WHERE id=$1 AND purpose='profile_avatar'`, id).Scan(&key, &ct, &name, &owner); e != nil {
		return fail(404, "AVATAR_UNAVAILABLE", "Avatar bytes unavailable")
	}
	if r.URL.Query().Get("playback") == "1" {
		if owner != u.ID || ct != "video/mp4" {
			return fail(404, "AVATAR_UNAVAILABLE", "Avatar playback unavailable")
		}
		var playbackID, playbackKey string
		e = a.DB.QueryRow(r.Context(), `SELECT id::text,storage_key FROM media.objects
			WHERE parent_object_id=$1 AND owner_id=$2 AND purpose='profile_avatar_playback' AND content_type='video/mp4'`, id, owner).Scan(&playbackID, &playbackKey)
		if e == nil {
			id, key, name = playbackID, playbackKey, "avatar-playback.mp4"
		} else if !errors.Is(e, pgx.ErrNoRows) {
			return e
		}
	}
	return a.servePrivateMedia(w, r, id, name, ct, key, "")
}
