// Created by Jobs on 2026年12月8日，星期二.

package jobsim

import (
	"context"
	"crypto/hmac"
	"encoding/base64"
	"encoding/json"
	"errors"
	"io"
	"mime"
	"net"
	"net/http"
	"net/url"
	"strings"
	"time"
	"unicode/utf8"

	"github.com/jackc/pgx/v5"
)

const (
	websiteContactPath           = "/api/website-contact"
	websiteAdminContactPath      = "/api/admin/website-contact"
	websiteContactCookie         = "__Secure-jobsim_consultation_"
	websiteContactClient         = "X-JobsIM-Website-Contact-Client"
	websiteContactProof          = "X-JobsIM-Website-Contact-Proof"
	websiteContactMaxText        = 2000
	websiteContactCookieLifetime = 30 * 24 * time.Hour
)

type websiteContactMessage struct {
	ID          string                     `json:"id"`
	ClientID    string                     `json:"clientId,omitempty"`
	Text        string                     `json:"text"`
	Own         bool                       `json:"own"`
	CreatedAt   time.Time                  `json:"createdAt"`
	Sender      string                     `json:"senderName"`
	Attachments []websiteContactAttachment `json:"attachments,omitempty"`
}

type websiteContactThread struct {
	ID        string    `json:"id"`
	UpdatedAt time.Time `json:"updatedAt"`
	Waiting   bool      `json:"waiting"`
}

type websiteContactInput struct {
	ClientID    string   `json:"clientId"`
	Text        string   `json:"text"`
	Attachments []string `json:"attachments,omitempty"`
}

func websiteContactAPI(path string) bool {
	return path == websiteContactPath || strings.HasPrefix(path, websiteContactPath+"/")
}

func websiteAdminContactAPI(path string) bool {
	return path == websiteAdminContactPath || strings.HasPrefix(path, websiteAdminContactPath+"/")
}

func (a *App) websiteContactProofFor(r *http.Request, client string) []byte {
	return keyedDigest(a.Config.Key, "website-contact-gateway", []byte(r.Method+"\n"+r.URL.Path+"\n"+client))
}

// The Control role accepts anonymous consultation solely through the HTTPS gateway.
func (a *App) attestWebsiteContact(r *http.Request) error {
	origin, err := url.Parse(r.Header.Get("Origin"))
	site := r.Header.Get("Sec-Fetch-Site")
	downloadID, download := strings.CutPrefix(r.URL.Path, websiteContactPath+"/attachments/")
	sameOriginDownload := r.Method == http.MethodGet && site == "same-origin" && download && validObjectID(downloadID)
	if r.TLS == nil || site == "cross-site" || (r.Header.Get("X-JobsIM-Website") != "contact" && !sameOriginDownload) {
		return fail(403, "WEBSITE_CONTACT_ORIGIN", "Same-origin HTTPS website consultation required")
	}
	if r.Method != http.MethodGet || r.Header.Get("Origin") != "" {
		if err != nil || origin.Scheme != "https" || !strings.EqualFold(origin.Host, r.Host) ||
			origin.User != nil || origin.Path != "" || origin.RawPath != "" || origin.RawQuery != "" || origin.ForceQuery || origin.Fragment != "" {
			return fail(403, "WEBSITE_CONTACT_ORIGIN", "Same-origin HTTPS website consultation required")
		}
	}
	host, _, err := net.SplitHostPort(r.RemoteAddr)
	ip := net.ParseIP(host)
	if err != nil || ip == nil {
		return fail(403, "WEBSITE_CONTACT_ORIGIN", "Website client unavailable")
	}
	if ipv4 := ip.To4(); ipv4 != nil {
		ip = ipv4
	} else {
		ip = ip.Mask(net.CIDRMask(64, 128))
	}
	client := base64.RawURLEncoding.EncodeToString(keyedDigest(a.Config.Key, "website-contact-rate", ip))
	r.Header.Set(websiteContactClient, client)
	r.Header.Set(websiteContactProof, base64.RawURLEncoding.EncodeToString(a.websiteContactProofFor(r, client)))
	return nil
}

func (a *App) verifiedWebsiteContact(next func(http.ResponseWriter, *http.Request) error) func(http.ResponseWriter, *http.Request) error {
	return func(w http.ResponseWriter, r *http.Request) error {
		client := r.Header.Get(websiteContactClient)
		peer, err := base64.RawURLEncoding.DecodeString(client)
		proof, proofErr := base64.RawURLEncoding.DecodeString(r.Header.Get(websiteContactProof))
		if err != nil || len(peer) != 32 || proofErr != nil || !hmac.Equal(proof, a.websiteContactProofFor(r, client)) {
			return fail(403, "WEBSITE_CONTACT_GATEWAY", "Trusted website gateway required")
		}
		return next(w, r)
	}
}

func decodeWebsiteContact(w http.ResponseWriter, r *http.Request, value any) error {
	mediaType, _, err := mime.ParseMediaType(r.Header.Get("Content-Type"))
	if err != nil || mediaType != "application/json" {
		return fail(415, "WEBSITE_CONTACT_JSON", "A JSON request is required")
	}
	decoder := json.NewDecoder(http.MaxBytesReader(w, r.Body, 32<<10))
	decoder.DisallowUnknownFields()
	if decoder.Decode(value) != nil || decoder.Decode(new(any)) != io.EOF {
		return fail(400, "WEBSITE_CONTACT_JSON", "A single bounded JSON request is required")
	}
	return nil
}

func (a *App) websiteContactRoutes(handle func(string, func(http.ResponseWriter, *http.Request) error)) {
	handle("POST "+websiteContactPath, a.verifiedWebsiteContact(a.openWebsiteContact))
	handle("GET "+websiteContactPath+"/history", a.verifiedWebsiteContact(a.visitorWebsiteContactHistory))
	handle("POST "+websiteContactPath+"/messages", a.verifiedWebsiteContact(a.visitorWebsiteContactSend))
	handle("GET "+websiteAdminContactPath, a.adminWebsiteContact(a.listWebsiteContacts))
	handle("GET "+websiteAdminContactPath+"/{id}/history", a.adminWebsiteContact(a.adminWebsiteContactHistory))
	handle("POST "+websiteAdminContactPath+"/{id}/reply", a.adminWebsiteContact(a.adminWebsiteContactReply))
	a.websiteContactAttachmentRoutes(handle)
}

func (a *App) adminWebsiteContact(next func(http.ResponseWriter, *http.Request, User) error) func(http.ResponseWriter, *http.Request) error {
	return func(w http.ResponseWriter, r *http.Request) error {
		user, err := a.current(r)
		if err != nil {
			return err
		}
		if !user.Admin || !validObjectID(user.ID) {
			return fail(403, "ADMIN_REQUIRED", "Administrator required")
		}
		return next(w, r, user)
	}
}

func websiteContactUnavailable() error {
	return fail(404, "WEBSITE_CONTACT_UNAVAILABLE", "Consultation is unavailable")
}

func (a *App) websiteContactCookieName() string {
	digest := keyedDigest(a.Config.Key, "website-contact-cookie", []byte(a.Config.DeploymentID))
	return websiteContactCookie + base64.RawURLEncoding.EncodeToString(digest[:12])
}

func (a *App) websiteContactSession(ctx context.Context, r *http.Request) (string, error) {
	cookie, err := r.Cookie(a.websiteContactCookieName())
	if err != nil {
		return "", websiteContactUnavailable()
	}
	token, err := base64.RawURLEncoding.DecodeString(cookie.Value)
	if err != nil || len(token) != 32 {
		return "", websiteContactUnavailable()
	}
	var id string
	err = a.DB.QueryRow(ctx, `SELECT id::text FROM control.website_contact_threads
		WHERE token_digest=$1 AND expires_at>now() AND restore_epoch=(SELECT restore_epoch FROM control.instance WHERE singleton)`, tokenDigest(cookie.Value)).Scan(&id)
	if errors.Is(err, pgx.ErrNoRows) {
		return "", websiteContactUnavailable()
	}
	return id, err
}

func (a *App) openWebsiteContact(w http.ResponseWriter, r *http.Request) error {
	if err := decodeWebsiteContact(w, r, &struct{}{}); err != nil {
		return err
	}
	ctx := r.Context()
	id, err := a.websiteContactSession(ctx, r)
	if err == nil {
		cookie, _ := r.Cookie(a.websiteContactCookieName())
		a.setWebsiteContactCookie(w, cookie.Value)
		respond(w, 200, map[string]string{"id": id})
		return nil
	}
	var apiErr *apiError
	if !errors.As(err, &apiErr) || apiErr.Code != "WEBSITE_CONTACT_UNAVAILABLE" {
		return err
	}
	rateKey, err := base64.RawURLEncoding.DecodeString(r.Header.Get(websiteContactClient))
	if err != nil {
		return websiteContactUnavailable()
	}
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	// Cap new conversation allocation across gateways before creating any guest state.
	if _, err := tx.Exec(ctx, `SELECT pg_advisory_xact_lock(hashtextextended('jobsim:website-contact:open',0))`); err != nil {
		return err
	}
	var all, recent, peerRecent int
	if err := tx.QueryRow(ctx, `SELECT count(*),count(*) FILTER (WHERE created_at>now()-interval '1 hour'),
		count(*) FILTER (WHERE created_at>now()-interval '1 hour' AND rate_key=$1)
		FROM control.website_contact_threads
		WHERE expires_at>now() AND restore_epoch=(SELECT restore_epoch FROM control.instance WHERE singleton)`, rateKey).Scan(&all, &recent, &peerRecent); err != nil {
		return err
	}
	if all >= 2000 || recent >= 180 || peerRecent >= 30 {
		w.Header().Set("Retry-After", "3600")
		return fail(429, "WEBSITE_CONTACT_RATE_LIMIT", "Too many new consultations; try again later")
	}
	id, token := newID(), randomToken(32)
	if _, err := tx.Exec(ctx, `INSERT INTO control.website_contact_threads(id,token_digest,rate_key,expires_at,restore_epoch)
		SELECT $1,$2,$3,now()+interval '168 hours',restore_epoch FROM control.instance WHERE singleton`, id, tokenDigest(token), rateKey); err != nil {
		return err
	}
	if err := tx.Commit(ctx); err != nil {
		return err
	}
	a.setWebsiteContactCookie(w, token)
	respond(w, 201, map[string]string{"id": id})
	return nil
}

func (a *App) setWebsiteContactCookie(w http.ResponseWriter, token string) {
	http.SetCookie(w, &http.Cookie{Name: a.websiteContactCookieName(), Value: token, Path: websiteContactPath, Secure: true,
		HttpOnly: true, SameSite: http.SameSiteStrictMode, MaxAge: int(websiteContactCookieLifetime.Seconds())})
}

func (a *App) websiteContactAAD(thread, message string) string {
	return a.Config.DeploymentID + ":website-contact:" + thread + ":" + message
}

func (a *App) websiteContactHistory(w http.ResponseWriter, r *http.Request, id string, admin bool) error {
	rows, err := a.DB.Query(r.Context(), `SELECT m.id::text,m.body,m.staff,m.created_at,
		CASE WHEN NOT m.staff AND NOT $2::boolean THEN m.client_id::text ELSE '' END,
		COALESCE((SELECT jsonb_agg(jsonb_build_object('id',f.id,'name',f.filename,'size',f.size_bytes) ORDER BY f.position)
			FROM control.website_contact_attachments f WHERE f.message_id=m.id),'[]'::jsonb)
		FROM control.website_contact_messages m JOIN control.website_contact_threads t ON t.id=m.thread_id
		WHERE t.id=$1 AND t.expires_at>now() AND t.restore_epoch=(SELECT restore_epoch FROM control.instance WHERE singleton) ORDER BY m.position`, id, admin)
	if err != nil {
		return err
	}
	defer rows.Close()
	items := []websiteContactMessage{}
	for rows.Next() {
		var message websiteContactMessage
		var sealed, attachments []byte
		var staff bool
		if err := rows.Scan(&message.ID, &sealed, &staff, &message.CreatedAt, &message.ClientID, &attachments); err != nil {
			return err
		}
		if err := json.Unmarshal(attachments, &message.Attachments); err != nil {
			return err
		}
		message.Text, err = a.unseal(sealed, a.websiteContactAAD(id, message.ID))
		if err != nil {
			return err
		}
		message.Own = staff == admin
		if staff {
			message.Sender = "support"
		} else {
			message.Sender = "visitor"
		}
		items = append(items, message)
	}
	if err := rows.Err(); err != nil {
		return err
	}
	respond(w, 200, map[string]any{"items": items})
	return nil
}

func (a *App) visitorWebsiteContactHistory(w http.ResponseWriter, r *http.Request) error {
	id, err := a.websiteContactSession(r.Context(), r)
	if err != nil {
		return err
	}
	return a.websiteContactHistory(w, r, id, false)
}

func (a *App) adminWebsiteContactHistory(w http.ResponseWriter, r *http.Request, _ User) error {
	id := strings.ToLower(r.PathValue("id"))
	if !validObjectID(id) {
		return websiteContactUnavailable()
	}
	var present bool
	if err := a.DB.QueryRow(r.Context(), `SELECT EXISTS(SELECT 1 FROM control.website_contact_threads
		WHERE id=$1 AND expires_at>now() AND visitor_count>0
		AND restore_epoch=(SELECT restore_epoch FROM control.instance WHERE singleton))`, id).Scan(&present); err != nil {
		return err
	}
	if !present {
		return websiteContactUnavailable()
	}
	return a.websiteContactHistory(w, r, id, true)
}

func (a *App) visitorWebsiteContactSend(w http.ResponseWriter, r *http.Request) error {
	id, err := a.websiteContactSession(r.Context(), r)
	if err != nil {
		return err
	}
	return a.writeWebsiteContactMessage(w, r, id, "")
}

func (a *App) adminWebsiteContactReply(w http.ResponseWriter, r *http.Request, user User) error {
	if !validObjectID(r.PathValue("id")) {
		return websiteContactUnavailable()
	}
	features, err := a.features(r.Context())
	if err != nil {
		return err
	}
	if !features["admin_writes"] {
		return fail(403, "FEATURE_DISABLED", "Administrative writes are unavailable")
	}
	return a.writeWebsiteContactMessage(w, r, strings.ToLower(r.PathValue("id")), user.ID)
}

func (a *App) writeWebsiteContactMessage(w http.ResponseWriter, r *http.Request, thread, actor string) error {
	var input websiteContactInput
	if err := decodeWebsiteContact(w, r, &input); err != nil {
		return err
	}
	input.Text = strings.TrimSpace(input.Text)
	if !validObjectID(input.ClientID) || (input.Text == "" && len(input.Attachments) == 0) ||
		utf8.RuneCountInString(input.Text) > websiteContactMaxText || strings.ContainsRune(input.Text, 0) {
		return fail(400, "WEBSITE_CONTACT_MESSAGE", "Use a stable request ID and text of at most 2000 characters or an attachment")
	}
	if err := validateWebsiteContactAttachments(input.Attachments); err != nil {
		return err
	}
	staff := actor != ""
	ctx := r.Context()
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	var count, visitorCount int
	err = tx.QueryRow(ctx, `SELECT message_count,visitor_count FROM control.website_contact_threads
		WHERE id=$1 AND expires_at>now() AND restore_epoch=(SELECT restore_epoch FROM control.instance WHERE singleton) FOR UPDATE`, thread).Scan(&count, &visitorCount)
	if errors.Is(err, pgx.ErrNoRows) || err == nil && staff && visitorCount == 0 {
		return websiteContactUnavailable()
	}
	if err != nil {
		return err
	}
	// Preserve the digest of existing text-only messages across upgrades.
	proof := thread + "\x00" + input.ClientID + "\x00" + input.Text
	if len(input.Attachments) != 0 {
		proof += "\x00" + strings.Join(input.Attachments, ",")
	}
	digest := keyedDigest(a.Config.Key, "website-contact-message", []byte(proof))
	var id string
	var previous []byte
	err = tx.QueryRow(ctx, `SELECT id::text,body_digest FROM control.website_contact_messages
		WHERE thread_id=$1 AND staff=$2 AND client_id=$3`, thread, staff, input.ClientID).Scan(&id, &previous)
	if err == nil {
		if !hmac.Equal(previous, digest) {
			return fail(409, "WEBSITE_CONTACT_REQUEST_CONFLICT", "Request was already used for another message")
		}
		respond(w, 200, map[string]string{"id": id})
		return nil
	}
	if !errors.Is(err, pgx.ErrNoRows) {
		return err
	}
	if count >= 64 || !staff && visitorCount >= 48 {
		return fail(409, "WEBSITE_CONTACT_FULL", "This consultation has reached its message limit")
	}
	if !staff {
		var recent int
		if err := tx.QueryRow(ctx, `SELECT count(*) FROM control.website_contact_messages WHERE thread_id=$1
			AND NOT staff AND created_at>now()-interval '30 seconds'`, thread).Scan(&recent); err != nil {
			return err
		}
		if recent >= 6 {
			w.Header().Set("Retry-After", "30")
			return fail(429, "WEBSITE_CONTACT_RATE_LIMIT", "Too many messages; try again shortly")
		}
	}
	id = newID()
	sealed, err := a.seal(input.Text, a.websiteContactAAD(thread, id))
	if err != nil {
		return err
	}
	if _, err := tx.Exec(ctx, `INSERT INTO control.website_contact_messages(id,thread_id,position,staff,staff_actor,client_id,body,body_digest)
		VALUES($1,$2,$3,$4,NULLIF($5,'')::uuid,$6,$7,$8)`, id, thread, count+1, staff, actor, input.ClientID, sealed, digest); err != nil {
		return err
	}
	if err := bindWebsiteContactAttachments(ctx, tx, thread, id, staff, input.Attachments); err != nil {
		return err
	}
	if _, err := tx.Exec(ctx, `UPDATE control.website_contact_threads SET message_count=message_count+1,
		visitor_count=visitor_count+CASE WHEN $2 THEN 0 ELSE 1 END,
		waiting=NOT $2,updated_at=now(),expires_at=now()+interval '168 hours' WHERE id=$1`, thread, staff); err != nil {
		return err
	}
	if err := tx.Commit(ctx); err != nil {
		return err
	}
	respond(w, 201, map[string]string{"id": id})
	return nil
}

func (a *App) listWebsiteContacts(w http.ResponseWriter, r *http.Request, _ User) error {
	beforeAt, beforeID := time.Now().AddDate(0, 1, 0), "ffffffff-ffff-ffff-ffff-ffffffffffff"
	if encoded := r.URL.Query().Get("before"); encoded != "" {
		if len(encoded) > 128 {
			return fail(400, "WEBSITE_CONTACT_CURSOR", "Invalid consultation cursor")
		}
		decoded, err := base64.RawURLEncoding.DecodeString(encoded)
		stamp, id, found := strings.Cut(string(decoded), "/")
		parsed, timeErr := time.Parse(time.RFC3339Nano, stamp)
		if err != nil || !found || !validObjectID(id) || timeErr != nil {
			return fail(400, "WEBSITE_CONTACT_CURSOR", "Invalid consultation cursor")
		}
		beforeAt, beforeID = parsed, id
	}
	const pageSize = 30
	rows, err := a.DB.Query(r.Context(), `SELECT id::text,updated_at,waiting
		FROM control.website_contact_threads WHERE visitor_count>0 AND expires_at>now()
		AND restore_epoch=(SELECT restore_epoch FROM control.instance WHERE singleton) AND (updated_at,id)<($1,$2) ORDER BY updated_at DESC,id DESC LIMIT $3`, beforeAt, beforeID, pageSize+1)
	if err != nil {
		return err
	}
	defer rows.Close()
	items := []websiteContactThread{}
	for rows.Next() {
		var thread websiteContactThread
		if err := rows.Scan(&thread.ID, &thread.UpdatedAt, &thread.Waiting); err != nil {
			return err
		}
		items = append(items, thread)
	}
	if err := rows.Err(); err != nil {
		return err
	}
	result := map[string]any{}
	if len(items) > pageSize {
		items = items[:pageSize]
		last := items[len(items)-1]
		result["nextCursor"] = base64.RawURLEncoding.EncodeToString([]byte(last.UpdatedAt.Format(time.RFC3339Nano) + "/" + last.ID))
	}
	result["items"] = items
	respond(w, 200, result)
	return nil
}

const websiteContactSchema = `
CREATE TABLE IF NOT EXISTS control.website_contact_threads(
	id uuid PRIMARY KEY,
	token_digest bytea NOT NULL UNIQUE,
	rate_key bytea NOT NULL,
	created_at timestamptz NOT NULL DEFAULT now(),
	updated_at timestamptz NOT NULL DEFAULT now(),
	expires_at timestamptz NOT NULL,
	restore_epoch bigint NOT NULL CHECK(restore_epoch>0),
	message_count int NOT NULL DEFAULT 0 CHECK(message_count BETWEEN 0 AND 64),
	visitor_count int NOT NULL DEFAULT 0 CHECK(visitor_count BETWEEN 0 AND 48),
	waiting boolean NOT NULL DEFAULT false
);
CREATE INDEX IF NOT EXISTS website_contact_expiry ON control.website_contact_threads(expires_at);
CREATE INDEX IF NOT EXISTS website_contact_peer ON control.website_contact_threads(rate_key);
UPDATE control.website_contact_threads SET expires_at=updated_at+interval '168 hours'
	WHERE expires_at>updated_at+interval '168 hours';
CREATE INDEX IF NOT EXISTS website_contact_inbox ON control.website_contact_threads(updated_at DESC,id DESC) WHERE visitor_count>0;
CREATE TABLE IF NOT EXISTS control.website_contact_messages(
	id uuid PRIMARY KEY,
	thread_id uuid NOT NULL REFERENCES control.website_contact_threads(id) ON DELETE CASCADE,
	position int NOT NULL CHECK(position BETWEEN 1 AND 64),
	staff boolean NOT NULL,
	staff_actor uuid,
	client_id uuid NOT NULL,
	body bytea NOT NULL,
	body_digest bytea NOT NULL,
	created_at timestamptz NOT NULL DEFAULT now(),
	CHECK(staff = (staff_actor IS NOT NULL)),
	UNIQUE(thread_id,staff,client_id),
	UNIQUE(thread_id,position)
);
` + websiteContactAttachmentSchema
