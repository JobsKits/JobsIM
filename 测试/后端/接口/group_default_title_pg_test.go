package jobsim

import (
	"net/http/httptest"
	"testing"
)

func TestGroupDefaultTitleUpgradeAndPermissionsPG(t *testing.T) {
	fixture := newDeletionPG(t, 2)
	conversation := fixture.nodes["conversation"]
	member, memberToken := uiRegressionPeer(t, fixture)
	manager, managerToken := uiRegressionPeer(t, fixture)
	pending, pendingToken := uiRegressionPeer(t, fixture)
	uiRegressionFriend(t, fixture, member, memberToken)
	uiRegressionFriend(t, fixture, manager, managerToken)
	uiRegressionFriend(t, fixture, pending, pendingToken)

	call := func(method, path, token string, data any, status int) map[string]any {
		t.Helper()
		return deletionBody(t, uiRegressionCall(conversation, method, path, token, data), status)
	}
	assertTitle := func(value map[string]any, count int, title string, automatic bool) {
		t.Helper()
		if value["title"] != title || value["memberCount"] != float64(count) || value["usesDefaultTitle"] != automatic {
			t.Fatalf("title %q / count %d / automatic %t required, got %v / %v / %v",
				title, count, automatic, value["title"], value["memberCount"], value["usesDefaultTitle"])
		}
	}
	call("PUT", "/api/conversations/invitation-confirmation", pendingToken, map[string]bool{"enabled": true}, 200)
	created := call("POST", "/api/conversations", fixture.token, map[string]any{
		"kind": "group", "contactSelection": true, "requestId": newID(),
		"memberIds": []string{member.ID, manager.ID, pending.ID},
	}, 200)
	assertTitle(created, 3, "群聊（3）", true)
	id := created["id"].(string)
	path := "/api/conversations/" + id
	listed := func() map[string]any {
		t.Helper()
		list := call("GET", "/api/conversations", fixture.token, nil, 200)
		for _, row := range list["items"].([]any) {
			item := row.(map[string]any)
			if item["id"] == id {
				return item
			}
		}
		t.Fatal("original group did not remain in the conversation list")
		return nil
	}

	// Restore the title and migration counter produced by the pre-upgrade app.
	// This database belongs only to the test and all member rows stay in place.
	deletionExec(t, fixture.ctx, conversation, `UPDATE conversation.conversations SET title='群聊' WHERE id=$1`, id)
	deletionExec(t, fixture.ctx, conversation, `UPDATE conversation.instance SET migration_version=1 WHERE singleton`)
	ref := syncRef{Owner: "conversation", Kind: "conversation", ID: id, ConversationID: id}
	revisionBefore, _, err := conversation.syncObjectRevision(fixture.ctx, ref)
	if err != nil {
		t.Fatal(err)
	}
	if err = conversation.migrate(fixture.ctx); err != nil {
		t.Fatal(err)
	}
	assertTitle(listed(), 3, "群聊（3）", true)

	assertProjectedTitle := func(count int, title string, automatic bool) string {
		t.Helper()
		current, epoch, err := conversation.syncObjectRevision(fixture.ctx, ref)
		if err != nil {
			t.Fatal(err)
		}
		ref.Revision, ref.RevisionEpoch = current, epoch
		snapshot, err := conversation.syncHydrate(httptest.NewRequest("GET", path, nil), fixture.user.ID, ref)
		item, ok := snapshot.Object.(Conversation)
		if err != nil || !ok || !snapshot.RevisionMatch || item.MemberCount != count || item.Title != title ||
			item.UsesDefaultTitle == nil || *item.UsesDefaultTitle != automatic {
			t.Fatalf("committed group projection disagrees with the visible title: %v", err)
		}
		return current
	}
	if revision := assertProjectedTitle(3, "群聊（3）", true); revision == revisionBefore {
		t.Fatal("upgrading the historical title did not invalidate existing replicas")
	}

	inbox := call("GET", "/api/conversations/member-invitations", pendingToken, nil, 200)
	invite := inbox["items"].([]any)[0].(map[string]any)["id"]
	call("POST", "/api/conversations/member-invitations/accept", pendingToken, map[string]any{"inviteId": invite}, 200)
	assertProjectedTitle(4, "群聊（4）", true)
	var source map[string]any
	err = fixture.nodes["message"].rpc(fixture.ctx, "conversation", "/internal/member", map[string]any{
		"userId": fixture.user.ID, "conversationId": id, "includeTitle": true,
	}, &source)
	if err != nil || source["title"] != "群聊（4）" {
		t.Fatal("an authorized forwarded source lost the group name", err)
	}
	var exported struct {
		Items []map[string]string `json:"items"`
	}
	err = fixture.nodes["identity"].rpc(fixture.ctx, "conversation", "/internal/export", map[string]string{
		"userId": fixture.user.ID,
	}, &exported)
	if err != nil || len(exported.Items) != 1 || exported.Items[0]["title"] != "群聊（4）" {
		t.Fatal("the export lost the group name", err)
	}
	call("DELETE", path+"/members/"+pending.ID+"?membershipGeneration=1", pendingToken, nil, 200)
	assertProjectedTitle(3, "群聊（3）", true)

	memberTitle := call("PATCH", path, memberToken, map[string]string{"title": "成员能改名"}, 200)
	assertTitle(memberTitle, 3, "成员能改名", false)
	governance := path + "/governance"
	changeGovernance := func(token string, payload map[string]any) {
		t.Helper()
		observed := call("GET", governance, token, nil, 200)
		proposal := managerBody(observed["version"].(string), observed["roleGeneration"].(string))
		for field, value := range payload {
			proposal[field] = value
		}
		call("POST", governance, token, proposal, 200)
	}
	changeGovernance(fixture.token, map[string]any{
		"action": "role", "role": "admin", "targetId": manager.ID,
		"targetMembershipGeneration": "1", "targetRoleGeneration": "1",
	})
	changeGovernance(managerToken, map[string]any{"action": "permissions", "renamePermission": "admins"})
	call("PATCH", path, memberToken, map[string]string{"title": "禁止的改名"}, 403)
	customTitle := call("PATCH", path, managerToken, map[string]string{"title": "群聊"}, 200)
	assertTitle(customTitle, 3, "群聊", false)
	if err = conversation.migrate(fixture.ctx); err != nil {
		t.Fatal(err)
	}
	assertProjectedTitle(3, "群聊", false)
	resetTitle := call("PATCH", path, managerToken, map[string]string{"title": ""}, 200)
	assertTitle(resetTitle, 3, "群聊（3）", true)
}
