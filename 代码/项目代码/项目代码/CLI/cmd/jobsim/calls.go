// calls.go
// JobsIM
// Created by Jobs on 2026年12月17日，星期四.

package main

import (
	"context"
	_ "embed"
	"encoding/json"
	"errors"
	"fmt"
	"net"
	"net/http"
	"os"
	"os/exec"
	"os/signal"
	"runtime"
	"strings"
	"time"
)

//go:embed call_devices.html
var callDevices []byte

//go:embed call_devices.js
var callScript []byte

type callTarget struct {
	ID           string `json:"id"`
	Conversation string `json:"conversationId"`
	CallerID     string `json:"callerId"`
	Mode         string `json:"mode"`
	State        string `json:"state"`
	Direction    string `json:"direction"`
}

// Only regular desktop sessions can open a local browser on this machine.
func desktopOpener() (string, []string, error) {
	if isConsole() && os.Getenv("SSH_CONNECTION") == "" && os.Getenv("SSH_TTY") == "" {
		switch runtime.GOOS {
		case "darwin":
			return "/usr/bin/open", nil, nil
		case "windows":
			if os.Getenv("SESSIONNAME") != "Services" {
				return "rundll32.exe", []string{"url.dll,FileProtocolHandler"}, nil
			}
		case "linux":
			if os.Getenv("DISPLAY") != "" || os.Getenv("WAYLAND_DISPLAY") != "" {
				if opener, err := exec.LookPath("xdg-open"); err == nil {
					return opener, nil, nil
				}
			}
		}
	}
	return "", nil, errors.New(tr("请在有浏览器的本机桌面终端使用通话。", "Calls require a local desktop terminal with a browser."))
}

func (c *client) openCall(cmd, conversation string) error {
	if c.token == "" || (conversation != "" && !syncUUIDPattern.MatchString(conversation)) {
		return errors.New(tr("请登录并选择有效单聊。", "Sign in and select a direct chat."))
	}
	program, args, err := desktopOpener()
	if err != nil {
		return err
	}
	target, err := c.callTarget(cmd, conversation)
	if err != nil || target.Conversation == "" {
		return err
	}
	var bootstrap struct{ Features map[string]bool }
	if err = c.call("GET", "/api/bootstrap", nil, &bootstrap); err != nil {
		return err
	}
	if !bootstrap.Features[target.Mode+"_calls"] {
		return errors.New(tr("当前服务器尚未启用该通话方式。", "The server does not support this call mode."))
	}
	fmt.Println(tr("请在本机浏览器检测设备并确认通话。关闭通话页或按 Ctrl+C 返回。", "Check devices and confirm in your browser. Close the page or press Ctrl+C to return."))
	ctx, cancel := signal.NotifyContext(context.Background(), os.Interrupt)
	defer cancel()
	return c.runCall(ctx, target, func(link string) error {
		// The ticket is a URL fragment, never a bearer credential or query parameter.
		open := exec.Command(program, append(args, link)...)
		if err := open.Start(); err != nil {
			return errors.New(tr("无法打开浏览器。", "Unable to open browser."))
		}
		go func() { _ = open.Wait() }()
		return nil
	})
}

func (c *client) callTarget(cmd, conversation string) (callTarget, error) {
	if cmd == "answer-call" {
		// Looking up the media type never accepts a call and does not return the caller's SDP.
		var result struct{ Call callTarget }
		if err := c.call("GET", "/api/calls/active?audio=1", nil, &result); err != nil {
			return callTarget{}, err
		}
		v := result.Call
		if v.Mode == "" {
			v.Mode = "video"
		}
		if v.Direction != "incoming" || v.State != "ringing" || !oneOf(v.Mode, "audio", "video") || !syncUUIDPattern.MatchString(v.ID) ||
			!syncUUIDPattern.MatchString(v.Conversation) || (conversation != "" && v.Conversation != conversation) {
			fmt.Println(tr("暂无匹配的来电。", "No matching incoming call."))
			return callTarget{}, nil
		}
		fmt.Println(tr("来电会话", "Incoming conversation"), v.Conversation)
		return v, nil
	}
	records, err := c.conversationRecords()
	if err != nil {
		return callTarget{}, err
	}
	var labels, ids []string
	for _, row := range records {
		var chat struct{ ID, Kind, Title string }
		if err = json.Unmarshal(row, &chat); err != nil {
			return callTarget{}, err
		}
		if chat.Kind == "direct" && syncUUIDPattern.MatchString(chat.ID) && (conversation == "" || chat.ID == conversation) {
			labels = append(labels, terminalText(chat.Title)+"  "+chat.ID)
			ids = append(ids, chat.ID)
		}
	}
	if len(ids) == 0 {
		return callTarget{}, errors.New(tr("仅支持与好友单聊通话，请先建立单聊。", "Choose an existing direct chat with a friend."))
	}
	if conversation == "" {
		i, err := pickOne(tr("选择通话对象", "Choose a direct chat"), labels)
		if err != nil || i < 0 {
			return callTarget{}, err
		}
		conversation = ids[i]
	}
	return callTarget{Mode: strings.TrimSuffix(cmd, "-call"), Conversation: conversation, Direction: "outgoing"}, nil
}

// A brief local device check is the only entry before the browser confirms hardware access.
func (c *client) runCall(ctx context.Context, target callTarget, open func(string) error) error {
	listener, err := net.Listen("tcp4", "127.0.0.1:0")
	if err != nil {
		return err
	}
	defer listener.Close()
	bridge := newCallBridge(c, target, listener.Addr().String())
	server := http.Server{Handler: bridge, ReadHeaderTimeout: 4 * time.Second, ReadTimeout: 8 * time.Second, WriteTimeout: 40 * time.Second, IdleTimeout: 10 * time.Second, MaxHeaderBytes: 8192}
	stopped := make(chan error, 1)
	go func() { stopped <- server.Serve(listener) }()
	defer func() {
		bridge.mu.Lock()
		bridge.closed = true
		bridge.mu.Unlock()
		drain, cancel := context.WithTimeout(context.Background(), time.Second)
		defer cancel()
		if server.Shutdown(drain) != nil {
			_ = server.Close()
		}
		if bridge.engaged && c.token != "" {
			_ = c.call("POST", "/api/calls/"+bridge.target.ID+"/hangup", nil, nil)
		}
	}()
	if err = open("http://" + bridge.host + "/rtc-call/#" + bridge.ticket); err != nil {
		return err
	}
	timer := time.NewTimer(75 * time.Second)
	defer timer.Stop()
	for {
		select {
		case <-ctx.Done():
			return nil
		case err := <-stopped:
			return err
		case err := <-bridge.done:
			return err
		case <-bridge.pulse:
			timer.Reset(20 * time.Second)
		case <-timer.C:
			return errors.New(tr("浏览器检测超时或通话页已断开。", "Device check timed out or browser disconnected."))
		}
	}
}
