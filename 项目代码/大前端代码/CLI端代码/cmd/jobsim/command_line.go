// command_line.go
// JobsIM
// Created by Jobs on 2026年12月24日，星期四.

package main

import (
	"bufio"
	"fmt"
	"io"
	"os"
	"strings"
	"time"

	"golang.org/x/term"
)

func terminalColor(stream *os.File, color, text string) string {
	if os.Getenv("NO_COLOR") != "" || os.Getenv("TERM") == "dumb" || !term.IsTerminal(int(stream.Fd())) {
		return text
	}
	return "\x1b[" + color + "m" + text + "\x1b[0m"
}

func promptText(label string) {
	fmt.Print(terminalColor(os.Stdout, "32", label))
}

func notice(args ...any) {
	fmt.Println(terminalColor(os.Stdout, "32", strings.TrimSuffix(fmt.Sprintln(args...), "\n")))
}

func reportError(args ...any) {
	fmt.Fprintln(os.Stderr, terminalColor(os.Stderr, "31", strings.TrimSuffix(fmt.Sprintln(args...), "\n")))
}

func (c *client) sessionPrompt(inChat bool) string {
	if isConsole() && c.auth != nil {
		if pair, err := c.auth.snapshot(); err == nil && pair.User.Username != "" {
			name := terminalText(pair.User.Username)
			if inChat {
				name += "/chat"
			}
			return name + "> "
		}
	}
	if inChat {
		return "chat> "
	}
	return "jobsim> "
}

// x/term normally saves every line. Only save recognized command names after
// menu resolution, never typed arguments, message text or account credentials.
type commandHistory []string

func (h *commandHistory) Add(string)          {}
func (h *commandHistory) Len() int            { return len(*h) }
func (h *commandHistory) At(index int) string { return (*h)[len(*h)-1-index] }

func (h *commandHistory) remember(command string, items []menuItem) {
	for _, item := range items {
		if command == item.command {
			h.record(item.command)
			return
		}
	}
}

func (h *commandHistory) record(command string) {
	if command == "" || len(*h) > 0 && h.At(0) == command {
		return
	}
	if len(*h) == 50 {
		*h = (*h)[1:]
	}
	// A substring from a valid command may share storage with secret arguments.
	*h = append(*h, strings.Clone(command))
}

// Leave the next line in the shared reader for follow-up prompts.
type commandInput struct {
	*bufio.Reader
	io.Writer
}

func (input commandInput) Read(p []byte) (int, error) {
	return input.Reader.Read(p[:min(1, len(p))])
}

func (h *commandHistory) read(reader *bufio.Reader, prompt string, ticks <-chan time.Time, update func(io.Writer)) (string, error) {
	if reader != consoleInput || !isConsole() {
		return promptLine(reader, prompt)
	}
	fd := int(os.Stdin.Fd())
	state, err := term.MakeRaw(fd)
	if err != nil {
		return "", err
	}
	defer term.Restore(fd, state)
	editor := term.NewTerminal(commandInput{reader, os.Stdout}, terminalColor(os.Stdout, "32", prompt))
	editor.History = h
	if width, height, err := term.GetSize(int(os.Stdout.Fd())); err == nil && width > 0 {
		editor.SetSize(width, height)
	}
	if ticks == nil {
		line, err := editor.ReadLine()
		return strings.TrimSpace(line), err
	}
	return readWithUpdates(editor, ticks, update)
}

// Only ReadLine runs concurrently. The client, auth and store stay on the
// session goroutine. Terminal.Write redraws the current line after updates.
func readWithUpdates(editor *term.Terminal, ticks <-chan time.Time, update func(io.Writer)) (string, error) {
	type input struct {
		line string
		err  error
	}
	done := make(chan input, 1)
	go func() {
		line, err := editor.ReadLine()
		done <- input{strings.TrimSpace(line), err}
	}()
	for {
		select {
		case result := <-done:
			return result.line, result.err
		default:
		}
		select {
		case result := <-done:
			return result.line, result.err
		case <-ticks:
			update(terminalUpdate{editor})
		}
	}
}

// x/term counts code points rather than display cells. Clear the rest of
// the prompt when a draft includes double-width characters.
type terminalUpdate struct{ io.Writer }

func (w terminalUpdate) Write(p []byte) (int, error) {
	n, err := w.Writer.Write(append([]byte("\r\x1b[2K"), p...))
	return max(0, n-5), err
}
