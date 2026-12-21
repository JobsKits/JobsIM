// Created by Jobs on 2026年12月14日，星期一.
package jobsim

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

func TestHostChatCaptionUsesOneMessage(t *testing.T) {
	const attachment = "52f39312-9377-4174-8d3a-6c4d95226169"
	for _, caption := range []string{"图片附文", ""} {
		t.Run(caption, func(t *testing.T) {
			var uploadID string
			var commits []sendPayload
			server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				switch r.URL.Path {
				case "/api/media":
					if r.ParseMultipartForm(4096) != nil || uploadID != "" {
						t.Error("expected a single image upload")
						http.Error(w, "unexpected upload", 400)
						return
					}
					uploadID = r.FormValue("requestId")
					respond(w, 200, mediaUploadResult{State: "committed", ID: attachment, ContentType: "image/png"})
				case "/api/conversations/one/messages":
					var body sendPayload
					if err := json.NewDecoder(r.Body).Decode(&body); err != nil {
						t.Error(err)
						http.Error(w, "invalid message", 400)
						return
					}
					commits = append(commits, body)
					respond(w, 200, Message{ID: "receipt"})
				default:
					http.NotFound(w, r)
				}
			}))
			app := App{Config: Config{RoleURLs: map[string]string{"media": server.URL, "message": server.URL}}, Client: server.Client()}
			req := httptest.NewRequest(http.MethodPost, "/api/host-chat", nil)
			q := hostChatRequest{
				Action: "send_image", ActorID: "customer", ConversationID: "one", ClientID: newID(),
				Text: caption, Data: []byte("\x89PNG\r\n\x1a\n"), Filename: "test.png",
			}
			out := httptest.NewRecorder()
			err := app.hostChatSend(out, req, q, authResult{}, map[string]any{"sendAdmission": "allowed"})
			server.Close()
			if err != nil {
				t.Fatal(err)
			}
			var response map[string]string
			if json.Unmarshal(out.Body.Bytes(), &response) != nil || response["id"] != "receipt" ||
				len(commits) != 1 || commits[0].Type != "image" || commits[0].AttachmentID != attachment ||
				commits[0].Text != caption || uploadID == "" || commits[0].ClientMsgID != uploadID {
				t.Fatalf("unexpected receipt or payload: %v, %+v", response, commits)
			}
		})
	}
}

func TestHostChatRejectsInvalidCaptionBeforeUploading(t *testing.T) {
	for _, text := range []string{strings.Repeat("x", 16385), contactCardPrefix + "invalid"} {
		var app App
		q := hostChatRequest{Action: "send_image", Text: text, Data: []byte("\x89PNG\r\n\x1a\n")}
		req := httptest.NewRequest(http.MethodPost, "/api/host-chat", nil)
		err := app.hostChatSend(httptest.NewRecorder(), req, q, authResult{}, map[string]any{"sendAdmission": "allowed"})
		if api, ok := err.(*apiError); !ok || api.Status != 400 || api.Code != "HOST_CHAT_CAPTION_INVALID" {
			t.Fatal(err)
		}
	}
}
