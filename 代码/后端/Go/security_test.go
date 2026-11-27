package jobsim

import (
	"strings"
	"testing"
)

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
