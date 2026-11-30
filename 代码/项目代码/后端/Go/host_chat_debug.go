package jobsim

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"time"
)

type hostChatDebugAccount struct {
	Username   string `json:"username"`
	Password   string `json:"password"`
	RegisterID string `json:"register_id"`
	UserID     string `json:"user_id,omitempty"`
	ContactID  string `json:"contact_id"`
}

type hostChatDebugPlan struct {
	DeploymentID string                          `json:"deployment_id"`
	Bearer       string                          `json:"bearer"`
	Accounts     map[string]hostChatDebugAccount `json:"accounts"`
}

// PrepareHostChatDebug seeds only the explicitly tagged, loopback debug instance.
func PrepareHostChatDebug(ctx context.Context, c Config, address, caFile string) (*HostChatConfig, error) {
	host, port, err := net.SplitHostPort(address)
	origin, originErr := url.Parse(c.PublicURL)
	if err != nil || host != "127.0.0.1" || port == "" || originErr != nil || origin.Scheme != "https" ||
		origin.Host != address || origin.User != nil || origin.Path != "" || origin.RawQuery != "" || origin.Fragment != "" || c.InsecureLoopback ||
		!c.LocalTestRegistration || c.HostChat != nil {
		return nil, fmt.Errorf("host chat debug requires an isolated TLS loopback instance")
	}
	stamp := filepath.Join(filepath.Dir(c.StateDir), "host-chat-debug-owner")
	marker, err := readPrivateHostChatDebugFile(stamp, 100)
	if err != nil || string(marker) != "jobsim-host-chat-debug-v1\n" {
		return nil, fmt.Errorf("host chat debug deployment marker is unavailable")
	}
	ca, err := os.Lstat(caFile)
	if err != nil || !ca.Mode().IsRegular() {
		return nil, fmt.Errorf("host chat debug requires its deployment CA")
	}

	planPath := filepath.Join(c.StateDir, "host-chat-debug.json")
	plan, err := loadHostChatDebugPlan(planPath, c.DeploymentID)
	if err != nil {
		return nil, err
	}
	client := &App{
		Config: c, Role: "gateway",
		Client: &http.Client{Timeout: 10 * time.Second},
	}
	config := &HostChatConfig{Bearer: plan.Bearer, Accounts: map[string]*hostChatAccount{}}
	for _, key := range []string{"customer", "admin", "customer2"} {
		account := plan.Accounts[key]
		session, err := client.debugHostSession(ctx, account)
		if err != nil {
			return nil, fmt.Errorf("host chat debug account setup failed for %s: %w", key, err)
		}
		account.UserID = session.User.ID
		plan.Accounts[key] = account
		if err := writePrivateHostChatJSON(planPath, plan); err != nil {
			return nil, err
		}
		config.Accounts[key] = &hostChatAccount{
			UserID: account.UserID, Username: account.Username, Password: account.Password, session: session,
		}
	}
	for _, customer := range []string{"customer", "customer2"} {
		err := client.debugHostPair(ctx, config.Accounts[customer], config.Accounts["admin"], plan.Accounts[customer].ContactID)
		if err != nil {
			return nil, fmt.Errorf("host chat debug contact setup failed for %s: %w", customer, err)
		}
	}
	handoff := map[string]string{"url": c.PublicURL, "caFile": caFile, "bearer": plan.Bearer, "deploymentId": c.DeploymentID}
	if err := writePrivateHostChatJSON(filepath.Join(c.StateDir, "host-chat-pending.json"), handoff); err != nil {
		return nil, err
	}
	return config, nil
}

func loadHostChatDebugPlan(path, deployment string) (hostChatDebugPlan, error) {
	var plan hostChatDebugPlan
	raw, err := readPrivateHostChatDebugFile(path, 1<<20)
	if errors.Is(err, os.ErrNotExist) {
		plan = hostChatDebugPlan{DeploymentID: deployment, Bearer: randomToken(40), Accounts: map[string]hostChatDebugAccount{}}
		for _, key := range []string{"customer", "admin", "customer2"} {
			plan.Accounts[key] = hostChatDebugAccount{
				Username: "debug_" + strings.ReplaceAll(newID()[:13], "-", ""),
				Password: randomToken(36), RegisterID: newID(), ContactID: newID(),
			}
		}
		return plan, writePrivateHostChatJSON(path, plan)
	}
	if err != nil {
		return plan, fmt.Errorf("host chat debug plan must be a private file")
	}
	if err := json.Unmarshal(raw, &plan); err != nil || plan.DeploymentID != deployment || len(plan.Bearer) < 32 || len(plan.Accounts) != 3 {
		return plan, fmt.Errorf("host chat debug plan does not match the current instance")
	}
	for _, key := range []string{"customer", "admin", "customer2"} {
		account := plan.Accounts[key]
		name, err := normalizeUsername(account.Username)
		if err != nil || name != account.Username || !strings.HasPrefix(name, "debug_") ||
			len(account.Password) < 32 || !validObjectID(account.RegisterID) || !validObjectID(account.ContactID) ||
			account.UserID != "" && !validObjectID(account.UserID) {
			return plan, fmt.Errorf("host chat debug plan has an invalid synthetic identity")
		}
	}
	return plan, nil
}

func readPrivateHostChatDebugFile(path string, limit int64) ([]byte, error) {
	info, err := os.Lstat(path)
	if err != nil {
		return nil, err
	}
	if !info.Mode().IsRegular() || info.Size() > limit {
		return nil, fmt.Errorf("host chat debug material must be a bounded regular file")
	}
	file, err := os.Open(path)
	if err != nil {
		return nil, err
	}
	defer file.Close()
	opened, err := file.Stat()
	if err != nil || !os.SameFile(info, opened) {
		return nil, fmt.Errorf("host chat debug material changed while opening")
	}
	private := opened.Mode().Perm()&0077 == 0
	if runtime.GOOS == "windows" {
		private = syncPrivateTokenFile(opened, file)
	}
	if !private {
		return nil, fmt.Errorf("host chat debug material lacks private ownership or permissions")
	}
	content, err := io.ReadAll(io.LimitReader(file, limit+1))
	if err == nil && int64(len(content)) > limit {
		return nil, fmt.Errorf("host chat debug material exceeds its size limit")
	}
	return content, err
}

func (a *App) debugHostSession(ctx context.Context, account hostChatDebugAccount) (authResult, error) {
	var session authResult
	body := map[string]string{
		"username": account.Username, "password": account.Password, "requestId": newID(), "deviceName": "JobsIM debug host",
	}
	err := a.hostChatJSON(ctx, "identity", "POST", "/api/auth/login", "", body, &session)
	var rejected *apiError
	if err != nil && account.UserID == "" && errors.As(err, &rejected) && rejected.Code == "INVALID_CREDENTIALS" {
		body["requestId"] = account.RegisterID
		err = a.hostChatJSON(ctx, "identity", "POST", "/api/auth/register", "", body, &session)
	}
	if err != nil {
		return authResult{}, err
	}
	if !validObjectID(session.User.ID) || session.User.Admin || session.User.Username != account.Username ||
		session.Token == "" || account.UserID != "" && account.UserID != session.User.ID {
		return authResult{}, fmt.Errorf("synthetic user identity mismatch")
	}
	return session, nil
}

func (a *App) debugHostPair(ctx context.Context, customer, coordinator *hostChatAccount, requestID string) error {
	var contacts struct {
		Items []User `json:"items"`
	}
	err := a.hostChatJSON(ctx, "directory", "GET", "/api/contacts", customer.session.Token, nil, &contacts)
	if err != nil {
		return err
	}
	for _, item := range contacts.Items {
		if item.ID == coordinator.UserID {
			return nil
		}
	}
	var request struct {
		ID string `json:"id"`
	}
	body := map[string]string{"userId": coordinator.UserID, "requestId": requestID}
	err = a.hostChatJSON(ctx, "directory", "POST", "/api/contacts/requests", customer.session.Token, body, &request)
	if err != nil {
		return err
	}
	if !validObjectID(request.ID) {
		return fmt.Errorf("debug contact request was not confirmed")
	}
	return a.hostChatJSON(ctx, "directory", "POST", "/api/contacts/requests/"+request.ID+"/accept", coordinator.session.Token, map[string]any{}, new(any))
}

func writePrivateHostChatJSON(path string, value any) error {
	file, err := os.CreateTemp(filepath.Dir(path), ".host-chat-debug-*")
	if err != nil {
		return err
	}
	defer os.Remove(file.Name())
	if err = json.NewEncoder(file).Encode(value); err == nil {
		err = file.Sync()
	}
	closeErr := file.Close()
	if err != nil {
		return err
	}
	if closeErr != nil {
		return closeErr
	}
	return os.Rename(file.Name(), path)
}
