// social.go
// JobsIM
// Created by Jobs on 2026年12月16日，星期三.

package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/url"
	"strings"
)

type socialUser struct {
	ID                    string `json:"id"`
	Username              string `json:"username"`
	DisplayName           string `json:"displayName"`
	UsernameSearchAllowed *bool  `json:"usernameSearchAllowed"`
}

type socialRequest struct {
	ID               string     `json:"id"`
	RequesterID      string     `json:"requesterId"`
	RecipientID      string     `json:"recipientId"`
	RequesterName    string     `json:"requesterName"`
	Requester        socialUser `json:"requester"`
	State            string     `json:"state"`
	VerificationText string     `json:"verificationText"`
}

type socialContacts struct {
	Items    []socialUser    `json:"items"`
	Requests []socialRequest `json:"requests"`
}

func (c *client) socialCommand(cmd, args string) (bool, error) {
	args = strings.TrimSpace(args)
	switch cmd {
	case "friends", "requests":
		var contacts socialContacts
		if err := c.call("GET", "/api/contacts", nil, &contacts); err != nil {
			return true, err
		}
		if cmd == "friends" {
			notice(fmt.Sprintf(tr("好友列表（%d）", "Friends (%d)"), len(contacts.Items)))
			for _, u := range contacts.Items {
				notice(u.label())
			}
		} else {
			notice(fmt.Sprintf(tr("好友申请（%d）", "Friend requests (%d)"), len(contacts.Requests)))
			for _, r := range contacts.Requests {
				notice(r.label(c.user))
			}
		}
		return true, nil
	case "add-friend":
		return true, c.addFriend(args)
	case "accept-friend", "reject-friend":
		return true, c.resolveFriendRequest(cmd == "accept-friend", args)
	case "profile-contacts":
		return true, c.profileContacts(args)
	case "profile", "edit-profile":
		return true, c.ownProfile(cmd == "edit-profile", args)
	default:
		return false, nil
	}
}

func (u socialUser) label() string {
	parts := []string{}
	if u.Username != "" {
		parts = append(parts, "@"+terminalText(u.Username))
	}
	parts = append(parts, terminalText(u.ID))
	if u.DisplayName != "" && u.DisplayName != u.Username {
		parts = append(parts, terminalText(u.DisplayName))
	}
	return strings.Join(parts, "  ")
}

func (r socialRequest) label(owner string) string {
	direction, peer := tr("发给", "To"), terminalText(r.RecipientID)
	if r.RecipientID == owner {
		requester := r.Requester
		requester.ID = r.RequesterID
		if requester.Username == "" {
			requester.Username = r.RequesterName
		}
		direction, peer = tr("来自", "From"), requester.label()
	}
	label := fmt.Sprintf("%s  %s %s  %s %s", friendRequestState(r.State), direction, peer, tr("申请编号", "Request ID"), terminalText(r.ID))
	if r.VerificationText != "" {
		label += "  " + tr("验证消息", "Note") + "  " + terminalText(r.VerificationText)
	}
	return label
}

func friendRequestState(state string) string {
	switch state {
	case "pending":
		return tr("待处理", "Pending")
	case "accepted":
		return tr("已同意", "Accepted")
	case "rejected":
		return tr("已拒绝", "Rejected")
	case "removed":
		return tr("已移除", "Removed")
	default:
		return tr("状态未知", "Unknown")
	}
}

func (c *client) addFriend(query string) error {
	if query == "" {
		var err error
		query, err = c.commandPrompt(tr("输入用户名关键词，@用户名 精确查找，留空取消 > ", "Search username, @name for exact match, blank to cancel > "))
		if err != nil || query == "" {
			return err
		}
	}
	var found struct {
		Items []socialUser `json:"items"`
	}
	if err := c.call("GET", "/api/users?q="+url.QueryEscape(query)+"&match=contains", nil, &found); err != nil {
		return err
	}
	var ids, labels []string
	for _, u := range found.Items {
		if u.ID == c.user || !syncUUIDPattern.MatchString(u.ID) || (u.UsernameSearchAllowed != nil && !*u.UsernameSearchAllowed) {
			continue
		}
		ids = append(ids, u.ID)
		labels = append(labels, u.label())
	}
	if len(ids) == 0 {
		notice(tr("没有找到可通过用户名添加的用户。", "No matching user accepts requests by username."))
		return nil
	}
	i, err := c.chooseOption(tr("选择用户并发送好友申请", "Select a user to send a friend request"), labels)
	if err != nil || i < 0 {
		return err
	}
	return c.startGovernance("request", ids[i], func(op governanceOperation) error {
		var result struct {
			State string `json:"state"`
		}
		if err := json.Unmarshal(op.Result, &result); err != nil {
			return err
		}
		switch result.State {
		case "pending":
			notice(tr("好友申请已发送，等待对方处理。", "Friend request sent. Waiting for a response."))
		case "accepted":
			notice(tr("你们已经是好友。", "You are already friends."))
		default:
			return errors.New(tr("未能确认申请结果，请查看好友申请。", "Could not confirm the result. Check friend requests."))
		}
		return nil
	})
}

func (c *client) resolveFriendRequest(accept bool, requestID string) error {
	action, title, expected := "reject", tr("选择要拒绝的好友申请", "Choose a request to reject"), "rejected"
	if accept {
		action, title, expected = "accept", tr("选择要同意的好友申请", "Choose a request to accept"), "accepted"
	}
	if requestID == "" {
		var contacts socialContacts
		if err := c.call("GET", "/api/contacts", nil, &contacts); err != nil {
			return err
		}
		var ids, labels []string
		for _, r := range contacts.Requests {
			if r.RecipientID == c.user && r.State == "pending" {
				ids = append(ids, r.ID)
				labels = append(labels, r.label(c.user))
			}
		}
		if len(ids) == 0 {
			notice(tr("没有待处理的好友申请。", "No incoming requests to review."))
			return nil
		}
		i, err := c.chooseOption(title, labels)
		if err != nil || i < 0 {
			return err
		}
		requestID = ids[i]
	}
	if !syncUUIDPattern.MatchString(requestID) {
		return errors.New(tr("请使用 requests 中的申请编号。", "Use a request ID from requests."))
	}
	var result struct {
		State string `json:"state"`
	}
	if err := c.call("POST", "/api/contacts/requests/"+requestID+"/"+action, nil, &result); err != nil {
		return err
	}
	if result.State != expected {
		return errors.New(tr("未能确认处理结果，请重新查看好友申请。", "Could not confirm the result. Check friend requests again."))
	}
	notice(tr("好友申请", "Friend request"), friendRequestState(result.State))
	return nil
}
