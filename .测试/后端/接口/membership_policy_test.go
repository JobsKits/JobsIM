// membership_policy_test.go
// JobsIM
// Created by Jobs on 2026年12月23日，星期三.

package jobsim

import (
	"bytes"
	"encoding/json"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

func TestMembershipExplicitAssignment(t *testing.T) {
	var item membershipAssignment
	for _, raw := range []string{`{}`, `{"level":null}`, `{"level":0,"unknown":true}`} {
		if json.Unmarshal([]byte(raw), &item) == nil {
			t.Fatal("ambiguous revocation accepted")
		}
	}
	if err := json.Unmarshal([]byte(`{"level":0}`), &item); err != nil || item.Level != 0 {
		t.Fatal("explicit revocation rejected")
	}
	if membershipID("00000000-0000-0000-0000-0000000000--") {
		t.Fatal("malformed account accepted")
	}
}

func TestMembershipInheritance(t *testing.T) {
	old := defaultMembership()
	if old.MaxLevel != 3 || len(old.Assignments) != 0 {
		t.Fatal("unexpected default membership")
	}
	both := membershipEnabled{true, true}
	policy := defaultMembership()
	policy.Levels[1].Search = 140
	policy.Levels[2].Favorites = 200
	levels, err := resolveLevels(policy, old, both)
	if err != nil || levels[0].Search != 100 || levels[3].Favorites != 200 || levels[3].Search != 140 {
		t.Fatal("inheritance lost", err)
	}
	disabled := membershipEnabled{false, true}
	if _, err = resolveLevels(policy, old, disabled); err == nil {
		t.Fatal("granted disabled search")
	}
	if result, e := resolveLevels(policy, policy, disabled); e != nil || result[2].Search != 0 {
		t.Fatal("disabled search still available")
	}
	for _, value := range []int{-1, 1, 100, 139, 201} {
		policy.Levels[2].Search = value
		if _, err = resolveLevels(policy, old, both); err == nil {
			t.Fatalf("invalid quota %d accepted", value)
		}
	}
	for _, n := range []int{0, 1, 100, 101} {
		p := membershipPolicy{MaxLevel: n, Levels: make([]membershipLevel, n+1)}
		for i := range p.Levels {
			p.Levels[i].Name = "Tier"
		}
		_, err = resolveLevels(p, old, both)
		if (err == nil) != (n == 1 || n == 100) {
			t.Fatalf("level bound %d", n)
		}
	}
	id := newID()
	old.Assignments = []membershipAssignment{{UserID: id, Level: 3}}
	reduced := membershipPolicy{MaxLevel: 1, Levels: old.Levels[:2]}
	now := time.Now()
	for _, assignments := range [][]membershipAssignment{nil, {{id, 2, nil}}, {{id, 1, &now}}, {{id, 1, nil}, {id, 0, nil}}, {{strings.ToUpper(id), 1, nil}}} {
		reduced.Assignments = assignments
		if _, _, err := previewMembership(reduced, old, both, now); err == nil {
			t.Fatal("invalid migration allowed")
		}
	}
	reduced.Assignments = []membershipAssignment{{id, 0, nil}}
	if p, _, e := previewMembership(reduced, old, both, now); e != nil || p.AffectedUsers != 1 {
		t.Fatal("explicit revocation rejected", e)
	}
}

func membershipRequest(a *App, method, path, token string, body any) *httptest.ResponseRecorder {
	data, _ := json.Marshal(body)
	r := httptest.NewRequest(method, path, bytes.NewReader(data))
	r.Header.Set("Content-Type", "application/json")
	r.Header.Set("Authorization", "Bearer "+token)
	w := httptest.NewRecorder()
	a.Handler().ServeHTTP(w, r)
	return w
}

// Include a deleted message, one from before joining, and one from a different group.
// Even a stored favorite must never expand the user's current readable scope.
func seedMembershipMessages(t *testing.T, f *deletionPGFixture) {
	t.Helper()
	a := f.nodes["message"]
	visible, other := newID(), newID()
	deletionExec(t, f.ctx, a, `INSERT INTO conversation.conversations(id,kind,title,owner_id)
        VALUES($1,'group','first',$3), ($2,'group','second',$4)`, visible, other, f.user.ID, newID())
	deletionExec(t, f.ctx, a, `INSERT INTO conversation.members(conversation_id,user_id,role) VALUES($1,$2,'owner')`, visible, f.user.ID)
	deletionExec(t, f.ctx, a, `WITH inserted AS (
        INSERT INTO message.messages(id,conversation_id,sender_id,client_msg_id,payload_digest,type,text,sequence,created_at,deleted)
        SELECT gen_random_uuid(), CASE WHEN i=181 THEN $2::uuid ELSE $1::uuid END,$3,gen_random_uuid()::text,
            'fixture'::bytea,'text',CASE WHEN i<=178 THEN 'test' ELSE 'test restricted' END,i,
            now() - CASE WHEN i=180 THEN interval '1 day' ELSE interval '0' END,i=179
        FROM generate_series(1,181) AS i RETURNING id
    ) INSERT INTO message.favorites(message_id,user_id) SELECT id,$3 FROM inserted`, visible, other, f.user.ID)
}

func TestMembershipPGPublicationAndAccess(t *testing.T) {
	f := newDeletionPG(t, 7)
	for _, node := range f.nodes {
		node.Config.DeploymentMode = "debug"
	}
	control := f.nodes["control"]
	const endpoint = "/api/admin/membership"
	const me = "/api/me/membership"
	call := func(role, method, path string, payload any, status int, dest any) {
		t.Helper()
		w := membershipRequest(f.nodes[role], method, path, f.token, payload)
		if w.Code != status {
			t.Fatalf("%s %s got %d, expected %d: %.220s", method, path, w.Code, status, w.Body.String())
		}
		if dest != nil {
			if err := json.Unmarshal(w.Body.Bytes(), dest); err != nil {
				t.Fatal(err)
			}
		}
	}
	call("control", "GET", endpoint, nil, 403, nil)
	call("control", "POST", endpoint+"/preview", nil, 403, nil)
	var result membershipStatus
	call("control", "GET", me, nil, 200, &result)
	if result.Level != 0 || result.Search != 100 || result.Version != "0" {
		t.Fatalf("invalid free defaults %+v", result)
	}
	deletionExec(t, f.ctx, control, "UPDATE auth.users SET admin=true WHERE id=$1", f.user.ID)
	var active membershipSnapshot
	call("control", "GET", endpoint, nil, 200, &active)
	if active.MaxLevel != 3 || !active.Enabled.Search {
		t.Fatal("control baseline missing")
	}
	draft := membershipDraft{membershipPolicy: active.membershipPolicy, ExpectedVersion: active.Version}
	draft.Levels[1].Search = 175
	draft.Levels[3].Favorites = 160
	draft.Assignments = []membershipAssignment{{f.user.ID, 3, nil}}
	authorize := func(d *membershipDraft) {
		t.Helper()
		var preview membershipPreview
		call("control", "POST", endpoint+"/preview", d, 200, &preview)
		if preview.PreviewID == "" || len(preview.Effective) != d.MaxLevel+1 {
			t.Fatal("preview missing")
		}
		d.PreviewID = preview.PreviewID
		d.RequestID = newID()
		var step struct {
			ID string `json:"authorizationId"`
		}
		call("identity", "POST", "/api/auth/step-up", map[string]any{"action": membershipAction, "targetId": "membership", "requestId": d.RequestID, "payload": d}, 200, &step)
		d.StepUpID = step.ID
	}
	authorize(&draft)
	call("message", "GET", "/api/search?q=test&limit=101", nil, 403, nil)
	call("message", "GET", "/api/search?q=test&limit=100", nil, 200, nil)
	changed := draft
	changed.PreviewID = "invalid"
	call("control", "PUT", endpoint, changed, 409, nil)
	changed = draft
	changed.StepUpID = newID()
	call("control", "PUT", endpoint, changed, 403, nil)
	var accepted struct {
		Version string `json:"version"`
	}
	call("control", "PUT", endpoint, draft, 200, &accepted)
	call("control", "PUT", endpoint, draft, 200, &accepted)
	call("control", "GET", me, nil, 200, &result)
	if result.Level != 3 || result.Search != 175 || result.Favorites != 160 || result.Version != accepted.Version {
		t.Fatalf("not active: %+v", result)
	}
	seedMembershipMessages(t, f)
	for path, size := range map[string]int{"/api/search?q=test&limit=175": 175, "/api/favorites?limit=160": 160} {
		var page struct {
			Items   []Message
			Cursor  string
			HasMore bool
		}
		call("message", "GET", path, nil, 200, &page)
		if !page.HasMore || len(page.Items) != size || page.Cursor == "0" {
			t.Fatalf("%s page length %d, more=%t", path, len(page.Items), page.HasMore)
		}
		seen := map[string]bool{}
		for step := 0; step < 2; step++ {
			if step == 1 {
				call("message", "GET", path+"&cursor="+page.Cursor, nil, 200, &page)
				if page.HasMore || len(page.Items) != 178-size {
					t.Fatalf("%s unexpected next page size %d", path, len(page.Items))
				}
			}
			for _, item := range page.Items {
				if item.Text != "test" || seen[item.ID] || !item.Favorite {
					t.Fatalf("%s leaked, repeated or lost a favorite", path)
				}
				seen[item.ID] = true
			}
		}
	}
	call("message", "GET", "/api/search?q=test&limit=176", nil, 403, nil)
	call("message", "GET", "/api/favorites?limit=161", nil, 403, nil)
	call("message", "GET", "/api/favorites?limit=201", nil, 400, nil)
	call("control", "GET", endpoint, nil, 200, &active)
	if len(active.Assignments) != 1 || len(active.History) != 1 || active.History[0].ActorID != f.user.ID {
		t.Fatal("missing actor, assigned user or duplicate activation")
	}
	reduced := membershipDraft{ExpectedVersion: active.Version, membershipPolicy: membershipPolicy{MaxLevel: 1, Levels: active.Levels[:2]}}
	call("control", "POST", endpoint+"/preview", reduced, 409, nil)
	reduced.Assignments = []membershipAssignment{{f.user.ID, 1, nil}}
	authorize(&reduced)
	competitor := reduced
	authorize(&competitor)
	barrier := make(chan struct{})
	results := make(chan int, 2)
	for _, d := range []membershipDraft{reduced, competitor} {
		go func() { <-barrier; results <- membershipRequest(control, "PUT", endpoint, f.token, d).Code }()
	}
	close(barrier)
	first, second := <-results, <-results
	if !(first == 200 && second == 409 || first == 409 && second == 200) {
		t.Fatalf("concurrent publications %d, %d", first, second)
	}
	call("control", "GET", endpoint+"?version="+accepted.Version, nil, 200, &active)
	if active.MaxLevel != 3 || len(active.History) != 2 {
		t.Fatal("history changed")
	}
	call("control", "GET", me, nil, 200, &result)
	if result.Level != 1 || result.Favorites != 100 {
		t.Fatal("downgrade not atomic")
	}
	deletionExec(t, f.ctx, control, "UPDATE control.user_levels SET expires_at=clock_timestamp() WHERE policy_version=$1", result.Version)
	call("control", "GET", me, nil, 200, &result)
	if result.Level != 0 || result.Search != 100 {
		t.Fatal("expired assignment retained privileges")
	}
	call("message", "GET", "/api/search?q=x&limit=175", nil, 403, nil)
	deletionExec(t, f.ctx, control, "UPDATE control.instance SET restore_epoch=restore_epoch+1")
	status, e := control.membershipFor(f.ctx, f.user.ID, "2")
	if e != nil || status.Version != "0" || status.Search != 100 {
		t.Fatal("restored policy reactivated", e)
	}
}
