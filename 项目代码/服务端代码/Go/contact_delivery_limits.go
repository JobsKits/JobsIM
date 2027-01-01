package jobsim

import (
	"context"
	"net/http"
	"strconv"

	"github.com/jackc/pgx/v5"
)

func contactCapability(kind string) string {
	if kind == "phone" {
		return "sms_otp"
	}
	return "email_otp"
}

// Hold the account and destination reservations together. The deadline uses
// the database clock across workers, including requests spanning a minute boundary.
func (a *App) reserveContactSend(w http.ResponseWriter, r *http.Request, kind, owner, value string) error {
	ctx := r.Context()
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	if _, err = tx.Exec(ctx, `DELETE FROM auth.contact_send_deadlines WHERE bucket IN
 (SELECT bucket FROM auth.contact_send_deadlines WHERE retry_at<=clock_timestamp() LIMIT 64 FOR UPDATE SKIP LOCKED)`); err != nil {
		return err
	}
	for _, bucket := range [][]byte{keyedDigest(a.Config.Key, "send-owner:"+kind, []byte(owner)), a.contactBindingDigest(kind, value)} {
		var ok bool
		err = tx.QueryRow(ctx, `INSERT INTO auth.contact_send_deadlines(bucket,retry_at) VALUES($1,clock_timestamp()+interval '60 seconds')
  ON CONFLICT(bucket) DO UPDATE SET retry_at=clock_timestamp()+interval '60 seconds'
  WHERE auth.contact_send_deadlines.retry_at<=clock_timestamp() RETURNING true`, bucket).Scan(&ok)
		if err == pgx.ErrNoRows {
			var seconds int
			if err = tx.QueryRow(ctx, `SELECT greatest(1,ceil(extract(epoch from retry_at-clock_timestamp()))::int)
     FROM auth.contact_send_deadlines WHERE bucket=$1`, bucket).Scan(&seconds); err != nil {
				return err
			}
			w.Header().Set("Retry-After", strconv.Itoa(seconds))
			return fail(429, "RATE_LIMITED", "Wait before requesting another code")
		}
		if err != nil {
			return err
		}
	}
	return tx.Commit(ctx)
}

// A placeholder SMS acknowledgement can only save an unverified private
// contact. It cannot install a binding, issue a proof or recover a password.
func (a *App) acknowledgeSMS(ctx context.Context, user User, token, id string) error {
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	family, err := lockProfileOwnerSession(ctx, tx, user, token)
	if err != nil {
		return err
	}
	var ciphertext []byte
	err = tx.QueryRow(ctx, `DELETE FROM auth.contact_binding_challenges WHERE id=$1 AND user_id=$2 AND family_id=$3
  AND restore_epoch=$4 AND kind='phone' AND simulated AND expires_at>clock_timestamp()
  RETURNING value_ciphertext`, id, user.ID, family, user.RestoreEpoch).Scan(&ciphertext)
	if err != nil {
		return invalidContactBindingCode()
	}
	value, err := a.unseal(ciphertext, a.contactBindingAAD("profile-contact-challenge", user.ID, "phone", id))
	if err != nil {
		return err
	}
	err = a.applyProfileContactDetail(ctx, tx, user.ID, profileContactDetailChange{Kind: "phone", Value: value, Operation: "add"})
	if err != nil {
		return err
	}
	return tx.Commit(ctx)
}

type bindingSwitches struct {
	Email bool `json:"email"`
	SMS   bool `json:"sms"`
}

func (s bindingSwitches) enabled(kind string) bool {
	return kind == "phone" && s.SMS || kind == "email" && s.Email
}

func (a *App) bindingSwitches(ctx context.Context) (bindingSwitches, error) {
	var switches bindingSwitches
	err := a.rpc(ctx, "control", "/internal/binding-switches", map[string]string{}, &switches)
	return switches, err
}
