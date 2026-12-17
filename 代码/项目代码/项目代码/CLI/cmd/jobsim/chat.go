package main

import (
	"errors"
	"fmt"
	"io"
	"os"
	"strings"
)

func (c *client) chat(conversation string) error {
	conversation = strings.TrimSpace(conversation)
	if !syncUUIDPattern.MatchString(conversation) {
		return errors.New(tr("请输入 chat 会话ID，或直接输入 chat 选择会话", "chat CONVERSATION_ID; list IDs with conversations"))
	}
	if c.reader == nil || c.store == nil || c.token == "" {
		return errors.New(tr("请先登录，再进入会话", "sign in before opening a chat"))
	}
	fmt.Println(tr("每行回车发送。help 打开菜单，/sync 补收，/back 返回。用 // 发送行首斜杠，/say help 发送 help 原文。", "Enter a line to send. help for menu, /sync, /outbox, /reconcile ID, /retry ID, /back. Use // for a leading slash or /say help to send help."))
	if err := c.command("sync", conversation); err != nil {
		fmt.Fprintln(os.Stderr, errorText(err))
	}
	for c.token != "" {
		fmt.Print("chat> ")
		line, err := c.reader.ReadString('\n')
		if errors.Is(err, io.EOF) {
			return nil
		}
		if err != nil {
			return err
		}
		line = strings.TrimSpace(line)
		if line == "" {
			continue
		}
		if line == "help" || line == "/help" {
			line, err = menuChoice(tr("聊天帮助", "Chat help"), chatMenu)
			if err != nil {
				return err
			}
			if line == "" {
				continue
			}
			if line == "/retry" || line == "/reconcile" {
				msg, err := promptLine(c.reader, tr("原消息 ID，留空取消 > ", "Original message ID, blank to cancel > "))
				if err != nil {
					return err
				}
				if msg == "" {
					continue
				}
				line += " " + msg
			}
		}
		verb, argument, _ := strings.Cut(line, " ")
		switch {
		case line == "/back":
			return nil
		case line == "/sync":
			err = c.command("sync", conversation)
		case line == "/outbox":
			err = c.showOutbox()
		case oneOf(line, "/audio-call", "/video-call", "/answer-call"):
			err = c.openCall(line[1:], conversation)
		case verb == "/reconcile" || verb == "/retry":
			err = c.command(verb[1:], strings.TrimSpace(argument))
		case verb == "/say" && argument != "":
			err = c.send(conversation, argument, "", "text")
		case strings.HasPrefix(line, "//"):
			err = c.send(conversation, line[1:], "", "text")
		case strings.HasPrefix(line, "/"):
			err = errors.New(tr("输入 help 查看聊天命令，用 // 发送以斜杠开头的消息。", "use /sync, /outbox, /reconcile ID, /retry ID or /back; use // for message text"))
		default:
			err = c.send(conversation, line, "", "text")
		}
		if err != nil {
			fmt.Fprintln(os.Stderr, errorText(err))
		}
	}
	return nil
}
