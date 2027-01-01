// Created by Jobs on 2026年11月16日，星期一.
package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/url"
	"strconv"
	"strings"
	"time"
)

func (c *client) syncCurrent(store *localStore, pair *authPair) bool {
	if store == nil || store.checkSyncFile() != nil {
		return false
	}
	if c.store != store || c.token == "" || c.base != store.identity.Origin || c.user != store.identity.UserID || c.deployment != store.identity.DeploymentID || c.epoch != store.epoch || c.serverDevice != store.identity.DeviceID {
		return false
	}
	return pair == nil || c.auth != nil && c.auth.owns(*pair)
}

// A paused page retains its cursor and is distinct from a rejected permission snapshot.
func syncDelay(now time.Time, value string) int64 {
	delay := 3 * time.Second
	if seconds, e := strconv.ParseInt(value, 10, 32); e == nil && seconds > 3 {
		delay = time.Duration(seconds) * time.Second
	} else if date, e := http.ParseTime(value); e == nil && date.Sub(now) > delay {
		delay = date.Sub(now)
	}
	return now.Add(delay).UnixMilli()
}
func (c *client) authoritativeSync() (err error) {
	c.syncMu.Lock()
	defer c.syncMu.Unlock()
	if c.store == nil {
		return syncRefuse("SYNC_STORE_REQUIRED")
	}
	s := c.store
	var pair *authPair
	if c.auth != nil {
		p, e := c.auth.snapshot()
		if e != nil {
			return e
		}
		pair = &p
		if p.SourceContextID != "personal" || !syncUUIDPattern.MatchString(p.FamilyID) {
			return syncRefuse("SYNC_NATIVE_IDENTITY_REQUIRED")
		}
	}
	current := func() bool { return c.syncCurrent(s, pair) }
	if !current() {
		return syncRefuse("SYNC_CONTEXT_CHANGED")
	}
	// Probe before taking durable responsibility; old servers must not strand a new store.
	var initial struct {
		Deployment string `json:"deploymentId"`
		Epoch      string `json:"restoreEpoch"`
		Features   struct {
			Authority bool `json:"authoritative_sync"`
			JetStream bool `json:"sync_jetstream"`
			Self      bool `json:"sync_self_state"`
		} `json:"features"`
	}
	responsible, e := s.syncResponsible()
	if e != nil {
		return e
	}
	if !responsible {
		if err = c.call("GET", "/api/bootstrap", nil, &initial); err != nil {
			return err
		}
		if !current() {
			return syncRefuse("SYNC_CONTEXT_CHANGED")
		}
		if initial.Deployment != c.deployment || initial.Epoch != c.epoch {
			return syncRefuse("RESTORE_EPOCH_CHANGED")
		}
		if !initial.Features.Authority || !initial.Features.JetStream {
			return syncRefuse("SYNC_CAPABILITY_REQUIRED")
		}
	}
	control, err := s.ensureSync()
	if err != nil {
		return err
	}
	if control.RetryAt > time.Now().UnixMilli() {
		return syncRefuse("SYNC_BACKOFF")
	}
	defer func() {
		if err != nil && current() {
			code := "SYNC_UNAVAILABLE"
			var failure *syncFailure
			var api *apiFailure
			if errors.As(err, &failure) {
				code = failure.Code
			} else if errors.As(err, &api) {
				code = api.Code
			}
			if code == "SYNC_CATCHING_UP" || code == "SYNC_LOCAL_GUARD_CHANGED" {
				return
			}
			var transport *url.Error
			interrupted := control.Cursor != "" && control.CatchingUp && errors.As(err, &transport)
			if interrupted || code == "SYNC_NO_PROGRESS" || code == "SYNC_EVENT_TOO_LARGE" || code == "SYNC_METADATA_TOO_LARGE" || api != nil && (api.Status == 429 || api.Code == "SYNC_STREAM_INCOMPLETE") {
				next := control
				next.CatchingUp, next.Paused, next.RetryAt = true, "", 0
				if api != nil && (api.Status == 429 || api.Code == "SYNC_STREAM_INCOMPLETE") {
					next.RetryAt = syncDelay(time.Now(), api.RetryAfter)
				} else if interrupted || code == "SYNC_NO_PROGRESS" {
					next.RetryAt = syncDelay(time.Now(), "")
				} else {
					next.Paused = code
				}
				if _, guardErr := s.updateSync(control, next, nil); guardErr != nil {
					err = fmt.Errorf("%w; sync pause: %v", err, guardErr)
				}
				return
			}
			obsolete := code == "SNAPSHOT_EXPIRED" || code == "SNAPSHOT_INVALIDATED" || code == "SYNC_SNAPSHOT_EXPIRED" || code == "SYNC_PERMISSION_CHANGED"
			if restrictErr := s.restrictSync(code, obsolete); restrictErr != nil {
				err = fmt.Errorf("%w; local restriction failed: %v", err, restrictErr)
			}
			c.lookup = nil
		}
	}()
	// Responsibility is already durable; broker failure cannot restore legacy reads.
	if err = s.drainSyncCleanup(); err != nil {
		return err
	}
	call := func(method, path string, body any) (json.RawMessage, error) {
		if !current() {
			return nil, syncRefuse("SYNC_CONTEXT_CHANGED")
		}
		var raw json.RawMessage
		e := c.call(method, path, body, &raw)
		if !current() {
			return nil, syncRefuse("SYNC_CONTEXT_CHANGED")
		}
		return raw, e
	}
	bootstrap, err := call("GET", "/api/bootstrap", nil)
	if err != nil {
		return err
	}
	var boot struct {
		Deployment string `json:"deploymentId"`
		Epoch      string `json:"restoreEpoch"`
		Features   struct {
			Authority bool `json:"authoritative_sync"`
			JetStream bool `json:"sync_jetstream"`
			Self      bool `json:"sync_self_state"`
		} `json:"features"`
	}
	if syncDecode(bootstrap, &boot) != nil {
		return syncRefuse("SYNC_INVALID_BOOTSTRAP")
	}
	if boot.Deployment != c.deployment || boot.Epoch != c.epoch {
		return syncRefuse("RESTORE_EPOCH_CHANGED")
	}
	if !boot.Features.Authority || !boot.Features.JetStream {
		return syncRefuse("SYNC_CAPABILITY_REQUIRED")
	}
	if boot.Features.Self && control.schema() != "2" {
		control, err = s.selectSyncSchema(control, "2")
		if err != nil {
			return err
		}
	}
	if control.schema() == "2" && !boot.Features.Self {
		return syncRefuse("SYNC_CAPABILITY_REQUIRED")
	}
	registrationBody := map[string]string{"requestId": control.RegistrationRequestID, "storeGeneration": control.StoreGeneration}
	if control.schema() == "2" {
		registrationBody["schemaVersion"] = "2"
	}
	registration, err := call("PUT", "/api/sync/device", registrationBody)
	if err != nil {
		return err
	}
	var bound struct {
		syncBinding
		Qualification string `json:"qualification"`
		Ack           *bool  `json:"qualifiedAck"`
		Schema        string `json:"schemaVersion"`
	}
	if syncDecode(registration, &bound) != nil || bound.Qualification != "transport_only" || bound.Ack == nil || *bound.Ack || !syncUUIDPattern.MatchString(bound.StreamID) {
		return syncRefuse("SYNC_INVALID_REGISTRATION")
	}
	if control.schema() == "2" && bound.Schema != "2" {
		return syncRefuse("SYNC_SCHEMA_MISMATCH")
	}
	if err = bound.syncBinding.check(control.syncBinding, false); err != nil {
		return err
	}
	if control.StreamID != "" && control.StreamID != bound.StreamID {
		return syncRefuse("SYNC_CONTEXT_CHANGED")
	}
	next := control
	next.StreamID = bound.StreamID
	next.CatchingUp = true
	control, err = s.updateSync(control, next, nil)
	if err != nil {
		return err
	}
	contextRaw, err := call("GET", syncSchemaPath("/api/sync/context", control.schema()), nil)
	if err != nil {
		return err
	}
	var context struct {
		syncBinding
		Head          string `json:"head"`
		Permission    string `json:"permissionGeneration"`
		Qualification string `json:"qualification"`
		Ack           *bool  `json:"qualifiedAck"`
		After         *bool  `json:"afterReceiptEnabled"`
		Coverage      struct {
			Schema string `json:"schemaVersion"`
		} `json:"coverage"`
	}
	if syncDecode(contextRaw, &context) != nil || context.Qualification != "transport_only" || context.Ack == nil || *context.Ack || context.After == nil || *context.After || !syncDigestPattern.MatchString(context.Permission) {
		return syncRefuse("SYNC_INVALID_CONTEXT")
	}
	if control.schema() == "2" && context.Coverage.Schema != "2" {
		return syncRefuse("SYNC_SCHEMA_MISMATCH")
	}
	if err = context.syncBinding.check(control.syncBinding, true); err != nil {
		return err
	}
	if _, err = syncCounter(context.Head); err != nil {
		return err
	}
	if control.Permission != "" && control.Permission != context.Permission {
		if err = s.restrictSync("SYNC_PERMISSION_CHANGED", true); err != nil {
			return err
		}
		control, _, err = syncLoadControl(s.db, s.epoch)
		if err != nil {
			return err
		}
	}
	var manifest *syncManifest
	var pages []syncPage
	var projections []syncProjection
	classification := control.Classification
	cursor, position := control.Cursor, control.Position
	if cursor == "" || control.Restriction != "" || control.Permission != context.Permission {
		if len(control.SnapshotRequest) == 0 {
			request, e := syncNewUUID()
			if e != nil {
				return e
			}
			next = control
			next.SnapshotRequest, _ = json.Marshal(map[string]any{"requestId": request, "storeGeneration": control.StoreGeneration, "schemaVersion": control.schema(), "pageSize": 100})
			control, err = s.updateSync(control, next, nil)
			if err != nil {
				return err
			}
		}
		raw, e := call("POST", "/api/sync/snapshots", control.SnapshotRequest)
		if e != nil {
			return e
		}
		m, e := syncReadManifest(raw, control.syncBinding)
		if e != nil {
			return e
		}
		manifest = &m
		if m.SchemaVersion != control.schema() {
			return syncRefuse("SYNC_SCHEMA_MISMATCH")
		}
		if m.PermissionGeneration != context.Permission {
			return syncRefuse("SYNC_PERMISSION_CHANGED")
		}
		if len(control.Manifest) != 0 && !syncEqual(control.Manifest, m.Raw) {
			return syncRefuse("SYNC_STAGE_CHANGED")
		}
		next = control
		next.Manifest = m.Raw
		control, err = s.updateSync(control, next, nil)
		if err != nil {
			return err
		}
		seen := map[string]bool{}
		for index := range m.PageManifest {
			raw, e = call("GET", "/api/sync/snapshots/"+m.SnapshotID+"/pages/"+fmt.Sprint(index), nil)
			if e != nil {
				return e
			}
			page, e := syncReadPage(raw, m, index)
			if e != nil {
				return e
			}
			for _, ref := range page.Refs {
				if seen[ref.key()] {
					return syncRefuse("SYNC_DUPLICATE_REFERENCE")
				}
				seen[ref.key()] = true
			}
			control, err = s.updateSync(control, control, &page)
			if err != nil {
				return err
			}
			pages = append(pages, page)
			projections = append(projections, page.Items...)
		}
		digests := make([]string, len(m.PageManifest))
		for i, page := range m.PageManifest {
			digests[i] = page.Digest
		}
		validated, e := call("POST", "/api/sync/snapshots/"+m.SnapshotID+"/validate", map[string]any{"pageDigests": digests})
		if e != nil {
			return e
		}
		classification, err = syncValidation(validated, m)
		if err != nil {
			return err
		}
		cursor, position = m.BoundaryToken, m.Boundary
	}
	// The last snapshot page and its first delta are one install. Later pages each commit separately.
	deadline := time.Now().Add(2 * time.Second)
	rounds, inRound := 1, 0
	seenCursors := map[string]bool{cursor: true}
	if manifest == nil && control.CatchingUp && control.PreviousCursor != "" {
		seenCursors[control.PreviousCursor] = true
	}
	observedHead, _ := syncCounter(context.Head)
	for {
		inRound++
		raw, e := call("GET", syncSchemaPath("/api/sync/changes?cursor="+url.QueryEscape(cursor)+"&limit=500", control.schema()), nil)
		if e != nil {
			return e
		}
		delta, e := syncReadChanges(raw, position, s.epoch, context.Permission, control.schema())
		if e != nil {
			return e
		}
		head, _ := syncCounter(delta.Head)
		if head < observedHead {
			return syncRefuse("SYNC_CONTINUITY_GAP")
		}
		observedHead = head
		if delta.HasMore && position == delta.Position || position != delta.Position && seenCursors[delta.Cursor] {
			return syncRefuse("SYNC_NO_PROGRESS")
		}
		next = control
		var proofs []syncProof
		if delta.HasMore {
			next.PreviousCursor = cursor
		} else {
			next.PreviousCursor = ""
			proofs, err = c.syncOutboxProofs(call, current, &next)
			if err != nil {
				return err
			}
		}
		next.Cursor, next.Position, next.Permission, next.Classification = delta.Cursor, delta.Position, delta.Permission, classification
		if !current() {
			return syncRefuse("SYNC_CONTEXT_CHANGED")
		}
		if err = s.commitSync(control, next, manifest, pages, append(projections, delta.Items...), delta, proofs, current, &control); err != nil {
			return err
		}
		c.lookup = nil
		if err = s.drainSyncCleanup(); err != nil {
			return err
		}
		if !current() {
			return syncRefuse("SYNC_CONTEXT_CHANGED")
		}
		if !delta.HasMore {
			return nil
		}
		if inRound >= 8 || !time.Now().Before(deadline) {
			// Leave long-running streams resumable by the next chat tick or explicit sync.
			if rounds >= 8 {
				return syncRefuse("SYNC_CATCHING_UP")
			}
			time.Sleep(50 * time.Millisecond)
			if !current() {
				return syncRefuse("SYNC_CONTEXT_CHANGED")
			}
			rounds++
			inRound = 0
			deadline = time.Now().Add(2 * time.Second)
		}
		manifest, pages, projections = nil, nil, nil
		cursor, position = control.Cursor, control.Position
		seenCursors[cursor] = true
	}
}

func (c *client) syncOutboxProofs(call func(string, string, any) (json.RawMessage, error), current func() bool, next *syncControl) ([]syncProof, error) {
	// Only the last page reviews original intents. Commit its bookmark with the verified page.
	const query = "WHERE client_msg_id>? AND restore_epoch=? AND state!='confirmed' ORDER BY client_msg_id LIMIT 32"
	items, err := c.store.readOutbox(query, next.ReviewAfter, c.epoch)
	if err == nil && len(items) == 0 && next.ReviewAfter != "" {
		items, err = c.store.readOutbox(query, "", c.epoch)
	}
	if err != nil {
		return nil, err
	}
	proofs := []syncProof{}
	next.ReviewAfter = ""
	for _, p := range items {
		next.ReviewAfter = p.ClientMsgID
		if !c.isSealedIntent(p) {
			continue
		}
		if p.State == "confirmed" || p.RestoreEpoch != c.epoch || p.UserID != c.user || p.DeploymentID != c.deployment || !syncUUIDPattern.MatchString(p.ConversationID) {
			continue
		}
		raw, e := call("POST", "/api/conversations/"+url.PathEscape(p.ConversationID)+"/message-results", p.payload())
		if !current() {
			return nil, syncRefuse("SYNC_CONTEXT_CHANGED")
		}
		if e != nil {
			var api *apiFailure
			if errors.As(e, &api) && (api.Status == 401 || api.Status == 429 || api.Code == "RESTORE_EPOCH_CHANGED" || api.Code == "STORE_GENERATION_CHANGED" || api.Code == "DEPLOYMENT_CHANGED") {
				return nil, e
			}
			continue
		}
		m, e := syncValidateMessage(raw, false)
		if e != nil || m.ClientMsgID != p.ClientMsgID || m.SenderID != p.UserID || m.ConversationID != p.ConversationID {
			continue
		}
		proofs = append(proofs, syncProof{Original: p, Result: raw, Guard: next.Guard})
	}
	return proofs, nil
}

func (c *client) reconcileReadOnly(p pending) error {
	if !c.isSealedIntent(p) {
		return fmt.Errorf("E2EE: cannot upload a legacy pending body")
	}
	if c.store == nil || p.UserID != c.user || p.DeploymentID != c.deployment || p.RestoreEpoch != c.epoch || c.store.epoch != c.epoch {
		return syncRefuse("SYNC_CONTEXT_CHANGED")
	}
	guard := ""
	if control, present, err := syncLoadControl(c.store.db, c.epoch); err != nil {
		return err
	} else if present {
		guard = control.Guard
	}
	var result json.RawMessage
	if err := c.call("POST", "/api/conversations/"+url.PathEscape(p.ConversationID)+"/message-results", p.payload(), &result); err != nil {
		return err
	}
	m, err := syncValidateMessage(result, false)
	if err != nil {
		return err
	}
	if m.ClientMsgID != p.ClientMsgID || m.SenderID != p.UserID || m.ConversationID != p.ConversationID {
		return syncRefuse("SYNC_OUTBOX_RESULT_INVALID")
	}
	if err = c.store.confirmReadOnly(p, result, guard); err != nil {
		return err
	}
	if err = c.store.drainSyncCleanup(); err != nil {
		return err
	}
	if c.liveChat != nil {
		return nil
	}
	return printJSON(map[string]any{"source": "read_only_original_result", "clientMsgId": p.ClientMsgID, "messageId": m.ID, "confirmed": true})
}

func syncProtectedPath(method, path string) bool {
	if strings.HasPrefix(path, "/api/sync/") || strings.HasPrefix(path, "/api/auth/") || path == "/api/bootstrap" {
		return false
	}
	return strings.HasPrefix(path, "/api/conversations") || strings.HasPrefix(path, "/api/messages") || strings.HasPrefix(path, "/api/search") || strings.HasPrefix(path, "/api/favorites") || strings.HasPrefix(path, "/api/media") || strings.HasPrefix(path, "/api/me/preferences")
}
func (c *client) syncHTTPGuard(method, path string) (string, error) {
	if c.store == nil || !syncProtectedPath(method, path) {
		return "", nil
	}
	responsible, err := c.store.syncResponsible()
	if err != nil || !responsible {
		return "", err
	}
	control, present, err := syncLoadControl(c.store.db, c.store.epoch)
	if err != nil {
		return "", err
	}
	if !present {
		return "", syncRefuse("SYNC_STORE_INVALID")
	}
	if !(method == "POST" && strings.HasSuffix(path, "/message-results")) {
		if err = c.store.syncReady(); err != nil {
			return "", err
		}
	}
	identity, _ := json.Marshal(c.store.identity)
	return fingerprint(string(identity)+"|"+c.base+"|"+c.user+"|"+c.epoch+"|"+c.serverDevice) + ":" + control.Guard, nil
}
func (c *client) syncHTTPAfter(stamp string) error {
	if stamp == "" {
		return nil
	}
	if c.store == nil {
		return syncRefuse("SYNC_CONTEXT_CHANGED")
	}
	control, present, err := syncLoadControl(c.store.db, c.store.epoch)
	if err != nil {
		return err
	}
	identity, _ := json.Marshal(c.store.identity)
	expected := fingerprint(string(identity)+"|"+c.base+"|"+c.user+"|"+c.epoch+"|"+c.serverDevice) + ":" + control.Guard
	if !present || stamp != expected {
		return syncRefuse("SYNC_LOCAL_GUARD_CHANGED")
	}
	return nil
}

func (c *client) observeMessageGlobals(method, path string, request any, raw json.RawMessage) error {
	if len(raw) == 0 || c.store == nil {
		return nil
	}
	u, err := url.ParseRequestURI(path)
	if err != nil {
		return syncRefuse("SYNC_ROUTE_INVALID")
	}
	parts := strings.Split(strings.Trim(u.Path, "/"), "/")
	expectedID, expectedConversation := "", ""
	if len(parts) >= 3 && parts[0] == "api" && parts[1] == "messages" {
		expectedID = parts[2]
	}
	if len(parts) >= 4 && parts[0] == "api" && parts[1] == "conversations" {
		expectedConversation = parts[2]
	}
	if u.Path == "/api/search" || u.Path == "/api/favorites" {
		expectedConversation = u.Query().Get("conversationId")
	}
	if expectedID == "" && expectedConversation == "" && u.Path != "/api/search" && u.Path != "/api/favorites" {
		return nil
	}
	var original struct {
		ClientMsgID string `json:"clientMsgId"`
	}
	resultRoute := method == "POST" && strings.HasSuffix(u.Path, "/message-results")
	if resultRoute {
		body, e := json.Marshal(request)
		if e != nil || syncDecode(body, &original) != nil || original.ClientMsgID == "" {
			return syncRefuse("SYNC_ROUTE_INVALID")
		}
	}
	var value any
	if err := syncDecode(raw, &value); err != nil {
		return err
	}
	var ids []string
	var visit func(any) error
	visit = func(value any) error {
		switch node := value.(type) {
		case []any:
			for _, item := range node {
				if err := visit(item); err != nil {
					return err
				}
			}
		case map[string]any:
			if _, isMessage := node["conversationId"]; isMessage {
				if _, hasClientID := node["clientMsgId"]; hasClientID {
					body, _ := json.Marshal(node)
					message, err := syncValidateMessage(body, false)
					if err != nil {
						return err
					}
					if expectedID != "" && message.ID != expectedID || expectedConversation != "" && message.ConversationID != expectedConversation || resultRoute && (message.ClientMsgID != original.ClientMsgID || message.SenderID != c.user) {
						return syncRefuse("SYNC_ROUTE_MISMATCH")
					}
					if node["deleted"] == true {
						ids = append(ids, message.ID)
					}
				}
			}
			for _, key := range []string{"items", "message"} {
				if child, ok := node[key]; ok {
					if err := visit(child); err != nil {
						return err
					}
				}
			}
		}
		return nil
	}
	if err := visit(value); err != nil {
		return err
	}
	if len(ids) == 0 {
		return nil
	}
	tx, err := c.store.db.Begin()
	if err != nil {
		return err
	}
	defer tx.Rollback()
	for _, id := range ids {
		if err = syncRecordGlobalTx(tx, c.epoch, id); err != nil {
			return err
		}
	}
	control, present, err := syncLoadControl(tx, c.epoch)
	if err != nil {
		return err
	}
	if present {
		control.Guard, err = syncNewUUID()
		if err != nil {
			return err
		}
		if err = syncSaveControl(tx, c.epoch, control); err != nil {
			return err
		}
	}
	if err = tx.Commit(); err != nil {
		return err
	}
	c.lookup = nil
	return c.store.drainSyncCleanup()
}

func (c *client) syncCommand(cmd, args string) (bool, error) {
	if c.store == nil {
		return false, nil
	}
	if cmd == "sync-status" {
		value, err := c.store.syncSummary()
		if err != nil {
			return true, err
		}
		return true, printJSON(value)
	}
	if cmd == "local-history" {
		parts := strings.Fields(args)
		if len(parts) != 1 {
			return true, fmt.Errorf("local-history CONVERSATION_ID")
		}
		if !c.syncCurrent(c.store, nil) {
			return true, syncRefuse("SYNC_CONTEXT_CHANGED")
		}
		items, err := c.store.localHistory(parts[0])
		if err != nil {
			return true, err
		}
		return true, printJSON(map[string]any{"source": "verified_local_history_read_only", "restoreEpoch": c.epoch, "items": items, "cloudPermission": false, "qualifiedAck": false})
	}
	if cmd != "sync" && cmd != "history" && cmd != "conversations" {
		return false, nil
	}
	responsible, err := c.store.syncResponsible()
	if err != nil {
		return true, err
	}
	if !responsible && !(cmd == "sync" && strings.TrimSpace(args) == "") {
		var boot struct {
			Deployment string `json:"deploymentId"`
			Epoch      string `json:"restoreEpoch"`
			Features   struct {
				Authority bool `json:"authoritative_sync"`
			} `json:"features"`
		}
		if err = c.call("GET", "/api/bootstrap", nil, &boot); err != nil {
			return true, err
		}
		if boot.Deployment != c.deployment || boot.Epoch != c.epoch {
			return true, syncRefuse("SYNC_CONTEXT_CHANGED")
		}
		if !boot.Features.Authority {
			return false, nil
		}
	}
	parts := strings.Fields(args)
	if len(parts) > 1 || cmd == "history" && len(parts) != 1 || cmd == "conversations" && len(parts) != 0 && (len(parts) != 1 || parts[0] != "all") {
		return true, fmt.Errorf("use sync [CONVERSATION_ID], history CONVERSATION_ID or conversations [all]; old history cursors are not stream cursors")
	}
	if err = c.authoritativeSync(); err != nil {
		return true, err
	}
	if cmd == "conversations" {
		rows, err := c.store.db.Query("SELECT payload FROM conversations WHERE epoch=? ORDER BY id", c.epoch)
		if err != nil {
			return true, err
		}
		defer rows.Close()
		items := []json.RawMessage{}
		for rows.Next() {
			var raw string
			if err = rows.Scan(&raw); err != nil {
				return true, err
			}
			items = append(items, json.RawMessage(raw))
		}
		if err = rows.Err(); err != nil {
			return true, err
		}
		if err = rows.Close(); err != nil {
			return true, err
		}
		control, present, err := syncLoadControl(c.store.db, c.epoch)
		if err != nil {
			return true, err
		}
		if present && control.schema() == "2" {
			value, err := c.store.selfConversationListing(items, len(parts) == 1)
			if err != nil {
				return true, err
			}
			return true, printJSON(value)
		}
		return true, printJSON(map[string]any{"source": "authoritative_sync", "items": items})
	}
	if len(parts) == 1 {
		items, err := c.store.history(parts[0])
		if err != nil {
			return true, err
		}
		if c.liveChat != nil {
			return true, c.liveChat.display(c.visibleChat(items))
		}
		return true, printJSON(map[string]any{"source": "authoritative_sync", "items": c.visibleChat(items), "restoreEpoch": c.epoch, "qualifiedAck": false})
	}
	value, err := c.store.syncSummary()
	if err != nil {
		return true, err
	}
	return true, printJSON(value)
}
