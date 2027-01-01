// Created by Jobs on 2026年12月17日，星期四.
package jobsim

import (
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"time"
)

// The gateway owns the clock. The host authorizes the same scope on every
// request, with its own duration and business rules. No SDP goes to disk.
type hostVoiceView struct {
	ID          string         `json:"id,omitempty"`
	State       string         `json:"state"`
	Direction   string         `json:"direction,omitempty"`
	Offer       string         `json:"offer,omitempty"`
	Answer      string         `json:"answer,omitempty"`
	RemainingMS int64          `json:"remaining_ms"`
	ICE         []rtcICEServer `json:"iceServers,omitempty"`
}

func validHostVoiceSDP(sdp string) bool {
	if len(sdp) > rtcSDPLimit || strings.ContainsRune(sdp, 0) {
		return false
	}
	normalized := strings.ReplaceAll(sdp, "\r\n", "\n")
	if !strings.HasPrefix(normalized, "v=0\n") || strings.ContainsRune(normalized, '\r') {
		return false
	}
	audio := false
	for line := range strings.SplitSeq(normalized, "\n") {
		line = strings.TrimSpace(line)
		if strings.HasPrefix(line, "m=") {
			if audio || !strings.HasPrefix(line, "m=audio ") {
				return false
			}
			audio = true
		}
	}
	return audio
}

func (a *App) hostVoice(w http.ResponseWriter, q hostChatRequest, session authResult, peer string, meta, peerMeta map[string]any) error {
	if !validObjectID(q.ClientID) || len(q.VoiceScope) > 128 || strings.TrimSpace(q.VoiceScope) == "" ||
		q.VoiceSeconds <= 0 || q.VoiceSeconds > 86400 || (q.CallID != "" && !validObjectID(q.CallID)) ||
		(q.Action == "voice_offer" || q.Action == "voice_answer") && !validHostVoiceSDP(q.SDP) {
		return fail(400, "HOST_VOICE_INVALID", "Invalid voice grant or signal")
	}
	grant, peerGrant := stringValue(meta, "sendAdmission"), stringValue(peerMeta, "sendAdmission")
	if grant == "" || peerGrant == "" || peerMeta["state"] != "active" || session.RestoreEpoch == "" {
		return fail(403, "HOST_VOICE_FORBIDDEN", "Two active contacts required")
	}
	u := User{ID: session.User.ID, DeviceID: q.ClientID, RestoreEpoch: session.RestoreEpoch}
	digest := sha256.Sum256([]byte(strings.ToLower(q.ConversationID) + "\x00" + q.VoiceScope))
	scope := hex.EncodeToString(digest[:])
	book := &a.Config.HostChat.voice
	view, err := book.hostSignal(a.Config.StateDir, scope, u, peer, grant, peerGrant, q)
	if err != nil {
		return err
	}
	if view.State == "idle" || view.State == "ringing" && view.Direction == "incoming" {
		view.ICE = a.Config.rtcICE.servers(u.ID, time.Now())
	}
	respond(w, 200, view)
	return nil
}

// A single-node gateway serializes the first answer and all subsequent
// attempts, including simultaneous tabs. Reconnects keep the first start time.
func (book *rtcBook) hostSignal(dir, scope string, user User, peer, grant, peerGrant string, q hostChatRequest) (hostVoiceView, error) {
	book.mu.Lock()
	defer book.mu.Unlock()
	now := time.Now()
	book.collect(now, user.RestoreEpoch)
	view := hostVoiceView{State: "idle", RemainingMS: int64(q.VoiceSeconds) * 1000}
	unavailable := fail(503, "HOST_VOICE_UNAVAILABLE", "Voice allowance unavailable")
	if dir == "" {
		return hostVoiceView{}, unavailable
	}
	path := filepath.Join(dir, "HostVoice", scope+".json")
	raw, err := os.ReadFile(path)
	started := false
	var start time.Time
	if err == nil {
		if json.Unmarshal(raw, &start) != nil || start.IsZero() || start.After(now) {
			return hostVoiceView{}, unavailable
		}
		started = true
		view.RemainingMS = max(0, start.Add(time.Duration(q.VoiceSeconds)*time.Second).Sub(now).Milliseconds())
	} else if !errors.Is(err, os.ErrNotExist) {
		return hostVoiceView{}, unavailable
	}

	var call rtcCall
	for _, current := range book.calls {
		if current.Conversation == scope && current.isActive() && current.side(user) != "" {
			call = current
			break
		}
	}
	if view.RemainingMS == 0 {
		if call.ID != "" {
			call.end("expired", now)
			book.calls[call.ID] = call
		}
		view.State = "expired"
		return view, nil
	}
	if q.Action == "voice_offer" {
		invited, _, err := book.inviteLocked(newID(), scope, user, peer, grant, peerGrant, "audio", q.SDP, sha256.Sum256([]byte(q.SDP)), now)
		if err != nil {
			return hostVoiceView{}, err
		}
		call = invited
	} else if call.ID == "" || q.CallID != "" && call.ID != q.CallID {
		if q.Action != "voice_poll" || q.CallID != "" {
			view.State = "ended"
		}
		return view, nil
	}

	direction := call.side(user)
	if direction == "outgoing" && (peer != call.Callee || grant != call.CallerGrant || peerGrant != call.CalleeGrant) ||
		direction == "incoming" && (peer != call.Caller || grant != call.CalleeGrant || peerGrant != call.CallerGrant) {
		call.end("ended", now)
		book.calls[call.ID] = call
		return hostVoiceView{}, fail(403, "HOST_VOICE_FORBIDDEN", "Contact grant changed")
	}
	var op string
	switch q.Action {
	case "voice_poll":
		// The caller includes the call ID only after applying the SDP answer.
		if call.State == "connected" && q.CallID == call.ID {
			op = "heartbeat"
		}
	case "voice_accept":
		op = "accept"
	case "voice_answer":
		op = "answer"
	case "voice_end":
		op = "hangup"
		if direction == "incoming" && call.State == "ringing" {
			op = "reject"
		}
	}
	if op != "" {
		if q.CallID == "" {
			return hostVoiceView{}, fail(400, "HOST_VOICE_INVALID", "Call identity required")
		}
		if err := call.apply(op, direction, user.DeviceID, q.SDP, now); err != nil {
			return hostVoiceView{}, err
		}
	}
	if call.State == "connected" {
		if !started {
			if op != "answer" || os.MkdirAll(filepath.Dir(path), 0700) != nil || writePrivateHostChatJSON(path, now) != nil {
				return hostVoiceView{}, unavailable
			}
			start = now
		}
		call.Deadline = start.Add(time.Duration(q.VoiceSeconds) * time.Second)
	}
	book.calls[call.ID] = call
	signal := call.view(user)
	view.ID, view.Direction, view.State = call.ID, direction, call.State
	view.Offer, view.Answer = signal.Offer, signal.Answer
	return view, nil
}
