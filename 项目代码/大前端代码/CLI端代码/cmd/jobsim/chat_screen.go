// chat_screen.go
// JobsIM
// Created by Jobs on 2026年12月24日，星期四.

package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net"
	"net/url"
	"os"
	"strings"
	"time"
)

type chatScreen struct {
	conversation, user   string
	output               io.Writer
	seen                 map[string]bool
	lastError, pendingID string
	offline              bool
}

func (s *chatScreen) display(items []json.RawMessage) error {
	initial := s.seen == nil
	if initial {
		s.seen = make(map[string]bool)
	}
	for i, raw := range items {
		var m struct {
			cacheMessage
			Type, Text                                                 string
			Deleted, ContentUnavailable, ForwardUnavailable, Forwarded bool
		}
		if err := json.Unmarshal(raw, &m); err != nil {
			return err
		}
		if m.ConversationID != s.conversation || m.ID == "" || s.seen[m.ID] {
			continue
		}
		s.seen[m.ID] = true
		if m.Deleted || initial && i < len(items)-30 || !initial && m.SenderID == s.user {
			continue
		}
		sender := terminalText(m.SenderID)
		if m.SenderID == s.user {
			sender = tr("我", "Me")
		}
		body := terminalText(m.Text)
		switch {
		case m.ContentUnavailable || m.ForwardUnavailable:
			body = tr("[内容不可用]", "[Content unavailable]")
		case m.Forwarded:
			body = tr("[转发消息]", "[Forwarded message]")
		case m.Type != "text" || body == "":
			body = "[" + terminalText(m.Type) + "]"
		}
		if _, err := fmt.Fprintf(s.output, "%s > %s\n", sender, body); err != nil {
			return err
		}
	}
	return nil
}

// Only /changes imports source events and allocates them to this device.
// /context can report an unchanged head indefinitely. Probe one event without
// advancing the local cursor; the full sync remains the only installer.
func (c *client) chatUnchanged() (bool, error) {
	control, present, err := syncLoadControl(c.store.db, c.epoch)
	if err != nil || !present {
		return false, err
	}
	if control.Paused != "" || control.RetryAt > time.Now().UnixMilli() {
		return true, nil
	}
	if control.Cursor == "" || control.Restriction != "" || control.CatchingUp {
		return false, nil
	}
	path := "/api/sync/changes?cursor=" + url.QueryEscape(control.Cursor) + "&limit=1"
	var raw json.RawMessage
	if err = c.call("GET", syncSchemaPath(path, control.schema()), nil, &raw); err != nil {
		var failure *apiFailure
		if errors.As(err, &failure) && (failure.Status == 429 || failure.Code == "SYNC_STREAM_INCOMPLETE" || failure.Code == "SYNC_EVENT_TOO_LARGE" || failure.Code == "SYNC_METADATA_TOO_LARGE") {
			next := control
			next.CatchingUp = true
			if failure.Status == 429 || failure.Code == "SYNC_STREAM_INCOMPLETE" {
				next.RetryAt = syncDelay(time.Now(), failure.RetryAfter)
			} else {
				next.Paused = failure.Code
			}
			if _, saveErr := c.store.updateSync(control, next, nil); saveErr != nil {
				return false, saveErr
			}
			return false, err
		}
		if isAPIStatus(err, 403, 409) {
			return false, nil
		}
		return false, err
	}
	delta, err := syncReadChanges(raw, control.Position, c.epoch, control.Permission, control.schema())
	return err == nil && !delta.HasMore && delta.Position == control.Position, nil
}

func (c *client) refreshChat(out io.Writer) {
	s := c.liveChat
	if c.token == "" {
		return
	}
	unchanged, err := c.chatUnchanged()
	if err == nil && !unchanged {
		previous := s.output
		s.output = out
		err = c.command("sync", s.conversation)
		s.output = previous
	}
	if c.token == "" {
		fmt.Fprintln(out, terminalColor(os.Stdout, "31", tr("登录已失效，请按回车退出会话。", "Session expired. Press Enter to leave the chat.")))
	} else if err != nil && !s.offline {
		s.lastError = chatErrorDetail(err)
		fmt.Fprintln(out, terminalColor(os.Stdout, "31", tr("收取失败，输入 /error 查看详情。", "Receive failed. Use /error for details.")))
	}
	s.offline = err != nil
}

// Never echo response bodies, authorization headers, file paths or message text.
func chatErrorDetail(err error) string {
	var api *apiFailure
	var network net.Error
	var syncErr *syncFailure
	switch {
	case errors.As(err, &api):
		status := fmt.Sprintf("HTTP %d", api.Status)
		if staleSendAdmission(api.Code) || oneOf(api.Code, "RATE_LIMITED", "UNAUTHORIZED", "MESSAGE_RESULT_NOT_FOUND", "RESTORE_EPOCH_CHANGED", "ACCESS_EXPIRED") {
			status += " " + api.Code
		}
		return status
	case errors.As(err, &network):
		return tr("网络连接失败，请检查连接后输入 /sync。", "Network error. Check the connection and use /sync.")
	case errors.As(err, &syncErr):
		return tr("同步状态受限，请输入 /sync 重新同步。", "Sync is restricted. Use /sync to refresh.")
	default:
		return tr("请检查命令参数与本机存储。输入 /outbox 核对待发消息。", "Check arguments and local storage. Use /outbox to inspect pending messages.")
	}
}

func (s *chatScreen) failure(err error, sending bool) {
	s.lastError = chatErrorDetail(err)
	if s.pendingID != "" {
		s.lastError += tr(" 待确认的原消息 ID ", " Pending original ID ") + terminalText(s.pendingID)
		s.pendingID = ""
	}
	if sending {
		reportError(tr("发送未确认，输入 /error 查看详情。", "Send not confirmed. Use /error for details."))
	} else {
		reportError(tr("操作失败，输入 /error 查看详情。", "Operation failed. Use /error for details."))
	}
}

func (s *chatScreen) details() {
	if s == nil || strings.TrimSpace(s.lastError) == "" {
		notice(tr("暂无错误。", "No error recorded."))
		return
	}
	reportError(s.lastError)
}
