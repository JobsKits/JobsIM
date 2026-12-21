package jobsim

import (
	"bytes"
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"mime/multipart"
	"net"
	"net/http"
	"os"
	"strconv"
	"strings"
	"sync"
	"time"
)

const hostChatImageLimit = 20 << 20

type HostChatConfig struct {
	Bearer   string                      `json:"bearer"`
	Accounts map[string]*hostChatAccount `json:"accounts"`
	debug    *hostChatDebugAccounts
	voice    rtcBook
	teachers sync.Map
	pairMu   sync.Mutex
}

type hostChatAccount struct {
	teacherID string
	initial   bool
	UserID    string `json:"user_id"`
	Username  string `json:"username"`
	Password  string `json:"password"`
	mu        sync.Mutex
	session   authResult
}

type hostChatRequest struct {
	Username       string `json:"username,omitempty"`
	Password       string `json:"password,omitempty"`
	Action         string `json:"action"`
	ActorID        string `json:"actor_id"`
	PeerID         string `json:"peer_id"`
	ConversationID string `json:"conversation_id,omitempty"`
	MessageID      string `json:"message_id,omitempty"`
	ClientID       string `json:"client_id,omitempty"`
	Text           string `json:"text,omitempty"`
	ContentType    string `json:"content_type,omitempty"`
	Filename       string `json:"filename,omitempty"`
	Data           []byte `json:"data_base64,omitempty"`
	VoiceScope     string `json:"voice_scope,omitempty"`
	AssignedPair   bool   `json:"assigned_pair,omitempty"`
	VoiceSeconds   int    `json:"voice_seconds,omitempty"`
	CallID         string `json:"call_id,omitempty"`
	SDP            string `json:"sdp,omitempty"`
}

type hostChatMessage struct {
	ID         string    `json:"id"`
	Own        bool      `json:"own"`
	SenderName string    `json:"senderName,omitempty"`
	Text       string    `json:"text,omitempty"`
	Image      bool      `json:"image,omitempty"`
	CreatedAt  time.Time `json:"createdAt"`
}

func LoadHostChatConfig(path string) (*HostChatConfig, error) {
	if path == "" {
		return nil, nil
	}
	f, err := os.Open(path)
	if err != nil {
		return nil, fmt.Errorf("open JobsIM host chat configuration: %w", err)
	}
	defer f.Close()
	info, err := f.Stat()
	if err != nil {
		return nil, err
	}
	if !info.Mode().IsRegular() || info.Mode().Perm()&0077 != 0 || info.Size() > 4<<20 {
		return nil, fmt.Errorf("JobsIM host chat configuration must be a bounded private file")
	}
	var config HostChatConfig
	decoder := json.NewDecoder(io.LimitReader(f, 4<<20))
	decoder.DisallowUnknownFields()
	if decoder.Decode(&config) != nil || decoder.Decode(new(any)) != io.EOF {
		return nil, fmt.Errorf("invalid JobsIM host chat configuration")
	}
	if len(config.Bearer) < 32 || len(config.Bearer) > 256 || strings.ContainsAny(config.Bearer, " \t\r\n\x00") || len(config.Accounts) < 2 {
		return nil, fmt.Errorf("JobsIM host chat requires a bearer secret and at least two dedicated accounts")
	}
	users, names := map[string]bool{}, map[string]bool{}
	for key, account := range config.Accounts {
		if key == "" || len(key) > 128 || strings.TrimSpace(key) != key || account == nil || !validObjectID(account.UserID) {
			return nil, fmt.Errorf("invalid JobsIM host chat account mapping")
		}
		name, nameErr := normalizeUsername(account.Username)
		_, passwordErr := normalizePassword(account.Password)
		if nameErr != nil || passwordErr != nil || reservedSystemUsername(name) || users[account.UserID] || names[name] {
			return nil, fmt.Errorf("invalid or duplicate dedicated JobsIM host chat identity")
		}
		account.Username = name
		users[account.UserID], names[name] = true, true
	}
	return &config, nil
}

func (a *App) hostChat(w http.ResponseWriter, r *http.Request) error {
	config := a.Config.HostChat
	if config == nil {
		return fail(404, "NOT_FOUND", "Host chat is disabled")
	}
	host, _, _ := net.SplitHostPort(r.RemoteAddr)
	if r.Header.Get("Origin") != "" || r.TLS == nil && !(a.Config.InsecureLoopback && net.ParseIP(host).IsLoopback()) ||
		!hmac.Equal([]byte(r.Header.Get("Authorization")), []byte("Bearer "+config.Bearer)) {
		return fail(403, "HOST_CHAT_AUTH_REQUIRED", "Trusted server request required")
	}

	var q hostChatRequest
	decoder := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4*hostChatImageLimit/3+65536))
	decoder.DisallowUnknownFields()
	if decoder.Decode(&q) != nil || decoder.Decode(new(any)) != io.EOF {
		return fail(400, "HOST_CHAT_REQUEST_INVALID", "A single bounded JSON request is required")
	}
	if q.Action == "register_teacher" || q.Action == "verify_teacher" {
		return a.hostTeacherOperation(w, r, q)
	}
	if q.Username != "" || q.Password != "" {
		return fail(400, "HOST_CHAT_REQUEST_INVALID", "Unexpected credentials")
	}
	if q.Action == "health" && q.ActorID == "" && q.PeerID == "" && q.ConversationID == "" && q.MessageID == "" && q.ClientID == "" && q.Text == "" && q.ContentType == "" && q.Filename == "" && len(q.Data) == 0 && !q.AssignedPair && q.VoiceScope == "" && q.VoiceSeconds == 0 && q.CallID == "" && q.SDP == "" {
		w.Header().Set("Cache-Control", "no-store")
		w.WriteHeader(http.StatusNoContent)
		return nil
	}
	switch q.Action {
	case "open", "lookup", "messages", "send_text", "send_image", "image", "verify",
		"voice_poll", "voice_offer", "voice_accept", "voice_answer", "voice_end":
	default:
		return fail(400, "HOST_CHAT_ACTION_INVALID", "Unsupported host chat action")
	}
	account, peer := config.Accounts[q.ActorID], config.Accounts[q.PeerID]
	var teacherErr error
	if account == nil && validObjectID(q.ActorID) {
		if account, teacherErr = a.findHostTeacher(r.Context(), q.ActorID, false); teacherErr != nil {
			return teacherErr
		}
	}
	if peer == nil && validObjectID(q.PeerID) {
		if peer, teacherErr = a.findHostTeacher(r.Context(), q.PeerID, q.Action == "lookup"); teacherErr != nil {
			return teacherErr
		}
	}
	if config.debug != nil {
		var err error
		account, peer, err = a.resolveHostChatDebugAccounts(r.Context(), q, account, peer)
		if err != nil {
			return err
		}
	}
	if account == nil || peer == nil || account == peer {
		return fail(403, "HOST_CHAT_ACCOUNT_UNAVAILABLE", "Assigned participants require distinct configured accounts")
	}
	if q.Action == "lookup" {
		if peer.teacherID != "" {
			respond(w, 200, map[string]string{"peer_username": peer.Username, "peer_user_id": peer.UserID, "initial_password_required": strconv.FormatBool(peer.initial)})
			return nil
		}
		if _, err := a.hostChatSession(r.Context(), peer); err != nil {
			return err
		}
		w.Header().Set("Cache-Control", "no-store")
		respond(w, 200, map[string]string{"peer_username": peer.Username, "peer_user_id": peer.UserID})
		return nil
	}
	if q.Action != "open" && !validObjectID(q.ConversationID) {
		return fail(404, "HOST_CHAT_CONVERSATION_UNAVAILABLE", "Bound direct conversation required")
	}
	if (q.Action == "verify" || q.Action == "image") && !validObjectID(q.MessageID) {
		return fail(404, "HOST_CHAT_IMAGE_UNAVAILABLE", "Image unavailable")
	}
	if (q.Action == "send_text" || q.Action == "send_image") && !validObjectID(q.ClientID) {
		return fail(400, "HOST_CHAT_REQUEST_INVALID", "Stable client UUID required")
	}

	ctx := r.Context()
	session, err := a.hostChatSession(ctx, account)
	if err != nil {
		return err
	}
	if q.Action == "open" && q.ConversationID == "" {
		if account.teacherID != "" || peer.teacherID != "" {
			if q.ActorID != "admin" && q.PeerID != "admin" && !q.AssignedPair {
				return fail(403, "HOST_CHAT_FORBIDDEN", "An assigned host pair is required")
			}
			if err := a.pairHostTeacher(ctx, account, peer); err != nil {
				return err
			}
		}
		var conv Conversation
		body := map[string]any{"kind": "direct", "memberIds": []string{peer.UserID}}
		err = a.hostChatJSON(ctx, "conversation", "POST", "/api/conversations", session.Token, body, &conv)
		if err != nil {
			return err
		}
		q.ConversationID = conv.ID
	}

	meta, err := a.member(ctx, account.UserID, q.ConversationID)
	if err != nil || meta["kind"] != "direct" || meta["peerId"] != peer.UserID || meta["state"] != "active" {
		return fail(404, "HOST_CHAT_CONVERSATION_UNAVAILABLE", "Bound direct conversation unavailable")
	}
	peerMeta, err := a.member(ctx, peer.UserID, q.ConversationID)
	if err != nil || peerMeta["peerId"] != account.UserID {
		return fail(404, "HOST_CHAT_CONVERSATION_UNAVAILABLE", "Bound direct conversation unavailable")
	}

	switch q.Action {
	case "open":
		respond(w, 200, map[string]string{"conversation_id": q.ConversationID, "peer_username": peer.Username, "peer_user_id": peer.UserID})
	case "voice_poll", "voice_offer", "voice_accept", "voice_answer", "voice_end":
		return a.hostVoice(w, q, session, peer.UserID, meta, peerMeta)
	case "messages":
		var history struct {
			Items []Message `json:"items"`
		}
		err = a.hostChatJSON(ctx, "message", "GET", "/api/conversations/"+q.ConversationID+"/messages?tail=true", session.Token, nil, &history)
		if err != nil {
			return err
		}
		items := make([]hostChatMessage, 0, len(history.Items))
		for _, msg := range history.Items {
			if msg.Deleted || msg.ContentUnavailable || msg.SenderID != account.UserID && msg.SenderID != peer.UserID {
				continue
			}
			if msg.Type == "text" || msg.Type == "image" && msg.AttachmentID != "" {
				sender := peer
				if msg.SenderID == account.UserID {
					sender = account
				}
				items = append(items, hostChatMessage{
					ID: msg.ID, Own: msg.SenderID == account.UserID, Text: msg.Text,
					Image: msg.Type == "image", CreatedAt: msg.CreatedAt, SenderName: sender.Username,
				})
			}
		}
		respond(w, 200, map[string]any{"items": items})
	case "send_text", "send_image":
		return a.hostChatSend(w, r, q, session, meta)
	case "image", "verify":
		return a.hostChatImage(w, r, q, session, account.UserID)
	}
	return nil
}

func (a *App) hostChatSession(ctx context.Context, account *hostChatAccount) (authResult, error) {
	account.mu.Lock()
	defer account.mu.Unlock()

	session := account.session
	if account.teacherID != "" && session.Token == "" {
		var reply hostTeacherResult
		if err := a.rpc(ctx, "identity", "/internal/host-teacher", hostTeacherCommand{Action: "session", HostID: account.teacherID}, &reply); err != nil {
			return authResult{}, err
		}
		if reply.Session == nil || reply.Session.User.ID != account.UserID || reply.Session.Token == "" {
			return authResult{}, fail(403, "HOST_CHAT_ACCOUNT_UNAVAILABLE", "Invalid host teacher session")
		}
		session = *reply.Session
	}
	if session.Token != "" && time.Until(session.AccessExpiresAt) <= 30*time.Second {
		var refreshed authResult
		refresh := refreshRequest{
			RefreshToken: session.RefreshToken, RequestID: newID(),
			FamilyID: session.FamilyID, RefreshGeneration: session.RefreshGeneration,
		}
		err := a.hostChatJSON(ctx, "identity", "POST", "/api/auth/refresh", "", refresh, &refreshed)
		if err != nil {
			account.session = authResult{}
			return authResult{}, fail(503, "HOST_CHAT_LOGIN_UNAVAILABLE", "Dedicated account requires reconnection")
		}
		session = refreshed
	}
	if session.Token == "" {
		var login authResult
		body := map[string]string{
			"username": account.Username, "password": account.Password,
			"requestId": newID(), "deviceName": "JobsIM host chat",
		}
		err := a.hostChatJSON(ctx, "identity", "POST", "/api/auth/login", "", body, &login)
		if err != nil {
			return authResult{}, fail(503, "HOST_CHAT_LOGIN_UNAVAILABLE", "Dedicated account is unavailable")
		}
		session = login
	}
	var user User
	err := a.hostChatJSON(ctx, "identity", "GET", "/api/me", session.Token, nil, &user)
	if err != nil || user.ID != account.UserID || user.Admin || session.Token == "" {
		account.session = authResult{}
		return authResult{}, fail(403, "HOST_CHAT_ACCOUNT_UNAVAILABLE", "Dedicated account is unavailable")
	}
	account.session = session
	return session, nil
}

func (a *App) hostChatSend(w http.ResponseWriter, r *http.Request, q hostChatRequest, session authResult, meta map[string]any) error {
	admission, _ := meta["sendAdmission"].(string)
	if admission == "" {
		return fail(403, "HOST_CHAT_SEND_DENIED", "Current direct message permission required")
	}
	clientDigest := sha256.Sum256([]byte(q.ActorID + "\x00" + q.ConversationID + "\x00" + q.ClientID))
	clientID := "host-chat-" + hex.EncodeToString(clientDigest[:])
	payload := sendPayload{
		Type: "text", Text: strings.TrimSpace(q.Text), ClientMsgID: clientID,
		RestoreEpoch: session.RestoreEpoch, SendAdmission: admission,
	}
	if q.Action == "send_image" {
		// 先拒绝无效附文，避免上传后才被消息服务拒绝。
		if len(payload.Text) > 16384 || strings.HasPrefix(payload.Text, contactCardPrefix) {
			return fail(400, "HOST_CHAT_CAPTION_INVALID", "Invalid image caption")
		}
		object, err := a.hostChatUpload(r.Context(), q, session, clientID)
		if err != nil {
			return err
		}
		payload.Type, payload.AttachmentID = "image", object
	}
	var message Message
	err := a.hostChatJSON(r.Context(), "message", "POST", "/api/conversations/"+q.ConversationID+"/messages", session.Token, payload, &message)
	if err != nil {
		return err
	}
	if message.ID == "" {
		return fail(503, "HOST_CHAT_MESSAGE_UNCONFIRMED", "Message commit could not be verified")
	}
	respond(w, 200, map[string]string{"id": message.ID})
	return nil
}

func hostChatImageType(contentType string) bool {
	switch contentType {
	case "image/jpeg", "image/png", "image/gif", "image/webp":
		return true
	default:
		return false
	}
}

func (a *App) hostChatUpload(ctx context.Context, q hostChatRequest, session authResult, clientID string) (string, error) {
	if len(q.Data) == 0 || len(q.Data) > hostChatImageLimit || !hostChatImageType(http.DetectContentType(q.Data)) {
		return "", fail(400, "HOST_CHAT_IMAGE_INVALID", "A supported image up to 20 MiB is required")
	}
	name := q.Filename
	if !validMediaUploadName(name) {
		name = "image"
	}
	digest := sha256.Sum256(q.Data)
	var body bytes.Buffer
	form := multipart.NewWriter(&body)
	fields := map[string]string{
		"requestId": clientID, "userId": session.User.ID, "deviceId": session.DeviceID,
		"familyId": session.FamilyID, "restoreEpoch": session.RestoreEpoch,
		"name": name, "size": strconv.Itoa(len(q.Data)), "sha256": hex.EncodeToString(digest[:]),
	}
	for key, value := range fields {
		if err := form.WriteField(key, value); err != nil {
			return "", err
		}
	}
	file, err := form.CreateFormFile("file", name)
	if err != nil {
		return "", err
	}
	if _, err = file.Write(q.Data); err != nil {
		return "", err
	}
	if err = form.Close(); err != nil {
		return "", err
	}
	response, err := a.hostChatCall(ctx, "media", "POST", "/api/media", session.Token, form.FormDataContentType(), &body)
	if err != nil {
		return "", err
	}
	defer response.Body.Close()
	var result mediaUploadResult
	if json.NewDecoder(io.LimitReader(response.Body, 1<<20)).Decode(&result) != nil || !validObjectID(result.ID) || !hostChatImageType(result.ContentType) || result.State != "committed" {
		return "", fail(503, "HOST_CHAT_UPLOAD_UNCONFIRMED", "Image commit could not be verified")
	}
	return result.ID, nil
}

func (a *App) hostChatImage(w http.ResponseWriter, r *http.Request, q hostChatRequest, session authResult, actor string) error {
	const unavailable = "HOST_CHAT_IMAGE_UNAVAILABLE"
	var message Message
	err := a.hostChatJSON(r.Context(), "message", "GET", "/api/messages/"+q.MessageID, session.Token, nil, &message)
	if err != nil {
		var upstream *apiError
		if errors.As(err, &upstream) && (upstream.Status == 403 || upstream.Status == 404) {
			return fail(404, unavailable, "Image unavailable")
		}
		return err
	}
	if message.ConversationID != q.ConversationID || message.Type != "image" || message.Deleted || message.ContentUnavailable ||
		!validObjectID(message.AttachmentID) || q.Action == "verify" && message.SenderID != actor {
		return fail(404, unavailable, "Image unavailable")
	}
	method := http.MethodGet
	if q.Action == "verify" {
		method = http.MethodHead
	}
	response, err := a.hostChatCall(r.Context(), "media", method, "/api/media/"+message.AttachmentID, session.Token, "", nil)
	if err != nil {
		var upstream *apiError
		if errors.As(err, &upstream) && (upstream.Status == 403 || upstream.Status == 404) {
			return fail(404, unavailable, "Image unavailable")
		}
		return err
	}
	defer response.Body.Close()
	mime := response.Header.Get("Content-Type")
	if !hostChatImageType(mime) || response.ContentLength > hostChatImageLimit {
		return fail(404, unavailable, "Image unavailable")
	}
	w.Header().Set("Cache-Control", "private, no-store")
	if q.Action == "verify" {
		w.WriteHeader(http.StatusNoContent)
		return nil
	}
	w.Header().Set("Content-Type", mime)
	if response.ContentLength >= 0 {
		w.Header().Set("Content-Length", strconv.FormatInt(response.ContentLength, 10))
	}
	w.WriteHeader(http.StatusOK)
	_, _ = io.Copy(w, io.LimitReader(response.Body, hostChatImageLimit))
	return nil
}

func (a *App) hostChatJSON(ctx context.Context, role, method, path, token string, params any, result any) error {
	var body io.Reader
	if params != nil {
		payload, err := json.Marshal(params)
		if err != nil {
			return err
		}
		body = bytes.NewReader(payload)
	}
	response, err := a.hostChatCall(ctx, role, method, path, token, "application/json", body)
	if err != nil {
		return err
	}
	defer response.Body.Close()
	return json.NewDecoder(io.LimitReader(response.Body, 8<<20)).Decode(result)
}

func (a *App) hostChatCall(ctx context.Context, role, method, path, token, mime string, body io.Reader) (*http.Response, error) {
	request, err := http.NewRequestWithContext(ctx, method, a.Config.RoleURLs[role]+path, body)
	if err != nil {
		return nil, err
	}
	if token != "" {
		request.Header.Set("Authorization", "Bearer "+token)
	}
	if mime != "" {
		request.Header.Set("Content-Type", mime)
	}
	client := *a.Client
	client.CheckRedirect = func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }
	response, err := client.Do(request)
	if err != nil {
		return nil, fail(503, "HOST_CHAT_DEPENDENCY_UNAVAILABLE", "JobsIM service unavailable")
	}
	if response.StatusCode >= 200 && response.StatusCode < 300 {
		return response, nil
	}
	defer response.Body.Close()
	var rejected struct {
		Error struct {
			Code    string `json:"code"`
			Message string `json:"message"`
		} `json:"error"`
	}
	_ = json.NewDecoder(io.LimitReader(response.Body, 64<<10)).Decode(&rejected)
	if rejected.Error.Code == "" {
		return nil, fail(503, "HOST_CHAT_DEPENDENCY_UNAVAILABLE", "JobsIM service unavailable")
	}
	return nil, fail(response.StatusCode, rejected.Error.Code, rejected.Error.Message)
}
