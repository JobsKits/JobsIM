package jobsim

import (
	"context"
	"errors"
	"net/http"
	"time"

	"github.com/jackc/pgx/v5"
)

func init() {
	migrations["conversation"] += `
CREATE TABLE IF NOT EXISTS conversation.group_invitation_preferences(
 user_id uuid PRIMARY KEY, requires_confirmation boolean NOT NULL);
CREATE TABLE IF NOT EXISTS conversation.targeted_group_invites(
 id uuid PRIMARY KEY, conversation_id uuid NOT NULL REFERENCES conversation.conversations(id),
 inviter_id uuid NOT NULL, recipient_id uuid NOT NULL, restore_epoch bigint NOT NULL,
 inviter_membership bigint NOT NULL, inviter_role bigint NOT NULL, inviter_security bigint NOT NULL,
 relationship_generation text NOT NULL, expires_at timestamptz NOT NULL, accepted_generation bigint,
 UNIQUE(conversation_id,recipient_id));
CREATE INDEX IF NOT EXISTS targeted_group_invite_inbox ON conversation.targeted_group_invites(recipient_id,expires_at);`
}

func (a *App) targetedGroupInviteRoutes(handle func(string, func(http.ResponseWriter, *http.Request) error)) {
	handle("GET /api/conversations/invitation-confirmation", a.groupInvitationPreference)
	handle("PUT /api/conversations/invitation-confirmation", a.groupInvitationPreference)
	handle("GET /api/conversations/member-invitations", a.targetedGroupInviteInbox)
	handle("GET /api/conversations/{id}/member-invitations", a.targetedGroupInviteNotices)
	handle("POST /api/conversations/member-invitations/accept", a.acceptTargetedGroupInvite)
}

func (a *App) groupInvitationPreference(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	enabled := false
	if r.Method == http.MethodPut {
		var input struct {
			Enabled *bool `json:"enabled"`
		}
		if err = decode(r, &input); err != nil {
			return err
		}
		if input.Enabled == nil {
			return fail(400, "INVITATION_PREFERENCE_REQUIRED", "Choose whether group invitations require confirmation")
		}
		enabled = *input.Enabled
		_, err = a.DB.Exec(r.Context(), `INSERT INTO conversation.group_invitation_preferences(user_id,requires_confirmation)
          VALUES($1,$2) ON CONFLICT(user_id) DO UPDATE SET requires_confirmation=EXCLUDED.requires_confirmation`, u.ID, enabled)
	} else {
		err = a.DB.QueryRow(r.Context(), `SELECT COALESCE((SELECT requires_confirmation FROM conversation.group_invitation_preferences WHERE user_id=$1),false)`, u.ID).Scan(&enabled)
	}
	if err != nil {
		return err
	}
	w.Header().Set("Cache-Control", "no-store")
	respond(w, 200, map[string]bool{"enabled": enabled})
	return nil
}

func (a *App) inviteGroupMemberIfRequired(ctx context.Context, tx pgx.Tx, actor User, conversation, target string) (bool, error) {
	var requiresConfirmation, currentMember bool
	err := tx.QueryRow(ctx, `SELECT COALESCE((SELECT requires_confirmation FROM conversation.group_invitation_preferences WHERE user_id=$1),false),
          EXISTS(SELECT 1 FROM conversation.members WHERE conversation_id=$2 AND user_id=$1 AND state='active')`, target, conversation).Scan(&requiresConfirmation, &currentMember)
	if err != nil || !requiresConfirmation || currentMember {
		return false, err
	}
	blocked, friends, permission, err := a.relationshipAdmission(ctx, actor.ID, target)
	if err != nil {
		return false, err
	}
	if blocked || !friends || permission == "" {
		return false, fail(403, "FRIENDSHIP_REQUIRED", "Current accepted contact required")
	}
	issuer, err := a.groupInvitationIssuer(ctx, actor.ID)
	if err != nil {
		return false, err
	}
	if !issuer.Active || issuer.Epoch != actor.RestoreEpoch {
		return false, fail(409, "GROUP_INVITE_ISSUER_CHANGED", "Current original inviter required")
	}
	_, err = tx.Exec(ctx, `INSERT INTO conversation.targeted_group_invites
          (id,conversation_id,inviter_id,recipient_id,restore_epoch,inviter_membership,inviter_role,inviter_security,relationship_generation,expires_at)
          SELECT $1,$2,$3,$4,$5,membership_generation,role_generation,$6,$7,now()+interval '24 hours'
          FROM conversation.members WHERE conversation_id=$2 AND user_id=$3 AND state='active' AND export_pending_operation_id IS NULL
          ON CONFLICT(conversation_id,recipient_id) DO UPDATE SET id=EXCLUDED.id,inviter_id=EXCLUDED.inviter_id,
          restore_epoch=EXCLUDED.restore_epoch,inviter_membership=EXCLUDED.inviter_membership,inviter_role=EXCLUDED.inviter_role,
          inviter_security=EXCLUDED.inviter_security,relationship_generation=EXCLUDED.relationship_generation,expires_at=EXCLUDED.expires_at,
          accepted_generation=NULL
          WHERE targeted_group_invites.expires_at<=now() OR targeted_group_invites.accepted_generation IS NOT NULL OR
            (targeted_group_invites.inviter_id,targeted_group_invites.restore_epoch,targeted_group_invites.inviter_membership,
             targeted_group_invites.inviter_role,targeted_group_invites.inviter_security,targeted_group_invites.relationship_generation)
            IS DISTINCT FROM (EXCLUDED.inviter_id,EXCLUDED.restore_epoch,EXCLUDED.inviter_membership,
             EXCLUDED.inviter_role,EXCLUDED.inviter_security,EXCLUDED.relationship_generation)`,
		newID(), conversation, actor.ID, target, actor.RestoreEpoch, issuer.Security, permission)
	return err == nil, err
}

func (a *App) targetedGroupInviteNotices(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	id := r.PathValue("id")
	if !validObjectID(id) {
		return groupTargetInviteUnavailable()
	}
	meta, err := a.member(r.Context(), u.ID, id)
	if err != nil || meta["kind"] != "group" || meta["state"] != "active" {
		return groupTargetInviteUnavailable()
	}
	return a.listTargetedGroupInvites(w, r, u, id)
}

func (a *App) targetedGroupInviteInbox(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	return a.listTargetedGroupInvites(w, r, u, "")
}

func (a *App) listTargetedGroupInvites(w http.ResponseWriter, r *http.Request, u User, group string) error {
	ctx := r.Context()
	rows, err := a.DB.Query(ctx, `SELECT i.id::text,i.conversation_id::text,
          CASE WHEN c.title='' THEN '群聊（'||(SELECT count(*) FROM conversation.members active WHERE active.conversation_id=c.id AND active.state='active')||'）' ELSE c.title END,
          i.inviter_id::text,i.recipient_id::text,i.inviter_security::text,i.relationship_generation,i.expires_at
          FROM conversation.targeted_group_invites i JOIN conversation.conversations c ON c.id=i.conversation_id
          JOIN conversation.members m ON m.conversation_id=i.conversation_id AND m.user_id=i.inviter_id
          LEFT JOIN conversation.group_settings policy ON policy.conversation_id=i.conversation_id
          WHERE c.state='active' AND i.restore_epoch=$2 AND i.expires_at>now() AND i.accepted_generation IS NULL
          AND (($3::text='' AND i.recipient_id=$1) OR ($3<>'' AND i.conversation_id::text=$3))
          AND m.state='active' AND m.export_pending_operation_id IS NULL AND m.membership_generation=i.inviter_membership AND m.role_generation=i.inviter_role
          AND (m.role='owner' OR policy.invite_permission='members' OR (m.role='admin' AND policy.invite_permission='admins'))
          AND NOT EXISTS(SELECT 1 FROM conversation.members present WHERE present.conversation_id=i.conversation_id AND present.user_id=i.recipient_id AND present.state='active')
          ORDER BY i.expires_at DESC LIMIT 100`, u.ID, u.RestoreEpoch, group)
	if err != nil {
		return err
	}
	defer rows.Close()
	items := make([]map[string]any, 0)
	for rows.Next() {
		var id, conversation, title, inviter, recipient, security, originalPermission string
		var expiry time.Time
		if err = rows.Scan(&id, &conversation, &title, &inviter, &recipient, &security, &originalPermission, &expiry); err != nil {
			return err
		}
		blocked, friends, permission, err := a.relationshipAdmission(ctx, inviter, recipient)
		if err != nil {
			return err
		}
		if blocked || !friends || permission != originalPermission {
			continue
		}
		issuer, err := a.groupInvitationIssuer(ctx, inviter)
		if err != nil {
			return err
		}
		if !issuer.Active || issuer.Epoch != u.RestoreEpoch || issuer.Security != security {
			continue
		}
		item := map[string]any{"conversationId": conversation, "title": title, "expiresAt": expiry}
		if group == "" {
			item["id"] = id
			item["inviterId"] = inviter
			item["link"] = "jobsim://group-invitation/" + id
		} else {
			item["recipientId"] = recipient
		}
		items = append(items, item)
	}
	if err = rows.Err(); err != nil {
		return err
	}
	w.Header().Set("Cache-Control", "no-store")
	respond(w, 200, map[string]any{"items": items})
	return nil
}

func groupTargetInviteUnavailable() error {
	return fail(404, "GROUP_INVITATION_UNAVAILABLE", "Invitation is unavailable or has expired")
}

func (a *App) acceptTargetedGroupInvite(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	if err = a.requireFeature(r.Context(), "groups"); err != nil {
		return err
	}
	var request struct {
		InviteID string `json:"inviteId"`
	}
	if err = decode(r, &request); err != nil {
		return err
	}
	id := request.InviteID
	if !validObjectID(id) {
		return groupTargetInviteUnavailable()
	}
	ctx := r.Context()
	var group string
	err = a.DB.QueryRow(ctx, `SELECT conversation_id::text FROM conversation.targeted_group_invites WHERE id=$1 AND recipient_id=$2 AND restore_epoch=$3`, id, u.ID, u.RestoreEpoch).Scan(&group)
	if errors.Is(err, pgx.ErrNoRows) {
		return groupTargetInviteUnavailable()
	}
	if err != nil {
		return err
	}
	tx, err := a.DB.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)
	r.SetPathValue("id", group)
	if _, state, err := lockGroupManagerVersion(r, tx); err != nil || state != "active" {
		return groupTargetInviteUnavailable()
	}
	var inviter, role, membership, security, permission string
	var accepted *int64
	err = tx.QueryRow(ctx, `SELECT inviter_id::text,inviter_role::text,inviter_membership::text,inviter_security::text,relationship_generation,accepted_generation
          FROM conversation.targeted_group_invites WHERE conversation_id=$1 AND id=$2 AND recipient_id=$3 AND restore_epoch=$4
          AND (expires_at>now() OR accepted_generation IS NOT NULL) FOR UPDATE`, group, id, u.ID, u.RestoreEpoch).Scan(&inviter, &role, &membership, &security, &permission, &accepted)
	if errors.Is(err, pgx.ErrNoRows) {
		return groupTargetInviteUnavailable()
	}
	if err != nil {
		return err
	}
	var generation int64
	err = tx.QueryRow(ctx, `SELECT membership_generation FROM conversation.members WHERE conversation_id=$1 AND user_id=$2 AND state='active' AND export_pending_operation_id IS NULL`, group, u.ID).Scan(&generation)
	if err != nil && !errors.Is(err, pgx.ErrNoRows) {
		return err
	}
	if accepted != nil {
		if generation != *accepted {
			return groupTargetInviteUnavailable()
		}
	} else {
		var currentRole string
		err = tx.QueryRow(ctx, `SELECT role FROM conversation.members WHERE conversation_id=$1 AND user_id=$2
              AND state='active' AND role_generation=$3 AND membership_generation=$4 AND export_pending_operation_id IS NULL`, group, inviter, role, membership).Scan(&currentRole)
		if errors.Is(err, pgx.ErrNoRows) {
			return groupTargetInviteUnavailable()
		}
		if err != nil {
			return err
		}
		policy, err := readGroupPolicy(ctx, tx, group)
		if err != nil {
			return err
		}
		if !groupAllowsRole(policy.InvitePermission, currentRole) {
			return groupTargetInviteUnavailable()
		}
		issuer, err := a.groupInvitationIssuer(ctx, inviter)
		if err != nil {
			return err
		}
		blocked, friends, consent, err := a.relationshipAdmission(ctx, inviter, u.ID)
		if err != nil {
			return err
		}
		if !issuer.Active || issuer.Security != security || issuer.Epoch != u.RestoreEpoch || blocked || !friends || consent != permission {
			return groupTargetInviteUnavailable()
		}
		if generation == 0 {
			generation, err = a.joinGroupTx(r, tx, u.ID)
			if err != nil {
				return err
			}
		}
		if _, err = tx.Exec(ctx, `UPDATE conversation.targeted_group_invites SET accepted_generation=$2 WHERE id=$1`, id, generation); err != nil {
			return err
		}
	}
	if err = tx.Commit(ctx); err != nil {
		return err
	}
	conversation, err := a.conversationByID(r, group, u.ID)
	if err != nil {
		return err
	}
	respond(w, 200, map[string]any{"status": "joined", "conversation": conversation})
	return nil
}
