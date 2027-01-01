// Created by Jobs on 2026年12月17日，星期四.
package jobsim

import (
	"context"
	"crypto/sha256"
	"errors"
	"net/http"
	"net/http/httptest"
	"sync/atomic"
	"testing"
	"time"
)

func TestRTCNegotiationRequiresMatchingMedia(t *testing.T) {
	const audio = "v=0\r\nm=audio 9 UDP/TLS/RTP/SAVPF 111\r\n"
	const video = audio + "m=video 9 UDP/TLS/RTP/SAVPF 96\r\n"
	for _, tc := range []struct {
		mode, sdp string
		valid     bool
	}{
		{"audio", audio, true},
		{"video", video, true},
		{"audio", video, false},
		{"audio", audio + " m=video 0 RTP/AVP 96\n", false},
		{"audio", audio + "m=application 9 UDP/DTLS/SCTP webrtc-datachannel\n", false},
		{"audio", audio + "m=audio 9 RTP/AVP 0\n", false},
		{"video", audio, false},
		{"unknown", video, false},
	} {
		if validRTCSDP(tc.mode, tc.sdp) != tc.valid {
			t.Errorf("mode %q, SDP %q: expected valid=%t", tc.mode, tc.sdp, tc.valid)
		}
	}
}

func TestRTCAudioInvitePreservesModeAndWithholdsOfferUntilAccept(t *testing.T) {
	const offer = "v=0\nm=audio 9 UDP/TLS/RTP/SAVPF 111\n"
	caller := User{ID: "a", DeviceID: "phone", RestoreEpoch: "epoch"}
	peer := User{ID: "b", DeviceID: "desktop", RestoreEpoch: "epoch"}
	var book rtcBook
	invite := func(mode string) (rtcCall, int, error) {
		return book.invite(t.Context(), "id", "direct", caller, peer.ID, "send-a", "send-b", mode, offer, sha256.Sum256([]byte(offer)), func(context.Context, rtcCall) error { return nil })
	}
	call, status, err := invite("audio")
	if err != nil || status != http.StatusCreated {
		t.Fatalf("invite: %d %v", status, err)
	}
	if view := call.view(peer); view.Mode != "audio" || view.Offer != "" || view.Direction != "incoming" {
		t.Fatalf("unexpected ringing view: %+v", view)
	}
	if _, status, err = invite("audio"); err != nil || status != http.StatusOK {
		t.Fatal("identical retry must reuse the original call")
	}
	if _, _, err = invite("video"); err == nil {
		t.Fatal("request ID reused with a different call mode")
	}
	call, err = book.access(peer, call, "accept", "")
	if err != nil || call.view(peer).Offer != offer || call.view(caller).Offer != "" {
		t.Fatalf("accept: %v", err)
	}
	peer.DeviceID = "another"
	if call.view(peer).Offer != "" {
		t.Fatal("a different device obtained the offer")
	}
}

func TestRTCCallMessageOutcome(t *testing.T) {
	base := time.Date(2026, 12, 17, 10, 0, 0, 0, time.UTC)
	for _, tc := range []struct {
		state, end string
		seconds    int
		want       string
	}{
		{"ringing", "rejected", 1, "已拒绝"},
		{"ringing", "expired", 45, "未接听"},
		{"ringing", "ended", 3, "已取消"},
		{"accepted", "expired", 30, "通话中断"},
		{"accepted", "ended", 3, "通话中断"},
		{"connected", "ended", 0, "通话时长 00:00"},
		{"connected", "ended", 72, "通话时长 01:12"},
		{"connected", "ended", 3605, "通话时长 01:00:05"},
		{"connected", "expired", 75, "通话中断 00:13"},
	} {
		call := rtcCall{State: tc.state, CreatedAt: base.Add(-8 * time.Second)}
		if tc.state == "connected" {
			call.connectedAt = base
			call.CallerSeen = base.Add(17 * time.Second)
			call.CalleeSeen = base.Add(13 * time.Second)
			call.Deadline = base.Add(rtcMaximumDuration)
		}
		call.end(tc.end, base.Add(time.Duration(tc.seconds)*time.Second))
		if call.outcome != tc.want {
			t.Errorf("%s/%s got %q, want %q", tc.state, tc.end, call.outcome, tc.want)
		}
	}
}

func TestRTCCallMessageIdentityAndPrivateRoutes(t *testing.T) {
	id := newID()
	if !isRTCMessageID(rtcMessagePrefix+id) || isRTCMessageID(id) || isRTCMessageID("jobsim-call:ordinary-message") ||
		isRTCMessageID("jobsim-call:"+id+":extra") {
		t.Fatal("only the exact internal client ID namespace is reserved")
	}
	if rtcTitle("video")+rtcPending != "[视频通话] 已发起" || rtcTitle("audio")+rtcPending != "[语音通话] 已发起" {
		t.Fatal("invitation must also be readable on clients with text-only rendering")
	}
	app := &App{}
	req := httptest.NewRequest("POST", rtcMessagePath, nil)
	for _, fn := range []func(http.ResponseWriter, *http.Request) error{app.receiveRTCMessage, app.rtcResults} {
		var api *apiError
		if err := fn(httptest.NewRecorder(), req); !errors.As(err, &api) || api.Status != http.StatusForbidden {
			t.Fatalf("forged internal request accepted: %v", err)
		}
	}
}

func TestRTCCallMessageConcurrentPublicationAndRecovery(t *testing.T) {
	var book rtcBook
	caller := User{ID: newID(), DeviceID: newID(), RestoreEpoch: "1"}
	id, conversation, peer := newID(), newID(), newID()
	var attempts atomic.Int32
	entered, release := make(chan struct{}), make(chan struct{})
	offline := errors.New("owner unavailable")
	publish := func(ctx context.Context, call rtcCall) error {
		switch attempts.Add(1) {
		case 1:
			return offline
		case 2:
			close(entered)
			select {
			case <-release:
			case <-ctx.Done():
				return ctx.Err()
			}
		}
		return nil
	}
	invite := func() error {
		_, _, err := book.invite(t.Context(), id, conversation, caller, peer, "a", "b", "audio", "offer", sha256.Sum256([]byte("offer")), publish)
		return err
	}
	if err := invite(); !errors.Is(err, offline) || len(book.calls) != 0 {
		t.Fatal("failed publication must not expose an invitation or block retry")
	}
	done := make(chan error, 8)
	for range cap(done) {
		go func() { done <- invite() }()
	}
	select {
	case <-entered:
	case <-time.After(2 * time.Second):
		t.Fatal("timed out waiting for message publication")
	}
	book.mu.Lock()
	publishing := book.calls[id].publishing != nil
	book.mu.Unlock()
	close(release)
	if !publishing {
		t.Fatal("invitation became visible before the original commit")
	}
	for range cap(done) {
		if err := <-done; err != nil {
			t.Fatal(err)
		}
	}
	if attempts.Load() != 2 || book.calls[id].publishing != nil || book.calls[id].State != "ringing" {
		t.Fatal("concurrent retries must share one successful publication")
	}
}

func TestRTCCallMessageWorkerExpiresIdleCalls(t *testing.T) {
	now := time.Now()
	call := rtcCall{ID: newID(), Caller: newID(), Conversation: newID(), Epoch: "1", State: "ringing", Mode: "video",
		CreatedAt: now, Deadline: now.Add(rtcRingDuration)}
	record := rtcPendingMessage{ID: newID(), CallID: call.ID, Caller: call.Caller, Conversation: call.Conversation, Epoch: "1", Mode: "video", CreatedAt: now}
	pending := []rtcPendingMessage{record}
	book := rtcBook{calls: map[string]rtcCall{call.ID: call}}
	if len(book.results(pending, now.Add(5*time.Second))) != 0 {
		t.Fatal("active invitation was finalized")
	}
	for _, delay := range []time.Duration{rtcRingDuration, rtcRingDuration + time.Second} {
		if result := book.results(pending, now.Add(delay)); result[record.ID] != "未接听" {
			t.Fatalf("idle timeout and retries must have the same result: %v", result)
		}
	}
	restarted := rtcBook{}
	if result := restarted.results(pending, now.Add(rtcRingDuration)); result[record.ID] != "通话中断" {
		t.Fatal("orphaned invitation not recovered after a restart")
	}
	pending[0].Caller = newID()
	if result := book.results(pending, now.Add(rtcRingDuration)); result[record.ID] != "通话中断" {
		t.Fatal("reused call ID leaked another sender's result")
	}
}

func TestRTCMessageDurationStartsAtAnswerAndRequiresBothPeers(t *testing.T) {
	now := time.Now()
	call := rtcCall{ID: newID(), Caller: newID(), Conversation: newID(), Epoch: "1", State: "ringing", Mode: "audio",
		CreatedAt: now.Add(-30 * time.Second), Deadline: now.Add(15 * time.Second)}
	if err := call.apply("accept", "incoming", "tablet", "", now.Add(-2*time.Second)); err != nil {
		t.Fatal(err)
	}
	if err := call.apply("answer", "incoming", "tablet", "answer", now); err != nil {
		t.Fatal(err)
	}
	for _, beat := range []struct {
		side string
		sec  int
	}{{"outgoing", 11}, {"incoming", 12}, {"outgoing", 44}} {
		if err := call.apply("heartbeat", beat.side, "", "", now.Add(time.Duration(beat.sec)*time.Second)); err != nil {
			t.Fatal(err)
		}
	}
	book := rtcBook{calls: map[string]rtcCall{call.ID: call}}
	msg := rtcPendingMessage{ID: newID(), CallID: call.ID, Caller: call.Caller, Conversation: call.Conversation,
		Epoch: call.Epoch, Mode: call.Mode, CreatedAt: call.CreatedAt}
	if len(book.results([]rtcPendingMessage{msg}, now.Add(51*time.Second))) != 0 {
		t.Fatal("valid peer lease expired early")
	}
	if got := book.results([]rtcPendingMessage{msg}, now.Add(52*time.Second))[msg.ID]; got != "通话中断 00:12" {
		t.Fatalf("one live peer must not renew a lost peer or count silence as talk time, got %q", got)
	}
	if book.calls[call.ID].State != "expired" {
		t.Fatal("idle worker did not close the call")
	}
}
