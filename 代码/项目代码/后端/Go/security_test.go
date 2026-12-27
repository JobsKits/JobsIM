package jobsim

import (
	"bytes"
	"encoding/base32"
	"encoding/json"
	"errors"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestAdministratorTOTPDeploymentModes(t *testing.T) {
	for _, mode := range []string{"", "online"} {
		app := App{Config: Config{DeploymentMode: mode}}
		var failure *apiError
		if err := app.verifyAdministratorTOTP(t.Context(), "test-admin", ""); !errors.As(err, &failure) || failure.Code != "MFA_REQUIRED" {
			t.Fatalf("deployment mode %q must require TOTP: %v", mode, err)
		}
	}
	debug := App{Config: Config{DeploymentMode: "debug"}}
	if err := debug.verifyAdministratorTOTP(t.Context(), "test-admin", ""); err != nil {
		t.Fatalf("debug administrator does not need TOTP: %v", err)
	}
	if _, err := PrepareConfig(Config{DeploymentMode: "Debug"}); err == nil {
		t.Fatal("an unknown profile must be rejected")
	}
	if err := debug.EnforceDeploymentAdminMode(t.Context()); err != nil {
		t.Fatalf("debug startup must leave existing sessions alone: %v", err)
	}
}

func TestAdminStepUpProofCannotCrossDeploymentModes(t *testing.T) {
	key := []byte("deployment-test-key")
	payload := []byte(`{"enabled":true}`)
	debug := App{Config: Config{Key: key, DeploymentMode: "debug"}}
	online := App{Config: Config{Key: key}}
	if bytes.Equal(debug.adminStepUpDigest(payload), online.adminStepUpDigest(payload)) {
		t.Fatal("a debug step-up grant must not carry a valid online proof")
	}
	if !bytes.Equal(online.adminStepUpDigest(payload), keyedDigest(key, "admin-operation", payload)) {
		t.Fatal("online mode must preserve the production step-up proof format")
	}
}

func TestRegistrationPasswordProfile(t *testing.T) {
	localTest := Config{LocalTestRegistration: true}

	for _, profile := range []struct {
		config Config
		want   int
	}{
		{Config{}, 15},
		{Config{DeploymentMode: "online"}, 15},
		{Config{DeploymentMode: "online", LocalTestRegistration: true}, 15},
		{Config{DeploymentMode: "unknown", LocalTestRegistration: true}, 15},
		{Config{DeploymentMode: "debug"}, 4},
		{Config{DeploymentMode: "debug", LocalTestRegistration: true}, 4},
		{localTest, 4},
	} {
		cfg := profile.config
		minimum := cfg.registrationPasswordMinimum()
		if minimum != profile.want {
			t.Fatalf("mode=%q localTest=%t: got minimum %d, want %d", cfg.DeploymentMode, cfg.LocalTestRegistration, minimum, profile.want)
		}
		for _, length := range []int{3, 4, 14, 15, 128, 129} {
			_, err := cfg.normalizeUserPassword(strings.Repeat("🧷", length))
			if (err == nil) != (length >= profile.want && length <= 128) {
				t.Fatalf("mode=%q localTest=%t: unexpected %d-character user password result: %v", cfg.DeploymentMode, cfg.LocalTestRegistration, length, err)
			}
		}
	}
	if _, err := normalizePassword("1234"); err == nil {
		t.Fatal("managed accounts must retain their separate strong password policy")
	}
	if password, err := localTest.normalizeUserPassword(strings.Repeat("e\u0301", 4)); err != nil || password != "éééé" {
		t.Fatal("local test must normalize to NFC before enforcing its minimum")
	}
	if _, err := localTest.normalizeUserPassword("123456789012345"); err == nil {
		t.Fatal("local test must retain the existing blocked-password check")
	}
}

func TestDeploymentAdminPasswordIsSixCharacters(t *testing.T) {
	path := filepath.Join(t.TempDir(), "admin-bootstrap.json")
	if err := createDeploymentAdminSecret(path, newID(), "admin"); err != nil {
		t.Fatal(err)
	}
	raw, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	var receipt deploymentAdminSecret
	if err := json.Unmarshal(raw, &receipt); err != nil {
		t.Fatal("could not decode deployment credential receipt")
	}
	if !deploymentAdminPasswordPattern.MatchString(receipt.Password) || len(receipt.Password) != 6 {
		t.Fatal("deployment password must contain six URL-safe characters")
	}
	seed, err := base32.StdEncoding.WithPadding(base32.NoPadding).DecodeString(receipt.TOTPSecret)
	if err != nil || len(seed) != 20 {
		t.Fatal("deployment administrator still requires a separate TOTP seed")
	}
	if _, err := normalizePassword(receipt.Password); err == nil {
		t.Fatal("deployment credential length must not change ordinary password creation")
	}
}
