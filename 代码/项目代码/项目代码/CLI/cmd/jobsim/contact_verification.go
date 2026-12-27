// contact_verification.go
// JobsIM
// Created by Jobs on 2026年12月25日，星期五.

package main

import (
	"bytes"
	"errors"
	"fmt"
	"net/mail"
	"net/url"
	"regexp"
	"strings"
	"time"
	"unicode/utf8"
)

var contactCodePattern = regexp.MustCompile("^[0-9]{6}$")

func (c *client) contactInput(kind string) (string, error) {
	if kind == "phone" {
		return c.phoneInput()
	}
	label := tr("邮箱前缀：", "Email before @: ")

	name, err := c.commandPrompt(label)
	if err != nil || name == "" {
		return "", err
	}
	domain, err := c.commandPrompt("@ " + tr("邮箱域名：", "Email domain: "))
	if err != nil {
		return "", err
	}
	value := name + "@" + strings.ToLower(domain)
	addr, err := mail.ParseAddress(value)
	if err != nil || addr.Address != value || len(value) > 254 || strings.Count(value, "@") != 1 || !strings.Contains(domain, ".") {
		return "", errors.New(tr("邮箱格式无效", "Invalid email"))
	}
	return value, nil
}

func (c *client) contactProofCode() (string, error) {
	code, err := waitForInput(c, func() ([]byte, error) {
		return secretInput(c.reader, tr("六位验证码：", "Six-digit code: "))
	})
	defer erase(code)
	if err != nil {
		return "", err
	}
	if !contactCodePattern.Match(code) {
		return "", errors.New(tr("验证码必须为六位数字", "Enter a six-digit code"))
	}
	return string(code), nil
}

// Anonymous challenges, their codes and proofs stay outside the session vault.
func (c *client) contactProof(purpose, username, kind, value string) (string, error) {
	var response struct {
		ChallengeID string `json:"challengeId"`
	}
	if err := c.checkCooldown(kind); err != nil {
		return "", err
	}
	request := map[string]string{"purpose": purpose, "username": username, "kind": kind, "value": value}
	if err := c.callWithToken("POST", "/api/auth/contact/send", request, &response, ""); err != nil {
		return "", err
	}
	if response.ChallengeID == "" {
		return "", errors.New(tr("验证码请求无效", "Missing challenge"))
	}
	c.startCooldown(kind)
	code, err := c.contactProofCode()
	if err != nil {
		return "", err
	}
	var result struct {
		Proof string `json:"proof"`
	}
	if err = c.callWithToken("POST", "/api/auth/contact/verify", map[string]string{"challengeId": response.ChallengeID, "code": code}, &result, ""); err != nil {
		return "", err
	}
	if result.Proof == "" {
		return "", errors.New(tr("联系方式验证未通过", "Verification failed"))
	}
	return result.Proof, nil
}

func (c *client) offerBinding(email, sms bool) error {
	answer, err := c.commandPrompt(tr("注册成功。现在绑定账户身份？输入 y 继续，回车跳过：", "Registration complete. Link recovery methods now? y to continue, Enter to skip: "))
	if err != nil || !strings.EqualFold(answer, "y") {
		return err
	}
	for {
		options := ""
		if email {
			options += " email"
		}
		if sms {
			options += " phone"
		}
		kind, err := c.commandPrompt(tr("账户身份绑定 · ? 查看用途 · 回车退出 ·", "Link recovery methods · ? for help · Enter to close ·") + options + ": ")
		if err != nil || kind == "" {
			return err
		}
		if kind == "?" {
			notice(tr("忘记密码时，可通过已验证的邮箱或手机号重置密码。", "Use verified contacts to reset your password."))
			continue
		}
		if !(kind == "email" && email || kind == "phone" && sms) {
			continue
		}
		value, err := c.contactInput(kind)
		if err != nil {
			return err
		}
		if value != "" {
			if err = c.bindContact(kind, value); err != nil {
				reportError(errorText(err))
			}
		}
	}
}

func (c *client) checkCooldown(kind string) error {
	if left := time.Until(c.contactDeadline[kind]); left > 0 {
		return fmt.Errorf(tr("%d 秒后可重新发送", "Wait %d seconds before resending"), int((left+time.Second-1)/time.Second))
	}
	return nil
}

func (c *client) startCooldown(kind string) {
	if c.contactDeadline == nil {
		c.contactDeadline = map[string]time.Time{}
	}
	c.contactDeadline[kind] = time.Now().Add(time.Minute)
	notice(tr("60 秒后可重新发送", "Resend available in 60 seconds"))
}

func contactMask(kind, value string) string {
	if kind == "phone" {
		if len(value) < 5 {
			return ""
		}
		return value[:2] + strings.Repeat("*", len(value)-4) + value[len(value)-2:]
	}
	name, domain, ok := strings.Cut(value, "@")
	if !ok || len(name) == 0 {
		return ""
	}
	if len(name) == 1 {
		return "*@" + domain
	}
	return name[:1] + strings.Repeat("*", len(name)-1) + "@" + strings.ToLower(domain)
}

func (c *client) accountSupport() error {
	site, err := url.Parse(c.base)
	if err != nil || site.Scheme != "https" || site.Host == "" || site.User != nil {
		return errors.New(tr("请核对实例地址", "Check the server URL"))
	}
	site.Path = "/"
	site.RawPath = ""
	site.Fragment = ""
	site.RawQuery = "accountHelp=1"
	notice(tr("打开此地址，与后台客服单独聊天。请勿发送密码或验证码。", "Open this address to chat privately with support. Never share passwords or verification codes."), terminalText(site.String()))
	return nil
}

func (c *client) recoverContact() error {
	var boot struct {
		RegistrationPasswordMinimum passwordPolicy
		Features                    map[string]bool
		DeploymentID                string
		RestoreEpoch                string
	}
	if err := c.callWithToken("GET", "/api/bootstrap", nil, &boot, ""); err != nil {
		return err
	}
	if boot.DeploymentID != c.deployment || boot.RestoreEpoch != c.epoch {
		return errors.New(tr("服务器身份已变更", "Server identity changed"))
	}
	if !boot.Features["email_otp"] && !(boot.Features["sms_otp"] && boot.Features["sms_recovery"]) {
		return c.accountSupport()
	}
	username, err := promptLine(c.reader, tr("用户名：", "Username: "))
	if err != nil {
		return err
	}
	var opts struct{ Email, Phone []string }
	if err = c.callWithToken("POST", "/api/auth/contact/options", map[string]string{"username": username}, &opts, ""); err != nil {
		return err
	}
	kind, hints := "email", opts.Email
	if len(opts.Email) > 0 && len(opts.Phone) > 0 {
		choice, err := c.commandPrompt(tr("找回方式 email 或 phone：", "Recovery method (email or phone): "))
		if err != nil {
			return err
		}
		if choice == "phone" {
			kind, hints = "phone", opts.Phone
		} else if choice != "email" {
			return nil
		}
	}
	if len(hints) == 0 {
		kind, hints = "phone", opts.Phone
	}
	if len(hints) == 0 {
		return c.accountSupport()
	}
	notice(tr("已验证的联系方式", "Verified contact"), terminalText(strings.Join(hints, " · ")))
	value, err := c.contactInput(kind)
	if err != nil {
		return err
	}
	mask := contactMask(kind, value)
	matched := false
	for _, hint := range hints {
		if mask != "" && strings.EqualFold(mask, hint) {
			matched = true
			break
		}
	}
	if !matched {
		return errors.New(tr("该联系方式与提示不符，未请求验证码", "Contact does not match the hint. No code requested."))
	}
	proof, err := c.contactProof("recover", username, kind, value)
	if err != nil {
		return err
	}
	minimum := boot.RegistrationPasswordMinimum.minimum(false)
	password, err := secretInput(c.reader, newPasswordPrompt(minimum))
	defer erase(password)
	if err != nil {
		return err
	}
	confirm, err := secretInput(c.reader, tr("确认新密码：", "Confirm new password: "))
	defer erase(confirm)
	if err != nil {
		return err
	}
	if !validContactPassword(password, confirm, minimum) {
		return errors.New(tr("密码长度不符、过于常见或两次输入不一致", "Passwords do not meet the requirements or differ"))
	}
	var result struct{ Status string }
	if err = c.callWithToken("POST", "/api/auth/contact/reset", map[string]string{"proof": proof, "newPassword": string(password)}, &result, ""); err != nil {
		return err
	}
	if result.Status != "changed" {
		return errors.New(tr("未能确认改密结果", "Password change not confirmed"))
	}
	notice(tr("密码已重置，请重新登录。", "Password reset. Sign in again."))
	return nil
}

func validContactPassword(secret, confirm []byte, minimum int) bool {
	size := utf8.RuneCount(secret)
	if size < minimum || size > 128 || len(secret) > 512 || !utf8.Valid(secret) || !bytes.Equal(secret, confirm) {
		return false
	}
	for _, common := range []string{"passwordpassword", "123456789012345", "1234567890123456", "qwertyuiopasdfgh", "letmeinletmeinletmein"} {
		if bytes.EqualFold(secret, []byte(common)) {
			return false
		}
	}
	return true
}

type profileContactItem struct {
	Value string `json:"value"`
}
type profileBindings struct {
	Simulated    bool
	Email, Phone []profileContactItem
	Delivery     map[string]bool
}

func (c *client) bindContact(kind, value string) error {
	if err := c.checkCooldown(kind); err != nil {
		return err
	}
	var challenge struct {
		ChallengeID string
		Simulated   bool
	}
	if err := c.call("POST", "/api/me/contact-bindings/challenges", map[string]string{"kind": kind, "value": value}, &challenge); err != nil {
		return err
	}
	if challenge.ChallengeID == "" {
		return errors.New(tr("验证码请求无效", "Missing challenge"))
	}
	c.startCooldown(kind)
	var code string
	var err error
	if challenge.Simulated {
		code, err = c.commandPrompt(tr("输入体验码（任意字符）：", "Enter a test code (any characters): "))
	} else {
		code, err = c.contactProofCode()
	}
	if err != nil {
		return err
	}
	var result profileBindings
	if err = c.call("POST", "/api/me/contact-bindings/verify", map[string]string{"challengeId": challenge.ChallengeID, "code": code}, &result); err != nil {
		return err
	}
	if result.Simulated || challenge.Simulated {
		notice(tr("号码已保存，未验证", "Number saved, unverified."))
		return nil
	}
	items := result.Email
	if kind == "phone" {
		items = result.Phone
	}
	for _, item := range items {
		if strings.EqualFold(item.Value, value) {
			notice(tr("已验证", "Verified"))
			return nil
		}
	}
	return errors.New(tr("未能确认绑定结果", "Binding not confirmed"))
}

func (c *client) profileContacts(args string) error {
	if args != "" {
		return errors.New(tr("联系方式仅在后续提示中输入", "Enter contacts only at the prompts"))
	}
	var saved struct{ Emails, Phones []string }
	var verified profileBindings
	if err := c.call("GET", "/api/me/profile-contact-details", nil, &saved); err != nil {
		return err
	}
	if err := c.call("GET", "/api/me/contact-bindings", nil, &verified); err != nil {
		return err
	}
	for _, group := range []struct {
		label     string
		values    []string
		confirmed []profileContactItem
	}{
		{tr("邮箱", "Email"), saved.Emails, verified.Email}, {tr("电话", "Phone"), saved.Phones, verified.Phone},
	} {
		seen := map[string]bool{}
		for _, item := range group.confirmed {
			seen[strings.ToLower(item.Value)] = true
			notice(group.label, terminalText(item.Value), "✓", tr("已验证", "Verified"))
		}
		for _, v := range group.values {
			if !seen[strings.ToLower(v)] {
				notice(group.label, terminalText(v), tr("未验证", "Unverified"))
			}
		}
	}
	operation, err := c.commandPrompt(tr("输入 add 新增、replace 修改、remove 删除、verify 验证。回车返回：", "Enter add, replace, remove or verify. Press Enter to return: "))
	if err != nil || operation == "" {
		return err
	}
	if !oneOf(operation, "add", "replace", "remove", "verify") {
		return errors.New(tr("未知操作", "Unknown action"))
	}
	kind, err := c.commandPrompt(tr("邮箱输入 email，电话输入 phone：", "Enter email or phone: "))
	if err != nil {
		return err
	}
	if !oneOf(kind, "email", "phone") {
		return errors.New(tr("联系方式类型无效", "Invalid contact type"))
	}
	if operation == "verify" && kind == "email" && !verified.Delivery[kind] {
		return errors.New(tr("此验证通道尚未开启", "Verification channel unavailable"))
	}
	value, err := c.contactInput(kind)
	if err != nil || value == "" {
		return err
	}
	if operation == "verify" {
		return c.bindContact(kind, value)
	}
	request := map[string]string{"kind": kind, "operation": operation, "value": value}
	if operation == "replace" {
		notice(tr("输入新联系方式，修改后需要重新验证。", "Enter the new contact. Verification will be required again."))
		request["previousValue"] = value
		value, err = c.contactInput(kind)
		if err != nil || value == "" {
			return err
		}
		request["value"] = value
	}
	if operation != "add" {
		confirm, err := c.commandPrompt(fmt.Sprintf(tr("此操作可能解除已验证的绑定。输入 %s 确认：", "This may remove an existing verified binding. Type %s to confirm: "), operation))
		if err != nil || confirm != operation {
			return err
		}
	}
	if err = c.call("PUT", "/api/me/profile-contact-details", request, nil); err != nil {
		return err
	}
	notice(tr("联系方式已更新。新联系方式需通过验证后才能找回密码。", "Contact updated. Verify a new contact before using it for account recovery."))
	return nil
}
