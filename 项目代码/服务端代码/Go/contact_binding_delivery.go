// contact_binding_delivery.go
// JobsIM
// Created by Jobs on 2026年11月27日，星期五.
package jobsim

import (
	"bytes"
	"context"
	"crypto/tls"
	"crypto/x509"
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"net/url"
	"os"
	"strings"
	"time"
)

// ContactBindingDelivery is an instance-owned HTTPS adapter for email or SMS.
// Providers receive only the destination and text needed to deliver the code.
type ContactBindingDelivery struct {
	JEV   *contactBindingProvider `json:"jev,omitempty"`
	Email *contactBindingProvider `json:"email"`
	Phone *contactBindingProvider `json:"phone"`
}

type contactBindingProvider struct {
	AppID    string `json:"appId,omitempty"`
	Endpoint string `json:"endpoint"`
	Token    string `json:"token"`
	CAPEM    string `json:"caPEM,omitempty"`
	client   *http.Client
}

func LoadContactBindingDelivery(path string) (*ContactBindingDelivery, error) {
	if path == "" {
		return nil, nil
	}
	info, err := os.Lstat(path)
	if err != nil || !info.Mode().IsRegular() || info.Size() > 65536 {
		return nil, errors.New("contact binding delivery config must be a private regular file")
	}
	file, err := os.Open(path)
	if err != nil {
		return nil, errors.New("contact binding delivery config could not open")
	}
	defer file.Close()
	opened, err := file.Stat()
	if err != nil || !os.SameFile(info, opened) || !syncPrivateTokenFile(opened, file) {
		return nil, errors.New("contact binding delivery config permissions are not private")
	}
	decoder := json.NewDecoder(io.LimitReader(file, 65536))
	decoder.DisallowUnknownFields()
	var config ContactBindingDelivery
	if err = decoder.Decode(&config); err != nil {
		return nil, errors.New("invalid contact binding delivery config")
	}
	if err = decoder.Decode(&struct{}{}); err != io.EOF {
		return nil, errors.New("unexpected contact binding delivery config content")
	}
	for _, provider := range []*contactBindingProvider{config.Email, config.Phone, config.JEV} {
		if provider == nil {
			continue
		}
		endpoint, parseErr := url.Parse(provider.Endpoint)
		if (provider == config.JEV) != (provider.AppID != "") || len(provider.AppID) > 128 || strings.ContainsFunc(provider.AppID, func(r rune) bool { return r < 33 || r > 126 }) {
			return nil, errors.New("invalid JobsEmailVerification application ID")
		}
		if parseErr != nil || endpoint.Scheme != "https" || endpoint.Hostname() == "" ||
			endpoint.User != nil || endpoint.RawQuery != "" || endpoint.Fragment != "" ||
			len(provider.Token) < 16 || len(provider.Token) > 512 || strings.ContainsFunc(provider.Token, func(r rune) bool {
			return r < 33 || r > 126
		}) {
			return nil, errors.New("invalid contact binding delivery endpoint or credential")
		}
		tlsConfig := &tls.Config{MinVersion: tls.VersionTLS12}
		if provider.CAPEM != "" {
			tlsConfig.RootCAs, err = x509.SystemCertPool()
			if err != nil {
				return nil, errors.New("system trust roots unavailable for contact binding delivery")
			}
			if !tlsConfig.RootCAs.AppendCertsFromPEM([]byte(provider.CAPEM)) {
				return nil, errors.New("invalid contact binding delivery CA")
			}
		}
		provider.client = &http.Client{
			Timeout:   8 * time.Second,
			Transport: &http.Transport{TLSClientConfig: tlsConfig, IdleConnTimeout: 30 * time.Second},
			CheckRedirect: func(_ *http.Request, _ []*http.Request) error {
				return http.ErrUseLastResponse
			},
		}
	}
	return &config, nil
}

func (c *ContactBindingDelivery) provider(kind string) *contactBindingProvider {
	if c == nil {
		return nil
	}
	if kind == "email" {
		return c.Email
	}
	return c.Phone
}

func (p *contactBindingProvider) send(ctx context.Context, kind, destination, id, code string, expiresAt time.Time) error {
	return p.sendPurpose(ctx, kind, destination, id, code, expiresAt, "profile_contact_binding")
}
func (p *contactBindingProvider) sendPurpose(ctx context.Context, kind, destination, id, code string, expiresAt time.Time, purpose string) error {
	data, err := json.Marshal(map[string]any{
		"kind": kind, "destination": destination, "challengeId": id,
		"code": code, "expiresAt": expiresAt, "purpose": purpose,
	})
	if err != nil {
		return err
	}
	req, err := http.NewRequestWithContext(ctx, "POST", p.Endpoint, bytes.NewReader(data))
	if err != nil {
		return err
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Authorization", "Bearer "+p.Token)
	req.Header.Set("Idempotency-Key", id)
	response, err := p.client.Do(req)
	if err != nil {
		return err
	}
	defer response.Body.Close()
	if response.StatusCode < 200 || response.StatusCode >= 300 {
		return errors.New("contact binding delivery was rejected")
	}
	return nil
}
