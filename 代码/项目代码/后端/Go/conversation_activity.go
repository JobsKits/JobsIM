package jobsim

import (
	"net/http"
	"sync"
	"time"
)

const conversationActivityTTL = 8 * time.Second

type conversationActivityKey struct {
	user, device string
}

type conversationActivityValue struct {
	kind, generation, admission string
	expiresAt                   time.Time
}

// Transient activity expires in memory. It is not a receipt or a history item.
type conversationActivity struct {
	mu        sync.Mutex
	rooms     map[string]map[conversationActivityKey]conversationActivityValue
	nextSweep time.Time
}

func (s *conversationActivity) sweep(now time.Time) {
	if now.Before(s.nextSweep) {
		return
	}
	for id, room := range s.rooms {
		for actor, entry := range room {
			if !entry.expiresAt.After(now) {
				delete(room, actor)
			}
		}
		if len(room) == 0 {
			delete(s.rooms, id)
		}
	}
	s.nextSweep = now.Add(conversationActivityTTL)
}

func (s *conversationActivity) write(conversation string, key conversationActivityKey, kind, generation, admission string, now time.Time) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.sweep(now)
	if kind == "" {
		delete(s.rooms[conversation], key)
		return
	}
	if s.rooms == nil {
		s.rooms = make(map[string]map[conversationActivityKey]conversationActivityValue)
	}
	room := s.rooms[conversation]
	if room == nil {
		room = make(map[conversationActivityKey]conversationActivityValue)
		s.rooms[conversation] = room
	}
	room[key] = conversationActivityValue{kind, generation, admission, now.Add(conversationActivityTTL)}
}

func (s *conversationActivity) peers(conversation, user string, now time.Time) map[conversationActivityKey]conversationActivityValue {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.sweep(now)
	peers := make(map[conversationActivityKey]conversationActivityValue)
	for key, entry := range s.rooms[conversation] {
		if key.user != user && entry.expiresAt.After(now) {
			peers[key] = entry
		}
	}
	return peers
}

func (a *App) writeConversationActivity(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	conversation := r.PathValue("id")
	if !validObjectID(conversation) {
		return fail(400, "INVALID_CONVERSATION_ID", "A conversation ID is required")
	}
	var q struct {
		Kind string `json:"kind"`
	}
	if err = decode(r, &q); err != nil {
		return err
	}
	if q.Kind != "" && q.Kind != "typing" && q.Kind != "uploading" {
		return fail(400, "INVALID_ACTIVITY", "Unrecognized conversation activity")
	}
	meta, err := a.member(r.Context(), u.ID, conversation)
	if err != nil {
		return err
	}
	admission, _ := meta["sendAdmission"].(string)
	if q.Kind != "" && admission == "" {
		return fail(403, "ACTIVITY_FORBIDDEN", "Only a participant allowed to send can publish activity")
	}
	if meta["kind"] != "self" {
		generation, _ := meta["membershipGeneration"].(string)
		a.chatActivity.write(conversation, conversationActivityKey{u.ID, u.DeviceID}, q.Kind, generation, admission, time.Now())
	}
	respond(w, 200, map[string]string{"kind": q.Kind})
	return nil
}

func (a *App) readConversationActivity(w http.ResponseWriter, r *http.Request) error {
	u, err := a.current(r)
	if err != nil {
		return err
	}
	conversation := r.PathValue("id")
	if !validObjectID(conversation) {
		return fail(400, "INVALID_CONVERSATION_ID", "A conversation ID is required")
	}
	ctx := r.Context()
	meta, err := a.member(ctx, u.ID, conversation)
	if err != nil {
		return err
	}
	kind, _ := meta["kind"].(string)
	response := map[string]string{"kind": ""}
	if kind == "self" || (kind == "direct" && meta["sendAdmission"] == "") {
		respond(w, 200, response)
		return nil
	}
	peers := a.chatActivity.peers(conversation, u.ID, time.Now())
	if len(peers) != 0 {
		var directAdmission string
		if kind == "direct" {
			peer, _ := meta["peerId"].(string)
			peerMeta, err := a.member(ctx, peer, conversation)
			if err != nil {
				return err
			}
			directAdmission, _ = peerMeta["sendAdmission"].(string)
		}
		ids := make([]string, 0, len(peers))
		for key := range peers {
			ids = append(ids, key.user)
		}
		rows, err := a.DB.Query(ctx, `SELECT user_id::text,membership_generation::text
			FROM conversation.members WHERE conversation_id=$1 AND state='active'
			AND export_pending_operation_id IS NULL AND user_id::text=ANY($2)`, conversation, ids)
		if err != nil {
			return err
		}
		defer rows.Close()
		current := make(map[string]string, len(ids))
		for rows.Next() {
			var user, generation string
			if err = rows.Scan(&user, &generation); err != nil {
				return err
			}
			current[user] = generation
		}
		if err = rows.Err(); err != nil {
			return err
		}
		for key, entry := range peers {
			if entry.generation == "" || current[key.user] != entry.generation ||
				(kind == "direct" && !sameAdmission(directAdmission, entry.admission)) {
				continue
			}
			response["kind"] = entry.kind
			if entry.kind == "uploading" {
				break
			}
		}
	}
	respond(w, 200, response)
	return nil
}
