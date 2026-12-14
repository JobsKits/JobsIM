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
	production := Config{}
	localTest := Config{LocalTestRegistration: true}

	if production.registrationPasswordMinimum() != 15 || localTest.registrationPasswordMinimum() != 4 {
		t.Fatal("registration profiles must advertise their actual accepted minimum")
	}
	if _, err := normalizePasswordWithMinimum("1234", production.registrationPasswordMinimum()); err == nil {
		t.Fatal("production must reject a 4-character registration")
	}
	if _, err := normalizePassword("1234"); err == nil {
		t.Fatal("password reset and change must retain their production minimum")
	}
	if _, err := normalizePasswordWithMinimum("123", localTest.registrationPasswordMinimum()); err == nil {
		t.Fatal("local test must reject a 3-character registration")
	}
	if _, err := normalizePasswordWithMinimum("1234", localTest.registrationPasswordMinimum()); err != nil {
		t.Fatalf("local test must accept a 4-character registration: %v", err)
	}
	if password, err := normalizePasswordWithMinimum(strings.Repeat("e\u0301", 4), localTest.registrationPasswordMinimum()); err != nil || password != "éééé" {
		t.Fatal("local test must normalize to NFC before enforcing its minimum")
	}
	if _, err := normalizePasswordWithMinimum(strings.Repeat("🧷", 129), localTest.registrationPasswordMinimum()); err == nil {
		t.Fatal("local test must retain the 128-character and 512-byte cap")
	}
	if _, err := normalizePasswordWithMinimum("123456789012345", localTest.registrationPasswordMinimum()); err == nil {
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
