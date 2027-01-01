// sync_changes_test.go
// JobsIM
// Created by Jobs on 2026年12月25日，星期五.

package jobsim

import (
	"encoding/json"
	"errors"
	"net/http/httptest"
	"strings"
	"testing"
)

func changeEvents(first int64, count int) []syncChangeEvent {
	events := make([]syncChangeEvent, count)
	for i := range events {
		n := first + int64(i)
		ref := syncRef{Owner: "message", Kind: "message", ID: str(n), Revision: "1", RevisionEpoch: "1", State: "active"}
		raw, _ := json.Marshal(ref)
		id := "origin-" + str(n)
		digest := syncJSONDigest(map[string]any{"position": str(n), "originEventId": id, "ref": ref})
		events[i] = syncChangeEvent{n, id, raw, digest}
	}
	return events
}

func TestSyncChangesWireBudgetAndContinuation(t *testing.T) {
	a := &App{Config: Config{Key: []byte("test"), DeploymentID: "test"}}
	u := User{ID: "reader", DeviceID: "device", RestoreEpoch: "1"}
	reg := syncRegistration{Store: "store", Stream: "stream", Schema: "2"}
	view := syncView{Permission: "new", Scopes: []readableScope{{ID: "group<&"}}}
	const start int64 = 9007199254740992
	events := changeEvents(start+1, 6)
	project := func(ref syncRef) (syncProjection, error) {
		if ref.ID == str(start+2) || ref.ID == str(start+3) {
			return syncProjection{State: "redacted"}, nil
		}
		return syncProjection{Ref: ref, State: "available", Object: strings.Repeat("<&>中文", 20000)}, nil
	}
	for _, bounds := range [][2]int{{0, 4}, {4, 6}, {6, 6}} {
		first, end := bounds[0], bounds[1]
		page, err := a.syncChangesPage(u, reg, view, "old", start+int64(first), start+6, events[first:], project)
		if err != nil {
			t.Fatal(err)
		}
		w := httptest.NewRecorder()
		respond(w, 200, page)
		if w.Body.Len() > syncChangesBytes || w.Body.Len() != len(page)+1 {
			t.Fatalf("actual bytes: %d", w.Body.Len())
		}
		var decoded struct {
			Position, Head, Cursor    string
			HasMore, SnapshotRequired bool
			Items                     []struct{ Kind, From, To, RangeDigest string }
		}
		if err = json.Unmarshal(w.Body.Bytes(), &decoded); err != nil {
			t.Fatal(err)
		}
		token, err := a.syncDecodeCursor(decoded.Cursor, u, reg)
		if err != nil || token.Permission != "old" || !decoded.SnapshotRequired || token.Position != str(start+int64(end)) ||
			decoded.Position != token.Position || decoded.Head != str(start+6) || decoded.HasMore != (end < 6) {
			t.Fatalf("page %d: position=%s, head=%s, more=%t, error=%v", first, decoded.Position, decoded.Head, decoded.HasMore, err)
		}
		if first == 0 {
			if len(decoded.Items) != 3 || decoded.Items[1].Kind != "redacted" || decoded.Items[1].From != str(start+2) ||
				decoded.Items[1].To != str(start+3) || decoded.Items[1].RangeDigest != syncJSONDigest([]string{events[1].digest, events[2].digest}) {
				t.Fatalf("incomplete hidden range: %+v", decoded.Items)
			}
		} else if len(decoded.Items) != end-first {
			t.Fatalf("page %d has %d items", first, len(decoded.Items))
		}
	}
}

func TestSyncChangesExactByteAndFailures(t *testing.T) {
	a := &App{}
	build := func(view syncView, events []syncChangeEvent, n int) (json.RawMessage, error) {
		return a.syncChangesPage(User{}, syncRegistration{}, view, "", 0, 1, events, func(ref syncRef) (syncProjection, error) {
			return syncProjection{Ref: ref, State: "available", Object: strings.Repeat("x", n)}, nil
		})
	}
	events := changeEvents(1, 1)
	small, err := build(syncView{}, events, 0)
	if err != nil {
		t.Fatal(err)
	}
	fits := syncChangesBytes - len(small) - 1
	page, err := build(syncView{}, events, fits)
	w := httptest.NewRecorder()
	respond(w, 200, page)
	if err != nil || w.Body.Len() != syncChangesBytes {
		t.Fatalf("exact limit %d: %v", w.Body.Len(), err)
	}
	for _, tc := range []struct {
		view   syncView
		events []syncChangeEvent
		length int
		status int
		code   string
	}{
		{syncView{}, events, fits + 1, 409, "SYNC_EVENT_TOO_LARGE"},
		{syncView{Scopes: []readableScope{{ID: strings.Repeat("x", syncChangesBytes)}}}, events, 0, 409, "SYNC_METADATA_TOO_LARGE"},
		{syncView{}, nil, 0, 503, "SYNC_STREAM_INCOMPLETE"},
		{syncView{}, changeEvents(2, 1), 0, 503, "SYNC_STREAM_INCOMPLETE"},
	} {
		page, err := build(tc.view, tc.events, tc.length)
		var api *apiError
		if page != nil || !errors.As(err, &api) || api.Code != tc.code || api.Status != tc.status {
			t.Fatalf("expected %s without cursor, got %v", tc.code, err)
		}
	}
}
