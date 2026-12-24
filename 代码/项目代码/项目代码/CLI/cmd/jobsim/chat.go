// chat.go
// JobsIM
// Created by Jobs on 2026年12月24日，星期四.

package main

import (
	"errors"
	"io"
	"os"
	"strings"
	"time"
)

func (c *client) chat(conversation string) error {
	conversation = strings.TrimSpace(conversation)
	if !syncUUIDPattern.MatchString(conversation) {
		return errors.New(tr("请输入 chat 会话ID，或直接输入 chat 选择会话", "chat CONVERSATION_ID; list IDs with conversations"))
	}
	if c.reader == nil || c.store == nil || c.token == "" {
		return errors.New(tr("请先登录，再进入会话", "sign in before opening a chat"))
	}
	var ticks <-chan time.Time
	if c.reader == consoleInput && isConsole() {
		ticker := time.NewTicker(2 * time.Second)
		defer ticker.Stop()
		ticks = ticker.C
		c.liveChat = &chatScreen{conversation: conversation, user: c.user, output: os.Stdout}
		defer func() { c.liveChat = nil }()
	}
	notice(tr("每行回车发送。help 打开菜单，/sync 补收，/error 查看错误，/back 返回。用 // 发送行首斜杠，/say help 发送 help 原文。", "Enter a line to send. help for menu, /sync, /error, /outbox, /reconcile ID, /retry ID, /back. Use // for a leading slash or /say help to send help."))
	if err := c.command("sync", conversation); err != nil {
		if c.liveChat != nil {
			c.liveChat.failure(err, false)
			c.liveChat.offline = true
		} else {
			reportError(errorText(err))
		}
	}
	var history commandHistory
	for c.token != "" {
		line, err := history.read(c.reader, c.sessionPrompt(true), ticks, c.refreshChat)
		if errors.Is(err, io.EOF) || c.token == "" {
			return nil
		}
		if err != nil {
			return err
		}
		if line == "help" || line == "/help" {
			line, err = waitForInput(c, func() (string, error) {
				return menuChoice(tr("聊天帮助", "Chat help"), chatMenu)
			})
			if err != nil {
				return err
			}
		}
		if line == "" {
			continue
		}
		verb, argument, _ := strings.Cut(line, " ")
		history.remember(verb, chatMenu)
		sending := false
		switch {
		case line == "/back":
			return nil
		case line == "/sync":
			err = c.command("sync", conversation)
		case line == "/error":
			c.liveChat.details()
		case line == "/outbox":
			err = c.showOutbox()
		case oneOf(line, "/audio-call", "/video-call", "/answer-call"):
			err = c.openCall(line[1:], conversation)
		case verb == "/reconcile" || verb == "/retry":
			if argument == "" {
				argument, err = c.commandPrompt(tr("原消息 ID，留空取消 > ", "Original message ID, blank to cancel > "))
				if err != nil {
					return err
				}
				if argument == "" {
					continue
				}
			}
			err = c.command(verb[1:], strings.TrimSpace(argument))
		case verb == "/say" && argument != "":
			sending = true
			err = c.send(conversation, argument, "", "text")
		case strings.HasPrefix(line, "//"):
			sending = true
			err = c.send(conversation, line[1:], "", "text")
		case strings.HasPrefix(line, "/"):
			reportError(tr("输入 help 查看聊天命令，用 // 发送以斜杠开头的消息。", "Use help for commands or // for a leading slash."))
		default:
			sending = true
			err = c.send(conversation, line, "", "text")
		}
		if err != nil {
			if c.liveChat != nil {
				c.liveChat.failure(err, sending)
			} else {
				reportError(errorText(err))
			}
		}
	}
	return nil
}
