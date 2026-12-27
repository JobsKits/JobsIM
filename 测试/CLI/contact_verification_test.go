// contact_verification_test.go
// JobsIM
// Created by Jobs on 2026年12月25日，星期五.

package main

import (
	"bufio"
	"bytes"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"image"
	"image/png"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync/atomic"
	"testing"
)

func TestContactRecoveryAndOptionalRegistration(t *testing.T) {
	var sends, verified, resets atomic.Int32
	server := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Header.Get("Authorization") != "" {
			t.Error("anonymous challenge must not include a session")
		}
		var fields map[string]string
		if r.Method == "POST" && json.NewDecoder(r.Body).Decode(&fields) != nil {
			t.Error("expected json body")
		}
		switch r.URL.Path {
		case "/api/bootstrap":
			fmt.Fprint(w, `{"deploymentId":"demo","restoreEpoch":"1","registrationPasswordMinimum":4,"features":{"email_otp":true}}`)
		case "/api/auth/contact/options":
			fmt.Fprint(w, `{"email":["a****@example.com"],"phone":[]}`)
		case "/api/auth/contact/send":
			if fields["value"] != "alice@example.com" || fields["username"] != "owner" || fields["kind"] != "email" || fields["purpose"] != "recover" {
				t.Error("wrong contact destination")
			}
			sends.Add(1)
			fmt.Fprint(w, `{"challengeId":"c1"}`)
		case "/api/auth/contact/verify":
			if fields["code"] != "123456" || fields["challengeId"] != "c1" {
				t.Error("wrong verification fields")
			}
			verified.Add(1)
			fmt.Fprint(w, `{"proof":"proof1"}`)
		case "/api/auth/contact/reset":
			if len(fields) != 2 || fields["proof"] != "proof1" || fields["newPassword"] != "新a12" {
				t.Error("wrong recovery body")
			}
			resets.Add(1)
			fmt.Fprint(w, `{"status":"changed"}`)
		default:
			t.Errorf("unexpected %s", r.URL.Path)
		}
	}))
	defer server.Close()
	c := &client{base: server.URL, http: server.Client(), token: "must-not-leak", deployment: "demo", epoch: "1"}
	input := func(v string) { c.reader = bufio.NewReader(strings.NewReader(v)) }
	input("\n")
	if err := c.offerBinding(true, false); err != nil || sends.Load() != 0 {
		t.Fatal("registration must be skippable")
	}
	input("owner\nwrong\nexample.com\n")
	if err := c.recoverContact(); err == nil || sends.Load() != 0 {
		t.Fatal("must not request a code for mismatching hint")
	}
	input("y\n?\n\n")
	if err := c.offerBinding(true, false); err != nil || sends.Load() != 0 {
		t.Fatal("help sent a code")
	}
	input("owner\nalice\nexample.com\n123456\n新a12\n新a12\n")
	if err := c.recoverContact(); err != nil || sends.Load() != 1 || verified.Load() != 1 || resets.Load() != 1 {
		t.Fatal("recovery failed", err)
	}
}

func TestCallingRegionSelection(t *testing.T) {
	labels, prefixes := callingChoices()
	if len(labels) != 245 || len(prefixes) != 245 {
		t.Fatal("unexpected region count")
	}
	matches := map[string]string{}
	for i, label := range labels {
		parts := strings.Fields(label)
		matches[parts[len(parts)-1]] = prefixes[i]
		if !strings.Contains(label, prefixes[i]) || len([]rune(parts[0])) != 2 {
			t.Fatal("flag or prefix missing")
		}
	}
	if matches["US"] != "+1" || matches["CA"] != "+1" || matches["CN"] != "+86" || matches["HK"] != "+852" ||
		joinCallingNumber("+86", "138 0000-0000") != "+8613800000000" || joinCallingNumber("+1", "00852-1234-5678") != "+85212345678" ||
		joinCallingNumber("+1", "+44 20 7946 0123") != "+442079460123" || joinCallingNumber("+86", "") != "" {
		t.Fatal("incorrect calling region or international number")
	}
}

func TestContactPhonePreviewWithoutProviderNotice(t *testing.T) {
	var verified atomic.Bool
	server := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		var fields map[string]string
		if r.Method != "POST" || json.NewDecoder(r.Body).Decode(&fields) != nil {
			t.Error("expected POST with JSON")
		}
		switch r.URL.Path {
		case "/api/me/contact-bindings/challenges":
			if fields["kind"] != "phone" || fields["value"] != "+12025550154" {
				t.Error("unexpected preview target")
			}
			fmt.Fprint(w, `{"challengeId":"test","simulated":true}`)
		case "/api/me/contact-bindings/verify":
			if fields["challengeId"] != "test" || fields["code"] != "试用ab!#1" {
				t.Error("non-numeric preview input lost")
			}
			verified.Store(true)
			fmt.Fprint(w, `{"simulated":true,"phone":[]}`)
		default:
			t.Error("unexpected endpoint")
		}
	}))
	defer server.Close()
	c := &client{base: server.URL, http: server.Client(), token: "local-test", reader: bufio.NewReader(strings.NewReader("y\nphone\n+12025550154\n试用ab!#1\n\n"))}
	out, err := captureCollaboration(t, func() error { return c.offerBinding(false, true) })
	if err != nil || !verified.Load() || strings.Contains(out, "尚未接入") || strings.Contains(out, "SMS unavailable") ||
		!strings.Contains(out, "未验证") && !strings.Contains(out, "unverified") {
		t.Fatal("preview must remain usable without a provider warning or verified status", err)
	}
}

func TestContactMockOnlyBypassesRecoveryForm(t *testing.T) {
	server := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/api/bootstrap" {
			t.Error("unexpected recovery request")
		}
		fmt.Fprint(w, `{"deploymentId":"demo","restoreEpoch":"1","features":{"sms_otp":true,"sms_recovery":false}}`)
	}))
	defer server.Close()
	c := &client{base: server.URL, http: server.Client(), deployment: "demo", epoch: "1", reader: bufio.NewReader(strings.NewReader(""))}
	out, err := captureCollaboration(t, c.recoverContact)
	if err != nil || !strings.Contains(out, server.URL+"/?accountHelp=1") {
		t.Fatal("SMS preview alone must open account support without a username")
	}
}

func TestPasswordPolicyForRecoveryAndChange(t *testing.T) {
	for _, tc := range []struct {
		policy passwordPolicy
		admin  bool
		want   int
	}{
		{4, false, 4}, {4, true, 15}, {0, false, 15}, {3, false, 15}, {5, false, 15}, {15, false, 15},
	} {
		minimum := tc.policy.minimum(tc.admin)
		if minimum != tc.want {
			t.Fatalf("unexpected minimum: %d", minimum)
		}
		for _, n := range []int{minimum - 1, minimum} {
			input := strings.Repeat("界", n) + "\n"
			proof, err := readSessionPassword(bufio.NewReader(strings.NewReader(input+input)), true, minimum)
			proof.clear()
			if (err == nil) != (n == minimum) {
				t.Fatalf("unexpected result for %d characters, minimum %d", n, minimum)
			}
		}
	}
}

func TestContactSupportAndPasswordInput(t *testing.T) {
	c := &client{base: "https://sample.example.com", reader: bufio.NewReader(strings.NewReader("replacement value\nreplacement value\n"))}
	out, err := captureCollaboration(t, c.accountSupport)
	if err != nil || !strings.Contains(out, "https://sample.example.com/?accountHelp=1") {
		t.Fatal("missing first-party support URL")
	}
	proof, err := readSessionPassword(c.reader, true, 15)
	defer proof.clear()
	if err != nil || len(proof.Current) > 0 || string(proof.New) != "replacement value" {
		t.Fatal("signed-in change should only ask for the new password twice")
	}
	if contactMask("email", "a@site.test") != "*@site.test" || contactMask("phone", "+1234567890") != "+1*******90" {
		t.Fatal("mask length mismatch")
	}
}

func TestProfileContactVerificationAndReplacement(t *testing.T) {
	var verified, replaced atomic.Bool
	server := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Header.Get("Authorization") != "Bearer local-test" {
			t.Error("profile mutation needs authentication")
		}
		var fields map[string]string
		if r.Method != "GET" && json.NewDecoder(r.Body).Decode(&fields) != nil {
			t.Error("missing body")
		}
		switch r.URL.Path {
		case "/api/me/profile-contact-details":
			if r.Method == "PUT" {
				if fields["previousValue"] != "alice@example.com" || fields["value"] != "bob@example.com" || fields["operation"] != "replace" {
					t.Error("wrong atomic replacement")
				}
				replaced.Store(true)
			}
			fmt.Fprint(w, `{"emails":["alice@example.com"],"phones":[]}`)
		case "/api/me/contact-bindings":
			fmt.Fprint(w, `{"email":[],"phone":[],"delivery":{"email":true,"phone":false}}`)
		case "/api/me/contact-bindings/challenges":
			if fields["kind"] != "email" || fields["value"] != "alice@example.com" {
				t.Error("wrong binding destination")
			}
			fmt.Fprint(w, `{"challengeId":"c1"}`)
		case "/api/me/contact-bindings/verify":
			if fields["challengeId"] != "c1" || fields["code"] != "123456" {
				t.Error("wrong binding proof")
			}
			verified.Store(true)
			fmt.Fprint(w, `{"email":[{"value":"alice@example.com"}]}`)
		default:
			t.Error("unexpected endpoint")
		}
	}))
	defer server.Close()
	c := &client{base: server.URL, http: server.Client(), token: "local-test"}
	c.reader = bufio.NewReader(strings.NewReader("verify\nemail\nalice\nexample.com\n123456\n"))
	if err := c.profileContacts(""); err != nil || !verified.Load() {
		t.Fatal("email did not verify", err)
	}
	c.reader = bufio.NewReader(strings.NewReader("replace\nemail\nalice\nexample.com\nbob\nexample.com\nreplace\n"))
	if err := c.profileContacts(""); err != nil || !replaced.Load() {
		t.Fatal("atomic replacement missing", err)
	}
}

func TestContactCaptchaAndCooldown(t *testing.T) {
	var raw bytes.Buffer
	if err := png.Encode(&raw, image.NewGray(image.Rect(0, 0, 176, 60))); err != nil {
		t.Fatal(err)
	}
	if _, err := terminalCaptcha("!"); err == nil {
		t.Fatal("accepted invalid PNG")
	}
	var requests atomic.Int32
	server := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		var fields map[string]string
		n := requests.Add(1)
		if r.URL.Path != "/api/auth/captcha" || r.Header.Get("Authorization") != "" || json.NewDecoder(r.Body).Decode(&fields) != nil || n == 2 && fields["previousId"] != "id1" {
			t.Error("refresh did not replace original ID")
		}
		fmt.Fprintf(w, `{"captchaId":"id%d","imageBase64":"%s"}`, n, base64.StdEncoding.EncodeToString(raw.Bytes()))
	}))
	defer server.Close()
	c := &client{base: server.URL, http: server.Client()}
	data := map[string]any{}
	if err := c.readCaptcha(bufio.NewReader(strings.NewReader("r\n00142\n")), data); err != nil || data["captchaId"] != "id2" || data["captchaCode"] != "00142" {
		t.Fatal(err)
	}
	c.startCooldown("phone")
	if c.checkCooldown("phone") == nil || c.checkCooldown("email") != nil {
		t.Fatal("channel cooldown")
	}
}

func TestContactPasswordValidation(t *testing.T) {
	for _, invalid := range []string{"PASSWORDpassword", "123456789012345", "1234567890123456", "Qwertyuiopasdfgh", "letmeinletmeinletmein", "short", strings.Repeat("x", 129)} {
		if validContactPassword([]byte(invalid), []byte(invalid), 15) {
			t.Fatal("accepted invalid password pair")
		}
	}
	first := []byte(strings.Repeat("甲", 15))
	if validContactPassword(first, []byte("different"), 15) || !validContactPassword(first, first, 15) {
		t.Fatal("incorrect confirmation or Unicode handling")
	}
}
