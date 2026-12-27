// profile_contact_details.go
// JobsIM
// Created by Jobs on 2026年11月27日，星期五.
package jobsim

import (
	"context"
	"net/http"
	"net/mail"
	"strings"
	"unicode"
	"unicode/utf8"

	"github.com/jackc/pgx/v5"
)

const profileContactDetailLimit = 20

func init() {
	migrations["identity"] += `
CREATE TABLE IF NOT EXISTS auth.profile_contact_details(
	user_id uuid NOT NULL REFERENCES auth.users(id),
	kind text NOT NULL CHECK(kind IN('email','phone')),
	value_digest bytea NOT NULL,
	value_ciphertext bytea NOT NULL,
	created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
	PRIMARY KEY(user_id,kind,value_digest));
`
}

type profileContactDetails struct {
	Emails []string `json:"emails"`
	Phones []string `json:"phones"`
}

type profileContactDetailChange struct {
	PreviousValue string `json:"previousValue,omitempty"`
	Kind          string `json:"kind"`
	Value         string `json:"value"`
	Operation     string `json:"operation"`
}

func normalizeProfileContactDetail(kind, supplied string) (string, string, bool) {
	value := strings.TrimSpace(supplied)
	if !utf8.ValidString(value) || strings.ContainsFunc(value, func(c rune) bool {
		return unicode.IsControl(c) || unicode.In(c, unicode.Cf)
	}) {
		return "", "", false
	}
	switch kind {
	case "email":
		if len(value) > 254 || strings.Count(value, "@") != 1 {
			return "", "", false
		}
		address, err := mail.ParseAddress(value)
		if err != nil || address.Name != "" || address.Address != value {
			return "", "", false
		}
		return value, strings.ToLower(value), true
	case "phone":
		if len(value) > 40 {
			return "", "", false
		}
		digits := make([]byte, 0, 15)
		for _, c := range strings.TrimPrefix(value, "+") {
			switch {
			case c >= '0' && c <= '9':
				digits = append(digits, byte(c))
			case c == ' ' || c == '-' || c == '.' || c == '(' || c == ')':
				continue
			default:
				return "", "", false
			}
		}
		if len(digits) < 3 || len(digits) > 15 {
			return "", "", false
		}
		canonical := string(digits)
		if strings.HasPrefix(value, "+") {
			canonical = "+" + canonical
		}
		return value, canonical, true
	default:
		return "", "", false
	}
}

func (a *App) profileContactDetailsRoutes(h func(string, func(http.ResponseWriter, *http.Request) error)) {
	h("GET /api/me/profile-contact-details", a.ownProfileContactDetails)
	h("PUT /api/me/profile-contact-details", a.ownProfileContactDetails)
}

func (a *App) ownProfileContactDetails(w http.ResponseWriter, r *http.Request) error {
	user, token, err := a.profileOwnerSession(r)
	if err != nil {
		return err
	}
	var change profileContactDetailChange
	if r.Method == http.MethodPut {
		if err = decode(r, &change); err != nil {
			return err
		}
	}
	ctx := r.Context()
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	if _, err = lockProfileOwnerSession(ctx, tx, user, token); err != nil {
		return err
	}
	if r.Method == http.MethodPut {
		if err = a.applyProfileContactDetail(ctx, tx, user.ID, change); err != nil {
			return err
		}
	}
	result, err := a.readProfileContactDetails(ctx, tx, user.ID)
	if err != nil {
		return err
	}
	if err = tx.Commit(ctx); err != nil {
		return err
	}
	respond(w, http.StatusOK, result)
	return nil
}

func (a *App) profileContactDetailAAD(user, kind string, digest []byte) string {
	return "private-profile-contact-detail:" + a.Config.DeploymentID + ":" + user + ":" + kind + ":" + stringBase64(digest)
}

func (a *App) applyProfileContactDetail(ctx context.Context, tx pgx.Tx, user string, change profileContactDetailChange) error {
	if change.Operation == "replace" {
		_, oldValue, oldOK := normalizeProfileContactDetail(change.Kind, change.PreviousValue)
		_, newValue, newOK := normalizeProfileContactDetail(change.Kind, change.Value)
		// Re-saving the same canonical address must not revoke a verified binding.
		if oldOK && newOK && oldValue == newValue {
			return nil
		}
		if err := a.applyProfileContactDetail(ctx, tx, user, profileContactDetailChange{Operation: "remove", Kind: change.Kind, Value: change.PreviousValue}); err != nil {
			return err
		}
		change.Operation = "add"
	}
	value, canonical, valid := normalizeProfileContactDetail(change.Kind, change.Value)
	if !valid || (change.Operation != "add" && change.Operation != "remove") {
		return fail(http.StatusBadRequest, "INVALID_PROFILE_CONTACT_DETAIL", "Enter a valid email or phone number")
	}
	digest := keyedDigest(a.Config.Key, "private-profile-contact-value:"+user+":"+change.Kind, []byte(canonical))
	if change.Operation == "remove" {
		if err := a.removeVerifiedContact(ctx, tx, user, change.Kind, canonical); err != nil {
			return err
		}
		_, err := tx.Exec(ctx, `DELETE FROM auth.profile_contact_details WHERE user_id=$1 AND kind=$2 AND value_digest=$3`,
			user, change.Kind, digest)
		return err
	}
	var count int
	var present bool
	err := tx.QueryRow(ctx, `SELECT count(*),COALESCE(bool_or(value_digest=$3),false)
		FROM auth.profile_contact_details WHERE user_id=$1 AND kind=$2`,
		user, change.Kind, digest).Scan(&count, &present)
	if err != nil || present {
		return err
	}
	if count >= profileContactDetailLimit {
		return fail(http.StatusConflict, "PROFILE_CONTACT_DETAILS_LIMIT", "No room for another entry of this kind")
	}
	encrypted, err := a.seal(value, a.profileContactDetailAAD(user, change.Kind, digest))
	if err != nil {
		return err
	}
	_, err = tx.Exec(ctx, `INSERT INTO auth.profile_contact_details(user_id,kind,value_digest,value_ciphertext) VALUES($1,$2,$3,$4)`,
		user, change.Kind, digest, encrypted)
	return err
}

func (a *App) readProfileContactDetails(ctx context.Context, tx pgx.Tx, user string) (profileContactDetails, error) {
	result := profileContactDetails{Emails: []string{}, Phones: []string{}}
	rows, err := tx.Query(ctx, `SELECT kind,value_digest,value_ciphertext FROM auth.profile_contact_details
		WHERE user_id=$1 ORDER BY created_at,value_digest`, user)
	if err != nil {
		return result, err
	}
	defer rows.Close()
	for rows.Next() {
		var kind string
		var digest, encrypted []byte
		if err = rows.Scan(&kind, &digest, &encrypted); err != nil {
			return result, err
		}
		value, err := a.unseal(encrypted, a.profileContactDetailAAD(user, kind, digest))
		if err != nil {
			return result, err
		}
		if kind == "email" {
			result.Emails = append(result.Emails, value)
		} else {
			result.Phones = append(result.Phones, value)
		}
	}
	return result, rows.Err()
}

func clearAccountProfileContactDetails(ctx context.Context, tx pgx.Tx, user string) error {
	var exists bool
	// A backup taken before this migration can receive an account erasure replay.
	if err := tx.QueryRow(ctx, `SELECT to_regclass('auth.profile_contact_details') IS NOT NULL`).Scan(&exists); err != nil || !exists {
		return err
	}
	_, err := tx.Exec(ctx, `DELETE FROM auth.profile_contact_details WHERE user_id=$1`, user)
	return err
}
