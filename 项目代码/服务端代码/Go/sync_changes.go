// sync_changes.go
// JobsIM
// Created by Jobs on 2026年12月25日，星期五.

package jobsim

import (
	"encoding/base64"
	"encoding/json"
	"errors"
)

const syncChangesBytes = 1 << 20

type syncChangeEvent struct {
	position int64
	id       string
	raw      []byte
	digest   string
}

func syncChangeTooLarge() error {
	return fail(409, "SYNC_EVENT_TOO_LARGE", "A complete synchronization event cannot fit in one response")
}

// Bound the complete wire representation, not the source body or the number of
// references. Never publish an empty, nonterminal page or split a projection.
func (a *App) syncChangesPage(u User, reg syncRegistration, view syncView, permission string, position, head int64,
	events []syncChangeEvent, project func(syncRef) (syncProjection, error)) (json.RawMessage, error) {
	items := []json.RawMessage{}
	page := map[string]any{
		"items": items, "cursor": "", "position": "", "head": str(head), "hasMore": true,
		"restoreEpoch": u.RestoreEpoch, "permissionGeneration": view.Permission,
		"authorizedScopes": view.Scopes, "snapshotRequired": permission != view.Permission, "qualifiedAck": false,
	}
	fixed, err := json.Marshal(page)
	if err != nil {
		return nil, err
	}
	// Base64url signatures and decimal positions require no JSON escaping.
	// Encoder.Encode adds LF, and false occupies one more byte than true.
	boundary := func(end int64) (string, int) {
		token := a.syncEncodeCursor(u, reg, str(end), permission)
		size := len(fixed) + len(token) + len(str(end)) + 1
		if end == head {
			size++
		}
		return token, size
	}
	cursor, size := boundary(position)
	if size > syncChangesBytes {
		return nil, fail(409, "SYNC_METADATA_TOO_LARGE", "Synchronization context exceeds the response limit")
	}

	var hidden []string
	var from int64
	redaction := func(end int64, digest string) ([]byte, error) {
		return json.Marshal(map[string]any{"kind": "redacted", "from": str(from), "to": str(end), "rangeDigest": digest})
	}
	flush := func() error {
		if len(hidden) > 0 {
			// Replace the fixed-width digest once per run, not once per position.
			row, err := redaction(position, syncJSONDigest(hidden))
			if err != nil {
				return err
			}
			items[len(items)-1] = row
			hidden = nil
		}
		return nil
	}
	itemBytes := 0
	for _, v := range events {
		if v.position != position+1 || v.position > head {
			return nil, fail(503, "SYNC_STREAM_INCOMPLETE", "Missing continuous stream position")
		}
		var ref syncRef
		if err = json.Unmarshal(v.raw, &ref); err != nil {
			return nil, err
		}
		envelope, err := json.Marshal(map[string]any{"position": str(v.position), "originEventId": v.id, "ref": ref})
		if err != nil || syncDigest(envelope) != v.digest {
			return nil, fail(503, "SYNC_EVENT_INTEGRITY_FAILED", "Immutable event envelope failed integrity verification")
		}
		projection, err := project(ref)
		if err != nil {
			var api *apiError
			if len(items) > 0 && errors.As(err, &api) && api.Code == "SYNC_EVENT_TOO_LARGE" {
				break
			}
			return nil, err
		}

		var item []byte
		replace := projection.State == "redacted" && len(hidden) > 0
		if projection.State == "redacted" {
			if !replace {
				from = v.position
			}
			item, err = redaction(v.position, v.digest)
		} else {
			if err = flush(); err != nil {
				return nil, err
			}
			item, err = json.Marshal(map[string]any{
				"kind": "reference", "position": str(v.position), "originEventId": v.id, "eventDigest": v.digest,
				"eventEnvelope": base64.RawURLEncoding.EncodeToString(envelope), "ref": ref, "projection": projection,
			})
		}
		if err != nil {
			return nil, err
		}
		nextBytes := itemBytes + len(item)
		if replace {
			nextBytes -= len(items[len(items)-1])
		} else if len(items) > 0 {
			nextBytes++ // comma
		}
		nextCursor, overhead := boundary(v.position)
		if nextBytes+overhead > syncChangesBytes {
			if len(items) == 0 {
				return nil, syncChangeTooLarge()
			}
			break
		}
		if replace {
			items[len(items)-1] = item
		} else {
			items = append(items, item)
		}
		if projection.State == "redacted" {
			hidden = append(hidden, v.digest)
		}
		cursor, position, itemBytes = nextCursor, v.position, nextBytes
	}
	if err = flush(); err != nil {
		return nil, err
	}
	if position < head && len(items) == 0 {
		return nil, fail(503, "SYNC_STREAM_INCOMPLETE", "Missing continuous stream position")
	}
	page["items"], page["cursor"], page["position"], page["hasMore"] = items, cursor, str(position), position < head
	raw, err := json.Marshal(page)
	if err != nil {
		return nil, err
	}
	if len(raw)+1 > syncChangesBytes {
		return nil, fail(503, "SYNC_RESPONSE_TOO_LARGE", "Encoded synchronization response exceeds the limit")
	}
	return raw, nil
}
