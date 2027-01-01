// voip_apns.go
// JobsIM
// Created by Jobs on 2026年12月25日，星期五.

package jobsim

import (
	"bytes"
	"context"
	"crypto/tls"
	"crypto/x509"
	"encoding/hex"
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"regexp"
	"strings"
	"time"
)

const (
	voipSandbox    = "https://api.sandbox.push.apple.com"
	voipProduction = "https://api.push.apple.com"
)

var voipBundleID = regexp.MustCompile(`^[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]+)+$`)

type voipAPNS struct {
	environment, bundle string
	validUntil          time.Time
	client              *http.Client
	slots               chan struct{}
}

func (p *voipAPNS) ready() bool {
	return p != nil && p.client != nil && time.Now().Before(p.validUntil)
}

type voipRegistration struct {
	Token       string `json:"token"`
	Environment string `json:"environment"`
	Bundle      string `json:"bundleId"`
}

func (q voipRegistration) valid() bool {
	if (q.Environment != "sandbox" && q.Environment != "production") ||
		len(q.Bundle) > 240 || !voipBundleID.MatchString(q.Bundle) ||
		len(q.Token) < 32 || len(q.Token) > 512 || q.Token != strings.ToLower(q.Token) {
		return false
	}
	_, err := hex.DecodeString(q.Token)
	return err == nil
}

// Only identity needs the operator's private key. The conversation role
// only needs the selected environment to enable the local wake-up RPC.
func ConfigureVoIP(config *Config, role, environment, bundle, certPath, keyPath string) error {
	config.voip, config.voipNotify = nil, false
	if role != "identity" && role != "conversation" || environment == "" && bundle == "" && certPath == "" && keyPath == "" {
		return nil
	}
	if environment != "production" && environment != "sandbox" {
		return errors.New("JOBS_IM_APNS_VOIP_ENVIRONMENT must be sandbox or production")
	}
	if role == "conversation" {
		config.voipNotify = true
		return nil
	}
	if len(bundle) > 240 || !voipBundleID.MatchString(bundle) {
		return errors.New("JOBS_IM_APNS_VOIP_BUNDLE_ID must be the signed app bundle identifier")
	}
	cert, err := readPrivateHostChatDebugFile(certPath, 64<<10)
	if err != nil {
		return errors.New("JOBS_IM_APNS_VOIP_CERT_FILE must be a private PEM certificate chain")
	}
	key, err := readPrivateHostChatDebugFile(keyPath, 64<<10)
	if err != nil {
		return errors.New("JOBS_IM_APNS_VOIP_KEY_FILE must be a private PEM key")
	}
	defer clear(key)
	pair, err := tls.X509KeyPair(cert, key)
	if err != nil {
		return errors.New("invalid APNs VoIP certificate and key pair")
	}
	leaf, err := x509.ParseCertificate(pair.Certificate[0])
	now := time.Now()
	if err != nil || now.Before(leaf.NotBefore) || !now.Before(leaf.NotAfter) {
		return errors.New("APNs VoIP certificate is outside its validity period")
	}
	var supportsVoIP bool
	for _, ext := range leaf.Extensions {
		switch ext.Id.String() {
		case "1.2.840.113635.100.6.3.4", "1.2.840.113635.100.6.3.6":
			supportsVoIP = true
		}
	}
	if !supportsVoIP {
		return errors.New("certificate has no APNs VoIP service extension")
	}
	protocols := &http.Protocols{}
	protocols.SetHTTP2(true)
	transport := &http.Transport{
		Protocols:       protocols,
		TLSClientConfig: &tls.Config{Certificates: []tls.Certificate{pair}, MinVersion: tls.VersionTLS12},
		MaxConnsPerHost: 4,
		IdleConnTimeout: 90 * time.Second,
	}
	config.voip = &voipAPNS{
		validUntil:  leaf.NotAfter,
		environment: environment, bundle: bundle, slots: make(chan struct{}, 32),
		client: &http.Client{
			Transport: transport, Timeout: 4 * time.Second,
			CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse },
		},
	}
	return nil
}

type voipInvite struct {
	CallID    string `json:"callId"`
	Mode      string `json:"mode"`
	CalleeID  string `json:"calleeId"`
	Epoch     string `json:"restoreEpoch"`
	ExpiresAt int64  `json:"expiresAt"`
}

func (v voipInvite) valid(now time.Time) bool {
	return isRTCMessageID(rtcMessagePrefix+v.CallID) && (v.Mode == "audio" || v.Mode == "video") &&
		validObjectID(v.CalleeID) && v.Epoch != "" && v.ExpiresAt > now.Unix() && v.ExpiresAt <= now.Add(rtcRingDuration).Unix()
}

type voipPayload struct {
	APS struct{} `json:"aps"`
	voipInvite
	DeploymentID string `json:"deploymentId"`
	DeviceID     string `json:"deviceId"`
	FamilyID     string `json:"familyId"`
}

// A transient failure never invalidates a device. Don't retry an old ring.
func (p *voipAPNS) invalidDevice(ctx context.Context, token string, payload voipPayload, registered time.Time) bool {
	if !payload.valid(time.Now()) || !(voipRegistration{token, p.environment, p.bundle}).valid() {
		return false
	}
	host := voipProduction
	if p.environment == "sandbox" {
		host = voipSandbox
	}
	body, err := json.Marshal(payload)
	if err != nil {
		return false
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, host+"/3/device/"+token, bytes.NewReader(body))
	if err != nil {
		return false
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("apns-topic", p.bundle+".voip")
	req.Header.Set("apns-push-type", "voip")
	req.Header.Set("apns-priority", "10")
	req.Header.Set("apns-expiration", "0")
	req.Header.Set("apns-id", payload.CallID)
	res, err := p.client.Do(req)
	if err != nil {
		return false
	}
	defer res.Body.Close()
	var result struct {
		Reason    string `json:"reason"`
		Timestamp int64  `json:"timestamp"`
	}
	if res.StatusCode != http.StatusGone && res.StatusCode != http.StatusBadRequest {
		return false
	}
	if json.NewDecoder(io.LimitReader(res.Body, 4096)).Decode(&result) != nil {
		return false
	}
	if res.StatusCode == http.StatusGone {
		return result.Reason == "Unregistered" && (result.Timestamp == 0 || result.Timestamp >= registered.UnixMilli())
	}
	return result.Reason == "BadDeviceToken" || result.Reason == "DeviceTokenNotForTopic"
}
