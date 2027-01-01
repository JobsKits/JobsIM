// rtc_calls.go
// JobsIM
// Created by Jobs on 2026年12月3日，星期四.

package jobsim

import (
	"context"
	"crypto/sha256"
	"errors"
	"net/http"
	"strings"
	"sync"
	"time"
)

const rtcCallsPath = "/api/calls"

const (
	rtcRingDuration      = 45 * time.Second
	rtcSetupDuration     = 30 * time.Second
	rtcHeartbeatDuration = 40 * time.Second
	rtcMaximumDuration   = 2 * time.Hour
	rtcResultRetention   = 5 * time.Minute
	rtcBookCapacity      = 1024
	rtcSDPLimit          = 64 * 1024
)

type rtcBook struct {
	mu    sync.Mutex
	calls map[string]rtcCall
}

type rtcCall struct {
	publishing   chan struct{}
	connectedAt  time.Time
	outcome      string
	ID           string
	Conversation string
	Caller       string
	Callee       string
	CallerDevice string
	CalleeDevice string
	Epoch        string
	CallerGrant  string
	CalleeGrant  string
	Mode         string
	State        string
	Offer        string
	Answer       string
	OfferDigest  [32]byte
	AnswerDigest [32]byte
	CreatedAt    time.Time
	Deadline     time.Time
	CallerSeen   time.Time
	CalleeSeen   time.Time
	RemoveAfter  time.Time
}

type rtcCallView struct {
	ID             string `json:"id"`
	ConversationID string `json:"conversationId"`
	CallerID       string `json:"callerId"`
	CalleeID       string `json:"calleeId"`
	Direction      string `json:"direction"`
	Mode           string `json:"mode"`
	State          string `json:"state"`
	Offer          string `json:"offer,omitempty"`
	Answer         string `json:"answer,omitempty"`
}

func isRTCPath(path string) bool {
	return path == rtcCallsPath || strings.HasPrefix(path, rtcCallsPath+"/")
}

func (call rtcCall) isActive() bool {
	return call.State == "ringing" || call.State == "accepted" || call.State == "connected"
}

func (call *rtcCall) end(state string, now time.Time) {
	call.outcome = call.messageOutcome(state, now)
	call.State = state
	call.Offer = ""
	call.Answer = ""
	call.RemoveAfter = now.Add(rtcResultRetention)
}

func (book *rtcBook) collect(now time.Time, epoch string) {
	for id, call := range book.calls {
		if epoch != "" && call.Epoch != epoch || !call.RemoveAfter.IsZero() && !now.Before(call.RemoveAfter) {
			delete(book.calls, id)
			continue
		}
		if call.isActive() && (!now.Before(call.Deadline) || call.State == "connected" &&
			(now.Sub(call.CallerSeen) >= rtcHeartbeatDuration || now.Sub(call.CalleeSeen) >= rtcHeartbeatDuration)) {
			call.end("expired", now)
			book.calls[id] = call
		}
	}
}

func (call rtcCall) side(user User) string {
	switch {
	case call.Epoch != user.RestoreEpoch:
		return ""
	case call.Caller == user.ID && call.CallerDevice == user.DeviceID:
		return "outgoing"
	case call.Callee == user.ID && (call.CalleeDevice == "" || call.CalleeDevice == user.DeviceID):
		return "incoming"
	default:
		return ""
	}
}

func (call rtcCall) view(user User) rtcCallView {
	direction := call.side(user)
	view := rtcCallView{
		ID: call.ID, ConversationID: call.Conversation, CallerID: call.Caller,
		CalleeID: call.Callee, Direction: direction, Mode: call.Mode, State: call.State,
	}
	// ICE addresses become visible only to the device that explicitly accepted the call.
	if direction == "incoming" && call.State == "accepted" {
		view.Offer = call.Offer
	}
	if direction == "outgoing" && call.State == "connected" {
		view.Answer = call.Answer
	}
	return view
}

func validRTCSDP(mode, value string) bool {
	if mode == "audio" {
		return validHostVoiceSDP(value)
	}
	if mode != "video" || len(value) > rtcSDPLimit || strings.IndexByte(value, 0) >= 0 {
		return false
	}
	return (strings.HasPrefix(value, "v=0\r\n") || strings.HasPrefix(value, "v=0\n")) &&
		strings.Contains(value, "\nm=video ") && strings.Contains(value, "\nm=audio ")
}

func (a *App) rtcRoutes(handle func(string, func(http.ResponseWriter, *http.Request) error)) {
	handle("POST "+rtcCallsPath, a.rtcInvite)
	handle("GET "+rtcCallsPath+"/ice", a.rtcICE)
	handle("GET "+rtcCallsPath+"/active", func(w http.ResponseWriter, r *http.Request) error {
		return a.rtcAccess(w, r, "active")
	})
	handle("GET "+rtcCallsPath+"/{id}", func(w http.ResponseWriter, r *http.Request) error {
		return a.rtcAccess(w, r, "")
	})
	for _, operation := range []string{"accept", "answer", "reject", "hangup", "heartbeat"} {
		handle("POST "+rtcCallsPath+"/{id}/"+operation, func(w http.ResponseWriter, r *http.Request) error {
			return a.rtcAccess(w, r, operation)
		})
	}
}

func (a *App) rtcMember(r *http.Request, user, conversation string) (peer, grant string, err error) {
	member, e := a.member(r.Context(), user, conversation)
	if e != nil {
		return "", "", e
	}
	peer, _ = member["peerId"].(string)
	grant, _ = member["sendAdmission"].(string)
	if member["kind"] != "direct" || member["state"] != "active" || peer == user || !validObjectID(peer) || grant == "" {
		return "", "", fail(403, "VIDEO_CALL_FORBIDDEN", "A current private conversation with an eligible contact is required")
	}
	return peer, grant, nil
}

func (a *App) rtcInvite(w http.ResponseWriter, r *http.Request) error {
	w.Header().Set("Cache-Control", "no-store")
	u, e := a.current(r)
	if e != nil {
		return e
	}
	var q struct {
		ID             string `json:"id"`
		ConversationID string `json:"conversationId"`
		Mode           string `json:"mode"`
		Offer          string `json:"offer"`
	}
	if e = decode(r, &q); e != nil {
		return e
	}
	if q.Mode == "" {
		q.Mode = "video"
	}
	if !isRTCMessageID(rtcMessagePrefix+q.ID) ||
		!validObjectID(q.ConversationID) || q.ConversationID != strings.ToLower(q.ConversationID) || !validRTCSDP(q.Mode, q.Offer) {
		return fail(400, "VIDEO_CALL_INVALID", "Invalid call identity or WebRTC media offer")
	}
	peer, callerGrant, e := a.rtcMember(r, u.ID, q.ConversationID)
	if e != nil {
		return e
	}
	other, calleeGrant, e := a.rtcMember(r, peer, q.ConversationID)
	if e != nil {
		return e
	}
	if other != u.ID || u.DeviceID == "" || u.RestoreEpoch == "" {
		return fail(403, "VIDEO_CALL_FORBIDDEN", "Current call permissions could not be verified")
	}
	offerDigest := sha256.Sum256([]byte(q.Offer))
	call, status, e := a.rtcCalls.invite(r.Context(), q.ID, q.ConversationID, u, peer, callerGrant, calleeGrant, q.Mode, q.Offer, offerDigest, a.publishRTCMessage)
	if e != nil {
		return e
	}
	a.notifyVoIP(r.Context(), call, status)
	respond(w, status, call.view(u))
	return nil
}

// Reserve both participants before publishing. Waiters share the committed invitation
// without exposing a ringing call or holding the whole book across a message RPC.
func (book *rtcBook) invite(ctx context.Context, id, conversation string, u User, peer, callerGrant, calleeGrant, mode, offer string, offerDigest [32]byte, publish func(context.Context, rtcCall) error) (rtcCall, int, error) {
	for {
		book.mu.Lock()
		now := time.Now()
		book.collect(now, u.RestoreEpoch)
		call, status, err := book.inviteLocked(id, conversation, u, peer, callerGrant, calleeGrant, mode, offer, offerDigest, now)
		if err != nil || status != http.StatusCreated && call.publishing == nil {
			book.mu.Unlock()
			return call, status, err
		}
		if call.publishing != nil {
			book.mu.Unlock()
			select {
			case <-ctx.Done():
				return rtcCall{}, 0, ctx.Err()
			case <-call.publishing:
				continue
			}
		}
		call.publishing = make(chan struct{})
		book.calls[id] = call
		book.mu.Unlock()
		err = publish(ctx, call)
		book.mu.Lock()
		defer book.mu.Unlock()
		close(call.publishing)
		if book.calls[id].publishing != call.publishing {
			return rtcCall{}, 0, fail(409, "VIDEO_CALL_STATE_CHANGED", "Call no longer current")
		}
		if err != nil {
			delete(book.calls, id)
			return rtcCall{}, 0, err
		}
		call.publishing = nil
		book.calls[id] = call
		return call, status, nil
	}
}

func (book *rtcBook) inviteLocked(id, conversation string, u User, peer, callerGrant, calleeGrant, mode, offer string, offerDigest [32]byte, now time.Time) (rtcCall, int, error) {
	if prior, exists := book.calls[id]; exists {
		if prior.side(u) != "outgoing" || prior.Conversation != conversation || prior.Mode != mode || prior.OfferDigest != offerDigest {
			return rtcCall{}, 0, fail(409, "VIDEO_CALL_ID_CONFLICT", "The call request does not match the original")
		}
		if prior.CallerGrant != callerGrant || prior.CalleeGrant != calleeGrant {
			return rtcCall{}, 0, fail(403, "VIDEO_CALL_FORBIDDEN", "Current call permission has changed")
		}
		return prior, 200, nil
	}
	for _, prior := range book.calls {
		if prior.isActive() && (prior.Caller == u.ID || prior.Callee == u.ID || prior.Caller == peer || prior.Callee == peer) {
			return rtcCall{}, 0, fail(409, "VIDEO_CALL_BUSY", "One participant already has an active call")
		}
		if prior.Caller == u.ID && now.Sub(prior.CreatedAt) < 2*time.Second {
			return rtcCall{}, 0, fail(429, "VIDEO_CALL_RATE_LIMIT", "Please wait before placing another call")
		}
	}
	if len(book.calls) >= rtcBookCapacity {
		return rtcCall{}, 0, fail(503, "VIDEO_CALL_CAPACITY", "Video call capacity reached")
	}
	call := rtcCall{
		ID: id, Conversation: conversation, Caller: u.ID, Callee: peer,
		CallerDevice: u.DeviceID, Epoch: u.RestoreEpoch, CallerGrant: callerGrant,
		CalleeGrant: calleeGrant, Mode: mode, State: "ringing", Offer: offer, OfferDigest: offerDigest,
		CreatedAt: now, Deadline: now.Add(rtcRingDuration),
	}
	if book.calls == nil {
		book.calls = make(map[string]rtcCall)
	}
	book.calls[call.ID] = call
	return call, 201, nil
}

func (a *App) rtcAccess(w http.ResponseWriter, r *http.Request, operation string) error {
	w.Header().Set("Cache-Control", "no-store")
	u, e := a.current(r)
	if e != nil {
		return e
	}
	book := &a.rtcCalls
	book.mu.Lock()
	book.collect(time.Now(), u.RestoreEpoch)
	call := book.calls[r.PathValue("id")]
	if operation == "active" {
		for _, existing := range book.calls {
			// Older clients treat every invitation as permission to start a video call.
			if existing.Mode == "audio" && r.URL.Query().Get("audio") != "1" {
				continue
			}
			if existing.side(u) != "" && existing.isActive() {
				call = existing
				break
			}
		}
	}
	book.mu.Unlock()
	if call.ID == "" || call.publishing != nil || call.side(u) == "" {
		if operation == "active" {
			respond(w, 200, map[string]*rtcCallView{"call": nil})
			return nil
		}
		return fail(404, "VIDEO_CALL_NOT_FOUND", "Call unavailable")
	}
	peer, grant, e := a.rtcMember(r, u.ID, call.Conversation)
	wantPeer, wantGrant := call.Caller, call.CalleeGrant
	if call.side(u) == "outgoing" {
		wantPeer, wantGrant = call.Callee, call.CallerGrant
	}
	if e == nil && (peer != wantPeer || grant != wantGrant) {
		e = fail(403, "VIDEO_CALL_FORBIDDEN", "Current call permission has changed")
	}
	if e != nil {
		var denied *apiError
		if errors.As(e, &denied) && denied.Status == 403 {
			book.revoke(call)
			if operation == "active" {
				respond(w, 200, map[string]*rtcCallView{"call": nil})
				return nil
			}
		}
		return e
	}
	answer := ""
	if operation == "answer" {
		var q struct {
			Answer string `json:"answer"`
		}
		if e := decode(r, &q); e != nil {
			return e
		}
		if !validRTCSDP(call.Mode, q.Answer) {
			return fail(400, "VIDEO_CALL_INVALID", "Invalid WebRTC media answer")
		}
		answer = q.Answer
	}
	call, e = book.access(u, call, operation, answer)
	if e != nil {
		return e
	}
	if operation == "active" {
		if call.isActive() {
			view := call.view(u)
			respond(w, 200, map[string]*rtcCallView{"call": &view})
		} else {
			respond(w, 200, map[string]*rtcCallView{"call": nil})
		}
		return nil
	}
	respond(w, 200, call.view(u))
	return nil
}

func (book *rtcBook) revoke(verified rtcCall) {
	book.mu.Lock()
	defer book.mu.Unlock()
	call := book.calls[verified.ID]
	if call.CreatedAt == verified.CreatedAt && call.isActive() {
		call.end("ended", time.Now())
		call.outcome = rtcInterrupted
		book.calls[call.ID] = call
	}
}

func (book *rtcBook) access(u User, verified rtcCall, operation, answer string) (rtcCall, error) {
	now := time.Now()
	book.mu.Lock()
	defer book.mu.Unlock()
	book.collect(now, u.RestoreEpoch)
	call := book.calls[verified.ID]
	direction := call.side(u)
	if direction == "" || call.CreatedAt != verified.CreatedAt {
		if operation == "active" {
			return rtcCall{}, nil
		}
		return rtcCall{}, fail(404, "VIDEO_CALL_NOT_FOUND", "Call unavailable")
	}
	if err := call.apply(operation, direction, u.DeviceID, answer, now); err != nil {
		return rtcCall{}, err
	}
	book.calls[call.ID] = call
	return call, nil
}

func (call *rtcCall) apply(operation, direction, device, answer string, now time.Time) error {
	switch operation {
	case "active", "":
		return nil
	case "accept":
		if direction != "incoming" {
			break
		}
		if call.State == "ringing" {
			call.CalleeDevice = device
			call.State = "accepted"
			call.Deadline = now.Add(rtcSetupDuration)
			return nil
		}
		if call.CalleeDevice == device && (call.State == "accepted" || call.State == "connected") {
			return nil
		}
	case "answer":
		if direction != "incoming" || call.CalleeDevice != device {
			break
		}
		digest := sha256.Sum256([]byte(answer))
		if call.State == "accepted" {
			call.Offer = ""
			call.Answer = answer
			call.AnswerDigest = digest
			call.connectedAt = now
			call.State = "connected"
			call.Deadline = now.Add(rtcMaximumDuration)
			call.CallerSeen, call.CalleeSeen = now, now
			return nil
		}
		if call.State == "connected" && call.AnswerDigest == digest {
			return nil
		}
	case "reject":
		if direction == "incoming" && call.State == "ringing" {
			call.CalleeDevice = device
			call.end("rejected", now)
			return nil
		}
		if direction == "incoming" && call.State == "rejected" {
			return nil
		}
	case "hangup":
		if direction == "outgoing" || call.CalleeDevice == device {
			if call.isActive() {
				call.end("ended", now)
			}
			return nil
		}
	case "heartbeat":
		if call.State == "connected" {
			if direction == "outgoing" {
				// The caller heartbeats after applying the remote answer.
				call.Answer = ""
				call.CallerSeen = now
			} else {
				call.CalleeSeen = now
			}
			return nil
		}
	}
	return fail(409, "VIDEO_CALL_STATE_CHANGED", "The call no longer permits this action")
}
