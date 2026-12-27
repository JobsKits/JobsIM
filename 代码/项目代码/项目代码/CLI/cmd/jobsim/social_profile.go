// social_profile.go
// JobsIM
// Created by Jobs on 2026年12月16日，星期三.

package main

import (
	"errors"
	"time"
	"unicode/utf8"
)

// Keep contact bindings and device metadata out of terminal output.
type socialProfile struct {
	ID             string `json:"id"`
	Username       string `json:"username"`
	DisplayName    string `json:"displayName"`
	Signature      string `json:"signature"`
	Birthday       string `json:"birthday"`
	Address        string `json:"address"`
	ProfileVersion string `json:"profileVersion"`
}

type profileField struct {
	key, label, value string
}

func (p socialProfile) fields() []profileField {
	return []profileField{
		{"displayName", tr("昵称", "Display name"), p.DisplayName},
		{"signature", tr("个性签名", "Signature"), p.Signature},
		{"birthday", tr("生日", "Birthday"), p.Birthday},
		{"address", tr("地址", "Address"), p.Address},
	}
}

func (c *client) readOwnProfile() (socialProfile, error) {
	var p socialProfile
	if err := c.call("GET", "/api/me", nil, &p); err != nil {
		return p, err
	}
	if p.ID == "" || p.ID != c.user {
		return p, errors.New(tr("无法确认当前账号，请重新登录。", "Cannot verify the current account. Sign in again."))
	}
	return p, nil
}

func (c *client) ownProfile(edit bool, key string) error {
	original, err := c.readOwnProfile()
	if err != nil {
		return err
	}
	fields := original.fields()
	if !edit {
		notice(tr("用户名", "Username"), "@"+terminalText(original.Username))
		notice(tr("用户编号", "User ID"), terminalText(original.ID))
		for _, field := range fields {
			notice(field.label, terminalText(field.value))
		}
		notice(tr("输入 profile-contacts 管理联系方式和验证状态。","Use profile-contacts to manage contacts and verification."))
		return nil
	}
	if key == "" {
		var labels []string
		for _, field := range fields {
			labels = append(labels, field.label)
		}
		i, err := c.chooseOption(tr("修改哪一项个人资料？", "Choose a profile field"), labels)
		if err != nil || i < 0 {
			return err
		}
		key = fields[i].key
	}
	for _, field := range fields {
		if key == field.key || key == field.label {
			return c.editProfileField(original, field)
		}
	}
	return errors.New(tr("输入 edit-profile 选择要修改的资料项。", "Use edit-profile to select a field."))
}

func (c *client) editProfileField(original socialProfile, field profileField) error {
	notice(tr("当前", "Current"), field.label, terminalText(field.value))
	hint := tr("（最多 200 字，/clear 清空，留空取消）", " (up to 200 characters, /clear to remove, blank to cancel)")
	switch field.key {
	case "displayName":
		hint = tr("（1 至 64 字，留空取消）", " (1–64 characters, blank to cancel)")
	case "birthday":
		hint = tr("（YYYY-MM-DD，/clear 清空，留空取消）", " (YYYY-MM-DD, /clear to remove, blank to cancel)")
	}
	value, err := c.commandPrompt(field.label + hint + " > ")
	if err != nil || value == "" {
		return err
	}
	if value == "/clear" {
		value = ""
	}
	if value == field.value {
		notice(tr("内容没有变化。", "No changes."))
		return nil
	}
	count := utf8.RuneCountInString(value)
	if !utf8.ValidString(value) || count > 200 || (field.key == "displayName" && (count == 0 || count > 64)) {
		return errors.New(tr("请检查输入内容及字数。", "Check the text and character limit."))
	}
	if field.key == "birthday" && value != "" {
		date, err := time.Parse(time.DateOnly, value)
		if err != nil || date.Year() < 1900 || value > time.Now().UTC().Add(14*time.Hour).Format(time.DateOnly) {
			return errors.New(tr("生日无效，请用 YYYY-MM-DD 格式。", "Use a valid birthday in YYYY-MM-DD format."))
		}
	}

	// PATCH has no version precondition. Recheck after input and only send this field.
	current, err := c.readOwnProfile()
	if err != nil {
		return err
	}
	if original.ProfileVersion == "" || original != current {
		return errors.New(tr("资料已变化或版本未知，本次未提交。请重新编辑。", "Profile changed or version unavailable. Nothing submitted. Edit again."))
	}
	var updated socialProfile
	if err := c.call("PATCH", "/api/me", map[string]string{field.key: value}, &updated); err != nil {
		return err
	}
	for _, saved := range updated.fields() {
		if updated.ID == original.ID && saved.key == field.key && saved.value == value {
			notice(tr("已更新", "Updated"), field.label)
			return nil
		}
	}
	return errors.New(tr("未能确认修改结果，请用 profile 查看。", "Could not confirm the change. Check profile."))
}
