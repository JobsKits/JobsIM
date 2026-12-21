// Created by Jobs on 2026年12月6日，星期日.

package main

import (
	"bytes"
	"strings"
	"testing"

	qrcode "github.com/skip2/go-qrcode"
)

const fixtureSeed = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ"
const fixtureReceipt = `{"username":"admin_test","password":"synthetic-secret","totpSecret":"` + fixtureSeed + `"}`

func TestAuthenticatorTerminalMatrix(t *testing.T) {
	t.Setenv("NO_COLOR", "")
	var out bytes.Buffer
	err := run([]string{"--authenticator", "--terminal-width", "100", "--terminal-height", "30", "--ansi"}, strings.NewReader(fixtureReceipt), &out)
	if err != nil {
		t.Fatal(err)
	}
	expected, err := qrcode.New("otpauth://totp/JobsIM:admin_test?issuer=JobsIM&secret="+fixtureSeed, qrcode.Medium)
	if err != nil {
		t.Fatal(err)
	}
	bitmap := expected.Bitmap()
	lines := strings.Split(strings.TrimSuffix(out.String(), "\n"), "\n")
	if len(lines) != (len(bitmap)+1)/2 {
		t.Fatal("stdout must contain only the compact QR matrix")
	}
	for row, line := range lines {
		cells := []rune(line)
		if len(cells) != len(bitmap) {
			t.Fatal("QR matrix width differs from expected enrollment URI")
		}
		for col, cell := range cells {
			upper := bitmap[2*row][col]
			lower := 2*row+1 < len(bitmap) && bitmap[2*row+1][col]
			if !strings.ContainsRune(" ▀▄█", cell) || upper != (cell == '▀' || cell == '█') || lower != (cell == '▄' || cell == '█') {
				t.Fatal("QR matrix differs from expected enrollment URI")
			}
		}
	}
}

func TestAuthenticatorFitsStandardTerminal(t *testing.T) {
	receipt := strings.Replace(fixtureReceipt, `"admin_test"`, `"admin"`, 1)
	for _, rows := range []string{"24", "30"} {
		var out bytes.Buffer
		if err := run([]string{"--authenticator", "--terminal-width", "80", "--terminal-height", rows, "--ansi"}, strings.NewReader(receipt), &out); err != nil {
			t.Fatalf("standard %s-row terminal could not show the enrollment: %v", rows, err)
		}
		if count := strings.Count(out.String(), "\n"); count != 23 {
			t.Fatalf("expected a 23-row compact matrix, got %d rows", count)
		}
	}
}

func TestAuthenticatorRefusesMixedOrUnsuitableOutput(t *testing.T) {
	cases := []struct {
		name    string
		options []string
		input   string
	}{
		{"files", []string{"--terminal-width", "100", "--output-dir", t.TempDir()}, fixtureReceipt},
		{"entry", []string{"--terminal-width", "100", "--entry", "site|https://example.test/"}, fixtureReceipt},
		{"narrow", []string{"--terminal-width", "20"}, fixtureReceipt},
		{"short", []string{"--terminal-width", "100", "--terminal-height", "10"}, fixtureReceipt},
		{"invalid key", []string{"--terminal-width", "100"}, strings.Replace(fixtureReceipt, fixtureSeed, "INVALID-KEY", 1)},
		{"malformed input", []string{"--terminal-width", "100"}, fixtureReceipt + fixtureReceipt},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			var out bytes.Buffer
			err := run(append([]string{"--authenticator"}, tc.options...), strings.NewReader(tc.input), &out)
			if err == nil || out.Len() != 0 {
				t.Fatal("invalid request did not stop before rendering")
			}
			if strings.Contains(err.Error(), fixtureSeed) || strings.Contains(err.Error(), "synthetic-secret") {
				t.Fatal("error includes enrollment credentials")
			}
		})
	}
}
