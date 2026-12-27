// JobsIM — JobsEmailVerification v1. Credentials stay on the identity service.
package jobsim

import (
	"bytes"
	"context"
	"encoding/json"
	"io"
	"net/http"
	"strings"
	"time"
)

type emailChallenge struct {
	RequestID string    `json:"requestId"`
	Purpose   string    `json:"purpose"`
	Method    string    `json:"method"`
	Status    string    `json:"status"`
	ExpiresAt time.Time `json:"expiresAt"`
}

func (c *ContactBindingDelivery) verifier(kind string) *contactBindingProvider {
	if c != nil && kind == "email" && c.JEV != nil {
		return c.JEV
	}
	return c.provider(kind)
}

func (p *contactBindingProvider) emailOperation(ctx context.Context, action, id, purpose string, body map[string]string) (emailChallenge, error) {
	var result emailChallenge
	raw, err := json.Marshal(body)
	if err != nil {
		return result, err
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, strings.TrimRight(p.Endpoint, "/")+"/v1/email/"+action, bytes.NewReader(raw))
	if err != nil {
		return result, contactBindingDeliveryUnavailable()
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Authorization", "Bearer "+p.Token)
	req.Header.Set("X-App-Id", p.AppID)
	expected, state := 200, "verified"
	switch action {
	case "send":
		req.Header.Set("Idempotency-Key", id)
		expected, state = 202, "pending"
	case "consume":
		state = "consumed"
	case "verify":
	default:
		return result, contactBindingDeliveryUnavailable()
	}
	resp, err := p.client.Do(req)
	if err != nil {
		return result, contactBindingDeliveryUnavailable()
	}
	defer resp.Body.Close()
	if resp.StatusCode == http.StatusTooManyRequests {
		return result, fail(http.StatusTooManyRequests, "RATE_LIMITED", "Try again after the verification cooldown")
	}
	if resp.StatusCode != expected {
		if action != "send" && (resp.StatusCode == 400 || resp.StatusCode == 404 || resp.StatusCode == 409 || resp.StatusCode == 410 || resp.StatusCode == 422 || resp.StatusCode == 423) {
			return result, invalidContactBindingCode()
		}
		return result, contactBindingDeliveryUnavailable()
	}
	raw, err = io.ReadAll(io.LimitReader(resp.Body, 8193))
	if err != nil || len(raw) > 8192 || json.Unmarshal(raw, &result) != nil || !validAssetID(result.RequestID) || result.Status != state || result.Method != "code" || result.Purpose != purpose || !result.ExpiresAt.After(time.Now()) || (action != "send" && result.RequestID != id) {
		return result, contactBindingDeliveryUnavailable()
	}
	return result, nil
}

func (p *contactBindingProvider) verifyEmail(ctx context.Context, id, purpose, address, code string) error {
	if _, err := p.emailOperation(ctx, "verify", id, purpose, map[string]string{"requestId": id, "code": code}); err != nil {
		return err
	}
	_, err := p.emailOperation(ctx, "consume", id, purpose, map[string]string{"requestId": id, "purpose": purpose, "email": address})
	return err
}
