package jobsim

import (
	"context"
	"strings"

	"github.com/jackc/pgx/v5"
)

// The caller locks the owner session. Remove the verified entry and any pending
// proof in the same transaction as the private profile edit.
func (a *App) removeVerifiedContact(ctx context.Context, tx pgx.Tx, user, kind, value string) error {
	if err := a.projectLegacyContactClaims(ctx, tx); err != nil {
		return err
	}
	digest := a.contactBindingDigest(kind, value)
	if _, err := tx.Exec(ctx, `DELETE FROM auth.contact_binding_challenges WHERE user_id=$1 AND kind=$2 AND value_digest=$3`, user, kind, digest); err != nil {
		return err
	}
	rows, err := tx.Query(ctx, `SELECT binding_id::text,value_ciphertext,verified_at,true AS primary_binding FROM auth.contact_bindings WHERE user_id=$1 AND kind=$2
 UNION ALL SELECT binding_id::text,value_ciphertext,verified_at,false FROM auth.contact_binding_items WHERE user_id=$1 AND kind=$2
 ORDER BY primary_binding DESC,verified_at,binding_id`, user, kind)
	if err != nil {
		return err
	}
	defer rows.Close()
	var items []verifiedContactBinding
	for rows.Next() {
		var item verifiedContactBinding
		var ciphertext []byte
		if err = rows.Scan(&item.ID, &ciphertext, &item.VerifiedAt, &item.IsPrimary); err != nil {
			return err
		}
		aad := a.contactBindingAAD("profile-contact-item", user, kind, item.ID)
		if item.IsPrimary {
			aad = "profile-contact:" + a.Config.DeploymentID + ":" + user + ":" + kind
		}
		item.Value, err = a.unseal(ciphertext, aad)
		if err != nil {
			return err
		}
		items = append(items, item)
	}
	if err = rows.Err(); err != nil {
		return err
	}
	primaryRemoved := false
	var next *verifiedContactBinding
	for i, item := range items {
		if !strings.EqualFold(value, item.Value) {
			if !item.IsPrimary && next == nil {
				next = &items[i]
			}
			continue
		}
		primaryRemoved = primaryRemoved || item.IsPrimary
		stmt := `DELETE FROM auth.contact_binding_items WHERE binding_id=$1 AND user_id=$2`
		if item.IsPrimary {
			stmt = `DELETE FROM auth.contact_bindings WHERE binding_id=$1 AND user_id=$2`
		}
		if _, err = tx.Exec(ctx, stmt, item.ID, user); err != nil {
			return err
		}
		if _, err = tx.Exec(ctx, `DELETE FROM auth.contact_proofs WHERE user_id=$1 AND binding_id=$2`, user, item.ID); err != nil {
			return err
		}
	}
	if _, err = tx.Exec(ctx, `DELETE FROM auth.contact_binding_claims WHERE user_id=$1 AND kind=$2 AND value_digest=$3`, user, kind, digest); err != nil {
		return err
	}
	if !primaryRemoved || next == nil {
		return nil
	}
	encrypted, err := a.seal(next.Value, "profile-contact:"+a.Config.DeploymentID+":"+user+":"+kind)
	if err != nil {
		return err
	}
	if _, err = tx.Exec(ctx, `INSERT INTO auth.contact_bindings(user_id,kind,value_ciphertext,binding_id,verified_at,claim_projected)
 VALUES($1,$2,$3,$4,$5,true)`, user, kind, encrypted, next.ID, next.VerifiedAt); err != nil {
		return err
	}
	_, err = tx.Exec(ctx, `DELETE FROM auth.contact_binding_items WHERE binding_id=$1 AND user_id=$2`, next.ID, user)
	return err
}
