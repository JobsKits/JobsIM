// chat_menu.go
// JobsIM
// Created by Jobs on 2026年12月16日，星期三.

package main

import (
	"encoding/json"
	"errors"
	"fmt"
)

var chatMenu = []menuItem{
	{"/sync", "同步新消息", "Sync messages"},
	{"/outbox", "查看待发消息", "View outbox"},
	{"/reconcile", "核对消息结果", "Check a message result"},
	{"/retry", "重试原消息", "Retry a message"},
	{"/audio-call", "语音通话", "Voice call"},
	{"/video-call", "视频通话", "Video call"},
	{"/answer-call", "查看来电", "Check incoming call"},
	{"/back", "返回主菜单", "Back to commands"},
	{"/error", "查看上次错误详情", "Show last error details"},
}

func (c *client) chooseConversation(members bool) error {
	records, err := c.conversationRecords()
	if err != nil {
		return err
	}
	var ids, labels []string
	for _, raw := range records {
		var item struct {
			localConversation
			Title string
		}
		if err = json.Unmarshal(raw, &item); err != nil {
			return err
		}
		if !syncUUIDPattern.MatchString(item.ID) || members && item.Kind != "group" {
			continue
		}
		kind := ""
		switch item.Kind {
		case "direct":
			kind = tr("单聊", "Direct")
		case "group":
			kind = tr("群聊", "Group")
		case "self":
			kind = tr("自己", "Self")
		default:
			continue
		}
		ids = append(ids, item.ID)
		labels = append(labels, fmt.Sprintf("%s  %s  %s", kind, terminalText(item.Title), item.ID))
	}
	if len(ids) == 0 {
		notice(tr("暂无符合条件的会话。输入 help 发起单聊或创建群聊。", "No matching conversation. Type help to start a chat."))
		return nil
	}
	i, err := c.chooseOption(tr("选择会话", "Choose a conversation"), labels)
	if err != nil || i < 0 {
		return err
	}
	if members {
		return c.command("members", ids[i])
	}
	notice(labels[i])
	return c.chat(ids[i])
}

// Keep the original direct ID and group TITLE | IDs commands for scripts.
func (c *client) startChat(kind string) error {
	var contacts socialContacts
	if err := c.call("GET", "/api/contacts", nil, &contacts); err != nil {
		return err
	}
	var labels, ids []string
	for _, friend := range contacts.Items {
		if friend.ID != c.user && syncUUIDPattern.MatchString(friend.ID) {
			labels = append(labels, friend.label())
			ids = append(ids, friend.ID)
		}
	}
	if len(ids) == 0 || kind == "group" && len(ids) < 2 {
		notice(tr("请先添加好友。创建群聊至少需要选择两位好友。", "Add friends first. Creating a group requires at least two friends."))
		return nil
	}
	var selected []string
	for len(ids) > 0 && len(selected) < 199 {
		title := tr("选择单聊好友", "Choose a friend")
		options := labels
		if kind == "group" {
			title = fmt.Sprintf(tr("选择群成员（已选 %d）", "Choose group members (%d selected)"), len(selected))
			if len(selected) >= 2 {
				options = append([]string{tr("完成选择，填写群名", "Done, enter group name")}, labels...)
			}
		}
		i, err := c.chooseOption(title, options)
		if err != nil || i < 0 {
			return err
		}
		if len(selected) >= 2 {
			if i == 0 {
				break
			}
			i--
		}
		selected = append(selected, ids[i])
		if kind == "direct" {
			break
		}
		notice(tr("已选择", "Selected"), labels[i])
		labels = append(labels[:i], labels[i+1:]...)
		ids = append(ids[:i], ids[i+1:]...)
	}
	requestID, err := syncNewUUID()
	if err != nil {
		return err
	}
	body := map[string]any{"kind": kind, "requestId": requestID, "memberIds": selected}
	if kind == "group" {
		title, err := c.commandPrompt(tr("输入群名并回车建群，留空取消 > ", "Enter group name to create, blank to cancel > "))
		if err != nil || title == "" {
			return err
		}
		body["title"], body["contactSelection"] = title, true
	}
	var conversation localConversation
	if err = c.call("POST", "/api/conversations", body, &conversation); err != nil {
		return err
	}
	if conversation.Kind != kind || !syncUUIDPattern.MatchString(conversation.ID) {
		return errors.New(tr("未能确认会话，请先查看会话列表。", "Conversation unconfirmed. Check the conversation list."))
	}
	notice(tr("进入会话", "Opening conversation"), conversation.ID)
	return c.chat(conversation.ID)
}
