package jobsim

import (
	"context"
	"crypto/hmac"
	"encoding/base64"
	"errors"
	"io/fs"
	"net"
	"net/http"
	"net/netip"
	"net/url"
	"path/filepath"
	"strconv"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
)

const (
	debugDeploymentAdminUsername = "admin"
	debugDeploymentAdminPassword = "Xf_IJd"
	debugDeploymentAdminProof    = "X-JobsIM-Debug-Admin-Proof"
	debugDeploymentAdminReady    = "/internal/deployment/debug-admin-ready"
)

// The fixed login is a convenience for the machine running a private debug listener.
func (a *App) directDebugDeploymentAdminRequest(r *http.Request) bool {
	if a.Config.DeploymentMode != "debug" || r.TLS == nil || r.Method != http.MethodPost ||
		r.Header.Get("X-JobsIM-Client") != "web" {
		return false
	}
	origin := deploymentAdminOrigin(a.Config.PublicURL)
	if origin == "" || r.Header.Get("Origin") != origin || deploymentAdminOrigin("https://"+r.Host) != origin {
		return false
	}
	site := r.Header.Get("Sec-Fetch-Site")
	if site != "" && site != "same-origin" {
		return false
	}
	for _, header := range []string{"CF-Connecting-IP", "CF-Ray", "Forwarded", "X-Forwarded-For", "X-Forwarded-Host", "X-Forwarded-Proto", "X-Real-IP"} {
		if r.Header.Get(header) != "" {
			return false
		}
	}
	listener, ok := r.Context().Value(http.LocalAddrContextKey).(*net.TCPAddr)
	if !ok || listener == nil {
		return false
	}
	local, ok := netip.AddrFromSlice(listener.IP)
	local = local.Unmap()
	peer, err := netip.ParseAddrPort(r.RemoteAddr)
	if !ok || err != nil || peer.Addr().Unmap() != local || !(local.IsPrivate() || local.IsLoopback()) {
		return false
	}
	parsed, err := url.Parse(origin)
	if err != nil {
		return false
	}
	port := parsed.Port()
	if port == "" {
		port = "443"
	}
	if port != strconv.Itoa(listener.Port) {
		return false
	}
	if parsed.Hostname() == "localhost" {
		return local.IsLoopback()
	}
	target, err := netip.ParseAddr(parsed.Hostname())
	return err == nil && target.Unmap() == local
}

func (a *App) debugAdminRequestProof(r *http.Request, stamp string) []byte {
	address := r.Header.Get("Origin")
	return keyedDigest(a.Config.Key, "debug-deployment-admin-login",
		[]byte(strings.Join([]string{stamp, r.Method, r.URL.Path, r.Host, address}, "\n")))
}

func (a *App) attestDebugDeploymentAdmin(r *http.Request) {
	r.Header.Del(debugDeploymentAdminProof)
	if r.URL.Path != "/api/auth/login" && r.URL.Path != "/api/auth/reauthenticate" {
		return
	}
	if a.directDebugDeploymentAdminRequest(r) {
		stamp := strconv.FormatInt(time.Now().Unix(), 10)
		proof := base64.RawURLEncoding.EncodeToString(a.debugAdminRequestProof(r, stamp))
		r.Header.Set(debugDeploymentAdminProof, stamp+"."+proof)
	}
}

func (a *App) acceptsDebugDeploymentAdminProof(r *http.Request) bool {
	if a.Config.DeploymentMode != "debug" || r.Method != http.MethodPost ||
		r.Header.Get("X-JobsIM-Client") != "web" {
		return false
	}
	stamp, encoded, found := strings.Cut(r.Header.Get(debugDeploymentAdminProof), ".")
	issued, err := strconv.ParseInt(stamp, 10, 64)
	now := time.Now().Unix()
	if !found || err != nil || issued < now-10 || issued > now+1 {
		return false
	}
	proof, err := base64.RawURLEncoding.DecodeString(encoded)
	return err == nil && hmac.Equal(proof, a.debugAdminRequestProof(r, stamp))
}

func (a *App) debugDeploymentAdminLoginPassword(ctx context.Context, r *http.Request, username, password string) (string, error) {
	if username != debugDeploymentAdminUsername || !hmac.Equal([]byte(password), []byte(debugDeploymentAdminPassword)) {
		return password, nil
	}
	invalid := fail(401, "INVALID_CREDENTIALS", "Invalid credentials")
	if !a.acceptsDebugDeploymentAdminProof(r) {
		return "", invalid
	}
	candidate, _, err := a.managedDebugDeploymentAdmin(ctx)
	if errors.Is(err, pgx.ErrNoRows) {
		return "", invalid
	}
	if err != nil {
		return "", err
	}
	// The ordinary password verifier still compares this value to the current database hash.
	return candidate.Password, nil
}

func (a *App) managedDebugDeploymentAdmin(ctx context.Context) (deploymentAdminSecret, deploymentAdminIdentity, error) {
	var account deploymentAdminIdentity
	path := filepath.Join(filepath.Dir(a.Config.StateDir), "Secrets", "admin-bootstrap.json")
	if a.Config.DeploymentMode != "debug" || validateDeploymentAdminPath(a.Config, path) != nil {
		return deploymentAdminSecret{}, account, pgx.ErrNoRows
	}
	candidate, err := readDeploymentAdminSecret(a.Config, path)
	if errors.Is(err, fs.ErrNotExist) || (err == nil && candidate.Username != debugDeploymentAdminUsername) {
		return deploymentAdminSecret{}, account, pgx.ErrNoRows
	}
	if err != nil {
		return deploymentAdminSecret{}, account, err
	}
	account, err = a.deploymentAdminIdentity(ctx, candidate)
	if err == nil && (account.pending || !strings.HasPrefix(account.passwordHash, deploymentAdminPasswordHashPrefix+"$")) {
		err = pgx.ErrNoRows
	}
	return candidate, account, err
}

func (a *App) verifyDebugDeploymentAdminReady(w http.ResponseWriter, r *http.Request) error {
	if r.Header.Get("X-JobsIM-Caller") != "gateway" {
		return fail(403, "GATEWAY_REQUIRED", "Deployment gateway required")
	}
	candidate, account, err := a.managedDebugDeploymentAdmin(r.Context())
	gone := fail(410, "ADMIN_PREFILL_UNAVAILABLE", "Administrator prefill is unavailable")
	if errors.Is(err, pgx.ErrNoRows) {
		return gone
	}
	if err != nil {
		return err
	}
	if err := a.passwordSlot(r.Context()); err != nil {
		return err
	}
	defer func() { <-a.hashSlots }()
	if !verifyPassword(account.passwordHash, candidate.Password) {
		return gone
	}
	w.WriteHeader(http.StatusNoContent)
	return nil
}
