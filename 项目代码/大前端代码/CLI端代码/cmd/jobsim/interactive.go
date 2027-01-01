// interactive.go
// JobsIM
// Created by Jobs on 2026年12月16日，星期三.

package main

import (
	"errors"
	"io"
	"strings"
)

var errExitCLI = errors.New("quit")

type menuItem struct{ command, zh, en string }

var accountMenu = []menuItem{
	{"login", "登录", "Sign in"},
	{"register", "注册", "Create an account"},
	{"recover", "忘记密码（邮箱验证或在线客服）", "Forgot password (verification or support)"},
	{"reset-password", "忘记密码（管理员签发的重置凭据）", "Forgot password (administrator-issued reset grant)"},
	{"reauthenticate", "重新验证身份", "Reauthenticate"},
	{"recovery-code", "使用个人恢复码", "Use recovery code"},
	{"quit", "退出", "Quit"},
}

// This probe only checks the provider files and signature. It never
// reads, writes or deletes an account's credentials.
func interactiveAccountMenu() []menuItem {
	if !isConsole() {
		return accountMenu
	}
	_, err := openCredentialVault(fingerprint("JobsIM CLI provider check"))
	if !errors.Is(err, errVaultUnavailable) {
		return accountMenu
	}
	return temporaryAccountMenu()
}

func temporaryAccountMenu() []menuItem {
	items := append([]menuItem(nil), accountMenu...)
	for i := range items {
		switch items[i].command {
		case "register":
			items[i].zh = "注册（账号保留，仅本次登录）"
			items[i].en = "Create an account and sign in for this session only"
		case "login", "reauthenticate":
			items[i].zh += "（仅本次登录）"
			items[i].en += " (this session only)"
		}
	}
	return items
}

var sessionMenu = []menuItem{
	{"chat", "进入会话（单聊、群聊）", "Open a conversation (direct or group)"},
	{"direct", "发起单聊", "Start a direct chat"},
	{"group", "创建群聊", "Create a group"},
	{"members", "查看群成员", "List group members"},
	{"add-friend", "添加好友", "Find and add a friend"},
	{"requests", "查看好友申请", "View friend requests"},
	{"accept-friend", "同意好友申请", "Accept a friend request"},
	{"reject-friend", "拒绝好友申请", "Reject a friend request"},
	{"friends", "查看好友列表", "List friends"},
	{"profile", "查看个人资料", "View my profile"},
	{"edit-profile", "修改个人资料", "Edit my profile"},
	{"recovery-codes", "生成新恢复码（仅显示一次）", "Generate recovery codes (shown once)"},
	{"outbox", "查看待发消息", "View outbox"},
	{"audio-call", "语音通话", "Voice call"},
	{"video-call", "视频通话", "Video call"},
	{"answer-call", "查看来电", "Check incoming call"},
	{"profile-contacts", "联系方式", "Profile contact details"},
	{"password-change", "修改密码", "Change password"},
	{"commands", "查看命令列表", "Command reference"},
	{"logout", "退出登录", "Sign out"},
	{"quit", "退出", "Quit"},
}

func menuChoice(title string, items []menuItem) (string, error) {
	labels := make([]string, len(items))
	for i, item := range items {
		labels[i] = tr(item.zh, item.en) + "  ·  " + item.command
	}
	i, err := pickOne(title, labels)
	if err != nil || i < 0 {
		return "", err
	}
	return items[i].command, nil
}

func readAction(line, title string, items []menuItem) (string, string, error) {
	if oneOf(line, "help", "帮助", "?") {
		cmd, err := menuChoice(title, items)
		return cmd, "", err
	}
	cmd, args, _ := strings.Cut(line, " ")
	for _, item := range items {
		alias, _, _ := strings.Cut(item.zh, "（")
		if cmd == alias || cmd == item.zh {
			return item.command, args, nil
		}
	}
	return cmd, args, nil
}

func (c *client) accountLobby(root, trust string, boot map[string]any, showMenu bool) error {
	items := interactiveAccountMenu()
	var history commandHistory
	for {
		notice(tr("输入 help 打开菜单，或输入 登录、注册、忘记密码、退出。使用管理员重置凭据请输入 reset-password。", "Type help for the menu, or login, register, recover, reset-password, quit."))
		line := "help"
		var err error
		if !showMenu {
			line, err = history.read(c.reader, "jobsim> ", nil, nil)
			if errors.Is(err, io.EOF) {
				return nil
			}
			if err != nil {
				return err
			}
		}
		showMenu = false
		action, args, err := readAction(line, tr("账号帮助", "Account help"), items)
		if args != "" {
			err = errors.New(tr("只需输入命令，按提示填写账号。请勿把密码写在命令中。", "Enter only the command. Never include passwords."))
		}
		if err == nil {
			history.remember(action, items)
			switch action {
			case "quit", "exit":
				return nil
			case "":
				continue
			}
			// Share connection settings only. Session credentials, stores and locks belong to one account.
			session := &client{
				base: c.base, http: c.http, deployment: c.deployment, epoch: c.epoch,
				passwordPolicy: c.passwordPolicy, reader: c.reader,
			}
			err = session.accountSession(action, root, trust, boot, isConsole())
			if err == nil && oneOf(action, "recovery-code", "reset-password") {
				notice(tr("密码已重置，请使用新密码登录。", "Password reset. Sign in with your new password."))
			}
		}
		if errors.Is(err, errExitCLI) {
			return nil
		}
		if err != nil {
			reportError(errorText(err))
		}
	}
}

func (c *client) sessionLoop() error {
	var history commandHistory
	notice(tr("输入 help 打开好友、资料、单聊和群聊菜单。输入 logout 退出登录，quit 退出程序。", "Type help for friends, profile and chat. Use logout to sign out, quit to exit."))
	for c.sessionActive() {
		line, err := history.read(c.reader, c.sessionPrompt(false), nil, nil)
		if errors.Is(err, io.EOF) {
			return errExitCLI
		}
		if err != nil {
			return err
		}
		cmd, args, err := readAction(line, tr("功能帮助", "Help"), sessionMenu)
		if err == nil {
			history.remember(cmd, sessionMenu)
			switch cmd {
			case "quit", "exit":
				return errExitCLI
			case "commands":
				printReference()
			case "":
				continue
			case "login", "register", "recover", "reset-password", "注册", "忘记密码":
				notice(tr("请先输入 logout 退出当前账号，再输入 help 选择账号操作。", "Sign out with logout, then type help for account actions."))
			default:
				err = c.runSessionCommand(cmd, args)
				if err == nil {
					history.record(cmd)
				}
			}
		}
		if err != nil {
			reportError(errorText(err))
		}
	}
	return nil
}

func printReference() {
	notice("jobsim --server URL [--ca CA.pem] [--lang zh|en] [--fzf PATH] interactive")
	notice(tr("在 jobsim> 输入 help 打开菜单。登录后输入 chat 选择单聊或群聊，输入 /back 返回。", "Type help at jobsim>. After login, use chat to select a direct or group conversation, /back to return."))
	notice(tr("端到端加密 · 请先核对完整指纹", "E2EE · Check full fingerprints first"), "· devices, approve-device KID, revoke-device KID, verify-devices CONVERSATION_ID [FINGERPRINT], send-file CONVERSATION_ID | PATH, save-file MESSAGE_ID | PATH")
	notice(tr("账号命令", "Account commands"), "· login, register, recover, recovery-code, reset-password, reauthenticate, bootstrap, password-changes, password-change-reconcile ID, password-change-retry ID")
	notice(tr("登录后可用", "After login"))
	notice(tr("账号和好友", "Account and friends"), "· account-delete, account-deletions, deletion-reconcile, deletion-retry, deletion-query, deletion-cancel, deletion-cancel-retry, password-change, password-changes, password-change-reconcile, password-change-retry, recovery-codes, friends, requests, add-friend, accept-friend, reject-friend, profile, edit-profile, profile-contacts")
	notice(tr("用户与关系", "Contacts"), "· users, contacts, relationship, request, reopen, operations, resume, accept, reject, remove-contact, block, unblock")
	notice(tr("单聊与群聊", "Chats"), "· direct, group, members, add-member, remove-member, rename, transfer")
	notice(tr("一对一通话（浏览器检测设备后确认）", "Direct calls (confirm in the browser after device checks)"), "· audio-call [ID], video-call [ID], answer-call")
	notice(tr("群管理", "Group management"), "· group-policy, group-change, group-recover, group-operations, group-check, group-retry, group-invites, invite-code, create-invite, revoke-invite, join-group, group-applications, group-approve, group-reject, leave")
	notice(tr("会话及同步", "History and sync"), "· conversations, chat, history, sync, sync-status, sync-schema, local-history, cached, draft, drafts, font, view, read")
	notice(tr("跨端草稿", "Cloud drafts"), "· cloud-draft, cloud-draft-clear, self-operations, resume-self")
	notice(tr("导出", "Export"), "· data-export, data-exports, data-export-status, data-export-reconcile, data-export-retry, data-export-cancel, data-export-download")
	notice(tr("迁移", "Migration"), "· migration-capabilities, migration-list, migration-status, migration-cancel, migration-history, migration-file")
	notice(tr("回执", "Receipt"), "· receipt-context, receipt-profiles, receipt-target, retention, retention-set, retention-operations, retention-retry")
	notice(tr("存储与收取", "Storage"), "· storage-status, storage-declare, receive-text, receive-message, receive-object, receive-object-file, receipt-file-status, receipts, reconcile-receipt, retry-receipt")
	notice(tr("发送与文件", "Sending and files"), "· message, send, reply, retry, reconcile, outbox, download, download-forward")
	notice(tr("消息管理", "Messages"), "· retract, react, pin, favorite, search, favorites, more, open-result")
	notice(tr("公告与退出", "Announcements and exit"), "· mention, announcement, announce, clear-announcement, announcement-operations, resume-announcement, logout, quit")
}
