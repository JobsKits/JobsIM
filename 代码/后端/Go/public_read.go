package jobsim

import (
	"crypto/sha256"
	"net/http"
	"strings"
)

const publicReadSharingPath = "/api/conversations/{id}/read-sharing"
const publicReadReceiptsPath = "/api/conversations/{id}/read-receipts"

type publicReadParticipant struct {
	id         string
	membership readPointMembership
	admission  [sha256.Size]byte
}

func (a *App) publicReadRoutes(handle func(string, func(http.ResponseWriter, *http.Request) error)) {
	handle("GET "+publicReadSharingPath, a.publicReadSharing)
	handle("PUT "+publicReadSharingPath, a.publicReadSharing)
	handle("POST "+publicReadReceiptsPath, a.publicReadReceipts)
}

func publicReadParticipantFrom(id string, meta map[string]any) (publicReadParticipant, string, error) {
	peer := stringValue(meta, "peerId")
	admission := stringValue(meta, "sendAdmission")
	if stringValue(meta, "kind") != "direct" || stringValue(meta, "state") != "active" ||
		admission == "" || !validObjectID(peer) || peer == id {
		return publicReadParticipant{}, "", fail(403, "READ_SHARING_UNAVAILABLE", "Current direct friendship required")
	}
	membership, err := readPointMembershipFromMetadata(meta)
	if err != nil {
		return publicReadParticipant{}, "", err
	}
	return publicReadParticipant{id, membership, sha256.Sum256([]byte(admission))}, peer, nil
}

func (a *App) publicReadPair(r *http.Request) (User, publicReadParticipant, publicReadParticipant, error) {
	var own, other publicReadParticipant
	u, err := a.syncUser(r)
	if err != nil {
		return u, own, other, err
	}
	conversation := r.PathValue("id")
	if !validObjectID(conversation) || conversation != strings.ToLower(conversation) {
		return u, own, other, invalidReadPoint()
	}
	current, err := a.member(r.Context(), u.ID, conversation)
	if err != nil {
		return u, own, other, err
	}
	own, peer, err := publicReadParticipantFrom(u.ID, current)
	if err != nil {
		return u, own, other, err
	}
	otherMeta, err := a.member(r.Context(), peer, conversation)
	if err != nil {
		return u, own, other, err
	}
	other, counterpart, err := publicReadParticipantFrom(peer, otherMeta)
	if err != nil {
		return u, own, other, err
	}
	if counterpart != u.ID {
		return u, own, other, fail(403, "READ_SHARING_UNAVAILABLE", "Current direct friendship required")
	}
	return u, own, other, nil
}

func (a *App) publicReadSharing(w http.ResponseWriter, r *http.Request) error {
	u, own, peer, err := a.publicReadPair(r)
	if err != nil {
		return err
	}
	ctx := r.Context()
	conversation := r.PathValue("id")
	args := []any{a.Config.DeploymentID, own.id, conversation, peer.id, u.RestoreEpoch, own.admission[:], peer.admission[:]}
	var enabled bool
	if r.Method == http.MethodPut {
		var request struct {
			Enabled *bool `json:"enabled"`
		}
		if err = decode(r, &request); err != nil {
			return err
		}
		if request.Enabled == nil {
			return fail(400, "READ_SHARING_CONSENT_REQUIRED", "Explicit read sharing preference required")
		}
		enabled = *request.Enabled
		if enabled {
			_, err = a.DB.Exec(ctx, `INSERT INTO sync.public_read_sharing
				(scope_id,user_id,conversation_id,peer_id,revision_epoch,owner_admission,peer_admission)
				VALUES($1,$2,$3,$4,$5,$6,$7)
				ON CONFLICT(scope_id,user_id,conversation_id) DO UPDATE SET
				peer_id=EXCLUDED.peer_id,revision_epoch=EXCLUDED.revision_epoch,
				owner_admission=EXCLUDED.owner_admission,peer_admission=EXCLUDED.peer_admission`, args...)
		} else {
			_, err = a.DB.Exec(ctx, `DELETE FROM sync.public_read_sharing
				WHERE scope_id=$1 AND user_id=$2 AND conversation_id=$3`, args[:3]...)
		}
	} else {
		err = a.DB.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM sync.public_read_sharing
			WHERE scope_id=$1 AND user_id=$2 AND conversation_id=$3 AND peer_id=$4
			AND revision_epoch=$5 AND owner_admission=$6 AND peer_admission=$7)`, args...).Scan(&enabled)
	}
	if err != nil {
		return err
	}
	w.Header().Set("Cache-Control", "no-store")
	respond(w, http.StatusOK, map[string]bool{"enabled": enabled})
	return nil
}

func (a *App) publicReadReceipts(w http.ResponseWriter, r *http.Request) error {
	u, sender, reader, err := a.publicReadPair(r)
	if err != nil {
		return err
	}
	var body struct {
		MessageIDs []string `json:"messageIds"`
	}
	if err = decode(r, &body); err != nil {
		return err
	}
	conversation := r.PathValue("id")
	request, err := normalizeReadPointRequest(readPointRequest{
		UserID: reader.id, ConversationID: conversation, MessageIDs: body.MessageIDs,
		After: readPoint{"0", "0"}, Through: readPoint{"0", "0"},
	})
	if err != nil || len(request.MessageIDs) == 0 {
		return invalidReadPoint()
	}
	w.Header().Set("Cache-Control", "no-store")
	ctx := r.Context()
	args := []any{a.Config.DeploymentID, reader.id, conversation, sender.id, u.RestoreEpoch, reader.admission[:], sender.admission[:]}
	const consent = `scope_id=$1 AND user_id=$2 AND conversation_id=$3 AND peer_id=$4
		AND revision_epoch=$5 AND owner_admission=$6 AND peer_admission=$7`
	var enabled bool
	err = a.DB.QueryRow(ctx, "SELECT EXISTS(SELECT 1 FROM sync.public_read_sharing WHERE "+consent+")", args...).Scan(&enabled)
	if err != nil {
		return err
	}
	ids := []string{}
	if !enabled {
		respond(w, http.StatusOK, map[string][]string{"readMessageIds": ids})
		return nil
	}
	var points readPointBoundaryResponse
	if err = a.rpc(ctx, "message", "/internal/read-boundaries", request, &points); err != nil {
		return err
	}
	if err = selfReadBoundaryMatches(points, u, reader.membership); err != nil {
		return err
	}
	candidates := make([]string, 0, len(points.Points))
	epochs := make([]int64, 0, len(points.Points))
	sequences := make([]int64, 0, len(points.Points))
	for _, point := range points.Points {
		if point.Deleted || point.SenderID != sender.id {
			continue
		}
		epoch, sequence := int64(0), int64(0)
		if point.OrderKnown {
			epoch, sequence, err = parseReadPoint(readPoint{point.CreationEpoch, point.CreationSequence})
			if err != nil {
				return err
			}
		}
		candidates = append(candidates, point.MessageID)
		epochs = append(epochs, epoch)
		sequences = append(sequences, sequence)
	}
	// Consent and read facts are checked in the same statement so a revoked
	// preference cannot leak a stale private cursor or observation.
	rows, err := a.DB.Query(ctx, `SELECT q.id::text
		FROM unnest($9::uuid[],$10::bigint[],$11::bigint[]) AS q(id,epoch,sequence)
		WHERE EXISTS(SELECT 1 FROM sync.public_read_sharing WHERE `+consent+`)
		AND (EXISTS(SELECT 1 FROM sync.read_observations o
			WHERE o.scope_id=$1 AND o.source_context_id='personal' AND o.user_id=$2
			AND o.conversation_id=$3 AND o.revision_epoch=$5 AND o.membership_generation=$8
			AND o.eligible AND o.message_id=q.id)
		OR (q.epoch>0 AND EXISTS(SELECT 1 FROM sync.read_cursors c
			WHERE c.scope_id=$1 AND c.source_context_id='personal' AND c.user_id=$2
			AND c.conversation_id=$3 AND c.revision_epoch=$5 AND c.membership_generation=$8
			AND (c.read_sequence_epoch,c.read_seq)>=(q.epoch,q.sequence))))`,
		append(args, reader.membership.Generation, candidates, epochs, sequences)...)
	if err != nil {
		return err
	}
	defer rows.Close()
	for rows.Next() {
		var id string
		if err = rows.Scan(&id); err != nil {
			return err
		}
		ids = append(ids, id)
	}
	if err = rows.Err(); err != nil {
		return err
	}
	respond(w, http.StatusOK, map[string][]string{"readMessageIds": ids})
	return nil
}
