// membership_policy.go
// JobsIM
// Created by Jobs on 2026年12月23日，星期三.

package jobsim

import (
	"bytes"
	"crypto/hmac"
	"encoding/base64"
	"encoding/json"
	"strconv"
	"strings"
	"time"
	"unicode"
	"unicode/utf8"
)

const (
	basePageLimit     = 100
	extendedPageLimit = 200
	membershipAction  = "membership.publish"
)

type membershipLevel struct {
	Name      string `json:"name"`
	Search    int    `json:"search"`
	Favorites int    `json:"favorites"`
}

type membershipAssignment struct {
	UserID    string     `json:"userId"`
	Level     int        `json:"level"`
	ExpiresAt *time.Time `json:"expiresAt"`
}

// An omitted or null level must never be treated as an explicit revocation.
func (a *membershipAssignment) UnmarshalJSON(raw []byte) error {
	var item struct {
		UserID    string     `json:"userId"`
		Level     *int       `json:"level"`
		ExpiresAt *time.Time `json:"expiresAt"`
	}
	decoder := json.NewDecoder(bytes.NewReader(raw))
	decoder.DisallowUnknownFields()
	if err := decoder.Decode(&item); err != nil {
		return err
	}
	if item.Level == nil {
		return invalidMembership()
	}
	*a = membershipAssignment{item.UserID, *item.Level, item.ExpiresAt}
	return nil
}

func membershipID(id string) bool {
	return syncValidationID(id) && strings.Count(id, "-") == 4
}

type membershipPolicy struct {
	MaxLevel    int                    `json:"maxLevel"`
	Levels      []membershipLevel      `json:"levels"`
	Assignments []membershipAssignment `json:"assignments"`
}

type membershipEnabled struct {
	Search    bool `json:"search"`
	Favorites bool `json:"favorites"`
}

type membershipDraft struct {
	membershipPolicy
	ExpectedVersion string `json:"expectedVersion"`
	PreviewID       string `json:"previewId,omitempty"`
	RequestID       string `json:"requestId,omitempty"`
	StepUpID        string `json:"stepUpId,omitempty"`
}

type membershipPreview struct {
	Effective     []membershipLevel `json:"effective"`
	AffectedUsers int               `json:"affectedUsers"`
	PreviewID     string            `json:"previewId"`
}

func defaultMembership() membershipPolicy {
	policy := membershipPolicy{MaxLevel: 3, Assignments: []membershipAssignment{}}
	for i := 0; i <= policy.MaxLevel; i++ {
		policy.Levels = append(policy.Levels, membershipLevel{Name: strconv.Itoa(i)})
	}
	return policy
}

func invalidMembership() error {
	return fail(400, "INVALID_MEMBERSHIP", "Check level names, inherited limits and assignments")
}

// Zero stores no local grant. The public page size remains available at every level.
func membershipLimit(value, inherited, previous int, enabled bool) (int, error) {
	if !enabled && value != previous {
		return 0, invalidMembership()
	}
	if value == 0 {
		return inherited, nil
	}
	if value <= basePageLimit || value > extendedPageLimit || value < inherited {
		return 0, invalidMembership()
	}
	return value, nil
}

func resolveLevels(policy, old membershipPolicy, enabled membershipEnabled) ([]membershipLevel, error) {
	if policy.MaxLevel < 1 || policy.MaxLevel > 100 || len(policy.Levels) != policy.MaxLevel+1 {
		return nil, invalidMembership()
	}
	effective := make([]membershipLevel, len(policy.Levels))
	prior := membershipLevel{Search: basePageLimit, Favorites: basePageLimit}
	for i, level := range policy.Levels {
		if level.Name == "" || level.Name != strings.TrimSpace(level.Name) || utf8.RuneCountInString(level.Name) > 40 || strings.IndexFunc(level.Name, unicode.IsControl) >= 0 {
			return nil, invalidMembership()
		}
		var previous membershipLevel
		if i < len(old.Levels) {
			previous = old.Levels[i]
		}
		search, err := membershipLimit(level.Search, prior.Search, previous.Search, enabled.Search)
		if err != nil {
			return nil, err
		}
		favorites, err := membershipLimit(level.Favorites, prior.Favorites, previous.Favorites, enabled.Favorites)
		if err != nil {
			return nil, err
		}
		prior = membershipLevel{level.Name, search, favorites}
		effective[i] = prior
		if !enabled.Search {
			effective[i].Search = 0
		}
		if !enabled.Favorites {
			effective[i].Favorites = 0
		}
	}
	return effective, nil
}

func sameExpiry(a, b *time.Time) bool {
	if a == nil || b == nil {
		return a == b
	}
	return a.Equal(*b)
}

// The complete assignment set is versioned with its policy. Explicit level 0 revokes a grant.
func previewMembership(policy, old membershipPolicy, enabled membershipEnabled, now time.Time) (membershipPreview, []string, error) {
	var out membershipPreview
	levels, err := resolveLevels(policy, old, enabled)
	if err != nil {
		return out, nil, err
	}
	previous, err := resolveLevels(old, old, enabled)
	if err != nil {
		return out, nil, err
	}
	out.Effective = levels
	remaining := map[string]membershipAssignment{}
	for _, assignment := range old.Assignments {
		remaining[assignment.UserID] = assignment
	}
	seen := map[string]bool{}
	var verify []string
	for _, item := range policy.Assignments {
		id := item.UserID
		if !membershipID(id) || seen[id] || item.Level < 0 || item.Level > policy.MaxLevel {
			return out, nil, invalidMembership()
		}
		seen[id] = true
		prior, exists := remaining[id]
		delete(remaining, id)
		changed := !exists || prior.Level != item.Level || !sameExpiry(item.ExpiresAt, prior.ExpiresAt)
		if changed {
			if item.Level > 0 {
				if item.ExpiresAt != nil && !item.ExpiresAt.After(now) {
					return out, nil, invalidMembership()
				}
				verify = append(verify, id)
			}
			out.AffectedUsers++
		} else if previous[prior.Level] != levels[item.Level] {
			out.AffectedUsers++
		}
	}
	if len(remaining) != 0 {
		return out, nil, fail(409, "MEMBERSHIP_MIGRATION_REQUIRED", "Every current assignment needs an explicit destination")
	}
	return out, verify, nil
}

// Bind the short-lived confirmation to this operator, deployment, device, epoch and exact preview.
func (a *App) membershipPreviewID(actor User, draft membershipDraft, enabled membershipEnabled, until string) string {
	draft.PreviewID, draft.StepUpID, draft.RequestID = "", "", ""
	raw, _ := json.Marshal([]any{a.Config.DeploymentID, actor.ID, actor.DeviceID, actor.RestoreEpoch, until, enabled, draft})
	return until + "." + base64.RawURLEncoding.EncodeToString(keyedDigest(a.Config.Key, "membership-preview-v1", raw))
}

func (a *App) validMembershipPreview(actor User, draft membershipDraft, enabled membershipEnabled, now time.Time) bool {
	until, _, ok := strings.Cut(draft.PreviewID, ".")
	expires, err := strconv.ParseInt(until, 10, 64)
	if !ok || err != nil || expires <= now.Unix() {
		return false
	}
	return hmac.Equal([]byte(draft.PreviewID), []byte(a.membershipPreviewID(actor, draft, enabled, until)))
}
