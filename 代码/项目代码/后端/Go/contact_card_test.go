// contact_card_test.go
// JobsIM
// Created by Jobs on 2026年11月28日，星期六.

package jobsim

import (
	"bytes"
	"encoding/json"
	"strings"
	"testing"
)

func TestContactCardProjectionOnlyExposesPublicSummary(t *testing.T) {
	const summary = "JobsMe\n@jobsme"
	m := Message{Type: "text", Text: contactCardPrefix + "private-data-token\n" + summary}
	projectContactCard(&m)
	if !m.ContactCard || m.contactCardSealed != "private-data-token" || m.Text != summary {
		t.Fatalf("contact card projection is incorrect: %+v", m)
	}
	jsonBody, err := json.Marshal(m)
	if err != nil {
		t.Fatal(err)
	}
	if strings.Contains(string(jsonBody), "private-data-token") || strings.Contains(string(jsonBody), contactCardPrefix) {
		t.Fatal("message JSON must never carry the private token")
	}
	forward := Message{Type: m.Type, Text: m.Text, Forwarded: true}
	if forward.ContactCard || forward.contactCardSealed != "" || forward.Text != summary {
		t.Fatal("forward projections must carry only the public summary")
	}
}

func TestContactCardCiphertextIsBoundToOriginalAudience(t *testing.T) {
	app := &App{Config: Config{DeploymentID: "deployment", Key: bytes.Repeat([]byte{7}, 32)}}
	aad := app.contactCardAAD("owner", "message", "conversation", "epoch")
	sealed, err := app.seal("private", aad)
	if err != nil {
		t.Fatal(err)
	}
	if plain, err := app.unseal(sealed, aad); err != nil || plain != "private" {
		t.Fatalf("original message must decrypt: %q, %v", plain, err)
	}
	for _, other := range []string{
		app.contactCardAAD("other", "message", "conversation", "epoch"),
		app.contactCardAAD("owner", "forward", "conversation", "epoch"),
		app.contactCardAAD("owner", "message", "another", "epoch"),
		app.contactCardAAD("owner", "message", "conversation", "restored"),
	} {
		if _, err := app.unseal(sealed, other); err == nil {
			t.Fatal("a foreign message or epoch accepted a shared contact card")
		}
	}
}
