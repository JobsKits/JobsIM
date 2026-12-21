// profile_code_pg_test.go
// JobsIM
// Created by Jobs on 2026年11月29日，星期日.

package jobsim

import (
	"encoding/base64"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"
)

func TestProfileCodesPGSavedImageAcrossAccounts(t *testing.T) {
	f := newDeletionPG(t, 7)
	directory := f.nodes["directory"]
	peer, scanner := uiRegressionPeer(t, f)
	call := func(path, account string, body any) *httptest.ResponseRecorder {
		return uiRegressionCall(directory, http.MethodPost, path, account, body)
	}
	resolve := func(account, purpose, code string) *httptest.ResponseRecorder {
		return call(profileCodePath+"/resolve", account, map[string]string{"purpose": purpose, "code": code})
	}
	now := time.Now()
	deletionBody(t, uiRegressionCall(directory, http.MethodPut, profileDiscoveryPath, f.token,
		map[string]bool{"allowed": false}), http.StatusOK)
	contact := deletionBody(t, call(profileCodePath, f.token, map[string]string{"purpose": "contact"}), http.StatusOK)
	contactCode := stringValue(contact, "code")
	resolved := deletionBody(t, resolve(scanner, "contact", contactCode), http.StatusOK)
	if stringValue(resolved, "id") != f.user.ID || stringValue(resolved, "username") != f.user.Username {
		t.Fatal("a different account could not resolve the owner of the saved code")
	}
	request := deletionBody(t, call("/api/contacts/requests", scanner, map[string]string{
		"userId": f.user.ID, "profileCode": contactCode,
		"requestId": newID(), "verificationText": "Contact request from a saved profile code",
	}), http.StatusOK)
	if stringValue(request, "state") != "pending" {
		t.Fatal("the saved contact code did not result in a pending friend request")
	}

	file := deletionBody(t, call(profileCodePath, f.token, map[string]string{"purpose": "file"}), http.StatusOK)
	for _, item := range []struct {
		response map[string]any
		lifetime time.Duration
	}{
		{response: contact, lifetime: 7 * 24 * time.Hour},
		{response: file, lifetime: 5 * time.Minute},
	} {
		expires, err := time.Parse(time.RFC3339, stringValue(item.response, "expiresAt"))
		target := now.Add(item.lifetime)
		if err != nil || expires.Before(target.Add(-time.Minute)) || expires.After(target.Add(time.Minute)) {
			t.Fatalf("expected profile code lifetime %v, got %v", item.lifetime, expires.Sub(now))
		}
	}
	expectError := func(w *httptest.ResponseRecorder, status int, code string) {
		t.Helper()
		result := deletionBody(t, w, status)
		details, _ := result["error"].(map[string]any)
		if stringValue(details, "code") != code {
			t.Fatalf("expected %s error, got %s", code, stringValue(details, "code"))
		}
	}
	expectError(resolve(f.token, "contact", contactCode), http.StatusBadRequest, "PROFILE_CODE_SELF")
	expectError(resolve(scanner, "file", contactCode), http.StatusForbidden, "PROFILE_CODE_UNAVAILABLE")
	foreign := &App{Config: directory.Config}
	foreign.Config.DeploymentID = newID()
	for _, item := range []struct {
		encoder *App
		epoch   string
		expiry  time.Time
		status  int
		code    string
	}{
		{directory, f.user.RestoreEpoch, now.Add(-time.Minute), http.StatusGone, "PROFILE_CODE_EXPIRED"},
		{directory, "999", now.Add(time.Hour), http.StatusForbidden, "PROFILE_CODE_UNAVAILABLE"},
		{foreign, f.user.RestoreEpoch, now.Add(time.Hour), http.StatusForbidden, "PROFILE_CODE_UNAVAILABLE"},
	} {
		payload, err := json.Marshal(profileCode{newID(), f.user.ID, "contact", item.epoch, item.expiry.Unix()})
		if err != nil {
			t.Fatal(err)
		}
		sealed, err := item.encoder.seal(string(payload), item.encoder.profileCodeAAD())
		if err != nil {
			t.Fatal(err)
		}
		expectError(resolve(scanner, "contact", base64.RawURLEncoding.EncodeToString(sealed)), item.status, item.code)
	}
	deletionBody(t, uiRegressionCall(directory, http.MethodPut, "/api/blocks/"+peer.ID, f.token, nil), http.StatusOK)
	expectError(resolve(scanner, "contact", contactCode), http.StatusForbidden, "PROFILE_CODE_OWNER_UNAVAILABLE")
}
