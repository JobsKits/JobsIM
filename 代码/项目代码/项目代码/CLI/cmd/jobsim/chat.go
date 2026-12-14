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
		return fmt.Errorf("chat CONVERSATION_ID; list IDs with conversations")
	}
	if c.reader == nil || c.store == nil || c.token == "" {
		return fmt.Errorf("sign in before opening a chat")
	}
	fmt.Println("Enter a line to send. /sync, /outbox, /reconcile ID, /retry ID, /back. Use // to send a leading slash.")
	if err := c.command("sync", conversation); err != nil {
		fmt.Fprintln(os.Stderr, err)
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
		verb, argument, _ := strings.Cut(line, " ")
		switch {
		case line == "/back":
			return nil
		case line == "/sync":
			err = c.command("sync", conversation)
		case line == "/outbox":
			err = c.showOutbox()
		case verb == "/reconcile" || verb == "/retry":
			err = c.command(verb[1:], strings.TrimSpace(argument))
		case strings.HasPrefix(line, "//"):
			err = c.send(conversation, line[1:], "", "text")
		case strings.HasPrefix(line, "/"):
			err = fmt.Errorf("use /sync, /outbox, /reconcile ID, /retry ID or /back; use // for message text")
		default:
			err = c.send(conversation, line, "", "text")
		}
		if err != nil {
			fmt.Fprintln(os.Stderr, err)
		}
	}
	return nil
}
