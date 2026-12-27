// Created by Jobs on 2026年11月15日，星期日.
package main

import (
	"bufio"
	"bytes"
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"math/big"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"time"

	"golang.org/x/term"

	"jobsim/cli/internal/localprofile"
)

var errVaultUnavailable = errors.New("system credential storage unavailable")
var errVaultNotFound = errors.New("system credential entry absent")

type credentialVault interface {
	Read() ([]byte, error)
	Write([]byte) error
	Delete() error
}

type authPair struct {
	Token             string `json:"token"`
	RefreshToken      string `json:"refreshToken"`
	FamilyID          string `json:"familyId"`
	RefreshGeneration string `json:"refreshGeneration"`
	DeviceID          string `json:"deviceId"`
	RestoreEpoch      string `json:"restoreEpoch"`
	SourceContextID   string `json:"sourceContextId"`
	AccessExpiresAt   string `json:"accessExpiresAt"`
	IdleExpiresAt     string `json:"idleExpiresAt"`
	AbsoluteExpiresAt string `json:"absoluteExpiresAt"`
	StoreGeneration   string `json:"storeGeneration,omitempty"`
	MessageStore      string `json:"messageStore,omitempty"`
	User              struct {
		Admin    bool   `json:"admin,omitempty"`
		ID       string `json:"id"`
		Username string `json:"username"`
	} `json:"user"`
}

// This structure is the only authentication data allowed in ordinary SQLite.
type authState struct {
	Status            string       `json:"status"`
	UserID            string       `json:"userId,omitempty"`
	FamilyID          string       `json:"familyId,omitempty"`
	DeviceID          string       `json:"deviceId,omitempty"`
	RefreshGeneration string       `json:"refreshGeneration,omitempty"`
	RefreshRequestID  string       `json:"refreshRequestId,omitempty"`
	InitialRequestID  string       `json:"initialRequestId,omitempty"`
	Pending           []authIntent `json:"pending,omitempty"`
	StoreGeneration   string       `json:"storeGeneration,omitempty"`
	MessageStore      string       `json:"messageStore,omitempty"`
}

type authIntent struct {
	Mode               string   `json:"mode"`
	Username           string   `json:"username"`
	RequestID          string   `json:"requestId"`
	DeviceName         string   `json:"deviceName"`
	PreviousFamilyID   string   `json:"previousFamilyId,omitempty"`
	PreviousRequestID  string   `json:"previousRequestId,omitempty"`
	PreviousRequestIDs []string `json:"previousRequestIds,omitempty"`
	DeliveryExpired    bool     `json:"deliveryExpired,omitempty"`
}

type authManager struct {
	mu                  sync.Mutex
	c                   *client
	db                  *sql.DB
	vault               credentialVault
	release             func()
	state               authState
	pair                authPair
	username            string
	profile             string
	root                string
	temporary           bool
	confirmWithPassword bool
	refresh             bool
	chain               bool
}

func confirmTemporarySession(reader *bufio.Reader) error {
	answer, err := promptLine(reader, tr(
		"系统凭据库不可用。仅本次使用，退出后需重新登录。输入 是 或 yes 确认：",
		"System credential storage unavailable. Use this process only and reauthenticate next time? Type yes: ",
	))
	if err != nil {
		return err
	}
	if answer != "是" && answer != "yes" {
		return errors.New(tr("已取消临时登录", "temporary session not selected"))
	}
	return nil
}

func openAuthManager(c *client, root, profile, username string, refresh, chain bool, reader *bufio.Reader, interactive bool) (*authManager, error) {
	username = strings.TrimSpace(username)
	if username == "" {
		return nil, errors.New(tr("请输入用户名", "username required"))
	}
	directory := filepath.Join(root, "JobsIM", "CLI", "Authentication", profile, fingerprint(username))
	if err := os.MkdirAll(directory, 0700); err != nil {
		return nil, err
	}
	release, err := localprofile.LockAuthDirectory(directory)
	if err != nil {
		return nil, err
	}
	m := &authManager{c: c, root: root, profile: profile, username: username, refresh: refresh, chain: chain, release: release}
	failed := true
	defer func() {
		if failed {
			m.close()
		}
	}()
	path := filepath.Join(directory, "authentication.sqlite")
	if info, err := os.Lstat(path); err == nil && (!info.Mode().IsRegular() || info.Mode()&os.ModeSymlink != 0) {
		return nil, errors.New(tr("登录状态只能保存在私有的普通文件中", "authentication state must be a private regular file"))
	}
	f, err := os.OpenFile(path, os.O_CREATE|os.O_RDWR, 0600)
	if err != nil {
		return nil, err
	}
	if err = f.Close(); err != nil {
		return nil, err
	}
	uri := url.URL{Scheme: "file", Path: filepath.ToSlash(path)}
	q := uri.Query()
	for _, value := range []string{"busy_timeout(5000)", "journal_mode(WAL)", "synchronous(FULL)"} {
		q.Add("_pragma", value)
	}
	uri.RawQuery = q.Encode()
	m.db, err = sql.Open("sqlite", uri.String())
	if err != nil {
		return nil, err
	}
	m.db.SetMaxOpenConns(1)
	var mode string
	var synchronous int
	if m.db.QueryRow("PRAGMA journal_mode").Scan(&mode) != nil || m.db.QueryRow("PRAGMA synchronous").Scan(&synchronous) != nil || mode != "wal" || synchronous != 2 {
		return nil, errors.New(tr("无法可靠保存本机登录状态", "durable authentication metadata storage unavailable"))
	}
	if _, err = m.db.Exec("CREATE TABLE IF NOT EXISTS authentication_state(singleton INTEGER PRIMARY KEY CHECK(singleton=1),payload TEXT NOT NULL)"); err != nil {
		return nil, err
	}
	var raw string
	err = m.db.QueryRow("SELECT payload FROM authentication_state WHERE singleton=1").Scan(&raw)
	if err == nil {
		if json.Unmarshal([]byte(raw), &m.state) != nil {
			return nil, errors.New(tr("本机登录记录已损坏，已保留原文件", "authentication metadata damaged; original retained"))
		}
	} else if err != sql.ErrNoRows {
		return nil, err
	}
	if err = m.ownDeletionRestoreGate(); err != nil {
		return nil, err
	}
	if err = m.passwordChangeRestoreGate(); err != nil {
		return nil, err
	}
	m.vault, err = openCredentialVault(fingerprint(profile + ":" + username + ":personal"))
	if err == nil {
		probe, readErr := m.vault.Read()
		if errors.Is(readErr, errVaultNotFound) {
			// A missing readable item does not prove the store accepts writes.
			err = m.vault.Write([]byte("JobsIM nonsecret availability probe"))
			if err == nil {
				err = m.vault.Delete()
			}
		} else if readErr == nil {
			err = m.vault.Write(probe)
		} else {
			err = readErr
		}
		erase(probe)
	}
	if err != nil {
		if !errors.Is(err, errVaultUnavailable) {
			return nil, err
		}
		if !term.IsTerminal(int(os.Stdin.Fd())) {
			return nil, errors.New(tr("系统凭据库不可用，请在交互终端登录", "system credentials unavailable; unattended login is refused"))
		}
		// In the account menu a temporary session is selected when the user
		// submits a non-empty password after the notice in authenticate.
		if interactive && isConsole() {
			m.confirmWithPassword = true
		} else if err = confirmTemporarySession(reader); err != nil {
			return nil, err
		}
		m.temporary = true
	}
	failed = false
	return m, nil
}

func (m *authManager) close() {
	m.pair = authPair{}
	if m.db != nil {
		m.db.Close()
	}
	if m.release != nil {
		m.release()
	}
}

func (m *authManager) persist() error {
	raw, err := json.Marshal(m.state)
	if err != nil {
		return err
	}
	_, err = m.db.Exec("INSERT INTO authentication_state(singleton,payload) VALUES(1,?) ON CONFLICT(singleton) DO UPDATE SET payload=excluded.payload", string(raw))
	return err
}

func (m *authManager) validPair(pair authPair) bool {
	if pair.Token == "" || pair.User.ID == "" || pair.User.Username != m.username || pair.DeviceID == "" || pair.RestoreEpoch != m.c.epoch {
		return false
	}
	if !m.refresh {
		return pair.RefreshToken == ""
	}
	if pair.RefreshToken == "" || pair.FamilyID == "" || !decimal.MatchString(pair.RefreshGeneration) || pair.SourceContextID != "personal" {
		return false
	}
	for _, value := range []string{pair.AccessExpiresAt, pair.IdleExpiresAt, pair.AbsoluteExpiresAt} {
		deadline, err := time.Parse(time.RFC3339Nano, value)
		if err != nil || deadline.Location() != time.UTC {
			return false
		}
	}
	return true
}

func (m *authManager) publish(pair authPair) {
	m.pair = pair
	m.c.token, m.c.user, m.c.serverDevice = pair.Token, pair.User.ID, pair.DeviceID
}

func (m *authManager) accept(pair authPair, initial string) error {
	if !m.validPair(pair) {
		return errors.New(tr("服务器返回的认证信息不完整，已保留原请求供核对", "authentication response is incomplete; original intent remains unknown"))
	}
	if m.state.FamilyID == pair.FamilyID && m.state.DeviceID == pair.DeviceID {
		pair.StoreGeneration, pair.MessageStore = m.state.StoreGeneration, m.state.MessageStore
	}
	if !m.temporary {
		raw, err := json.Marshal(pair)
		if err != nil {
			return err
		}
		err = m.vault.Write(raw)
		erase(raw)
		if err != nil {
			return errors.New(tr("无法更新系统凭据，原认证结果待核对", "secure credential replacement failed; original result remains unknown"))
		}
	}
	previous := m.state
	m.state = authState{Status: "active", UserID: pair.User.ID, FamilyID: pair.FamilyID, DeviceID: pair.DeviceID, RefreshGeneration: pair.RefreshGeneration, InitialRequestID: initial, StoreGeneration: pair.StoreGeneration, MessageStore: pair.MessageStore}
	if err := m.persist(); err != nil {
		m.state = previous
		return errors.New(tr("登录状态保存失败，已保留待核对的请求", "authentication handoff failed; protected unknown marker retained"))
	}
	m.publish(pair)
	return nil
}

func (m *authManager) restore() (bool, error) {
	if err := m.ownDeletionRestoreGate(); err != nil {
		return false, err
	}
	if err := m.passwordChangeRestoreGate(); err != nil {
		return false, err
	}
	if m.temporary || m.state.Status != "active" || len(m.state.Pending) > 0 {
		return false, nil
	}
	raw, err := m.vault.Read()
	if errors.Is(err, errVaultNotFound) {
		return false, nil
	}
	if err != nil {
		return false, errors.New(tr("无法读取系统凭据，请解锁系统凭据库再试", "system credential entry cannot be read; retain protected state and unlock the system store"))
	}
	defer erase(raw)
	var pair authPair
	if json.Unmarshal(raw, &pair) != nil || !m.validPair(pair) || pair.FamilyID != m.state.FamilyID || pair.DeviceID != m.state.DeviceID || pair.RefreshGeneration != m.state.RefreshGeneration {
		m.state.Status = "reauth_required"
		return false, m.persist()
	}
	if !m.existingStoreMatches(pair) {
		m.state.Status = "reauth_required"
		return false, m.persist()
	}
	m.publish(pair)
	var context authPair
	if err := m.c.call("GET", "/api/auth/context", nil, &context); err != nil {
		var api *apiFailure
		if !errors.As(err, &api) || api.Status != 401 {
			return false, err
		}
		m.pair = authPair{}
		m.c.token = ""
		m.state.Status = "reauth_required"
		return false, m.persist()
	}
	if context.FamilyID != m.pair.FamilyID || context.DeviceID != m.pair.DeviceID || context.User.ID != m.pair.User.ID || context.RestoreEpoch != m.c.epoch {
		return false, errors.New(tr("登录身份已变更，未打开本地消息库", "authenticated context changed; no local namespace opened"))
	}
	return true, nil
}

func (m *authManager) existingStoreMatches(pair authPair) bool {
	if m.state.MessageStore == "" || m.state.StoreGeneration == "" || pair.MessageStore != m.state.MessageStore || pair.StoreGeneration != m.state.StoreGeneration || filepath.IsAbs(pair.MessageStore) || filepath.Clean(pair.MessageStore) != pair.MessageStore {
		return false
	}
	base := filepath.Join(m.root, "JobsIM", "CLI", m.profile)
	path := filepath.Join(base, pair.MessageStore)
	relative, err := filepath.Rel(base, path)
	if err != nil || strings.HasPrefix(relative, ".."+string(filepath.Separator)) || relative == ".." {
		return false
	}
	info, err := os.Lstat(path)
	if err != nil || !info.Mode().IsRegular() {
		return false
	}
	u := url.URL{Scheme: "file", Path: filepath.ToSlash(path)}
	db, err := sql.Open("sqlite", u.String()+"?mode=ro&_pragma=busy_timeout(5000)")
	if err != nil {
		return false
	}
	defer db.Close()
	var raw, epoch string
	var retired int
	if db.QueryRow("SELECT value FROM metadata WHERE key='identity'").Scan(&raw) != nil || db.QueryRow("SELECT value FROM metadata WHERE key='epoch'").Scan(&epoch) != nil || db.QueryRow("SELECT count(*) FROM metadata WHERE key='auth_retired' AND value='1'").Scan(&retired) != nil || retired != 0 || epoch != m.c.epoch {
		return false
	}
	var identity localIdentity
	return json.Unmarshal([]byte(raw), &identity) == nil && identity.ConnectionProfile == m.profile && identity.DeploymentID == m.c.deployment && identity.UserID == pair.User.ID && identity.DeviceID == pair.DeviceID && identity.Space == "personal" && identity.StoreGeneration == pair.StoreGeneration
}

func (m *authManager) bindMessageStore(relative, generation string) error {
	m.mu.Lock()
	defer m.mu.Unlock()
	pair := m.pair
	pair.MessageStore, pair.StoreGeneration = relative, generation
	if !m.temporary {
		raw, err := json.Marshal(pair)
		if err != nil {
			return err
		}
		err = m.vault.Write(raw)
		erase(raw)
		if err != nil {
			return errors.New(tr("无法绑定本地消息库，本机登录尚未生效", "secure local-store binding failed; authentication remains unactivated locally"))
		}
	}
	m.state.MessageStore, m.state.StoreGeneration = relative, generation
	if err := m.persist(); err != nil {
		return err
	}
	m.publish(pair)
	return nil
}

func appendAuthKey(keys []string, key string) []string {
	if key == "" {
		return keys
	}
	for _, existing := range keys {
		if existing == key {
			return keys
		}
	}
	return append(keys, key)
}

// Older clients persisted even a rejected login. Only a lone, unbound
// login for this username may coexist with a new registration.
func (m *authManager) hasOnlyPendingLogin() bool {
	s := m.state
	if s.Status != "initial_pending" || len(s.Pending) != 1 || s.UserID != "" ||
		s.FamilyID != "" || s.DeviceID != "" || s.InitialRequestID != "" || s.RefreshRequestID != "" {
		return false
	}
	login := s.Pending[0]
	return login.Mode == "login" && login.Username == m.username && login.RequestID != "" &&
		!login.DeliveryExpired && login.PreviousFamilyID == "" && login.PreviousRequestID == "" &&
		len(login.PreviousRequestIDs) == 0
}

func (m *authManager) prepareInitial(mode string) (authIntent, error) {
	if len(m.state.Pending) > 0 && mode != "reauthenticate" {
		last := m.state.Pending[len(m.state.Pending)-1]
		if mode == "login" && last.Mode == "register" {
			return authIntent{}, errors.New(tr("上次注册结果待核对，请选择注册并使用原密码重试", "Previous registration pending. Retry register with its original proof."))
		}
		if mode != "register" || last.Mode == "register" {
			return last, nil
		}
		if !m.hasOnlyPendingLogin() {
			return authIntent{}, errors.New(tr("上次登录结果待核对，请先选择登录重试，或选择重新验证身份", "Previous sign-in pending. Retry login or choose reauthenticate first."))
		}
	}
	intent := authIntent{Mode: mode, Username: m.username, RequestID: id(), DeviceName: "JobsIM CLI"}
	// Registration keeps the login in local history but must not send its
	// ID, credentials or retirement fields to the registration endpoint.
	if len(m.state.Pending) > 0 && mode == "reauthenticate" {
		last := m.state.Pending[len(m.state.Pending)-1]
		if last.Mode == "register" && !last.DeliveryExpired && m.state.FamilyID == "" {
			return intent, errors.New(tr("上次注册结果待核对，请使用原密码继续注册。服务器确认交付过期后才能重新验证身份", "unknown registration must continue its original ID until the server confirms delivery expiry; local elapsed time proves nothing"))
		}
		var keys []string
		for _, previous := range m.state.Pending {
			for _, key := range previous.PreviousRequestIDs {
				keys = appendAuthKey(keys, key)
			}
			keys = appendAuthKey(keys, previous.PreviousRequestID)
			keys = appendAuthKey(keys, previous.RequestID)
		}
		if len(keys) > 64 || len(keys) > 1 && !m.chain {
			return intent, errors.New(tr("服务器无法确认全部待处理的登录记录，请按原方式重试", "server does not prove this complete authentication retirement chain; continue the original intent"))
		}
		intent.Mode, intent.PreviousRequestIDs = "reauthenticate", keys
		intent.PreviousRequestID = keys[len(keys)-1]
	}
	if m.state.FamilyID != "" && mode != "register" {
		intent.Mode, intent.PreviousFamilyID = "reauthenticate", m.state.FamilyID
	}
	if intent.Mode == "reauthenticate" && intent.PreviousFamilyID == "" && len(intent.PreviousRequestIDs) == 0 {
		return intent, errors.New(tr("本机没有需要重新验证身份的会话，请选择登录", "no original family or unknown initial intent is recorded; use login"))
	}
	previous := m.state
	m.state.Pending = append(m.state.Pending, intent)
	m.state.Status = "initial_pending"
	if err := m.persist(); err != nil {
		m.state = previous
		return intent, err
	}
	return intent, nil
}

// Only explicit pre-issuance rejections may undo a new intent. Transport errors,
// an undecodable response and an expired delivery must retain the original ID.
func initialAuthRejected(api *apiFailure) bool {
	switch api.Status {
	case 400:
		return oneOf(api.Code, "INVALID_USERNAME", "INVALID_PASSWORD", "WEAK_PASSWORD", "RESERVED_USERNAME", "CONTACT_BINDING_CODE_INVALID", "CAPTCHA_INVALID")
	case 401:
		return oneOf(api.Code, "INVALID_CREDENTIALS", "USERNAME_NOT_FOUND", "INCORRECT_PASSWORD")
	case 403:
		return oneOf(api.Code, "FEATURE_DISABLED", "MFA_REQUIRED", "MFA_NOT_ENROLLED", "MFA_INVALID", "MFA_REPLAY")
	case 409:
		return oneOf(api.Code, "USERNAME_TAKEN", "USERNAME_RESERVED", "CONTACT_BINDING_UNAVAILABLE")
	case 429:
		return api.Code == "RATE_LIMITED"
	}
	return false
}

func (m *authManager) authenticate(mode string, reader *bufio.Reader) error {
	previous := m.state
	intent, err := m.prepareInitial(mode)
	if err != nil {
		return err
	}
	cancelInitial := func(cause error) error {
		if len(previous.Pending) == len(m.state.Pending) {
			return cause
		}
		pending := m.state
		m.state = previous
		if saveErr := m.persist(); saveErr != nil {
			m.state = pending
			return fmt.Errorf(tr("无法恢复原登录记录，请先核对本机状态。%w", "Cannot restore previous sign-in state: %w"), saveErr)
		}
		return cause
	}
	var capability struct {
		DeploymentID    string         `json:"deploymentId"`
		RestoreEpoch    string         `json:"restoreEpoch"`
		PasswordMinimum passwordPolicy `json:"registrationPasswordMinimum"`
		Features        struct {
			Refresh bool `json:"auth_refresh"`
			Chain   bool `json:"auth_retirement_chain"`
			Email   bool `json:"email_otp"`
			SMS     bool `json:"sms_otp"`
			Captcha bool `json:"registration_captcha"`
		} `json:"features"`
	}
	if err = m.c.callWithToken("GET", "/api/bootstrap", nil, &capability, ""); err != nil {
		return cancelInitial(err)
	}
	if capability.DeploymentID != m.c.deployment || capability.RestoreEpoch != m.c.epoch || m.refresh && !capability.Features.Refresh || len(intent.PreviousRequestIDs) > 1 && !capability.Features.Chain {
		return cancelInitial(errors.New(tr("服务器的认证环境或会话撤销能力已变更，请核对连接后再试", "server no longer proves the original authentication context or complete retirement protocol; original intent retained")))
	}
	passwordPrompt := tr("密码：", "Password: ")
	if chinese() && intent.Mode == "register" {
		if len(previous.Pending) == len(m.state.Pending) {
			passwordPrompt = "请重新输入上次注册时的密码："
		} else {
			passwordPrompt = "请设置注册密码："
			notice(fmt.Sprintf("注册密码至少需要 %d 个字符。", capability.PasswordMinimum.minimum(false)))
		}
	}
	if m.confirmWithPassword {
		if intent.Mode == "register" {
			notice(tr("注册成功后账号会保留在服务器。", "Your account will remain on the server."))
		}
		notice(tr("输入密码并回车即选择仅本次登录，退出后需重新登录。输入不回显，留空取消。",
			"Enter a password to sign in for this session only. Sign in again after exit. Input is hidden. Leave blank to cancel."))
	}
	password, err := secretInput(reader, passwordPrompt)
	if err != nil {
		return cancelInitial(err)
	}
	defer erase(password)
	if len(password) == 0 {
		return cancelInitial(errors.New(tr("没有输入密码，已取消", "No password entered, canceled")))
	}
	payload := map[string]any{"username": intent.Username, "password": string(password), "requestId": intent.RequestID, "deviceName": intent.DeviceName}
	if intent.Mode == "register" && isConsole() && len(previous.Pending) != len(m.state.Pending) {
		confirm, e := secretInput(reader, tr("确认注册密码：", "Confirm registration password: "))
		if e != nil {
			return cancelInitial(e)
		}
		valid := validContactPassword(password, confirm, capability.PasswordMinimum.minimum(false))
		erase(confirm)
		if !valid {
			return cancelInitial(errors.New(tr("密码长度不符、过于常见或两次输入不一致", "Passwords do not meet the requirements or differ")))
		}
	}
	if intent.Mode == "register" && capability.Features.Captcha {
		if err = m.c.readCaptcha(reader, payload); err != nil {
			return cancelInitial(err)
		}
		defer delete(payload, "captchaCode")
	}
	if intent.PreviousFamilyID != "" {
		payload["previousFamilyId"] = intent.PreviousFamilyID
	}
	if intent.PreviousRequestID != "" {
		payload["previousRequestId"] = intent.PreviousRequestID
	}
	if len(intent.PreviousRequestIDs) > 0 {
		payload["previousRequestIds"] = intent.PreviousRequestIDs
	}
	defer delete(payload, "password")
	var pair authPair
	err = m.c.callWithToken("POST", "/api/auth/"+intent.Mode, payload, &pair, "")
	var api *apiFailure
	if errors.As(err, &api) && api.Code == "MFA_REQUIRED" {
		otp, readErr := secretInput(reader, tr("验证器动态码：", "Authenticator code: "))
		if readErr != nil {
			return cancelInitial(readErr)
		}
		payload["otp"] = string(otp)
		err = m.c.callWithToken("POST", "/api/auth/"+intent.Mode, payload, &pair, "")
		erase(otp)
		delete(payload, "otp")
	}
	if err != nil {
		if errors.As(err, &api) && initialAuthRejected(api) {
			return cancelInitial(err)
		}
		if errors.As(err, &api) && api.Code == "DELIVERY_EXPIRED" {
			m.state.Pending[len(m.state.Pending)-1].DeliveryExpired = true
			if persistErr := m.persist(); persistErr != nil {
				return persistErr
			}
		}
		return fmt.Errorf(tr("%w。已保留原认证请求，请使用原凭据重试或选择重新验证身份", "%w; original authentication intent retained; use its original proof or explicit reauthenticate"), err)
	}
	if err = m.accept(pair, intent.RequestID); err != nil {
		return err
	}
	if intent.Mode == "register" && isConsole() && (capability.Features.Email || capability.Features.SMS) {
		if err = m.c.offerBinding(capability.Features.Email, capability.Features.SMS); err != nil {
			reportError(errorText(err))
		}
	}
	return nil
}

func (m *authManager) snapshot() (authPair, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	if m.state.Status != "active" || m.pair.Token == "" {
		return authPair{}, errors.New(tr("当前会话已停止，请重新验证身份并撤销待核对的旧会话", "authentication is stopped; verify the account and retire the original unknown family"))
	}
	return m.pair, nil
}

func (m *authManager) rotate(original authPair) (authPair, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	if m.state.Status != "active" || m.pair.FamilyID != original.FamilyID || m.pair.DeviceID != original.DeviceID || m.pair.User.ID != original.User.ID {
		return authPair{}, errors.New(tr("原登录会话已失效", "original authentication context is no longer active"))
	}
	if m.pair.RefreshGeneration != original.RefreshGeneration {
		return m.pair, nil
	}
	if !m.refresh || original.RefreshToken == "" {
		return authPair{}, errors.New(tr("当前服务器或会话不支持刷新，请重新登录", "this server/session has no refresh protocol; authenticate again"))
	}
	m.state.Status, m.state.RefreshRequestID = "refresh_unknown", id()
	if err := m.persist(); err != nil {
		return authPair{}, err
	}
	body := map[string]string{"requestId": m.state.RefreshRequestID, "refreshToken": original.RefreshToken, "familyId": original.FamilyID, "refreshGeneration": original.RefreshGeneration}
	var fresh authPair
	if err := m.c.callWithToken("POST", "/api/auth/refresh", body, &fresh, ""); err != nil {
		m.pair = authPair{}
		m.c.token = ""
		return authPair{}, fmt.Errorf(tr("%w。会话刷新已停止，旧刷新凭据不会再次使用", "%w; refresh outcome is stopped, old refresh credential will not be reused"), err)
	}
	next, ok := new(big.Int).SetString(original.RefreshGeneration, 10)
	if !ok {
		return authPair{}, errors.New(tr("原会话的刷新版本无效", "original refresh generation invalid"))
	}
	next.Add(next, big.NewInt(1))
	if !m.validPair(fresh) || fresh.FamilyID != original.FamilyID || fresh.DeviceID != original.DeviceID || fresh.User.ID != original.User.ID || fresh.RefreshGeneration != next.String() || fresh.AbsoluteExpiresAt != original.AbsoluteExpiresAt {
		m.pair, m.c.token = authPair{}, ""
		return authPair{}, errors.New(tr("刷新结果与原身份或期限不一致，请重新验证身份", "refresh response changed the original identity or deadline; outcome remains unknown"))
	}
	if err := m.accept(fresh, m.state.InitialRequestID); err != nil {
		m.pair, m.c.token = authPair{}, ""
		return authPair{}, err
	}
	return fresh, nil
}

func (m *authManager) logout() error {
	m.mu.Lock()
	defer m.mu.Unlock()
	if (m.state.Status == "signed_out" || m.state.Status == "password_changed" || m.state.Status == "account_deletion_stopped" || m.state.Status == "account_deletion_unknown") && m.pair.Token == "" {
		return nil
	}
	original := m.pair
	m.state.Status = "logout_pending"
	persistErr := m.persist()
	m.pair, m.c.token = authPair{}, ""
	var deleteErr error
	if m.vault != nil && !m.temporary {
		deleteErr = m.vault.Delete()
	}
	if original.Token == "" {
		if persistErr != nil {
			return errors.New(tr("本机凭据已停用，本地撤销记录及服务器退出结果仍待核对", "local credentials stopped; durable revocation record and server completion remain unconfirmed"))
		}
		return errors.New(tr("原会话仍待验证并撤销", "original family remains pending verified revocation"))
	}
	err := m.c.callWithToken("POST", "/api/auth/logout", map[string]string{}, nil, original.Token)
	if err == nil {
		m.state.Status = "signed_out"
		if persistErr := m.persist(); persistErr != nil {
			return persistErr
		}
	}
	if deleteErr != nil {
		return errors.New(tr("本机会话已停止，系统凭据未能删除，请重试", "local session stopped; system credential deletion requires retry"))
	}
	if persistErr != nil {
		return errors.New(tr("运行时及系统凭据已清除，本机撤销记录未能更新", "runtime and system credentials cleared; durable revocation record could not be updated"))
	}
	return err
}

func (c *client) call(method, path string, body any, out any) error {
	stamp, guardErr := c.syncHTTPGuard(method, path)
	if guardErr != nil {
		return guardErr
	}
	var observed json.RawMessage
	target := out
	observe := c.store != nil && syncProtectedPath(method, path) && !strings.HasSuffix(path, "/message-results")
	if observe {
		target = &observed
	}
	finish := func(e error) error {
		if e != nil {
			var api *apiFailure
			if c.store != nil && errors.As(e, &api) && (api.Status == 401 || api.Code == "RESTORE_EPOCH_CHANGED" || api.Code == "DEPLOYMENT_CHANGED") {
				retireErr := c.store.retireSyncIdentity("SYNC_REAUTH_REQUIRED")
				c.lookup = nil
				c.token = ""
				if retireErr != nil {
					return fmt.Errorf(tr("%w。停用本机旧身份失败，%v", "%w; retiring local identity failed: %v"), e, retireErr)
				}
			}
			return e
		}
		if observe {
			if e = c.observeMessageGlobals(method, path, body, observed); e != nil {
				return e
			}
			if out != nil && len(observed) != 0 {
				return syncDecode(observed, out)
			}
		}
		return nil
	}
	if c.auth == nil {
		err := c.callWithToken(method, path, body, target, c.token)
		if guardErr := c.syncHTTPAfter(stamp); guardErr != nil {
			return guardErr
		}
		return finish(err)
	}
	original, err := c.auth.snapshot()
	if err != nil {
		return err
	}
	var frozen any
	if body != nil {
		raw, err := json.Marshal(body)
		if err != nil {
			return err
		}
		frozen = json.RawMessage(raw)
	}
	err = c.callWithToken(method, path, frozen, target, original.Token)
	if guardErr := c.syncHTTPAfter(stamp); guardErr != nil {
		return guardErr
	}
	if !c.auth.owns(original) {
		return errors.New(tr("原会话已停止，已忽略迟到的响应", "late response belongs to a stopped authentication context"))
	}
	var api *apiFailure
	if !errors.As(err, &api) || api.Status != 401 || api.Code != "ACCESS_EXPIRED" {
		return finish(err)
	}
	fresh, err := c.auth.rotate(original)
	if err != nil {
		return err
	}
	err = c.callWithToken(method, path, frozen, target, fresh.Token)
	if guardErr := c.syncHTTPAfter(stamp); guardErr != nil {
		return guardErr
	}
	if !c.auth.owns(fresh) {
		return errors.New(tr("原会话已停止，已忽略迟到的重试响应", "late retried response belongs to a stopped authentication context"))
	}
	return finish(err)
}

func (m *authManager) owns(original authPair) bool {
	m.mu.Lock()
	defer m.mu.Unlock()
	return m.state.Status == "active" && m.pair.FamilyID == original.FamilyID && m.pair.DeviceID == original.DeviceID && m.pair.User.ID == original.User.ID
}

// Body bytes are replayed only after an authenticated ACCESS_EXPIRED rejection.
// A transport failure remains unknown and never enters this replay path.
func (c *client) authenticatedResponse(method, path, contentType string, body []byte, timeout time.Duration) (*http.Response, error) {
	return c.authenticatedDownloadResponse(method, path, contentType, body, timeout, "")
}

// Short export tickets stay in this request header and in memory only.
func (c *client) authenticatedDownloadResponse(method, path, contentType string, body []byte, timeout time.Duration, downloadToken string) (*http.Response, error) {
	var token string
	var original authPair
	var err error
	if c.auth != nil {
		original, err = c.auth.snapshot()
		if err != nil {
			return nil, err
		}
		token = original.Token
	} else {
		token = c.token
	}
	request := func(token string) (*http.Response, error) {
		r, err := http.NewRequest(method, c.base+path, bytes.NewReader(body))
		if err != nil {
			return nil, err
		}
		r.Header.Set("Authorization", "Bearer "+token)
		if downloadToken != "" {
			r.Header.Set("X-JobsIM-Download-Token", downloadToken)
		}
		if contentType != "" {
			r.Header.Set("Content-Type", contentType)
		}
		transport := *c.http
		transport.Timeout = timeout
		if downloadToken != "" {
			transport.CheckRedirect = func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }
		}
		return transport.Do(r)
	}
	response, err := request(token)
	if err != nil || c.auth == nil {
		return response, err
	}
	if !c.auth.owns(original) {
		response.Body.Close()
		return nil, errors.New(tr("原会话已停止，已忽略迟到的媒体响应", "late media response belongs to a stopped authentication context"))
	}
	if response.StatusCode != 401 {
		return response, nil
	}
	raw, readErr := readLimited(response.Body, 1<<20)
	response.Body.Close()
	var rejection struct {
		Error struct {
			Code string `json:"code"`
		} `json:"error"`
	}
	if readErr != nil || json.Unmarshal(raw, &rejection) != nil || rejection.Error.Code != "ACCESS_EXPIRED" {
		return nil, errors.New(tr("媒体授权失败，未重试原操作", "media authorization rejected; original operation is not replayed"))
	}
	fresh, err := c.auth.rotate(original)
	if err != nil {
		return nil, err
	}
	response, err = request(fresh.Token)
	if err == nil && !c.auth.owns(fresh) {
		response.Body.Close()
		return nil, errors.New(tr("原会话已停止，已忽略迟到的媒体重试响应", "late media retry belongs to a stopped authentication context"))
	}
	return response, err
}

func freezePreviousCLIStores(root, origin, profile, deployment, user, device, epoch string) error {
	for _, bucket := range []string{profile, fingerprint(origin)} {
		base := filepath.Join(root, "JobsIM", "CLI", bucket)
		entries, err := os.ReadDir(base)
		if os.IsNotExist(err) {
			continue
		}
		if err != nil {
			return err
		}
		for _, entry := range entries {
			if !entry.IsDir() || entry.Type()&os.ModeSymlink != 0 {
				continue
			}
			path := filepath.Join(base, entry.Name(), "client.sqlite")
			info, err := os.Lstat(path)
			if os.IsNotExist(err) {
				continue
			}
			if err != nil || !info.Mode().IsRegular() {
				return errors.New(tr("旧版客户端数据库不是私有的普通文件", "old CLI store is not a regular private file"))
			}
			u := url.URL{Scheme: "file", Path: filepath.ToSlash(path)}
			db, err := sql.Open("sqlite", u.String()+"?_pragma=busy_timeout(5000)&_pragma=journal_mode(WAL)&_pragma=synchronous(FULL)")
			if err != nil {
				return err
			}
			err = freezePreviousCLIStore(db, deployment, user, device, epoch)
			db.Close()
			if err != nil {
				return err
			}
		}
	}
	return nil
}

func freezePreviousCLIStore(db *sql.DB, deployment, user, device, epoch string) error {
	tx, err := db.Begin()
	if err != nil {
		return err
	}
	defer tx.Rollback()
	var raw, previousEpoch string
	if tx.QueryRow("SELECT value FROM metadata WHERE key='identity'").Scan(&raw) != nil || tx.QueryRow("SELECT value FROM metadata WHERE key='epoch'").Scan(&previousEpoch) != nil {
		return errors.New(tr("无法核对旧版客户端数据库的归属，已保留原数据", "old CLI namespace cannot be proved; original data retained"))
	}
	var identity localIdentity
	if json.Unmarshal([]byte(raw), &identity) != nil {
		return errors.New(tr("旧版客户端数据库的身份记录已损坏，已保留原数据", "old CLI namespace damaged; original retained"))
	}
	if identity.DeploymentID != deployment || identity.UserID != user || identity.Space != "personal" || identity.DeviceID == device && previousEpoch == epoch {
		return nil
	}
	if _, err = tx.Exec("INSERT INTO metadata(key,value) VALUES('auth_retired','1') ON CONFLICT(key) DO UPDATE SET value='1'"); err != nil {
		return err
	}
	columns, err := tx.Query("PRAGMA table_info(outbox)")
	if err != nil {
		return err
	}
	hasReason := false
	for columns.Next() {
		var ordinal, required, primary int
		var name, kind string
		var defaultValue any
		if err = columns.Scan(&ordinal, &name, &kind, &required, &defaultValue, &primary); err != nil {
			columns.Close()
			return err
		}
		hasReason = hasReason || name == "freeze_reason"
	}
	columns.Close()
	update := "UPDATE outbox SET state='frozen',updated_at=? WHERE state='pending'"
	if hasReason {
		update = "UPDATE outbox SET state='frozen',freeze_reason='AUTH_CONTEXT_CHANGED',updated_at=? WHERE state='pending'"
	}
	if _, err = tx.Exec(update, time.Now().UTC().Format(time.RFC3339Nano)); err != nil {
		return err
	}
	for _, table := range []string{"governance_operations", "announcement_operations"} {
		var present int
		if err = tx.QueryRow("SELECT count(*) FROM sqlite_master WHERE type='table' AND name=?", table).Scan(&present); err != nil {
			return err
		}
		if present > 0 {
			if _, err = tx.Exec("UPDATE "+table+" SET state='frozen',error_code='AUTH_CONTEXT_CHANGED',updated_at=? WHERE state='pending'", time.Now().UTC().Format(time.RFC3339Nano)); err != nil {
				return err
			}
		}
	}
	return tx.Commit()
}
