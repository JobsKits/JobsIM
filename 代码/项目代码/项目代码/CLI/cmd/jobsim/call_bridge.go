// call_bridge.go
// JobsIM
// Created by Jobs on 2026年12月17日，星期四.

package main

import (
	"crypto/subtle"
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"regexp"
	"strings"
	"sync"
)

type callBridge struct {
	mu                sync.Mutex
	client            *client
	target            callTarget
	host, ticket, key string
	script, style     string
	engaged, closed   bool
	done              chan error
	pulse             chan struct{}
}

func newCallBridge(c *client, target callTarget, host string) *callBridge {
	return &callBridge{client: c, target: target, host: host, ticket: id(), done: make(chan error, 1), pulse: make(chan struct{}, 1)}
}

type browserRequest struct {
	Method, Path                string
	Body                        map[string]string
	Microphone, Speaker, Camera bool
}

func (b *callBridge) finish(err error) {
	b.closed = true
	b.done <- err
}

// No browser request can specify a server, credentials, headers or arbitrary API path.
func (b *callBridge) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	if r.Host != b.host || r.URL.RawQuery != "" || r.URL.RawPath != "" {
		w.WriteHeader(403)
		return
	}
	h := w.Header()
	h.Set("Cache-Control", "no-store")
	h.Set("Cross-Origin-Resource-Policy", "same-origin")
	h.Set("Referrer-Policy", "no-referrer")
	h.Set("X-Content-Type-Options", "nosniff")
	h.Set("Content-Security-Policy", "default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; connect-src 'self'; img-src 'self' data:; font-src 'self'; media-src blob:; frame-ancestors 'none'; base-uri 'none'; form-action 'none'")
	if b.target.Mode == "audio" {
		h.Set("Permissions-Policy", "camera=()")
	}
	b.mu.Lock()
	defer b.mu.Unlock()
	if b.closed {
		w.WriteHeader(410)
		return
	}
	path := r.URL.Path
	if r.Method == "GET" {
		switch {
		case path == "/rtc-call/":
			h.Set("Content-Type", "text/html; charset=utf-8")
			_, _ = w.Write(callDevices)
		case path == "/devices.js":
			h.Set("Content-Type", "text/javascript")
			_, _ = w.Write(callScript)
		case b.script != "" && oneOf(path, b.script, b.style, "/Fonts/SourceSans3.ttf"):
			content, err := b.publicFile(path, 8<<20)
			if err != nil {
				w.WriteHeader(502)
				return
			}
			h.Set("Content-Type", "text/javascript")
			if path == b.style {
				h.Set("Content-Type", "text/css")
			} else if path == "/Fonts/SourceSans3.ttf" {
				h.Set("Content-Type", "font/ttf")
			}
			_, _ = w.Write(content)
		default:
			w.WriteHeader(404)
		}
		return
	}
	if r.Method != "POST" || r.Header.Get("Origin") != "http://"+b.host || r.Header.Get("Content-Type") != "application/json" {
		w.WriteHeader(403)
		return
	}
	key := b.key
	if path == "/begin" {
		key = b.ticket
	}
	if key == "" || subtle.ConstantTimeCompare([]byte(r.Header.Get("X-JobsIM-Call")), []byte(key)) != 1 {
		w.WriteHeader(403)
		return
	}
	var req browserRequest
	decoder := json.NewDecoder(http.MaxBytesReader(w, r.Body, 128<<10))
	decoder.DisallowUnknownFields()
	if decoder.Decode(&req) != nil || decoder.Decode(new(any)) != io.EOF {
		w.WriteHeader(400)
		return
	}
	h.Set("Content-Type", "application/json")
	var result any = struct{}{}
	switch path {
	case "/begin":
		b.ticket = ""
		b.key = id()
		result = map[string]any{"key": b.key, "mode": b.target.Mode, "locale": tr("zh-Hans", "en"), "incoming": b.target.Direction == "incoming"}
	case "/failed":
		b.finish(errors.New(tr("设备或权限检测失败，未开启通话。", "Device or permission check failed. No call started.")))
	case "/close":
		b.finish(nil)
	case "/ready":
		if b.script != "" || !req.Microphone || !req.Speaker || req.Camera != (b.target.Mode == "video") {
			w.WriteHeader(403)
			return
		}
		if err := b.loadPage(); err != nil {
			b.finish(err)
			w.WriteHeader(502)
			return
		}
		result = map[string]string{"conversationId": b.target.Conversation, "script": b.script, "style": b.style}
	case "/signal":
		if b.script == "" {
			w.WriteHeader(403)
			return
		}
		data, err := b.signal(req)
		if err != nil {
			status := 403
			var api *apiFailure
			if errors.As(err, &api) {
				status = api.Status
			} else if !errors.Is(err, errCallDenied) {
				status = 502
			}
			w.WriteHeader(status)
			return
		}
		result = data
	case "/pulse":
		if b.script == "" {
			w.WriteHeader(403)
			return
		}
		select {
		case b.pulse <- struct{}{}:
		default:
		}
	default:
		w.WriteHeader(404)
		return
	}
	_ = json.NewEncoder(w).Encode(result)
}

var errCallDenied = errors.New("call outside the selected conversation")
var scriptAsset = regexp.MustCompile(`src="(/assets/index-[A-Za-z0-9_-]+\.js)"`)
var styleAsset = regexp.MustCompile(`href="(/assets/index-[A-Za-z0-9_-]+\.css)"`)

// Fetch the installed WebRTC client through the same verified TLS transport without account headers.
func (b *callBridge) publicFile(path string, limit int64) ([]byte, error) {
	response, err := b.client.http.Get(b.client.base + path)
	if err != nil {
		return nil, err
	}
	defer response.Body.Close()
	if response.StatusCode != 200 {
		return nil, errCallDenied
	}
	return readLimited(response.Body, limit)
}

func (b *callBridge) loadPage() error {
	html, err := b.publicFile("/rtc-call/", 128<<10)
	if err != nil {
		return err
	}
	script, style := scriptAsset.FindSubmatch(html), styleAsset.FindSubmatch(html)
	if script == nil || style == nil {
		return errors.New(tr("当前实例缺少通话页面。", "Call page unavailable on this server."))
	}
	b.script, b.style = string(script[1]), string(style[1])
	return nil
}

func (b *callBridge) signal(req browserRequest) (json.RawMessage, error) {
	if req.Method == "GET" && req.Path == "/calls/active?audio=1" {
		none := json.RawMessage(`{"call":null}`)
		if b.target.Direction != "incoming" || b.engaged {
			return none, nil
		}
		var active struct {
			Call callTarget `json:"call"`
		}
		if err := b.client.call("GET", "/api"+req.Path, nil, &active); err != nil {
			return nil, err
		}
		if active.Call.Mode == "" {
			active.Call.Mode = "video"
		}
		if active.Call != b.target {
			b.finish(errors.New(tr("该来电已结束。", "This incoming call ended.")))
			return none, nil
		}
		return json.Marshal(active)
	}
	if !b.allow(req) {
		return nil, errCallDenied
	}
	var body any
	if req.Body != nil {
		body = req.Body
	}
	var data json.RawMessage
	if req.Path == "/calls" || strings.HasSuffix(req.Path, "/accept") {
		b.engaged = true
	}
	if err := b.client.call(req.Method, "/api"+req.Path, body, &data); err != nil {
		return nil, err
	}
	if strings.HasPrefix(req.Path, "/calls/ice?") {
		return data, nil
	}
	var response callTarget
	if json.Unmarshal(data, &response) != nil {
		return nil, errCallDenied
	}
	if response.Mode == "" {
		response.Mode = "video"
	}
	if response.ID != b.target.ID || response.Mode != b.target.Mode || response.Conversation != b.target.Conversation || response.Direction != b.target.Direction {
		return nil, errCallDenied
	}
	if oneOf(response.State, "ended", "rejected", "expired") {
		b.engaged = false
		b.finish(nil)
	}
	return data, nil
}

func (b *callBridge) allow(req browserRequest) bool {
	t := &b.target
	if req.Method == "GET" {
		return len(req.Body) == 0 && (req.Path == "/calls/ice?conversationId="+t.Conversation || (t.ID != "" && req.Path == "/calls/"+t.ID))
	}
	if req.Method != "POST" {
		return false
	}
	if req.Path == "/calls" {
		mode := req.Body["mode"]
		if mode == "" {
			mode = "video"
		}
		callID := req.Body["id"]
		if t.Direction != "outgoing" || mode != t.Mode || req.Body["conversationId"] != t.Conversation || !syncUUIDPattern.MatchString(callID) ||
			(t.ID != "" && t.ID != callID) || req.Body["offer"] == "" {
			return false
		}
		for k := range req.Body {
			if !oneOf(k, "mode", "id", "conversationId", "offer") {
				return false
			}
		}
		t.ID = callID
		return true
	}
	if t.ID == "" {
		return false
	}
	prefix := "/calls/" + t.ID + "/"
	if req.Path == prefix+"answer" {
		return t.Direction == "incoming" && b.engaged && len(req.Body) == 1 && req.Body["answer"] != ""
	}
	if len(req.Body) != 0 {
		return false
	}
	if t.Direction == "incoming" && oneOf(req.Path, prefix+"accept", prefix+"reject") {
		return true
	}
	return b.engaged && oneOf(req.Path, prefix+"heartbeat", prefix+"hangup")
}
