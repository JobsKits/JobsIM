// Created by Jobs on 2026年12月6日，星期日.

package jobsim

import (
	"bytes"
	"crypto/aes"
	"crypto/cipher"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"time"
)

const deploymentAdminPrefillPath = "/api/admin/deployment-credentials"
const deploymentAdminPrefillLifetime = 5 * time.Minute

type deploymentAdminPrefillTicket struct {
	Origin    string `json:"origin"`
	ExpiresAt int64  `json:"expiresAt"`
	Payload   []byte `json:"payload"`
}

type deploymentAdminPrefillCredentials struct {
	Username string `json:"username"`
	Password string `json:"password"`
}

func deploymentAdminOrigin(value string) string {
	origin, err := url.Parse(value)
	if err != nil || origin.Scheme != "https" || origin.Hostname() == "" || origin.User != nil ||
		origin.Path != "" || origin.RawQuery != "" || origin.ForceQuery || origin.Fragment != "" {
		return ""
	}
	host := strings.ToLower(origin.Host)
	if origin.Port() == "443" {
		host = strings.TrimSuffix(host, ":443")
	}
	return "https://" + host
}

func deploymentAdminPrefillDir(stateDir string) string {
	return filepath.Join(stateDir, ".admin-prefill")
}

func deploymentAdminTicketName(secret []byte) string {
	digest := sha256.Sum256(secret)
	return hex.EncodeToString(digest[:]) + ".json"
}

func deploymentAdminTicketCipher(secret []byte) (cipher.AEAD, error) {
	block, err := aes.NewCipher(secret)
	if err != nil {
		return nil, err
	}
	return cipher.NewGCMWithRandomNonce(block)
}

func deploymentAdminPrefillDirPrivate(dir string) bool {
	info, err := os.Lstat(dir)
	return err == nil && info.IsDir() && (runtime.GOOS == "windows" || info.Mode().Perm()&0077 == 0)
}

// IssueDeploymentAdminPrefill grants one browser handoff for a locally verified administrator.
func IssueDeploymentAdminPrefill(stateDir, origin, username, password string) (string, error) {
	origin = deploymentAdminOrigin(origin)
	if !filepath.IsAbs(stateDir) || origin == "" || username == "" || password == "" {
		return "", fmt.Errorf("invalid deployment administrator prefill request")
	}
	dir := deploymentAdminPrefillDir(stateDir)
	if err := os.Mkdir(dir, 0700); err != nil && !os.IsExist(err) {
		return "", err
	}
	if !deploymentAdminPrefillDirPrivate(dir) {
		return "", fmt.Errorf("deployment administrator prefill directory is not private")
	}
	now := time.Now()
	if entries, err := os.ReadDir(dir); err == nil {
		for _, entry := range entries {
			name := entry.Name()
			if len(name) != 69 || (name[64:] != ".json" && name[64:] != ".used") || !entry.Type().IsRegular() {
				continue
			}
			if _, err := hex.DecodeString(name[:64]); err != nil {
				continue
			}
			if old, err := entry.Info(); err == nil && now.Sub(old.ModTime()) >= deploymentAdminPrefillLifetime {
				_ = os.Remove(filepath.Join(dir, name))
			}
		}
	}
	secret := make([]byte, 32)
	if _, err := rand.Read(secret); err != nil {
		return "", err
	}
	box, err := deploymentAdminTicketCipher(secret)
	if err != nil {
		return "", err
	}
	credentials, err := json.Marshal(deploymentAdminPrefillCredentials{Username: username, Password: password})
	if err != nil {
		return "", err
	}
	ticket := deploymentAdminPrefillTicket{
		Origin: origin, ExpiresAt: now.Add(deploymentAdminPrefillLifetime).Unix(),
		Payload: box.Seal(nil, nil, credentials, []byte(origin)),
	}
	path := filepath.Join(dir, deploymentAdminTicketName(secret))
	if err = writePrivateHostChatJSON(path, ticket); err != nil {
		return "", err
	}
	if _, err := readPrivateHostChatDebugFile(path, 2048); err != nil {
		_ = os.Remove(path)
		return "", err
	}
	return base64.RawURLEncoding.EncodeToString(secret), nil
}

func (a *App) redeemDeploymentAdminPrefill(w http.ResponseWriter, r *http.Request) error {
	w.Header().Set("Cache-Control", "no-store")
	if a.Config.adminTOTPRequired() {
		return fail(404, "NOT_FOUND", "Administrator prefill is available only in debug deployments")
	}
	origin := deploymentAdminOrigin(a.Config.PublicURL)
	if origin == "" || r.TLS == nil || deploymentAdminOrigin("https://"+r.Host) != origin ||
		r.Header.Get("Origin") != origin || r.Header.Get("X-JobsIM-Client") != "web" ||
		!strings.EqualFold(strings.TrimSpace(strings.SplitN(r.Header.Get("Content-Type"), ";", 2)[0]), "application/json") {
		return fail(403, "ADMIN_PREFILL_ORIGIN", "Administrator prefill requires the deployment origin")
	}
	var request struct {
		Token string `json:"token"`
	}
	content, err := io.ReadAll(http.MaxBytesReader(w, r.Body, 256))
	if err != nil {
		return fail(400, "ADMIN_PREFILL_INVALID", "Invalid administrator prefill request")
	}
	gone := fail(410, "ADMIN_PREFILL_UNAVAILABLE", "Administrator prefill is unavailable")
	if bytes.Equal(bytes.TrimSpace(content), []byte("{}")) {
		if !a.directDebugDeploymentAdminRequest(r) {
			return gone
		}
		if err := a.rpc(r.Context(), "identity", debugDeploymentAdminReady, struct{}{}, nil); err != nil {
			return err
		}
		respond(w, http.StatusOK, deploymentAdminPrefillCredentials{Username: debugDeploymentAdminUsername, Password: debugDeploymentAdminPassword})
		return nil
	}
	decoder := json.NewDecoder(bytes.NewReader(content))
	decoder.DisallowUnknownFields()
	if err := decoder.Decode(&request); err != nil || decoder.Decode(&struct{}{}) != io.EOF {
		return fail(400, "ADMIN_PREFILL_INVALID", "Invalid administrator prefill request")
	}
	secret, err := base64.RawURLEncoding.Strict().DecodeString(request.Token)
	if err != nil || len(secret) != 32 || len(request.Token) != 43 || !filepath.IsAbs(a.Config.StateDir) {
		return gone
	}
	dir := deploymentAdminPrefillDir(a.Config.StateDir)
	if !deploymentAdminPrefillDirPrivate(dir) {
		return gone
	}
	path := filepath.Join(dir, deploymentAdminTicketName(secret))
	raw, err := readPrivateHostChatDebugFile(path, 2048)
	if err != nil {
		return gone
	}
	var ticket deploymentAdminPrefillTicket
	if err := json.Unmarshal(raw, &ticket); err != nil || ticket.Origin != origin || time.Now().Unix() >= ticket.ExpiresAt {
		return gone
	}
	box, err := deploymentAdminTicketCipher(secret)
	if err != nil {
		return gone
	}
	plain, err := box.Open(nil, nil, ticket.Payload, []byte(origin))
	if err != nil {
		return gone
	}
	var credentials deploymentAdminPrefillCredentials
	if err := json.Unmarshal(plain, &credentials); err != nil || credentials.Username == "" || credentials.Password == "" {
		return gone
	}
	// Keep an exclusive claim until expiry, even if deletion is retried.
	claim, err := os.OpenFile(strings.TrimSuffix(path, ".json")+".used", os.O_CREATE|os.O_EXCL|os.O_WRONLY, 0600)
	if err != nil {
		return gone
	}
	if err := claim.Close(); err != nil {
		return gone
	}
	_ = os.Remove(path)
	if credentials.Username == debugDeploymentAdminUsername && a.directDebugDeploymentAdminRequest(r) {
		credentials.Password = debugDeploymentAdminPassword
	}
	respond(w, http.StatusOK, credentials)
	return nil
}
