// terminal.go
// JobsIM
// Created by Jobs on 2026年12月16日，星期三.

package main

import (
	"bufio"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"strconv"
	"strings"
	"unicode"

	"golang.org/x/term"
)

var (
	language     = "zh"
	fzfPath      string
	consoleInput = bufio.NewReader(os.Stdin)
)

func chinese() bool { return language != "en" }

func tr(zh, en string) string {
	if chinese() {
		return zh
	}
	return en
}

func promptLine(reader *bufio.Reader, prompt string) (string, error) {
	promptText(prompt)
	line, err := reader.ReadString('\n')
	return strings.TrimSpace(line), err
}

func terminalText(s string) string {
	// A server label must stay on one line, even if it contains terminal controls.
	return strings.Map(func(r rune) rune {
		if unicode.IsControl(r) || r == '\u2028' || r == '\u2029' || unicode.Is(unicode.Bidi_Control, r) {
			return ' '
		}
		return r
	}, s)
}

func isConsole() bool {
	return term.IsTerminal(int(os.Stdin.Fd())) && term.IsTerminal(int(os.Stdout.Fd()))
}

func pickOne(title string, labels []string) (int, error) {
	if len(labels) == 0 {
		return -1, nil
	}
	if isConsole() {
		binary := fzfPath
		if binary == "" {
			binary, _ = exec.LookPath("fzf")
		}
		if binary != "" {
			index, err := fzfChoice(binary, title, labels)
			if err == nil {
				return index, nil
			}
		}
		notice(tr("fzf 不可用，改用编号选择。", "fzf unavailable. Choose by number."))
	}
	return numberedChoice(consoleInput, title, labels)
}

func fzfChoice(binary, title string, labels []string) (int, error) {
	var input strings.Builder
	for i, label := range labels {
		fmt.Fprintf(&input, "%d\t%s\n", i, terminalText(label))
	}
	cmd := exec.Command(binary, "--no-multi", "--layout=reverse", "--border",
		"--delimiter=\t", "--with-nth=2..", "--bind=left:abort", "--prompt="+terminalText(title)+" > ",
		"--header="+tr("输入关键词搜索  ↑↓ 选择  回车确认  ← / Esc 返回", "Search  ↑↓ select  Enter confirm  ← / Esc back"))
	// Ignore user bindings, previews and history when private contacts appear in the list.
	cmd.Env = append(os.Environ(), "FZF_DEFAULT_OPTS=", "FZF_DEFAULT_OPTS_FILE="+os.DevNull, "FZF_DEFAULT_COMMAND=")
	cmd.Stdin, cmd.Stderr = strings.NewReader(input.String()), os.Stderr
	out, err := cmd.Output()
	if err != nil {
		var status *exec.ExitError
		if errors.As(err, &status) && (status.ExitCode() == 1 || status.ExitCode() == 130) {
			return -1, nil
		}
		return -1, err
	}
	key, _, ok := strings.Cut(string(out), "\t")
	index, err := strconv.Atoi(key)
	if !ok || err != nil || index < 0 || index >= len(labels) {
		return -1, errors.New(tr("菜单没有返回有效选项", "Invalid menu selection"))
	}
	return index, nil
}

func numberedChoice(reader *bufio.Reader, title string, labels []string) (int, error) {
	notice(terminalText(title))
	for i, label := range labels {
		notice(fmt.Sprintf("  %2d  %s", i+1, terminalText(label)))
	}
	line, err := promptLine(reader, tr("输入编号，直接回车返回 > ", "Number, Enter to go back > "))
	if err != nil || line == "" {
		return -1, err
	}
	index, err := strconv.Atoi(line)
	if err != nil || index < 1 || index > len(labels) {
		return -1, errors.New(tr("编号无效，已取消", "Invalid number, canceled"))
	}
	return index - 1, nil
}

func errorText(err error) string {
	var api *apiFailure
	text := err.Error()
	if chinese() && errors.As(err, &api) {
		message := map[string]string{
			"WEAK_PASSWORD":                "这个密码过于常见，请更换。",
			"RESERVED_USERNAME":            "这个用户名为系统保留，请换一个。",
			"USERNAME_RESERVED":            "此用户名受保护，请联系管理员。",
			"MFA_INVALID":                  "动态码不正确，请重新输入。",
			"MFA_REPLAY":                   "动态码已使用，请等下一组动态码。",
			"MFA_NOT_ENROLLED":             "请先绑定身份验证器。",
			"IDEMPOTENCY_CONFLICT":         "请求内容与原请求不一致，请先核对原操作。",
			"CONTACT_RATE_LIMITED":         "好友申请过于频繁，请稍后再试。",
			"REQUEST_NOT_ALLOWED":          "当前不能发送好友申请。",
			"REQUEST_STALE":                "申请状态已变化，请重新查看申请。",
			"REQUEST_NOT_FOUND":            "申请不存在，请刷新好友申请。",
			"USERNAME_DISCOVERY_DISABLED":  "该用户未开放用户名查找。",
			"FRIENDSHIP_REQUIRED":          "请先添加对方为好友并等待通过。",
			"GROUP_LIMIT":                  "群名或成员数量超过限制。",
			"INVALID_CREDENTIALS":          "用户名或密码错误，请重试。没有账号可选择注册，忘记密码可验证绑定的联系方式或联系客服。",
			"INCORRECT_PASSWORD":           "密码错误，请重试或选择忘记密码。",
			"USERNAME_NOT_FOUND":           "找不到该用户名，请检查输入或选择注册。",
			"USERNAME_TAKEN":               "用户名已被注册，请登录或更换用户名。",
			"INVALID_USERNAME":             "用户名请使用 3 至 32 位英文字母、数字或下划线。",
			"INVALID_PASSWORD":             "密码不符合当前实例的要求。",
			"CAPTCHA_INVALID":              "图形验证码无效或已过期，请更换图片后重试。",
			"CONTACT_BINDING_CODE_INVALID": "验证码错误或已过期，请重试。",
			"REGISTRATION_DISABLED":        "当前实例未开放注册。",
			"RECOVERY_REJECTED":            "账号或恢复凭据无效，请检查凭据类型、有效期及是否已使用。",
			"REAUTH_REQUIRED":              "请使用当前密码重新验证。",
			"UNAUTHORIZED":                 "请重新登录。",
			"MFA_REQUIRED":                 "需要身份验证器动态码。",
			"RATE_LIMITED":                 "请求过于频繁，请稍后再试。",
			"FEATURE_DISABLED":             "当前实例尚未开放这项功能。",
			"DELIVERY_EXPIRED":             "原请求的交付期限已过，请使用 reauthenticate 重新验证身份。",
		}[api.Code]
		if message == "" {
			message = "请求失败，请核对输入与当前账号权限。" + api.Message
		}
		text = strings.Replace(text, api.Error(), fmt.Sprintf("%s（HTTP %d %s）", message, api.Status, api.Code), 1)
	}
	return terminalText(text)
}
