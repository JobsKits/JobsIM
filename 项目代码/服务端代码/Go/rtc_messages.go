// rtc_messages.go
// JobsIM
// Created by Jobs on 2026年12月17日，星期四.

package jobsim

import (
	"context"
	"fmt"
	"net/http"
	"strings"
	"time"
)

const (
	rtcMessagePath   = "/internal/rtc/message"
	rtcResultsPath   = "/internal/rtc/results"
	rtcMessagePrefix = "jobsim-call:"
	rtcAudioTitle    = "[语音通话] "
	rtcVideoTitle    = "[视频通话] "
	rtcPending       = "已发起"
	rtcInterrupted   = "通话中断"
	rtcBatchSize     = 128
	// An unfinished message is its own durable work item. No offer, answer or access
	// credential is persisted, and retracted messages leave the queue automatically.
	rtcPendingFilter = "type='text' AND client_msg_id LIKE 'jobsim-call:%' AND text IN ('" + rtcAudioTitle + rtcPending + "','" + rtcVideoTitle + rtcPending + "')"
)

func init() {
	migrations["message"] += "CREATE INDEX IF NOT EXISTS pending_call_messages ON message.messages(id) WHERE " + rtcPendingFilter + ";"
}

func isRTCMessageID(id string) bool {
	callID, found := strings.CutPrefix(id, rtcMessagePrefix)
	return found && validObjectID(callID) && strings.Count(callID, "-") == 4 && callID == strings.ToLower(callID)
}

func rtcTitle(mode string) string {
	if mode == "audio" {
		return rtcAudioTitle
	}
	return rtcVideoTitle
}

func (call rtcCall) messageOutcome(state string, now time.Time) string {
	if call.connectedAt.IsZero() {
		switch {
		case state == "rejected":
			return "已拒绝"
		case call.State == "ringing" && state == "expired":
			return "未接听"
		case call.State == "ringing" && state == "ended":
			return "已取消"
		default:
			return rtcInterrupted
		}
	}
	label := "通话时长"
	if state == "expired" {
		label = rtcInterrupted
		// Don't count the time spent waiting for the lost participant's lease.
		first := call.CallerSeen
		if call.CalleeSeen.Before(first) {
			first = call.CalleeSeen
		}
		now = call.Deadline
		if first.Add(rtcHeartbeatDuration).Before(now) {
			now = first
		}
	}
	seconds := max(0, int(now.Sub(call.connectedAt)/time.Second))
	if seconds >= 3600 {
		return fmt.Sprintf("%s %02d:%02d:%02d", label, seconds/3600, seconds/60%60, seconds%60)
	}
	return fmt.Sprintf("%s %02d:%02d", label, seconds/60, seconds%60)
}

// Separate the private RPC from the public send endpoint. The conversation owner
// supplies only the validated caller, the message owner rechecks send admission.
type rtcMessageRequest struct {
	ID, Conversation, Caller, Epoch, Admission, Mode string
}

func (a *App) publishRTCMessage(ctx context.Context, call rtcCall) error {
	q := rtcMessageRequest{call.ID, call.Conversation, call.Caller, call.Epoch, call.CallerGrant, call.Mode}
	var m Message
	if err := a.rpc(ctx, "message", rtcMessagePath, q, &m); err != nil {
		return err
	}
	if m.ClientMsgID != rtcMessagePrefix+call.ID || m.SenderID != call.Caller || m.ConversationID != call.Conversation ||
		m.Text != rtcTitle(call.Mode)+rtcPending || m.Deleted || m.ContentUnavailable || time.Since(m.CreatedAt) >= rtcRingDuration {
		return fail(409, "VIDEO_CALL_STATE_CHANGED", "Call invitation already closed")
	}
	return nil
}

func (a *App) receiveRTCMessage(w http.ResponseWriter, r *http.Request) error {
	if r.Header.Get("X-JobsIM-Caller") != "conversation" || !(a.hasGatewayProjectionFence(r, false) || a.hasGatewayProjectionFence(r, true)) {
		return fail(403, "VIDEO_CALL_FORBIDDEN", "Call owner required")
	}
	var q rtcMessageRequest
	if err := decode(r, &q); err != nil {
		return err
	}
	if !isRTCMessageID(rtcMessagePrefix+q.ID) || !validObjectID(q.Conversation) || !validObjectID(q.Caller) || q.Epoch == "" || q.Admission == "" ||
		(q.Mode != "audio" && q.Mode != "video") {
		return fail(400, "VIDEO_CALL_INVALID", "Invalid call record")
	}
	r.SetPathValue("id", q.Conversation)
	return a.sendMessagePayload(w, r, User{ID: q.Caller, RestoreEpoch: q.Epoch}, sendPayload{
		ClientMsgID: rtcMessagePrefix + q.ID, Type: "text", Text: rtcTitle(q.Mode) + rtcPending,
		RestoreEpoch: q.Epoch, SendAdmission: q.Admission,
	})
}

type rtcPendingMessage struct {
	ID, CallID, Conversation, Caller, Epoch, Mode string
	CreatedAt                                     time.Time
}

func (a *App) rtcResults(w http.ResponseWriter, r *http.Request) error {
	if r.Header.Get("X-JobsIM-Caller") != "message" {
		return fail(403, "VIDEO_CALL_FORBIDDEN", "Message owner required")
	}
	var pending []rtcPendingMessage
	if err := decode(r, &pending); err != nil {
		return err
	}
	if len(pending) > rtcBatchSize {
		return fail(400, "VIDEO_CALL_INVALID", "Too many call records")
	}
	respond(w, http.StatusOK, a.rtcCalls.results(pending, time.Now()))
	return nil
}

func (book *rtcBook) results(pending []rtcPendingMessage, now time.Time) map[string]string {
	book.mu.Lock()
	defer book.mu.Unlock()
	book.collect(now, "")
	results := make(map[string]string)
	for _, m := range pending {
		call, ok := book.calls[m.CallID]
		if ok && call.Caller == m.Caller && call.Conversation == m.Conversation && call.Epoch == m.Epoch && call.Mode == m.Mode {
			if call.outcome != "" {
				results[m.ID] = call.outcome
			}
		} else if now.Sub(m.CreatedAt) >= rtcRingDuration {
			// The in-memory call book may have disappeared with a service restart.
			results[m.ID] = rtcInterrupted
		}
	}
	return results
}

func (a *App) StartRTCMessageWorker(ctx context.Context) {
	if a.Role != "message" {
		return
	}
	a.startRuntimeWorker(ctx, func(ctx context.Context) {
		ticker := time.NewTicker(time.Second)
		defer ticker.Stop()
		var cursor string
		for {
			select {
			case <-ctx.Done():
				return
			case <-ticker.C:
				attempt, cancel := context.WithTimeout(ctx, 10*time.Second)
				cursor, _ = a.finishRTCMessages(attempt, cursor)
				cancel()
			}
		}
	})
}

func (a *App) finishRTCMessages(ctx context.Context, cursor string) (string, error) {
	// Do not revive records from a restored epoch or reschedule a completed receipt.
	rows, err := a.DB.Query(ctx, `SELECT id::text,client_msg_id,conversation_id::text,sender_id::text,sequence_epoch::text,text,created_at
		FROM message.messages m WHERE `+rtcPendingFilter+`
		AND NOT deleted AND NOT content_unavailable AND content_version=1
		AND sequence_epoch=(SELECT restore_epoch FROM message.instance WHERE singleton)
		AND NOT EXISTS (SELECT 1 FROM message.retention_assignments ra
			WHERE ra.scope_id=$3 AND ra.message_id=m.id AND ra.policy->>'mode'='after_receipt'
			AND (ra.receipt_complete_at IS NOT NULL OR ra.state <> 'waiting'))
		AND id>COALESCE(NULLIF($1,'')::uuid,'00000000-0000-0000-0000-000000000000')
		ORDER BY id LIMIT $2`, cursor, rtcBatchSize, a.Config.DeploymentID)
	if err != nil {
		return cursor, err
	}
	defer rows.Close()
	var pending []rtcPendingMessage
	var last string
	scanned := 0
	for rows.Next() {
		var m rtcPendingMessage
		var clientID, text string
		if err = rows.Scan(&m.ID, &clientID, &m.Conversation, &m.Caller, &m.Epoch, &text, &m.CreatedAt); err != nil {
			return cursor, err
		}
		last = m.ID
		scanned++
		if !isRTCMessageID(clientID) {
			continue
		}
		m.CallID = strings.TrimPrefix(clientID, rtcMessagePrefix)
		m.Mode = "video"
		if text == rtcAudioTitle+rtcPending {
			m.Mode = "audio"
		}
		pending = append(pending, m)
	}
	if err = rows.Err(); err != nil {
		return cursor, err
	}
	if scanned < rtcBatchSize {
		last = ""
	}
	if len(pending) == 0 {
		return last, nil
	}
	var results map[string]string
	if err = a.rpc(ctx, "conversation", rtcResultsPath, pending, &results); err != nil {
		return cursor, err
	}
	var firstErr error
	for _, item := range pending {
		if outcome := results[item.ID]; outcome != "" {
			if err = a.finishRTCMessage(ctx, item, outcome); err != nil && firstErr == nil {
				firstErr = err
			}
		}
	}
	return last, firstErr
}

func (a *App) finishRTCMessage(ctx context.Context, item rtcPendingMessage, outcome string) error {
	// Re-read inside the same exclusive fence as a regular edit. A recall,
	// expired retention window or a concurrent finalizer must win.
	const pattern = "PATCH /api/messages/{id}"
	edit := func(_ http.ResponseWriter, r *http.Request) error {
		m, err := scanMessage(a.DB.QueryRow(r.Context(), "SELECT "+messageColumns+` FROM message.messages
			WHERE id=$1 AND sequence_epoch=(SELECT restore_epoch FROM message.instance WHERE singleton)`, item.ID))
		if err != nil {
			return err
		}
		title := rtcTitle(item.Mode)
		if m.SenderID != item.Caller || m.ConversationID != item.Conversation || m.CreationEpoch != item.Epoch ||
			m.ClientMsgID != rtcMessagePrefix+item.CallID || m.Type != "text" || m.Text != title+rtcPending || m.ContentVersion != "1" {
			return nil
		}
		op := a.messageMutationOperation(m.SenderID, m.ID, "edit", "call-result:"+item.CallID)
		return a.commitTextEdit(r, User{ID: m.SenderID}, m, op, title+outcome)
	}
	r, _ := http.NewRequestWithContext(ctx, "PATCH", "http://127.0.0.1/api/messages/"+item.ID, nil)
	w := &personalExportBufferedResponse{header: make(http.Header)}
	return a.withAdmissionFence(pattern, a.withPersonalExportSourceDrain(pattern, edit))(w, r)
}
