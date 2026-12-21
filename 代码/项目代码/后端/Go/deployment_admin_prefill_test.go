// Created by Jobs on 2026年12月6日，星期日.

package jobsim

import (
	"encoding/base64"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"testing"
	"time"
)

func TestDeploymentAdminPrefillConsumesOnlyOneVerifiedOriginRequest(t *testing.T) {
	const origin = "https://jobsim.test"
	const password = "a-synthetic-administrator-password"
	state := t.TempDir()
	token, err := IssueDeploymentAdminPrefill(state, origin+":443", "admin", password)
	if err != nil {
		t.Fatal(err)
	}
	rawToken, err := base64.RawURLEncoding.DecodeString(token)
	if err != nil {
		t.Fatal(err)
	}
	path := filepath.Join(deploymentAdminPrefillDir(state), deploymentAdminTicketName(rawToken))
	payload, err := os.ReadFile(path)
	if err != nil || strings.Contains(string(payload), password) || strings.Contains(string(payload), token) {
		t.Fatal("prefill ticket does not keep the login material encrypted")
	}
	gateway := &App{Role: "gateway", Config: Config{StateDir: state, PublicURL: origin + ":443", DeploymentMode: "debug"}}
	handler := gateway.Handler()
	redeem := func(url, requestOrigin, token string) *httptest.ResponseRecorder {
		request := httptest.NewRequest(http.MethodPost, url+deploymentAdminPrefillPath, strings.NewReader(`{"token":"`+token+`"}`))
		request.Header.Set("Origin", requestOrigin)
		request.Header.Set("X-JobsIM-Client", "web")
		request.Header.Set("Content-Type", "application/json")
		recorder := httptest.NewRecorder()
		handler.ServeHTTP(recorder, request)
		return recorder
	}
	for _, invalid := range []struct{ url, origin string }{
		{origin, "https://foreign.test"},
		{"https://foreign.test", origin},
		{"http://jobsim.test", origin},
	} {
		if got := redeem(invalid.url, invalid.origin, token); got.Code != 403 || strings.Contains(got.Body.String(), password) {
			t.Fatalf("foreign origin received status %d", got.Code)
		}
	}

	production := &App{Role: "gateway", Config: Config{StateDir: state, PublicURL: origin, DeploymentMode: "online"}}
	productionRequest := httptest.NewRequest(http.MethodPost, origin+deploymentAdminPrefillPath, strings.NewReader(`{"token":"`+token+`"}`))
	productionRequest.Header.Set("Origin", origin)
	productionRequest.Header.Set("X-JobsIM-Client", "web")
	productionRequest.Header.Set("Content-Type", "application/json")
	productionResponse := httptest.NewRecorder()
	production.Handler().ServeHTTP(productionResponse, productionRequest)
	if productionResponse.Code != http.StatusNotFound || strings.Contains(productionResponse.Body.String(), password) {
		t.Fatal("production exposed debug credential prefill")
	}

	var group sync.WaitGroup
	successes := make(chan *httptest.ResponseRecorder, 2)
	for range 2 {
		group.Go(func() {
			successes <- redeem(origin, origin, token)
		})
	}
	group.Wait()
	close(successes)
	totalOK := 0
	for response := range successes {
		if response.Header().Get("Cache-Control") != "no-store" {
			t.Fatal("prefill response can be cached")
		}
		switch response.Code {
		case 200:
			totalOK++
			var credentials deploymentAdminPrefillCredentials
			if err := json.Unmarshal(response.Body.Bytes(), &credentials); err != nil ||
				credentials.Username != "admin" || credentials.Password != password || response.Header().Get("Set-Cookie") != "" {
				t.Fatal("expected credentials for the form without logging in")
			}
		case 410:
			if strings.Contains(response.Body.String(), password) {
				t.Fatal("replayed request received a password")
			}
		default:
			t.Fatalf("unexpected prefill response status %d", response.Code)
		}
	}
	if totalOK != 1 {
		t.Fatalf("expected a single successful redemption, got %d", totalOK)
	}

	token, err = IssueDeploymentAdminPrefill(state, origin, "admin", password)
	if err != nil {
		t.Fatal(err)
	}
	rawToken, err = base64.RawURLEncoding.DecodeString(token)
	if err != nil {
		t.Fatal(err)
	}
	path = filepath.Join(deploymentAdminPrefillDir(state), deploymentAdminTicketName(rawToken))
	payload, err = os.ReadFile(path)
	var expired deploymentAdminPrefillTicket
	if err != nil || json.Unmarshal(payload, &expired) != nil {
		t.Fatal("cannot read the isolated ticket")
	}
	expired.ExpiresAt = time.Now().Add(-time.Minute).Unix()
	if err = writePrivateHostChatJSON(path, expired); err != nil {
		t.Fatal(err)
	}
	if got := redeem(origin, origin, token); got.Code != 410 || strings.Contains(got.Body.String(), password) {
		t.Fatal("expired prefill request got the credentials")
	}
}
