// contact_card.go
// JobsIM
// Created by Jobs on 2026年11月28日，星期六.

package jobsim

import (
	"context"
	"encoding/base64"
	"encoding/json"
	"net/http"
	"slices"
	"strings"
	"time"
)

const contactCardPrefix = "jobsim-contact-card:v1\n"
const contactCardSnapshotPath = "/internal/contact-card/snapshot"
const contactCardDetailsPath = "GET /api/messages/{id}/contact-card"

type contactCardSnapshot struct {
	ID                 string   `json:"id"`
	Username           string   `json:"username,omitempty"`
	DisplayName        string   `json:"displayName,omitempty"`
	AvatarURL          string   `json:"avatarURL,omitempty"`
	AvatarThumbnailURL string   `json:"avatarThumbnailURL,omitempty"`
	CreatedAt          string   `json:"createdAt,omitempty"`
	Address            string   `json:"address,omitempty"`
	Emails             []string `json:"emails,omitempty"`
	Phones             []string `json:"phones,omitempty"`
	QRCode             string   `json:"qrCode,omitempty"`
	QRExpires          int64    `json:"qrExpires,omitempty"`
}

func (card contactCardSnapshot) displayText() string {
	lines := make([]string, 0, 2)
	if card.DisplayName != "" {
		lines = append(lines, card.DisplayName)
	}
	if card.Username != "" {
		lines = append(lines, "@"+card.Username)
	}
	return strings.Join(lines, "\n")
}

func (a *App) ownContactCardSnapshot(w http.ResponseWriter, r *http.Request) error {
	if r.Header.Get("X-JobsIM-Caller") != "message" {
		return fail(http.StatusForbidden, "CONTACT_CARD_FORBIDDEN", "Message owner required")
	}
	var q struct {
		Owner   string `json:"ownerId"`
		Epoch   string `json:"restoreEpoch"`
		Details bool   `json:"details"`
	}
	if err := decode(r, &q); err != nil {
		return err
	}
	if !validAssetID(q.Owner) {
		return fail(http.StatusBadRequest, "CONTACT_CARD_OWNER_REQUIRED", "A valid card owner is required")
	}
	ctx := r.Context()
	card := contactCardSnapshot{ID: q.Owner}
	var registered time.Time
	if err := a.DB.QueryRow(ctx, `SELECT username,display_name,created_at FROM auth.users WHERE id=$1 AND state='active' AND deletion_state='none'`, q.Owner).
		Scan(&card.Username, &card.DisplayName, &registered); err != nil {
		return err
	}
	var avatar AvatarProfile
	if err := a.rpc(ctx, "directory", "/internal/profile", map[string]string{"userId": q.Owner}, &avatar); err != nil {
		return err
	}
	if avatar.DisplayName != "" {
		card.DisplayName = avatar.DisplayName
	}
	card.AvatarURL, card.AvatarThumbnailURL = avatar.AvatarURL, avatar.AvatarThumbnailURL
	card.CreatedAt = registered.UTC().Format(time.RFC3339Nano)
	if q.Details {
		extras, err := a.readProfileExtras(ctx, q.Owner, q.Owner)
		if err != nil {
			return err
		}
		tx, err := a.DB.Begin(ctx)
		if err != nil {
			return err
		}
		defer tx.Rollback(ctx)
		details, err := a.readProfileContactDetails(ctx, tx, q.Owner)
		if err != nil {
			return err
		}
		card.Address, card.Emails, card.Phones = extras.Address, details.Emails, details.Phones
		if err = tx.Commit(ctx); err != nil {
			return err
		}
		bindings, err := a.ownContactBindings(ctx, q.Owner)
		if err != nil {
			return err
		}
		card.Emails = cardContactValues(bindings.Email, card.Emails)
		card.Phones = cardContactValues(bindings.Phone, card.Phones)
		code, expires, err := a.makeProfileCode(User{ID: q.Owner, RestoreEpoch: q.Epoch}, "contact", profileTemporaryCodeLifetime)
		if err != nil {
			return err
		}
		card.QRCode, card.QRExpires = code, expires.Unix()
	}
	w.Header().Set("Cache-Control", "no-store")
	respond(w, http.StatusOK, card)
	return nil
}

func cardContactValues(binding ContactBinding, values []string) []string {
	if binding.State == "bound" && binding.Value != "" && !slices.Contains(values, binding.Value) {
		return append([]string{binding.Value}, values...)
	}
	return values
}

func (a *App) contactCardAAD(owner, message, conversation, epoch string) string {
	return strings.Join([]string{"contact-card-v1", a.Config.DeploymentID, owner, message, conversation, epoch}, ":")
}

func (a *App) sealContactCard(ctx context.Context, sender User, id, conversation string, details bool) (string, error) {
	var card contactCardSnapshot
	err := a.rpc(ctx, "identity", contactCardSnapshotPath,
		map[string]any{"ownerId": sender.ID, "restoreEpoch": sender.RestoreEpoch, "details": details}, &card)
	if err != nil {
		return "", err
	}
	if card.ID != sender.ID {
		return "", fail(http.StatusForbidden, "CONTACT_CARD_OWNER_REQUIRED", "Card owner does not match the sender")
	}
	value, err := json.Marshal(card)
	if err != nil {
		return "", err
	}
	sealed, err := a.seal(string(value), a.contactCardAAD(sender.ID, id, conversation, sender.RestoreEpoch))
	if err != nil {
		return "", err
	}
	// The normal message lifecycle clears the sealed details together with the text.
	return contactCardPrefix + base64.RawURLEncoding.EncodeToString(sealed) + "\n" + card.displayText(), nil
}

func projectContactCard(m *Message) {
	suffix, ok := strings.CutPrefix(m.Text, contactCardPrefix)
	if !ok || m.Type != "text" {
		return
	}
	sealed, display, ok := strings.Cut(suffix, "\n")
	m.Text = ""
	if !ok || sealed == "" {
		return
	}
	m.ContactCard = true
	m.contactCardSealed = sealed
	m.Text = display
}

func (a *App) readContactCard(w http.ResponseWriter, r *http.Request) error {
	viewer, err := a.current(r)
	if err != nil {
		return err
	}
	m, err := a.loadMessage(r.Context(), r.PathValue("id"), viewer.ID)
	if err != nil {
		return err
	}
	unavailable := fail(http.StatusNotFound, "CONTACT_CARD_UNAVAILABLE", "The shared contact card is unavailable")
	if !m.ContactCard || m.Deleted || m.ContentUnavailable || m.sourcePending || m.Forwarded {
		return unavailable
	}
	if m.SenderID != viewer.ID {
		blocked, _, _, err := a.relationshipAdmission(r.Context(), viewer.ID, m.SenderID)
		if err != nil {
			return err
		}
		if blocked {
			return unavailable
		}
	}
	sealed, err := base64.RawURLEncoding.DecodeString(m.contactCardSealed)
	if err != nil {
		return unavailable
	}
	value, err := a.unseal(sealed, a.contactCardAAD(m.SenderID, m.ID, m.ConversationID, viewer.RestoreEpoch))
	var card contactCardSnapshot
	if err != nil || json.Unmarshal([]byte(value), &card) != nil || card.ID != m.SenderID {
		return unavailable
	}
	if card.QRExpires <= time.Now().Unix() {
		card.QRCode, card.QRExpires = "", 0
	}
	w.Header().Set("Cache-Control", "no-store")
	respond(w, http.StatusOK, card)
	return nil
}
