// Created by Jobs on 2026年11月14日，星期六.
package main

import (
	"bufio"
	"bytes"
	"errors"
	"fmt"
	"os"

	"golang.org/x/term"
)

func secretInput(reader *bufio.Reader, label string) ([]byte, error) {
	var value []byte
	var err error
	fd := int(os.Stdin.Fd())
	if term.IsTerminal(fd) {
		// Disable echo before the prompt becomes visible, including for an immediate paste.
		previous, prepareErr := term.MakeRaw(fd)
		if prepareErr != nil {
			return nil, prepareErr
		}
		fmt.Print(label)
		value, err = term.ReadPassword(fd)
		restoreErr := term.Restore(fd, previous)
		fmt.Println()
		if err == nil {
			err = restoreErr
		}
	} else {
		fmt.Print(label)
		value, err = reader.ReadBytes('\n')
		value = bytes.TrimSuffix(bytes.TrimSuffix(value, []byte("\n")), []byte("\r"))
	}
	if err != nil {
		erase(value)
		return nil, err
	}
	return value, nil
}

func erase(value []byte) {
	for i := range value {
		value[i] = 0
	}
}

func (c *client) recoverAccount() error {
	return c.recoverWithCredential("/api/auth/recover", "code", tr("恢复码：", "Recovery code: "))
}

func (c *client) resetPassword() error {
	return c.recoverWithCredential("/api/auth/reset-password", "grant", tr("管理员签发的重置凭据：", "Password reset grant: "))
}

func (c *client) recoverWithCredential(path, field, prompt string) error {
	username, err := promptLine(c.reader, tr("用户名：", "Username: "))
	if err != nil {
		return err
	}
	if username == "" {
		return errors.New(tr("请输入用户名", "username required"))
	}
	proof, err := secretInput(c.reader, prompt)
	if err != nil {
		return err
	}
	defer erase(proof)
	if len(proof) == 0 {
		return errors.New(tr("没有输入找回凭据，已取消", "No recovery credential entered, canceled"))
	}
	if chinese() {
		fmt.Println("重置密码需要 15 至 128 个字符，留空取消。")
	}
	password, err := secretInput(c.reader, tr("新密码：", "New password: "))
	if err != nil {
		return err
	}
	defer erase(password)
	if len(password) == 0 {
		return errors.New(tr("没有输入新密码，已取消", "No new password entered, canceled"))
	}
	// Recovery never sends a session token or a credential intended for the other endpoint.
	body := map[string]string{"username": username, field: string(proof), "password": string(password), "requestId": id()}
	var result map[string]any
	if err = c.callWithToken("POST", path, body, &result, ""); err != nil {
		return err
	}
	if result["status"] != "recovered" {
		return errors.New(tr("服务器未确认密码重置结果，请先核对账号状态", "Password reset not confirmed, verify the account state"))
	}
	return printJSON(result)
}

func (c *client) recoveryCodes() error {
	password, err := secretInput(c.reader, tr("生成后旧恢复码将失效，新恢复码仅显示一次。请输入当前密码：", "Current password (codes shown once): "))
	if err != nil {
		return err
	}
	defer erase(password)
	var result any
	if err = c.call("POST", "/api/auth/recovery-codes", map[string]string{"password": string(password), "requestId": id()}, &result); err != nil {
		return err
	}
	return printJSON(result)
}
