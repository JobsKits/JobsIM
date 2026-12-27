// registration_captcha.go
// JobsIM
// Created by Jobs on 2026年12月26日，星期六.

package main

import (
	"bufio"
	"bytes"
	"encoding/base64"
	"errors"
	"fmt"
	"image/png"
	"strings"
)

// Render the same PNG as the GUI. Only the dark strokes contribute to each
// half cell, so a terminal never needs a server-side plaintext alternative.
func terminalCaptcha(encoded string) (string, error) {
	bad := errors.New(tr("无法显示验证码", "Cannot display code image"))
	if len(encoded) > 16384 {
		return "", bad
	}
	raw, err := base64.StdEncoding.DecodeString(encoded)
	if err != nil {
		return "", bad
	}
	info, err := png.DecodeConfig(bytes.NewReader(raw))
	if err != nil || info.Width != 176 || info.Height != 60 {
		return "", bad
	}
	img, err := png.Decode(bytes.NewReader(raw))
	if err != nil {
		return "", bad
	}
	dark := func(x, y int) bool {
		ink := 0
		for i := x; i < x+3 && i < info.Width; i++ {
			for j := y; j < y+3; j++ {
				r, g, b, _ := img.At(i, j).RGBA()
				if (r+g+b)>>8 < 340 {
					ink++
				}
			}
		}
		return ink >= 3
	}
	var out strings.Builder
	for y := 0; y < info.Height; y += 6 {
		for x := 0; x < info.Width; x += 3 {
			mask := 0
			if dark(x, y) {
				mask++
			}
			if dark(x, y+3) {
				mask += 2
			}
			out.WriteRune([]rune(" ▀▄█")[mask])
		}
		out.WriteByte('\n')
	}
	return out.String(), nil
}

func (c *client) readCaptcha(reader *bufio.Reader, payload map[string]any) error {
	var image struct{ CaptchaID, ImageBase64 string }
	for {
		previous := image.CaptchaID
		image.CaptchaID, image.ImageBase64 = "", ""
		if err := c.callWithToken("POST", "/api/auth/captcha", map[string]string{"previousId": previous}, &image, ""); err != nil {
			return err
		}
		rendered, err := terminalCaptcha(image.ImageBase64)
		if err != nil {
			return err
		}
		fmt.Print(rendered)
		answer, err := promptLine(reader, tr("图形验证码（r 换图，回车取消）：", "Image code (r to refresh, Enter to cancel): "))
		if err != nil {
			return err
		}
		if strings.EqualFold(answer, "r") {
			continue
		}
		if answer == "" {
			return errors.New(tr("已取消注册", "Registration canceled"))
		}
		payload["captchaCode"], payload["captchaId"] = answer, image.CaptchaID
		return nil
	}
}
