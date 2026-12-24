// Created by Jobs on 2026年12月24日，星期四.
package main

import (
	"errors"
	"net/http"
	"time"
)

// Only the foreground command or an idle prompt may rotate the session, never both.
func (c *client) sessionActive() bool {
	c.promptMu.Lock()
	defer c.promptMu.Unlock()
	return c.token != ""
}

func (c *client) runSessionCommand(cmd, args string) error {
	c.promptMu.Lock()
	defer c.promptMu.Unlock()
	if c.token == "" {
		return nil
	}
	c.inCommand = true
	defer func() { c.inCommand = false }()
	return c.command(cmd, args)
}

// A selection may outlive the access token. Release the command lock only
// for terminal input. Resume with the same identity, even after token rotation.
func waitForInput[T any](c *client, read func() (T, error)) (T, error) {
	if !c.inCommand || c.auth == nil {
		return read()
	}
	var zero T
	before, err := c.auth.snapshot()
	if err != nil {
		return zero, err
	}
	c.promptMu.Unlock()
	value, err := func() (T, error) {
		defer c.promptMu.Lock()
		return read()
	}()
	if err != nil {
		return zero, err
	}
	after, err := c.auth.snapshot()
	if err != nil || c.token == "" || !samePresenceSession(before, after) {
		return zero, errors.New(tr("原会话已停止，本次输入已取消。", "Session changed. Input canceled."))
	}
	return value, nil
}

func samePresenceSession(a, b authPair) bool {
	return a.User.ID == b.User.ID && a.DeviceID == b.DeviceID && a.FamilyID == b.FamilyID &&
		a.RestoreEpoch == b.RestoreEpoch && a.SourceContextID == b.SourceContextID &&
		a.StoreGeneration == b.StoreGeneration && a.MessageStore == b.MessageStore
}

func (c *client) commandPrompt(label string) (string, error) {
	return waitForInput(c, func() (string, error) {
		return promptLine(c.reader, label)
	})
}

func (c *client) chooseOption(title string, labels []string) (int, error) {
	return waitForInput(c, func() (int, error) {
		return pickOne(title, labels)
	})
}

func (c *client) startPresence() func() {
	// Renew well inside the server's 90-second foreground lease.
	ticker := time.NewTicker(30 * time.Second)
	stop := c.presenceLoop(ticker.C)
	return func() {
		ticker.Stop()
		stop()
	}
}

func (c *client) presenceLoop(ticks <-chan time.Time) func() {
	stop, done := make(chan struct{}), make(chan struct{})
	go func() {
		defer close(done)
		c.sendPresence(true, stop)
		for {
			select {
			case <-ticks:
				c.sendPresence(true, stop)
			case <-stop:
				// Wait for the last PATCH so an in-flight heartbeat cannot follow our withdrawal.
				c.reportPresence(false)
				return
			}
		}
	}()
	return func() {
		close(stop)
		<-done
	}
}

func (c *client) reportPresence(online bool) {
	c.sendPresence(online, nil)
}

func (c *client) sendPresence(online bool, stop <-chan struct{}) {
	stopping := func() bool {
		select {
		case <-stop:
			return true
		default:
			return false
		}
	}
	if stopping() {
		return
	}
	pair, err := c.auth.snapshot()
	if err != nil {
		return
	}
	// Keep the verified transport and redirect policy. A failed heartbeat must not retire
	// the message store or re-enter the command handler while it is syncing.
	transport := *c.http
	transport.Timeout = 3 * time.Second
	isolated := client{base: c.base, http: &transport}
	send := func(token string) error {
		return isolated.callWithToken(http.MethodPatch, "/api/me/presence", map[string]bool{"online": online}, nil, token)
	}
	err = send(pair.Token)
	var api *apiFailure
	if !online || !errors.As(err, &api) || api.Status != http.StatusUnauthorized || api.Code != "ACCESS_EXPIRED" || !c.promptMu.TryLock() {
		return
	}
	// A chat owns refresh during sync. At the prompt there may be no other request for hours.
	defer c.promptMu.Unlock()
	if stopping() || c.token == "" || !c.auth.refresh {
		return
	}
	current, err := c.auth.snapshot()
	if err != nil || !samePresenceSession(pair, current) {
		return
	}
	fresh, err := c.auth.rotate(pair)
	if err == nil && !stopping() {
		_ = send(fresh.Token)
	}
}
