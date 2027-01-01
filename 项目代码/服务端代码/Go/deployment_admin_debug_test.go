package jobsim

import (
	"bytes"
	"context"
	"encoding/base64"
	"encoding/json"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync/atomic"
	"testing"
)

func TestDeploymentAdminDebugProofRequiresLocalPrivateTLS(t *testing.T) {
	const localOrigin = "https://192.168.50.8:9443"
	local := &net.TCPAddr{IP: net.ParseIP("192.168.50.8"), Port: 9443}
	tests := []struct {
		name, mode, origin, host, peer string
		visit                          func(*http.Request)
		want                           bool
	}{
		{"direct", "debug", localOrigin, localOrigin, "192.168.50.8:51876", nil, true},
		{"another LAN device", "debug", localOrigin, localOrigin, "192.168.50.9:51876", nil, false},
		{"tunnel", "debug", "https://example.trycloudflare.com", "https://example.trycloudflare.com", "192.168.50.8:51876", nil, false},
		{"different origin", "debug", localOrigin, localOrigin, "192.168.50.8:51876", func(r *http.Request) { r.Header.Set("Origin", "https://other.test") }, false},
		{"cross site", "debug", localOrigin, localOrigin, "192.168.50.8:51876", func(r *http.Request) { r.Header.Set("Sec-Fetch-Site", "cross-site") }, false},
		{"forwarded", "debug", localOrigin, localOrigin, "192.168.50.8:51876", func(r *http.Request) { r.Header.Set("X-Forwarded-For", "203.0.113.5") }, false},
		{"cloudflare", "debug", localOrigin, localOrigin, "192.168.50.8:51876", func(r *http.Request) { r.Header.Set("CF-Ray", "test") }, false},
		{"plaintext", "debug", localOrigin, localOrigin, "192.168.50.8:51876", func(r *http.Request) { r.TLS = nil }, false},
		{"production", "online", localOrigin, localOrigin, "192.168.50.8:51876", nil, false},
		{"different listener port", "debug", "https://192.168.50.8:9444", "https://192.168.50.8:9444", "192.168.50.8:51876", nil, false},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			app := &App{Config: Config{DeploymentMode: test.mode, PublicURL: test.origin, Key: bytes.Repeat([]byte{0x53}, 32)}}
			r := httptest.NewRequest(http.MethodPost, test.host+"/api/auth/login", nil)
			r = r.WithContext(context.WithValue(r.Context(), http.LocalAddrContextKey, local))
			r.RemoteAddr = test.peer
			r.Header.Set("Origin", test.origin)
			r.Header.Set("X-JobsIM-Client", "web")
			r.Header.Set(debugDeploymentAdminProof, "spoofed")
			if test.visit != nil {
				test.visit(r)
			}
			app.attestDebugDeploymentAdmin(r)
			if got := app.acceptsDebugDeploymentAdminProof(r); got != test.want {
				t.Fatalf("valid proof = %v, want %v", got, test.want)
			}
			if proof := r.Header.Get(debugDeploymentAdminProof); !test.want && proof != "" {
				t.Fatal("untrusted proof reached the internal handler")
			}
			r.URL.Path = "/api/auth/reauthenticate"
			if app.acceptsDebugDeploymentAdminProof(r) {
				t.Fatal("proof was accepted on a different route")
			}
		})
	}
}

func TestDeploymentAdminDebugAliasRejectsMissingProof(t *testing.T) {
	app := &App{Config: Config{DeploymentMode: "debug"}}
	r := httptest.NewRequest(http.MethodPost, "https://example.test/api/auth/login", nil)
	r.Header.Set(debugDeploymentAdminProof, "fabricated")
	if _, err := app.debugDeploymentAdminLoginPassword(r.Context(), r, debugDeploymentAdminUsername, debugDeploymentAdminPassword); err == nil {
		t.Fatal("fixed credential reached the ordinary verifier without trusted local proof")
	}
	const regular = "synthetic-ordinary-password"
	password, err := app.debugDeploymentAdminLoginPassword(r.Context(), r, debugDeploymentAdminUsername, regular)
	if err != nil || password != regular {
		t.Fatal("ordinary administrator password no longer passes through")
	}
}

func TestDebugDeploymentAdminDirectPrefillUsesPrivateOwnershipCheck(t *testing.T) {
	var checks atomic.Int64
	var ownsAdmin atomic.Bool
	ownsAdmin.Store(true)
	key := bytes.Repeat([]byte{0x45}, 32)
	identity := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		checks.Add(1)
		if r.URL.Path != debugDeploymentAdminReady || r.Header.Get("X-JobsIM-Caller") != "gateway" ||
			r.Header.Get("X-JobsIM-Service-Key") != base64.RawURLEncoding.EncodeToString(key) {
			http.Error(w, "incorrect internal request", http.StatusForbidden)
			return
		}
		if !ownsAdmin.Load() {
			http.Error(w, "no owned administrator", http.StatusGone)
			return
		}
		w.WriteHeader(http.StatusNoContent)
	}))
	defer identity.Close()
	app := &App{Role: "gateway", Client: identity.Client(), Config: Config{
		DeploymentMode: "debug", Key: key, RoleURLs: map[string]string{"identity": identity.URL},
	}}
	gateway := httptest.NewUnstartedServer(app.Handler())
	app.Config.PublicURL = "https://" + gateway.Listener.Addr().String()
	gateway.StartTLS()
	defer gateway.Close()

	prefill := func(origin, forwarded string) (int, []byte) {
		t.Helper()
		request, err := http.NewRequest(http.MethodPost, gateway.URL+deploymentAdminPrefillPath, strings.NewReader("{}"))
		if err != nil {
			t.Fatal(err)
		}
		request.Header.Set("Content-Type", "application/json")
		request.Header.Set("X-JobsIM-Client", "web")
		request.Header.Set("Origin", origin)
		request.Header.Set("X-Forwarded-For", forwarded)
		response, err := gateway.Client().Do(request)
		if err != nil {
			t.Fatal(err)
		}
		defer response.Body.Close()
		body, err := io.ReadAll(response.Body)
		if err != nil {
			t.Fatal(err)
		}
		return response.StatusCode, body
	}

	status, body := prefill(gateway.URL, "")
	var credentials deploymentAdminPrefillCredentials
	if status != http.StatusOK || json.Unmarshal(body, &credentials) != nil ||
		credentials.Username != debugDeploymentAdminUsername || credentials.Password != debugDeploymentAdminPassword ||
		checks.Load() != 1 {
		t.Fatal("verified local prefill did not return both fields")
	}
	if status, body := prefill(gateway.URL, "203.0.113.5"); status != http.StatusGone ||
		bytes.Contains(body, []byte(debugDeploymentAdminPassword)) || checks.Load() != 1 {
		t.Fatal("proxied request reached the identity ownership check or received credentials")
	}
	if status, _ := prefill("https://unrelated.test", ""); status != http.StatusForbidden || checks.Load() != 1 {
		t.Fatal("foreign origin reached the identity ownership check")
	}
	ownsAdmin.Store(false)
	if status, body := prefill(gateway.URL, ""); status != http.StatusGone ||
		bytes.Contains(body, []byte(debugDeploymentAdminPassword)) || checks.Load() != 2 {
		t.Fatal("local prefill returned credentials without verified ownership")
	}
}

func TestGatewayDebugAdminProofSurvivesLocalReverseProxy(t *testing.T) {
	key := bytes.Repeat([]byte{0x55}, 32)
	identity := &App{Role: "identity", Config: Config{DeploymentMode: "debug", Key: key}}
	backend := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if !identity.acceptsDebugDeploymentAdminProof(r) {
			w.WriteHeader(http.StatusForbidden)
			return
		}
		w.WriteHeader(http.StatusNoContent)
	}))
	defer backend.Close()
	gateway := &App{Role: "gateway", Config: Config{
		DeploymentMode: "debug", Key: key, RoleURLs: map[string]string{"identity": backend.URL},
	}}
	server := httptest.NewUnstartedServer(gateway.Handler())
	gateway.Config.PublicURL = "https://" + server.Listener.Addr().String()
	server.StartTLS()
	defer server.Close()

	login := func(proxyHeader string) int {
		t.Helper()
		request, err := http.NewRequest(http.MethodPost, server.URL+"/api/auth/login", strings.NewReader("{}"))
		if err != nil {
			t.Fatal(err)
		}
		request.Header.Set("X-JobsIM-Client", "web")
		request.Header.Set("Origin", server.URL)
		request.Header.Set("X-Forwarded-For", proxyHeader)
		request.Header.Set(debugDeploymentAdminProof, "forged")
		response, err := server.Client().Do(request)
		if err != nil {
			t.Fatal(err)
		}
		defer response.Body.Close()
		return response.StatusCode
	}
	if status := login(""); status != http.StatusNoContent {
		t.Fatalf("local reverse proxy did not deliver an authenticated assertion, status %d", status)
	}
	if status := login("203.0.113.5"); status != http.StatusForbidden {
		t.Fatalf("forwarded reverse proxy request received an assertion, status %d", status)
	}
}
