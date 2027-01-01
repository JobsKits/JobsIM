// support_log_trace.go
// JobsIM
// Created by Jobs on 2026年12月30日，星期三.

package jobsim

import (
	"context"
	"encoding/base64"
	"encoding/json"
	"net/http"
	"regexp"
	"strings"
	"sync"
	"time"
)

const supportDetailHeader = "X-JobsIM-Internal-Diagnostics"
const maxSupportSpans = 12

var supportVersion = regexp.MustCompile(`^[0-9A-Za-z._+-]{1,32}$`)

func supportClient(value string) string {
	switch strings.ToLower(value) {
	case "web", "ios", "android", "harmony", "macos", "windows", "cli":
		return strings.ToLower(value)
	}
	return ""
}

func supportClientMetadata(r *http.Request) (string, string) {
	client := supportClient(r.Header.Get("X-JobsIM-Client"))
	version := r.Header.Get("X-JobsIM-Version")
	if client == "" || !supportVersion.MatchString(version) {
		version = ""
	}
	return client, version
}

func supportAction(role, method, path string) string {
	switch {
	case path == "/api/auth/login" || path == "/api/auth/reauthenticate":
		return "login"
	case role == "message" && method == http.MethodPost && strings.HasPrefix(path, "/api/conversations/") && strings.HasSuffix(path, "/messages"):
		return "send"
	case role == "media" && (method == http.MethodPost || method == http.MethodPut):
		return "upload"
	case role == "sync":
		return "sync"
	case strings.HasPrefix(path, "/api/auth/") || strings.HasPrefix(path, "/api/me/") || path == "/api/me":
		return "account"
	}
	return "request"
}

func validSupportAction(value string) bool {
	switch value {
	case "login", "send", "upload", "sync", "account", "request":
		return true
	}
	return false
}

// 仅在业务请求内部记录已完成的首层 RPC。忽略参数、返回正文和未获授权的账号线索。
type supportSpan struct {
	At         time.Time `json:"at"`
	Service    string    `json:"service"`
	Action     string    `json:"action"`
	Status     int       `json:"status"`
	DurationMS int64     `json:"durationMs"`
}

type supportTraceKey struct{}
type supportTrace struct {
	mu    sync.Mutex
	start time.Time
	actor string
	spans []supportSpan
}

type supportDetails struct {
	Actor   string
	Elapsed int64
	Spans   []supportSpan
}

func withSupportTrace(r *http.Request) *http.Request {
	if !validAssetID(r.Header.Get(supportTraceHeader)) || !strings.HasPrefix(r.URL.Path, "/api/") {
		return r
	}
	state := &supportTrace{start: time.Now()}
	return r.WithContext(context.WithValue(r.Context(), supportTraceKey{}, state))
}

func supportRPC(ctx context.Context, role, path string, start time.Time, response *http.Response) {
	state, _ := ctx.Value(supportTraceKey{}).(*supportTrace)
	if state == nil || !supportLogService(role) {
		return
	}
	status, action := 503, "rpc"
	if response != nil {
		status = response.StatusCode
	}
	if role == "identity" && (path == "/internal/authorize" || path == "/internal/media-upload/principal") {
		action = "authorize"
	}
	state.mu.Lock()
	defer state.mu.Unlock()
	if len(state.spans) < maxSupportSpans {
		state.spans = append(state.spans, supportSpan{time.Now().UTC(), role, action, status, time.Since(start).Milliseconds()})
	}
}

func supportActor(ctx context.Context, id string) {
	state, _ := ctx.Value(supportTraceKey{}).(*supportTrace)
	if state != nil && validAssetID(id) {
		state.mu.Lock()
		state.actor = id
		state.mu.Unlock()
	}
}

// 复用实例已有的密封机制，绑定本次网关排查码。私有响应头不会随代理响应下发。
func (a *App) attachSupportDetails(w http.ResponseWriter, r *http.Request) {
	state, _ := r.Context().Value(supportTraceKey{}).(*supportTrace)
	if state == nil {
		return
	}
	state.mu.Lock()
	raw, err := json.Marshal(supportDetails{state.actor, time.Since(state.start).Milliseconds(), state.spans})
	state.mu.Unlock()
	if err != nil {
		return
	}
	sealed, err := a.seal(string(raw), "support:"+r.Header.Get(supportTraceHeader))
	if err == nil {
		w.Header().Set(supportDetailHeader, base64.RawURLEncoding.EncodeToString(sealed))
	}
}

func (a *App) readSupportDetails(event *supportEvent, header http.Header) {
	value := header.Get(supportDetailHeader)
	if value == "" || len(value) > 4096 {
		return
	}
	data, err := base64.RawURLEncoding.DecodeString(value)
	if err != nil {
		return
	}
	plain, err := a.unseal(data, "support:"+event.TraceID)
	var detail supportDetails
	if err != nil || json.Unmarshal([]byte(plain), &detail) != nil || len(detail.Spans) > maxSupportSpans {
		return
	}
	event.ActorID = detail.Actor
	event.Spans = append(detail.Spans, supportSpan{event.At, event.Service, event.Action, event.Status, detail.Elapsed})
}
