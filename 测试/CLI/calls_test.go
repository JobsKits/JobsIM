// calls_test.go
// JobsIM
// Created by Jobs on 2026年12月17日，星期四.

package main

import (
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync/atomic"
	"testing"
)

func TestCallDeviceGateAndOneTimeTicket(t *testing.T) {
	var remote atomic.Int32
	c := socialFixture(t, func(w http.ResponseWriter, r *http.Request) {
		remote.Add(1)
		if r.URL.Path != "/rtc-call/" || r.Header.Get("Authorization") != "" {
			t.Error("unexpected request during checks")
		}
		fmt.Fprint(w, `<script src="/assets/index-A.js"></script><link href="/assets/index-B.css">`)
	})
	c.token = "private-session"
	for _, mode := range []string{"audio", "video"} {
		b := newCallBridge(c, callTarget{Conversation: socialPeer, Mode: mode, Direction: "outgoing"}, "127.0.0.1:8000")
		origin := "http://" + b.host
		send := func(path, host, source, key, data string, expected int) string {
			t.Helper()
			r := httptest.NewRequest("POST", origin+path, strings.NewReader(data))
			r.Host = host
			r.Header.Set("Origin", source)
			r.Header.Set("Content-Type", "application/json")
			r.Header.Set("X-JobsIM-Call", key)
			w := httptest.NewRecorder()
			b.ServeHTTP(w, r)
			if w.Code != expected || strings.Contains(w.Body.String(), c.token) {
				t.Fatalf("%s returned %d; want %d", path, w.Code, expected)
			}
			return w.Body.String()
		}
		before := remote.Load()
		ticket := b.ticket
		send("/begin", "attacker.invalid", origin, ticket, "{}", 403)
		send("/begin", b.host, "https://attacker.invalid", ticket, "{}", 403)
		var grant struct{ Key string }
		if err := json.Unmarshal([]byte(send("/begin", b.host, origin, ticket, "{}", 200)), &grant); err != nil || grant.Key == "" || grant.Key == ticket {
			t.Fatal("ticket was not rotated")
		}
		send("/begin", b.host, origin, ticket, "{}", 403)
		send("/signal", b.host, origin, grant.Key, `{"method":"GET","path":"/calls/active?audio=1"}`, 403)
		send("/ready", b.host, origin, grant.Key, `{"microphone":true}`, 403)
		send("/ready", b.host, origin, grant.Key, `{"speaker":true}`, 403)
		send("/ready", b.host, origin, grant.Key, fmt.Sprintf(`{"microphone":true,"speaker":true,"camera":%t}`, mode != "video"), 403)
		if remote.Load() != before {
			t.Fatal("failed device gate reached remote server")
		}
		send("/ready", b.host, origin, grant.Key, fmt.Sprintf(`{"microphone":true,"speaker":true,"camera":%t}`, mode == "video"), 200)
		send("/signal", b.host, origin, grant.Key, `{"method":"GET","path":"/auth/sessions"}`, 403)
		send("/signal", b.host, origin, grant.Key, `{"method":"GET","path":"/calls/active?audio=1"}`, 200)
		if remote.Load() != before+1 {
			t.Fatal("unexpected access beyond public RTC page")
		}
		send("/close", b.host, origin, grant.Key, "{}", 200)
		send("/ready", b.host, origin, grant.Key, "{}", 410)
	}
}

func TestCallScopeAndMode(t *testing.T) {
	b := newCallBridge(nil, callTarget{Conversation: socialPeer, Mode: "audio", Direction: "outgoing"}, "")
	offer := browserRequest{Method: "POST", Path: "/calls", Body: map[string]string{"conversationId": socialPeer, "id": incomingID, "offer": "v=0"}}
	if b.allow(offer) {
		t.Fatal("audio bridge permitted implicit video")
	}
	offer.Body["mode"] = "audio"
	offer.Body["conversationId"] = incomingID
	if b.allow(offer) {
		t.Fatal("wrong conversation")
	}
	offer.Body["conversationId"] = socialPeer
	if !b.allow(offer) || !b.allow(offer) {
		t.Fatal("valid offer/retry denied")
	}
	offer.Body["id"] = socialPeer
	if b.allow(offer) {
		t.Fatal("second call ID permitted")
	}
	b.engaged = true
	for _, path := range []string{"/calls/" + socialPeer + "/hangup", "/calls/" + incomingID + "/accept", "/calls/" + incomingID + "/../reject", "/calls/" + incomingID + "/heartbeat?admin=1"} {
		if b.allow(browserRequest{Method: "POST", Path: path}) {
			t.Fatalf("out-of-scope action %s", path)
		}
	}
	if !b.allow(browserRequest{Method: "POST", Path: "/calls/" + incomingID + "/hangup"}) {
		t.Fatal("hangup denied")
	}
}

func TestCallTargetFiltersGroupsAndOtherIncoming(t *testing.T) {
	c := socialFixture(t, func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.RequestURI() {
		case "/api/conversations":
			fmt.Fprintf(w, `{"items":[{"id":"%s","kind":"direct"},{"id":"%s","kind":"group"}]}`, socialPeer, incomingID)
		case "/api/calls/active?audio=1":
			fmt.Fprintf(w, `{"call":{"id":"%s","mode":"audio","conversationId":"%s","state":"ringing","direction":"incoming"}}`, incomingID, socialPeer)
		default:
			t.Errorf("unexpected request %s", r.URL.Path)
		}
	})
	if _, err := c.callTarget("video-call", incomingID); err == nil {
		t.Fatal("group call accepted")
	}
	if v, err := c.callTarget("video-call", socialPeer); err != nil || v.Mode != "video" {
		t.Fatal("direct chat unavailable")
	}
	if v, err := c.callTarget("answer-call", incomingID); err != nil || v.ID != "" {
		t.Fatal("mismatched conversation")
	}
	if v, err := c.callTarget("answer-call", ""); err != nil || v.ID != incomingID || v.Mode != "audio" {
		t.Fatal("missing incoming voice call")
	}
}
