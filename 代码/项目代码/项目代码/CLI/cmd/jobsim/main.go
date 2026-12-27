package main

import (
	"bufio"
	"bytes"
	"context"
	"crypto/rand"
	"crypto/tls"
	"crypto/x509"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"encoding/pem"
	"errors"
	"flag"
	"fmt"
	"io"
	"mime/multipart"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"time"

	"jobsim/cli/internal/localprofile"
)

// These public values are populated only by receipt-backed packaging.
var builtMode, builtServer, builtDeployment, builtPublicCA string

type client struct {
	base            string
	http            *http.Client
	token           string
	deployment      string
	user            string
	store           *localStore
	epoch           string
	passwordPolicy  passwordPolicy
	device          string
	serverDevice    string
	reader          *bufio.Reader
	lookup          *lookupSession
	auth            *authManager
	syncMu          sync.Mutex
	promptMu        sync.Mutex
	inCommand       bool
	liveChat        *chatScreen
	contactDeadline map[string]time.Time
}

func id() string {
	b := make([]byte, 16)
	if _, e := rand.Read(b); e != nil {
		panic(e)
	}
	return hex.EncodeToString(b)
}
func main() {
	restore := enableTerminalOutput()
	if e := run(); e != nil && !errors.Is(e, errExitCLI) {
		reportError(errorText(e))
		restore()
		os.Exit(1)
	}
	restore()
}
func run() error {
	dataDirectory := flag.String("data-dir", "", tr("本地私有数据目录，默认使用用户配置目录", "Private local state root; defaults to the user configuration directory"))
	base := flag.String("server", builtServer, tr("JobsIM 实例 HTTPS 地址", "JobsIM instance HTTPS URL"))
	ca := flag.String("ca", "", tr("实例专用的 CA 证书 PEM 文件", "Instance-specific trusted CA PEM"))
	flag.StringVar(&language, "lang", "zh", "界面语言 zh / en")
	flag.StringVar(&fzfPath, "fzf", "", "指定 fzf 可执行文件，默认从 PATH 查找")
	flag.Parse()
	if language != "zh" && language != "en" {
		return errors.New("--lang 仅支持 zh 或 en")
	}
	args := flag.Args()
	if (len(args) == 0 || args[0] == "help") && (*base == "" || !isConsole()) {
		printReference()
		return nil
	}
	usingReceipt := true
	flag.Visit(func(value *flag.Flag) {
		if value.Name == "server" {
			usingReceipt = false
		}
	})
	if *base == "" {
		return errors.New(tr("请用 --server 指定 JobsIM 实例的 HTTPS 地址", "server address required; pass --server with a JobsIM HTTPS URL"))
	}
	if usingReceipt && ((builtMode != "debug" && builtMode != "online") || !syncUUIDPattern.MatchString(builtDeployment)) {
		return errors.New(tr("内置部署收据无效", "invalid embedded deployment receipt"))
	}
	u, e := url.Parse(*base)
	if e != nil || u.Host == "" || u.Opaque != "" || u.User != nil || u.RawQuery != "" || u.Fragment != "" {
		return errors.New(tr("服务器地址无效", "invalid server URL"))
	}
	if usingReceipt && (u.Scheme != "https" || u.Port() == "" || u.Path != "" || u.ForceQuery) {
		return errors.New(tr("内置服务地址必须使用 HTTPS 并指定端口", "embedded server must be an HTTPS origin with an explicit port"))
	}
	if u.Scheme != "https" {
		return errors.New(tr("JobsIM 包括本机调试在内均须使用 HTTPS", "JobsIM servers require HTTPS, including local debugging"))
	}
	roots, trust, e := connectionTrust(*ca, usingReceipt)
	if e != nil {
		return e
	}
	c := &client{base: strings.TrimRight(*base, "/"), http: &http.Client{Timeout: 20 * time.Second, Transport: &http.Transport{TLSClientConfig: &tls.Config{MinVersion: tls.VersionTLS12, RootCAs: roots}}, CheckRedirect: func(r *http.Request, via []*http.Request) error { return http.ErrUseLastResponse }}}
	var boot map[string]any
	if e = c.call("GET", "/api/bootstrap", nil, &boot); e != nil {
		return e
	}
	c.deployment, _ = boot["deploymentId"].(string)
	if usingReceipt && c.deployment != builtDeployment {
		return errors.New(tr("服务器身份与内置部署收据不匹配", "server identity does not match the embedded deployment receipt"))
	}
	c.epoch, _ = boot["restoreEpoch"].(string)
	if c.epoch == "" {
		return errors.New(tr("服务器没有返回恢复代次", "server restore epoch missing"))
	}
	if c.deployment == "" {
		return errors.New(tr("缺少实例标识", "instance identity absent"))
	}
	if declared, ok := boot["registrationPasswordMinimum"].(json.Number); ok {
		if minimum, err := declared.Int64(); err == nil {
			c.passwordPolicy = passwordPolicy(minimum)
		}
	}
	notice(tr("JobsIM 实例", "JobsIM instance:"), terminalText(fmt.Sprint(boot["name"])), terminalText(c.deployment))
	c.reader = consoleInput
	if len(args) == 0 || oneOf(args[0], "interactive", "help") {
		return c.accountLobby(*dataDirectory, trust, boot, len(args) > 0 && args[0] == "help")
	}
	if args[0] == "bootstrap" {
		return printJSON(boot)
	}
	if oneOf(args[0], "account-deletions", "deletion-reconcile", "deletion-retry", "deletion-query", "deletion-cancel", "deletion-cancel-retry") {
		return c.runOwnDeletionResume(*dataDirectory, trust, args, c.reader)
	}
	if oneOf(args[0], "password-change-reconcile", "password-change-retry", "password-changes") {
		return c.runPasswordChangeResume(*dataDirectory, trust, args, c.reader)
	}
	return c.accountSession(args[0], *dataDirectory, trust, boot, false)
}

func (c *client) accountSession(action, dataDirectory, trust string, boot map[string]any, interactive bool) error {
	switch action {
	case "recover":
		return c.recoverContact()
	case "recovery-code":
		return c.recoverAccount()
	case "reset-password":
		return c.resetPassword()
	case "login", "register", "reauthenticate":
	default:
		return errors.New(tr("请输入 help 查看账号操作", "Use help to list account actions"))
	}
	reader := c.reader
	prompt := tr("用户名：", "Username: ")
	if chinese() && action == "register" {
		prompt = "注册 · 用户名："
	}
	username, e := promptLine(reader, prompt)
	if e != nil {
		return e
	}
	if interactive && username == "" {
		return nil
	}
	root, e := os.UserConfigDir()
	if dataDirectory != "" {
		root, e = filepath.Abs(dataDirectory)
	}
	if e != nil {
		return e
	}
	if dataDirectory == "" {
		if e = localprofile.Register(root, c.base, trust, c.deployment); e != nil {
			return errors.New(tr("无法登记本机实例，请检查 CLI 目录权限和连接信息", "could not register the local instance, check CLI directory permissions and connection details"))
		}
	}
	profile := localprofile.Key(c.base, trust, c.deployment)
	features, _ := boot["features"].(map[string]any)
	refresh, _ := features["auth_refresh"].(bool)
	chain, _ := features["auth_retirement_chain"].(bool)
	c.auth, e = openAuthManager(c, root, profile, username, refresh, chain, reader, interactive)
	if e != nil {
		return e
	}
	defer c.auth.close()
	restored := false
	if action == "login" {
		restored, e = c.auth.restore()
		if e != nil {
			return e
		}
	}
	if !restored {
		if e = c.auth.authenticate(action, reader); e != nil {
			return e
		}
	}
	defer func() {
		if e := c.auth.logout(); e != nil {
			reportError(errorText(e))
		}
	}()
	installation, e := installationIdentity(filepath.Join(root, "JobsIM", "CLI", profile))
	if e != nil {
		return e
	}
	c.device = c.serverDevice
	if e = freezePreviousCLIStores(root, c.base, profile, c.deployment, c.user, c.device, c.epoch); e != nil {
		return e
	}
	identity := localIdentity{Origin: c.base, DeploymentID: c.deployment, UserID: c.user, DeviceID: c.device, Space: "personal", ConnectionProfile: profile, StoreGeneration: installation}
	namespace, _ := json.Marshal(identity)
	directory := filepath.Join(root, "JobsIM", "CLI", profile, fingerprint(string(namespace)))
	c.store, e = openStore(filepath.Join(directory, "client.sqlite"), identity, c.epoch)
	if e != nil {
		return e
	}
	defer c.store.close()
	if e = c.auth.bindMessageStore(filepath.Join(fingerprint(string(namespace)), "client.sqlite"), installation); e != nil {
		return e
	}
	if e = c.store.drainSyncCleanup(); e != nil {
		return e
	}
	authority, _ := features["authoritative_sync"].(bool)
	responsible, responsibilityErr := c.store.syncResponsible()
	if responsibilityErr != nil {
		return responsibilityErr
	}
	if authority || responsible {
		if e = c.authoritativeSync(); e != nil {
			reportError(tr("权威同步受限", "Authoritative synchronization is restricted:"), errorText(e))
		}
	}
	if action == "register" && interactive {
		notice(tr("注册成功，账号已保存在服务器。", "Account created on the server."))
	}
	if c.auth.temporary {
		notice(tr("已登录。凭据只在本进程有效，下次启动需要重新验证。", "Authenticated. Explicit temporary session; credentials remain in this process and restarting requires verified authentication."))
	} else {
		notice(tr("已登录。系统凭据库保护刷新凭据，退出会撤销本次会话。结果未知时请重新验证。", "Authenticated. System credentials protect refresh; quit revokes this session. Unknown results require verified reauthentication."))
	}
	if interactive || isConsole() {
		defer c.startPresence()()
	}
	return c.sessionLoop()
}

// connectionTrust selects TLS roots and records the same trust identity for every local account operation.
func connectionTrust(caPath string, usingReceipt bool) (*x509.CertPool, string, error) {
	if caPath == "" && usingReceipt && builtPublicCA != "" {
		if builtMode != "debug" {
			return nil, "", errors.New(tr("内置公开 CA 仅支持调试部署收据", "embedded public CA requires a debug deployment receipt"))
		}
		raw, err := base64.StdEncoding.DecodeString(builtPublicCA)
		if err != nil || len(raw) > 65_536 {
			return nil, "", errors.New(tr("内置公开 CA 无效", "invalid embedded public CA"))
		}
		rawPEM := bytes.TrimSpace(raw)
		block, rest := pem.Decode(rawPEM)
		if block == nil || block.Type != "CERTIFICATE" || len(block.Headers) != 0 || len(bytes.TrimSpace(rest)) != 0 ||
			!bytes.HasPrefix(rawPEM, []byte("-----BEGIN CERTIFICATE-----")) {
			return nil, "", errors.New(tr("内置公开 CA 无效", "invalid embedded public CA"))
		}
		certificate, err := x509.ParseCertificate(block.Bytes)
		if err != nil || !certificate.BasicConstraintsValid || !certificate.IsCA {
			return nil, "", errors.New(tr("内置公开 CA 无效", "invalid embedded public CA"))
		}
		roots := x509.NewCertPool()
		roots.AddCert(certificate)
		return roots, fingerprint(string(raw)), nil
	}
	roots, err := x509.SystemCertPool()
	if err != nil {
		roots = x509.NewCertPool()
	}
	if caPath == "" {
		return roots, "system", nil
	}
	raw, err := os.ReadFile(caPath)
	if err != nil {
		return nil, "", err
	}
	if !roots.AppendCertsFromPEM(raw) {
		return nil, "", errors.New(tr("CA 文件无效", "invalid CA file"))
	}
	return roots, fingerprint(string(raw)), nil
}

func (c *client) callWithToken(method, path string, body any, out any, token string) error {
	var src io.Reader
	if body != nil {
		b, e := json.Marshal(body)
		if e != nil {
			return e
		}
		src = bytes.NewReader(b)
	}
	req, e := http.NewRequest(method, c.base+path, src)
	if e != nil {
		return e
	}
	// Keep a slow idle probe from delaying /back or a newly entered line.
	if c.liveChat != nil && method == "GET" && req.URL.Path == "/api/sync/changes" && req.URL.Query().Get("limit") == "1" {
		ctx, cancel := context.WithTimeout(req.Context(), 2*time.Second)
		defer cancel()
		req = req.WithContext(ctx)
	}
	req.Header.Set("Content-Type", "application/json")
	if err := c.receiptRequestHeaders(req); err != nil {
		return err
	}
	if token != "" {
		req.Header.Set("Authorization", "Bearer "+token)
	}
	res, e := c.http.Do(req)
	if e != nil {
		return fmt.Errorf("result unknown: %w; preserve original message ID and reconcile", e)
	}
	defer res.Body.Close()
	data, e := readLimited(res.Body, 12<<20)
	if e != nil {
		return e
	}
	if res.StatusCode >= 300 {
		var payload struct {
			Error struct {
				Code    string `json:"code"`
				Message string `json:"message"`
			} `json:"error"`
		}
		_ = json.Unmarshal(data, &payload)
		if payload.Error.Code == "" {
			payload.Error.Code = "INVALID_ERROR_RESPONSE"
		}
		return &apiFailure{Status: res.StatusCode, RetryAfter: res.Header.Get("Retry-After"), Code: payload.Error.Code, Message: payload.Error.Message}
	}
	if out != nil && len(data) > 0 {
		decoder := json.NewDecoder(bytes.NewReader(data))
		decoder.UseNumber()
		if err := decoder.Decode(out); err != nil {
			return err
		}
		var extra any
		if err := decoder.Decode(&extra); err != io.EOF {
			return fmt.Errorf("invalid trailing JSON response")
		}
		return nil
	}
	return nil
}
func printJSON(v any) error {
	b, e := json.Marshal(v)
	if e != nil {
		return e
	}
	decoder := json.NewDecoder(bytes.NewReader(b))
	decoder.UseNumber()
	var view any
	if e = decoder.Decode(&view); e != nil {
		return e
	}
	projectUnavailable(view)
	b, e = json.MarshalIndent(view, "", "  ")
	if e == nil {
		fmt.Println(string(b))
	}
	return e
}

// Presentation never exposes an older body when recovery retained only its identity.
func projectUnavailable(value any) {
	switch item := value.(type) {
	case map[string]any:
		delete(item, "forwardAdmission")
		delete(item, "replyAdmission")
		delete(item, "draftAdmission")
		if item["deleted"] == true || item["contentUnavailable"] == true || item["forwardUnavailable"] == true {
			item["text"] = ""
			item["displayText"] = "[Content unavailable after restore]"
			if item["deleted"] == true {
				item["displayText"] = "[Deleted]"
			}
			delete(item, "attachmentId")
			delete(item, "attachmentURL")
		}
		for _, child := range item {
			projectUnavailable(child)
		}
	case []any:
		for _, child := range item {
			projectUnavailable(child)
		}
	}
}
func (c *client) command(cmd, args string) error {
	if oneOf(cmd, "audio-call", "video-call", "answer-call") {
		return c.openCall(cmd, strings.TrimSpace(args))
	}
	if strings.TrimSpace(args) == "" {
		switch cmd {
		case "chat", "members":
			return c.chooseConversation(cmd == "members")
		case "direct", "group":
			return c.startChat(cmd)
		}
	}
	if handled, err := c.socialCommand(cmd, args); handled {
		return err
	}
	if handled, err := c.migrationCommand(cmd, args); handled {
		return err
	}
	if handled, err := c.ownDeletionCommand(cmd, args); handled {
		return err
	}
	if handled, err := c.groupCommand(cmd, args); handled {
		return err
	}
	if handled, err := c.passwordChangeCommand(cmd, args); handled {
		return err
	}
	if handled, err := c.dataExportCommand(cmd, args); handled {
		return err
	}
	if handled, err := c.receiptCommand(cmd, args); handled {
		return err
	}
	if handled, err := c.selfCommand(cmd, args); handled {
		return err
	}
	if handled, err := c.syncCommand(cmd, args); handled {
		return err
	}
	if handled, err := c.collaborationCommand(cmd, args); handled {
		return err
	}
	parts := strings.Fields(args)
	var result any
	method, path := "GET", ""
	var body any
	switch cmd {
	case "users":
		path = "/api/users?q=" + url.QueryEscape(args)
	case "contacts":
		path = "/api/contacts"
	case "request", "reopen":
		if len(parts) != 1 {
			return fmt.Errorf("%s USER_ID", cmd)
		}
		return c.governance(cmd, parts[0])
	case "operations":
		items, err := c.store.operations()
		if err != nil {
			return err
		}
		return printJSON(items)
	case "resume":
		if len(parts) != 1 {
			return fmt.Errorf("resume ORIGINAL_OPERATION_ID")
		}
		return c.resumeGovernance(parts[0])
	case "relationship":
		if len(parts) != 1 {
			return fmt.Errorf("relationship USER_ID")
		}
		path = "/api/contacts/" + url.PathEscape(parts[0]) + "/relationship"
	case "remove-contact":
		if len(parts) != 1 {
			return fmt.Errorf("remove-contact USER_ID")
		}
		fresh, err := c.conversationRecords()
		if err != nil {
			return err
		}
		if err = c.store.prepareRelationshipRevocation(parts[0], "CONTACT_REMOVED", fresh); err != nil {
			return err
		}
		method, path = "DELETE", "/api/contacts/"+url.PathEscape(parts[0])
	case "accept", "reject":
		if len(parts) != 1 {
			return fmt.Errorf("%s REQUEST_ID", cmd)
		}
		method = "POST"
		path = "/api/contacts/requests/" + url.PathEscape(parts[0]) + "/" + cmd
	case "direct":
		if len(parts) != 1 {
			return fmt.Errorf("direct USER_ID")
		}
		method = "POST"
		path = "/api/conversations"
		body = map[string]any{"kind": "direct", "memberIds": parts, "requestId": id()}
	case "group":
		title, members, _ := strings.Cut(args, "|")
		ids := strings.Fields(members)
		method = "POST"
		path = "/api/conversations"
		body = map[string]any{"kind": "group", "title": strings.TrimSpace(title), "memberIds": ids, "requestId": id()}
	case "conversations":
		path = "/api/conversations"
	case "chat":
		return c.chat(args)
	case "members":
		if len(parts) < 1 || len(parts) > 2 {
			return fmt.Errorf("members CONVERSATION_ID [CURSOR]")
		}
		path = "/api/conversations/" + url.PathEscape(parts[0]) + "/members?limit=50"
		if len(parts) == 2 {
			path += "&after=" + url.QueryEscape(parts[1])
		}
	case "add-member":
		if len(parts) != 2 {
			return fmt.Errorf("add-member CONVERSATION_ID USER_ID")
		}
		method, path = "POST", "/api/conversations/"+url.PathEscape(parts[0])+"/members"
		body = map[string]string{"userId": parts[1]}
	case "remove-member", "leave":
		if (cmd == "remove-member" && len(parts) != 3) || (cmd == "leave" && len(parts) != 2) {
			return fmt.Errorf("remove-member CONVERSATION_ID USER_ID ORIGINAL_MEMBERSHIP_GENERATION | leave CONVERSATION_ID ORIGINAL_MEMBERSHIP_GENERATION")
		}
		user, generation := c.user, parts[len(parts)-1]
		if cmd == "remove-member" {
			user = parts[1]
		}
		if !decimal.MatchString(generation) {
			return fmt.Errorf("original membership generation must be an explicit positive decimal string")
		}
		if user == c.user {
			fresh, err := c.conversationRecords()
			if err != nil {
				return err
			}
			if err = c.store.prepareLeave(parts[0], generation, fresh); err != nil {
				return err
			}
		}
		method, path = "DELETE", "/api/conversations/"+url.PathEscape(parts[0])+"/members/"+url.PathEscape(user)+"?membershipGeneration="+url.QueryEscape(generation)
	case "rename":
		conversation, title, ok := strings.Cut(args, " ")
		if !ok || strings.TrimSpace(title) == "" {
			return fmt.Errorf("rename CONVERSATION_ID NEW_TITLE")
		}
		method, path = "PATCH", "/api/conversations/"+url.PathEscape(conversation)
		body = map[string]string{"title": strings.TrimSpace(title)}
	case "sync", "history":
		if len(parts) < 1 {
			return fmt.Errorf("history CONVERSATION_ID [CURSOR] | sync CONVERSATION_ID")
		}
		cursor := "0"
		if cmd == "sync" {
			var err error
			cursor, err = c.store.cursor(parts[0])
			if err != nil {
				return err
			}
		}
		if len(parts) > 1 {
			cursor = parts[1]
		}
		return c.syncHistory(parts[0], cursor)
	case "cached":
		if len(parts) != 1 {
			return fmt.Errorf("cached CONVERSATION_ID")
		}
		messages, err := c.store.history(parts[0])
		if err != nil {
			return err
		}
		return printJSON(map[string]any{"source": "local_cache", "restoreEpoch": c.epoch, "items": messages})
	case "draft":
		conversation, text, ok := strings.Cut(args, " ")
		if !ok {
			return fmt.Errorf("draft CONVERSATION_ID TEXT")
		}
		return c.store.draft(conversation, text)
	case "drafts":
		drafts, err := c.store.drafts()
		if err != nil {
			return err
		}
		return printJSON(drafts)
	case "import-outbox":
		source, deployment, ok := strings.Cut(args, " | ")
		if !ok {
			return fmt.Errorf("import-outbox PATH | CONFIRMED_DEPLOYMENT_ID; only import a source you verified belongs to this server")
		}
		return c.store.importLegacy(source, deployment)
	case "send":
		conv, text, ok := strings.Cut(args, " ")
		if !ok {
			return fmt.Errorf("send CONVERSATION_ID TEXT")
		}
		return c.send(conv, text, "", "text")
	case "retry", "reconcile":
		if len(parts) != 1 {
			return fmt.Errorf("retry CLIENT_MSG_ID")
		}
		return c.retry(parts[0], cmd == "reconcile")
	case "outbox":
		return c.showOutbox()
	case "send-media":
		if len(parts) < 3 {
			return fmt.Errorf("send-media CONVERSATION_ID image|audio|video|file OBJECT_ID [CAPTION]")
		}
		if !map[string]bool{"image": true, "audio": true, "video": true, "file": true}[parts[1]] {
			return fmt.Errorf("unsupported media kind")
		}
		return c.queueAndSend(pending{ConversationID: parts[0], Type: parts[1], AttachmentID: parts[2], Text: strings.Join(parts[3:], " ")})
	case "reply":
		conversation, rest, ok := strings.Cut(args, " ")
		source, text, ok2 := strings.Cut(rest, " ")
		if !ok || !ok2 {
			return fmt.Errorf("reply CONVERSATION_ID SOURCE_MESSAGE_ID TEXT")
		}
		return c.queueAndSend(pending{ConversationID: conversation, Type: "text", ReplyToID: source, Text: text})
	case "forward":
		if len(parts) != 3 {
			return fmt.Errorf("forward CONVERSATION_ID SOURCE_MESSAGE_ID SOURCE_CONTENT_VERSION; inspect with message SOURCE_MESSAGE_ID first")
		}
		return c.forwardMessage(parts[0], parts[1], parts[2])
	case "message":
		if len(parts) != 1 {
			return fmt.Errorf("message MESSAGE_ID")
		}
		path = "/api/messages/" + url.PathEscape(parts[0])
	case "download-forward":
		object, destination, ok := strings.Cut(args, " | ")
		if !ok {
			return fmt.Errorf("download-forward MESSAGE_ID | OUTPUT_PATH")
		}
		return c.downloadForward(object, destination)
	case "recovery-codes":
		return c.recoveryCodes()
	case "download":
		object, destination, ok := strings.Cut(args, " | ")
		if !ok {
			return fmt.Errorf("download OBJECT_ID | OUTPUT_PATH (existing files are retained)")
		}
		return c.download(object, destination)
	case "sessions":
		path = "/api/auth/sessions"
	case "revoke":
		if len(parts) != 1 {
			return fmt.Errorf("revoke DEVICE_ID")
		}
		method = "DELETE"
		path = "/api/auth/sessions/" + url.PathEscape(parts[0])
	case "block", "unblock":
		if len(parts) != 1 {
			return fmt.Errorf("block|unblock USER_ID")
		}
		method = "PUT"
		if cmd == "unblock" {
			method = "DELETE"
		} else {
			fresh, err := c.conversationRecords()
			if err != nil {
				return err
			}
			if err = c.store.prepareRelationshipRevocation(parts[0], "PEER_BLOCKED", fresh); err != nil {
				return err
			}
		}
		path = "/api/blocks/" + url.PathEscape(parts[0])
	case "unpin", "unfavorite":
		if len(parts) != 1 {
			return fmt.Errorf("unpin|unfavorite MESSAGE_ID")
		}
		method = "DELETE"
		path = "/api/messages/" + url.PathEscape(parts[0]) + "/" + strings.TrimPrefix(cmd, "un")
	case "upload":
		return c.upload(args)
	case "edit":
		mid, rest, ok := strings.Cut(args, " ")
		ver, text, ok2 := strings.Cut(rest, " ")
		if !ok || !ok2 {
			return fmt.Errorf("edit MESSAGE_ID EXPECTED_VERSION TEXT")
		}
		method = "PATCH"
		path = "/api/messages/" + url.PathEscape(mid)
		body = map[string]string{"text": text, "expectedVersion": ver, "requestId": id()}
	case "retract":
		method = "DELETE"
		path = "/api/messages/" + url.PathEscape(args)
	case "react":
		if len(parts) != 2 {
			return fmt.Errorf("react MESSAGE_ID EMOJI")
		}
		method = "POST"
		path = "/api/messages/" + url.PathEscape(parts[0]) + "/reactions"
		body = map[string]string{"emoji": parts[1]}
	case "pin", "favorite":
		method = "PUT"
		path = "/api/messages/" + args + "/" + cmd
	case "logout":
		if c.auth != nil {
			return c.auth.logout()
		}
		method = "POST"
		path = "/api/auth/logout"
	default:
		return errors.New(tr("命令无法识别，请输入 help 查看菜单", "unknown command"))
	}
	if e := c.call(method, path, body, &result); e != nil {
		return e
	}
	if cmd == "logout" {
		c.token = ""
	}
	return printJSON(result)
}

func (c *client) upload(path string) error {
	f, e := os.Open(path)
	if e != nil {
		return e
	}
	defer f.Close()
	var b bytes.Buffer
	writer := multipart.NewWriter(&b)
	part, e := writer.CreateFormFile("file", filepath.Base(path))
	if e != nil {
		return e
	}
	if _, e = io.Copy(part, io.LimitReader(f, (64<<20)+1)); e != nil {
		return e
	}
	if b.Len() > 64<<20 {
		return fmt.Errorf("upload exceeds 64 MiB")
	}
	writer.Close()
	res, e := c.authenticatedResponse("POST", "/api/media", writer.FormDataContentType(), b.Bytes(), 20*time.Second)
	if e != nil {
		return e
	}
	defer res.Body.Close()
	data, e := io.ReadAll(io.LimitReader(res.Body, 1<<20))
	if e != nil {
		return e
	}
	if res.StatusCode >= 300 {
		return fmt.Errorf("upload HTTP %d: %s", res.StatusCode, data)
	}
	fmt.Println(string(data))
	return nil
}
