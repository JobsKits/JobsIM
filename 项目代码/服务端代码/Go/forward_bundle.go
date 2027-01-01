package jobsim

import (
	"context"
	"net/http"
	"sort"
	"strconv"
	"strings"
	"time"
)

const (
	maxForwardBundleSize        = 20
	forwardBundleDetailsPath    = "GET /api/messages/{id}/forward-bundle"
	forwardBundleAttachmentPath = "GET /api/messages/{id}/forward-bundle/{position}"
)

type forwardSourceInput struct {
	ID      string `json:"forwardOfId"`
	Version string `json:"forwardSourceVersion"`
	Proof   string `json:"forwardAdmission"`
}

type forwardBundleEntry struct {
	SenderID           string    `json:"senderId"`
	SenderName         string    `json:"senderName,omitempty"`
	AvatarURL          string    `json:"avatarURL,omitempty"`
	AvatarThumbnailURL string    `json:"avatarThumbnailURL,omitempty"`
	CreatedAt          time.Time `json:"createdAt"`
	Type               string    `json:"type"`
	Text               string    `json:"text,omitempty"`
	AttachmentURL      string    `json:"attachmentURL,omitempty"`
}

func validForwardInput(q sendPayload) bool {
	if q.Text != "" || q.AttachmentID != "" || q.ReplyToID != "" || q.MentionAll || len(q.MentionedUserIDs) > 0 {
		return false
	}
	if q.ForwardSources == nil {
		return q.ForwardOfID != "" && q.ForwardSourceVersion != ""
	}
	if q.ForwardOfID != "" || q.ForwardSourceVersion != "" || q.ForwardAdmission != "" ||
		len(q.ForwardSources) == 0 || len(q.ForwardSources) > maxForwardBundleSize {
		return false
	}
	seen := make(map[string]bool, len(q.ForwardSources))
	for _, source := range q.ForwardSources {
		id := strings.ToLower(source.ID)
		if !validObjectID(id) || seen[id] || source.Proof == "" {
			return false
		}
		if _, ok := canonicalCounter(source.Version, false); !ok {
			return false
		}
		seen[id] = true
	}
	return true
}

func (a *App) prepareForwardSources(ctx context.Context, user string, q sendPayload) ([]forwardReference, error) {
	input := q.ForwardSources
	if input == nil {
		input = []forwardSourceInput{{ID: q.ForwardOfID, Version: q.ForwardSourceVersion, Proof: q.ForwardAdmission}}
	}
	type preparedSource struct {
		ref      forwardReference
		at       time.Time
		sequence int64
	}
	prepared := make([]preparedSource, 0, len(input))
	needsMedia := false
	for _, item := range input {
		ref, message, err := a.prepareForward(ctx, user, item.ID, item.Version, item.Proof)
		if err != nil {
			return nil, err
		}
		if len(prepared) > 0 && ref.SourceConversationID != prepared[0].ref.SourceConversationID {
			return nil, fail(400, "INVALID_FORWARD", "A chat record must come from one conversation")
		}
		sequence, _ := strconv.ParseInt(message.CreationSequence, 10, 64)
		prepared = append(prepared, preparedSource{ref: *ref, at: message.CreatedAt, sequence: sequence})
		needsMedia = needsMedia || message.Type != "text"
	}
	if needsMedia {
		if err := a.requireFeature(ctx, "media"); err != nil {
			return nil, err
		}
	}
	sort.SliceStable(prepared, func(i, j int) bool {
		if prepared[i].at.Equal(prepared[j].at) {
			return prepared[i].sequence < prepared[j].sequence
		}
		return prepared[i].at.Before(prepared[j].at)
	})
	refs := make([]forwardReference, len(prepared))
	for i, source := range prepared {
		refs[i] = source.ref
		if q.ForwardSources != nil {
			refs[i].Position = i + 1
		}
	}
	return refs, nil
}

func (a *App) currentForwardBundle(r *http.Request) (Message, User, error) {
	user, err := a.current(r)
	if err != nil {
		return Message{}, User{}, err
	}
	message, err := a.loadMessage(r.Context(), r.PathValue("id"), user.ID)
	if err != nil {
		return message, user, err
	}
	if message.forwardUncertain {
		return message, user, fail(503, "FORWARD_QUALIFICATION_UNAVAILABLE", "Current chat record qualification cannot be proved")
	}
	if message.ForwardBundleCount == 0 || message.ForwardUnavailable || len(message.forwardBundle) != message.ForwardBundleCount {
		return message, user, fail(404, "FORWARD_BUNDLE_UNAVAILABLE", "The chat record is unavailable")
	}
	return message, user, nil
}

func (a *App) readForwardBundle(w http.ResponseWriter, r *http.Request) error {
	message, viewer, err := a.currentForwardBundle(r)
	if err != nil {
		return err
	}
	ids := make([]string, 0, len(message.forwardBundle))
	seen := make(map[string]bool, len(message.forwardBundle))
	for _, source := range message.forwardBundle {
		if !seen[source.SenderID] {
			ids = append(ids, source.SenderID)
			seen[source.SenderID] = true
		}
	}
	// The forward grants no membership in the original conversation.
	var sourceMembership map[string]any
	if err := a.rpc(r.Context(), "conversation", "/internal/member", map[string]any{
		"userId": viewer.ID, "conversationId": message.forwardBundle[0].ConversationID, "includeTitle": true,
	}, &sourceMembership); err != nil {
		sourceMembership = nil
	}
	sourceKind := stringValue(sourceMembership, "kind")
	peer := stringValue(sourceMembership, "peerId")
	if sourceKind == "direct" && peer != "" && !seen[peer] {
		ids = append(ids, peer)
	}
	var result struct {
		Items []User `json:"items"`
	}
	if err := a.rpc(r.Context(), "identity", "/internal/users", map[string]any{"ids": ids, "skipUnavailable": true}, &result); err != nil {
		return err
	}
	profiles := make(map[string]User, len(result.Items))
	for _, profile := range result.Items {
		profiles[profile.ID] = profile
	}
	if _, ok := profiles[viewer.ID]; !ok {
		profiles[viewer.ID] = viewer
	}
	items := make([]forwardBundleEntry, 0, len(message.forwardBundle))
	for i, source := range message.forwardBundle {
		profile := profiles[source.SenderID]
		item := forwardBundleEntry{
			SenderID: source.SenderID, SenderName: forwardBundleSenderName(profile), AvatarURL: profile.AvatarURL,
			AvatarThumbnailURL: profile.AvatarThumbnailURL, CreatedAt: source.CreatedAt, Type: source.Type, Text: source.Text,
		}
		if source.AttachmentID != "" || source.forwardLeafAttachment != "" {
			item.AttachmentURL = "/api/messages/" + message.ID + "/forward-bundle/" + strconv.Itoa(i+1)
		}
		items = append(items, item)
	}
	w.Header().Set("Cache-Control", "no-store")
	response := map[string]any{"id": message.ID, "conversationId": message.ConversationID, "contentVersion": message.ContentVersion, "items": items}
	sourceTitle := stringValue(sourceMembership, "title")
	if sourceKind == "direct" {
		sourceTitle = forwardBundleSenderName(profiles[peer])
	}
	if sourceTitle != "" && (sourceKind == "group" || sourceKind == "direct") {
		response["sourceConversationKind"] = sourceKind
		response["sourceConversationTitle"] = sourceTitle
	}
	respond(w, 200, response)
	return nil
}

func forwardBundleSenderName(profile User) string {
	if name := strings.TrimSpace(profile.DisplayName); name != "" {
		return name
	}
	return strings.TrimSpace(profile.Username)
}

func (a *App) forwardBundleAttachment(w http.ResponseWriter, r *http.Request) error {
	message, _, err := a.currentForwardBundle(r)
	if err != nil {
		return err
	}
	position, err := strconv.Atoi(r.PathValue("position"))
	if err != nil || position < 1 || position > len(message.forwardBundle) {
		return fail(404, "FORWARD_ATTACHMENT_UNAVAILABLE", "Chat record attachment unavailable")
	}
	source := message.forwardBundle[position-1]
	attachment, owner := source.AttachmentID, source.ID
	if source.Forwarded {
		attachment, owner = source.forwardLeafAttachment, source.forwardLeafMessage
	}
	if attachment == "" {
		return fail(404, "FORWARD_ATTACHMENT_UNAVAILABLE", "Chat record attachment unavailable")
	}
	return a.streamForwardAttachment(w, r, attachment, owner)
}
