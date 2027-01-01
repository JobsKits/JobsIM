// Created by Jobs on 2026年12月14日，星期一.
package jobsim

import (
	"bytes"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"
)

// No server-side proxy is allowed to send on behalf of an encrypted endpoint.
func TestE2EEHostChatCannotSubmitTextOrImages(t *testing.T) {
	config := &HostChatConfig{Bearer: newID()}
	app := App{Config: Config{HostChat: config}}
	for _, action := range []string{"send_text", "send_image"} {
		for _, caption := range []string{"", "图片附文", contactCardPrefix + "unsupported"} {
			q := hostChatRequest{Action: action, ActorID: "customer", ClientID: newID(), ConversationID: newID(), Text: caption}
			if action == "send_image" {
				q.Filename = "image.png"
				q.Data = []byte("\x89PNG\r\n\x1a\n")
			}
			payload, err := json.Marshal(q)
			if err != nil {
				t.Fatal(err)
			}
			req := httptest.NewRequest(http.MethodPost, "https://example.invalid/api/host-chat", bytes.NewReader(payload))
			req.Header.Set("Authorization", "Bearer "+config.Bearer)
			err = app.hostChat(httptest.NewRecorder(), req)
			if problem, ok := err.(*apiError); !ok || problem.Status != 422 || problem.Code != "E2EE_REQUIRED" {
				t.Fatal("host accepted a plain submission", err)
			}
		}
	}
}
