// presence_pg_test.go
// JobsIM
// Created by Jobs on 2026年11月29日，星期日.

package jobsim

import (
	"bytes"
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestPresencePGPrivacyExpiryAndMultipleDevices(t *testing.T) {
	f := newDeletionPG(t, 7)
	identity, directory := f.nodes["identity"], f.nodes["directory"]
	peer, firstToken := uiRegressionPeer(t, f)
	outsider, outsiderToken := uiRegressionPeer(t, f)
	uiRegressionFriend(t, f, peer, firstToken)

	set := func(token string, online bool, expected int) {
		t.Helper()
		w := uiRegressionCall(identity, http.MethodPatch, ownPresencePath, token, map[string]bool{"online": online})
		if w.Code != expected {
			t.Fatalf("presence update got HTTP %d, want %d: %s", w.Code, expected, w.Body.String())
		}
	}
	check := func(expectedPeer *bool) {
		t.Helper()
		w := uiRegressionCall(directory, http.MethodPost, contactsPresencePath, f.token, presenceRequest{
			UserIDs: []string{peer.ID, outsider.ID, peer.ID},
		})
		result := deletionBody(t, w, http.StatusOK)["items"].([]any)
		if w.Header().Get("Cache-Control") != "no-store" {
			t.Fatal("presence projection must not be cached")
		}
		if expectedPeer == nil {
			if len(result) != 0 {
				t.Fatal("blocked or unrelated user appeared in presence results")
			}
			return
		}
		if len(result) != 1 {
			t.Fatal("unrelated user appeared or valid friend was missing")
		}
		item := result[0].(map[string]any)
		if len(item) != 2 || item["userId"] != peer.ID || item["online"] != *expectedPeer {
			t.Fatalf("incorrect presence state or unexpected projection fields: %v", item)
		}
	}

	offline, online := false, true
	set("", true, http.StatusUnauthorized)
	deletionBody(t, uiRegressionCall(directory, http.MethodPost, contactsPresencePath, f.token, presenceRequest{
		UserIDs: []string{"missing-invalid-id"},
	}), http.StatusBadRequest)
	set(outsiderToken, true, http.StatusNoContent)
	check(&offline)
	set(firstToken, true, http.StatusNoContent)
	check(&online)

	tx, err := identity.DB.Begin(f.ctx)
	if err != nil {
		t.Fatal(err)
	}
	defer tx.Rollback(f.ctx)
	second, err := identity.issueSession(f.ctx, tx, peer, "presence second device", 1, 1, 1, false)
	if err != nil {
		t.Fatal(err)
	}
	if err = tx.Commit(f.ctx); err != nil {
		t.Fatal(err)
	}
	set(second.Result.Token, true, http.StatusNoContent)
	set(firstToken, false, http.StatusNoContent)
	check(&online)
	deletionExec(t, f.ctx, identity, `UPDATE auth.presence_leases SET expires_at=now() - interval '1 second' WHERE session_id=$1`, second.SessionID)
	check(&offline)
	set(second.Result.Token, true, http.StatusNoContent)
	check(&online)
	deletionExec(t, f.ctx, identity, `UPDATE auth.sessions SET revoked_at=now() WHERE id=$1`, second.SessionID)
	check(&offline)
	set(second.Result.Token, true, http.StatusUnauthorized)

	set(firstToken, true, http.StatusNoContent)
	deletionExec(t, f.ctx, identity, `UPDATE auth.sessions SET access_expires_at=now() - interval '1 second' WHERE device_id=$1`, peer.DeviceID)
	check(&offline)
	set(firstToken, true, http.StatusUnauthorized)
	deletionExec(t, f.ctx, identity, `UPDATE auth.sessions SET access_expires_at=now() + interval '10 minutes' WHERE device_id=$1`, peer.DeviceID)
	check(&online)
	deletionExec(t, f.ctx, directory, `INSERT INTO directory.blocks(owner_id,peer_id) VALUES($1,$2)`, peer.ID, f.user.ID)
	check(nil)
}

func TestPresencePGBrowserRequiresOriginAndCSRF(t *testing.T) {
	f := newDeletionPG(t, 7)
	identity := f.nodes["identity"]
	tx, err := identity.DB.Begin(f.ctx)
	if err != nil {
		t.Fatal(err)
	}
	defer tx.Rollback(f.ctx)
	web, err := identity.issueSession(f.ctx, tx, f.user, "presence browser", 1, 1, 1, true)
	if err != nil {
		t.Fatal(err)
	}
	if err = tx.Commit(f.ctx); err != nil {
		t.Fatal(err)
	}
	deletionExec(t, f.ctx, identity, `UPDATE auth.bff_sessions SET state='active',browser_confirmed_at=now() WHERE session_id=$1`, web.SessionID)
	deletionExec(t, f.ctx, identity, `UPDATE auth.sessions SET web_pending=false WHERE id=$1`, web.SessionID)
	for _, test := range []struct {
		origin, csrf string
		expected     int
	}{
		{identity.Config.PublicURL, "", http.StatusForbidden},
		{"https://unrelated.example", identity.csrf(web.BrowserCookie), http.StatusForbidden},
		{identity.Config.PublicURL, identity.csrf(web.BrowserCookie), http.StatusNoContent},
	} {
		r := httptest.NewRequest(http.MethodPatch, ownPresencePath, bytes.NewBufferString(`{"online":true}`))
		r.AddCookie(&http.Cookie{Name: "__Host-jobsim_session", Value: web.BrowserCookie})
		r.Header.Set("Origin", test.origin)
		r.Header.Set("X-CSRF-Token", test.csrf)
		r.Header.Set("X-JobsIM-Auth-Family", web.Result.FamilyID)
		w := httptest.NewRecorder()
		identity.Handler().ServeHTTP(w, r)
		if w.Code != test.expected {
			t.Fatalf("browser presence got HTTP %d, want %d: %s", w.Code, test.expected, w.Body.String())
		}
	}
}
