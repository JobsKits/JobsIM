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

// Match by member IDs, never by a display name shared by several contacts.
func (c *client) directPeer(chat localConversation) string {
	if chat.Kind != "direct" || len(chat.MemberIDs) != 2 {
		return ""
	}
	for i, id := range chat.MemberIDs {
		peer := chat.MemberIDs[1-i]
		if id == c.user && peer != c.user && syncUUIDPattern.MatchString(peer) {
			return peer
		}
	}
	return ""
}

func (c *client) chooseConversation(members bool) error {
	records, err := c.conversationRecords()
	if err != nil {
		return err
	}
	var contacts socialContacts
	var contactsErr error
	names := make(map[string]string)
	if !members {
		contactsErr = c.call("GET", "/api/contacts", nil, &contacts)
		if contactsErr != nil {
			if c.token == "" {
				return contactsErr
			}
			contacts.Items = nil
		}
		for _, friend := range contacts.Items {
			if friend.ID != c.user && syncUUIDPattern.MatchString(friend.ID) {
				names[friend.ID] = friend.label()
			}
		}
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
			peer := c.directPeer(item.localConversation)
			if label, ok := names[peer]; ok {
				if item.Title == "" {
					item.Title = label
				}
				delete(names, peer)
			}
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
	if contactsErr != nil {
		if len(ids) == 0 {
			return contactsErr
		}
		reportError(tr("暂时无法读取好友，仅显示已有会话。", "Friends unavailable. Showing existing conversations only."))
	}
	// Keep the server's conversation order, then append friends without a direct chat.
	existing := len(ids)
	for _, friend := range contacts.Items {
		if label, ok := names[friend.ID]; ok {
			ids = append(ids, friend.ID)
			labels = append(labels, tr("发起单聊", "Start direct chat")+"  "+label)
			delete(names, friend.ID)
		}
	}
	if len(ids) == 0 {
		if members {
			notice(tr("暂无群聊。输入 group 创建群聊。", "No groups. Type group to create one."))
		} else {
			notice(tr("暂无会话或好友。输入 add-friend 添加好友。", "No conversations or friends. Type add-friend to add a friend."))
		}
		return nil
	}
	title := tr("选择会话或好友", "Choose a conversation or friend")
	if members {
		title = tr("选择群聊", "Choose a group")
	}
	i, err := c.chooseOption(title, labels)
	if err != nil || i < 0 {
		return err
	}
	if members {
		return c.command("members", ids[i])
	}
	if i >= existing {
		return c.createAndOpenChat("direct", []string{ids[i]})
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
	return c.createAndOpenChat(kind, selected)
}

func (c *client) createAndOpenChat(kind string, selected []string) error {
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
	if conversation.Kind != kind || !syncUUIDPattern.MatchString(conversation.ID) ||
		(kind == "direct" && (len(selected) != 1 || c.directPeer(conversation) != selected[0])) {
		return errors.New(tr("未能确认会话，请先查看会话列表。", "Conversation unconfirmed. Check the conversation list."))
	}
	notice(tr("进入会话", "Opening conversation"), conversation.ID)
	return c.chat(conversation.ID)
}
