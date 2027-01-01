// support_ops_ai.go
// JobsIM
// Created by Jobs on 2026年12月30日，星期三.

package jobsim

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/url"
	"os"
	"regexp"
	"strings"
	"time"
	"unicode"
	"unicode/utf8"
)

type supportModel struct {
	endpoint string
	model    string
	key      string
}

var (
	supportModelName      = regexp.MustCompile(`^[a-zA-Z0-9][a-zA-Z0-9._:/-]{0,127}$`)
	supportModelKey       = regexp.MustCompile(`^[!-~]{0,512}$`)
	supportUnsafeResponse = regexp.MustCompile(`(?i)https?://|[<>@]|\b(?:Bearer |sk-|password\s*[:=]|token\s*[:=]|[a-f0-9]{8}-[a-f0-9]{4}-)|[0-9]{8,}`)
)

// Only an explicit numeric loopback endpoint is accepted. No DNS, redirects or environment proxies.
func configuredSupportModel() (supportModel, bool) {
	model := supportModel{os.Getenv("JOBS_IM_SUPPORT_AI_URL"), os.Getenv("JOBS_IM_SUPPORT_AI_MODEL"), os.Getenv("JOBS_IM_SUPPORT_AI_KEY")}
	u, err := url.Parse(model.endpoint)
	if err != nil || (u.Scheme != "http" && u.Scheme != "https") || !net.ParseIP(u.Hostname()).IsLoopback() ||
		u.User != nil || u.RawQuery != "" || u.ForceQuery || u.Fragment != "" || u.RawPath != "" || u.Path != "/v1/chat/completions" ||
		!supportModelName.MatchString(model.model) || !supportModelKey.MatchString(model.key) {
		return supportModel{}, false
	}
	return model, true
}

func supportAIEnabled() bool {
	_, ok := configuredSupportModel()
	return ok
}

func supportAnalysis(ctx context.Context, event supportTicket, language string) (string, string) {
	model, ok := configuredSupportModel()
	if ok && supportLogService(event.Service) && event.Status >= 400 && event.Status <= 599 {
		if text := model.analyze(ctx, event, language); text != "" {
			return text, "ai"
		}
	}
	// The Web client localizes these categories from the same status fields.
	switch {
	case event.Status == 401 || event.Status == 403:
		return "Check session expiry and access permissions.", "rules"
	case event.Status == 429:
		return "Reduce request frequency and retry later.", "rules"
	case event.Status >= 500:
		return "Check repeated failures and the health of this service and its dependencies.", "rules"
	default:
		return "Verify the client version, request parameters and target resource.", "rules"
	}
}

func (model supportModel) analyze(ctx context.Context, event supportTicket, language string) string {
	if language == "" {
		language = "zh-CN"
	}
	// No raw text, identifier, credential, URL or user-controlled prompt may enter the payload.
	payload := map[string]any{
		"model": model.model, "max_tokens": 180, "stream": false,
		"messages": []map[string]string{
			{"role": "system", "content": "Provide one plausible cause and one read-only check in " + language + ". Only two short plain-text sentences. Do not invent facts, identifiers, commands or links."},
			{"role": "user", "content": fmt.Sprintf("Service %s, HTTP %d, diagnostic %s.", event.Service, event.Status, supportDiagnostic(event.Status, event.Code))},
		},
	}
	body, err := json.Marshal(payload)
	if err != nil {
		return ""
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, model.endpoint, bytes.NewReader(body))
	if err != nil {
		return ""
	}
	req.Header.Set("Content-Type", "application/json")
	if model.key != "" {
		req.Header.Set("Authorization", "Bearer "+model.key)
	}
	client := http.Client{
		Timeout:       3 * time.Second,
		Transport:     &http.Transport{DisableKeepAlives: true, DisableCompression: true, MaxResponseHeaderBytes: 8192},
		CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse },
	}
	resp, err := client.Do(req)
	if err != nil {
		return ""
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return ""
	}
	const maxResponse = 16 << 10
	raw, err := io.ReadAll(io.LimitReader(resp.Body, maxResponse+1))
	if err != nil || len(raw) > maxResponse || !utf8.Valid(raw) {
		return ""
	}
	var reply struct {
		Choices []struct {
			Message struct {
				Content string `json:"content"`
			} `json:"message"`
		} `json:"choices"`
	}
	if json.Unmarshal(raw, &reply) != nil || len(reply.Choices) != 1 {
		return ""
	}
	text := strings.TrimSpace(reply.Choices[0].Message.Content)
	if utf8.RuneCountInString(text) > 600 || supportUnsafeResponse.MatchString(text) || model.key != "" && strings.Contains(text, model.key) {
		return ""
	}
	for _, r := range text {
		if !unicode.IsPrint(r) && r != '\n' && r != '\r' && r != '\t' {
			return ""
		}
	}
	return text
}
