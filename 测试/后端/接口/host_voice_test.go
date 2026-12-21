// Created by Jobs on 2026年12月17日，星期四.
package jobsim

import (
	"encoding/json"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

const hostVoiceAudio = "v=0\r\nm=audio 9 UDP/TLS/RTP/SAVPF 111\r\n"

func TestHostVoiceRejectsAdditionalMedia(t *testing.T) {
	for _, sdp := range []string{"", "v=0\nm=video 1", hostVoiceAudio + "m=application 1", hostVoiceAudio + "m=video 1", hostVoiceAudio + "m=audio 1", hostVoiceAudio + strings.Repeat("x", rtcSDPLimit)} {
		if validHostVoiceSDP(sdp) {
			t.Fatal("accepted invalid or non-audio SDP")
		}
	}
	if !validHostVoiceSDP(hostVoiceAudio) {
		t.Fatal("rejected valid audio SDP")
	}
}

func TestHostVoiceScopeAndClock(t *testing.T) {
	dir := t.TempDir()
	app := &App{Config: Config{HostChat: &HostChatConfig{}, StateDir: dir}}
	buyer, tutor := newID(), newID()
	buyerTab, tutorTab, conversation := newID(), newID(), newID()
	meta := map[string]any{"state": "active", "sendAdmission": "binding"}
	signal := func(action, scope, user, tab, id, sdp string, seconds int, denied bool) hostVoiceView {
		t.Helper()
		peer := tutor
		if user == tutor {
			peer = buyer
		}
		q := hostChatRequest{Action: "voice_" + action, ConversationID: conversation, VoiceScope: scope,
			VoiceSeconds: seconds, ClientID: tab, CallID: id, SDP: sdp}
		out := httptest.NewRecorder()
		err := app.hostVoice(out, q, authResult{User: User{ID: user}, RestoreEpoch: "1"}, peer, meta, meta)
		if denied {
			if err == nil {
				t.Fatal("unexpected grant", action)
			}
			return hostVoiceView{}
		}
		var view hostVoiceView
		if err != nil || json.Unmarshal(out.Body.Bytes(), &view) != nil {
			t.Fatal(action, err, out.Body.String())
		}
		return view
	}
	signal("poll", "", buyer, buyerTab, "", "", 900, true)
	signal("poll", "one", buyer, buyerTab, "", "", 0, true)
	signal("offer", "one", buyer, buyerTab, "", hostVoiceAudio+"m=video 1", 900, true)
	invite := signal("offer", "one", buyer, buyerTab, "", hostVoiceAudio, 900, false)
	if invite.State != "ringing" || invite.Direction != "outgoing" || invite.ID == "" {
		t.Fatal(invite)
	}
	signal("offer", "one", buyer, newID(), "", hostVoiceAudio, 900, true)
	if other := signal("poll", "two", tutor, tutorTab, "", "", 900, false); other.State != "idle" {
		t.Fatal("scope leak", other)
	}
	if ring := signal("poll", "one", tutor, tutorTab, "", "", 900, false); ring.Offer != "" || ring.Direction != "incoming" {
		t.Fatal("IP exposure before accept", ring)
	}
	signal("answer", "one", tutor, tutorTab, invite.ID, hostVoiceAudio, 900, true)
	if accept := signal("accept", "one", tutor, tutorTab, invite.ID, "", 900, false); accept.Offer != hostVoiceAudio {
		t.Fatal(accept)
	}
	if other := signal("poll", "one", tutor, newID(), "", "", 900, false); other.State != "idle" || other.Offer != "" {
		t.Fatal("device leak", other)
	}
	if answer := signal("answer", "one", tutor, tutorTab, invite.ID, hostVoiceAudio, 900, false); answer.State != "connected" || answer.RemainingMS != 900000 {
		t.Fatal(answer)
	}
	if reply := signal("poll", "one", buyer, buyerTab, "", "", 900, false); reply.Answer != hostVoiceAudio {
		t.Fatal(reply)
	}
	if reply := signal("poll", "one", buyer, buyerTab, invite.ID, "", 900, false); reply.Answer != "" {
		t.Fatal("SDP retained after ack")
	}
	files, err := os.ReadDir(filepath.Join(dir, "HostVoice"))
	if err != nil || len(files) != 1 {
		t.Fatal("allowance not persisted", err)
	}
	path := filepath.Join(dir, "HostVoice", files[0].Name())
	if err := writePrivateHostChatJSON(path, time.Now().Add(-899*time.Second)); err != nil {
		t.Fatal(err)
	}
	if reply := signal("poll", "one", tutor, tutorTab, invite.ID, "", 900, false); reply.RemainingMS > 1000 || reply.RemainingMS <= 0 {
		t.Fatal("wrong time left", reply)
	}
	signal("end", "one", tutor, tutorTab, invite.ID, "", 900, false)
	app.Config.HostChat = &HostChatConfig{} // same instance, new gateway
	if err := writePrivateHostChatJSON(path, time.Now().Add(-901*time.Second)); err != nil {
		t.Fatal(err)
	}
	if again := signal("offer", "one", buyer, newID(), "", hostVoiceAudio, 900, false); again.State != "expired" || again.RemainingMS != 0 {
		t.Fatal("redial restored the allowance", again)
	}
	if another := signal("offer", "two", buyer, newID(), "", hostVoiceAudio, 960, false); another.State != "ringing" || another.RemainingMS != 960000 {
		t.Fatal("another assignment did not get a fresh grant", another)
	}
	if err := os.WriteFile(path, []byte("invalid"), 0600); err != nil {
		t.Fatal(err)
	}
	signal("poll", "one", tutor, tutorTab, "", "", 900, true)
}
