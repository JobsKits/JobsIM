package jobsim

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"net"
	"net/http"
	"net/netip"
	"net/url"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"time"
)

const publicCAPath = "/ca.crt"

func publicCAHandler(certificate []byte) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != publicCAPath || r.URL.RawPath != "" || (r.Method != http.MethodGet && r.Method != http.MethodHead) {
			http.NotFound(w, r)
			return
		}
		w.Header().Set("Cache-Control", "no-store")
		w.Header().Set("Content-Disposition", `attachment; filename="ca.crt"`)
		w.Header().Set("Content-Type", "application/octet-stream")
		w.Header().Set("X-Content-Type-Options", "nosniff")
		if r.Method == http.MethodGet {
			_, _ = w.Write(certificate)
		}
	})
}

// StartLANCertificateSharing waits for the authenticated local receipt and, in
// on-demand mode, a confirmation file from the deployment owner.
func (a *App) StartLANCertificateSharing(ctx context.Context, onDemand bool) {
	origin := a.lanConnectionOrigin()
	if a.Role != "gateway" || origin == nil || origin.String() != a.Config.PublicURL {
		return
	}
	go func() {
		if onDemand && !waitForLANCertificateShareRequest(ctx, filepath.Dir(a.Config.LANConnectionFile)) {
			return
		}
		if err := a.shareLANCertificate(ctx); err != nil && ctx.Err() == nil {
			slog.Warn("ngrok CA sharing unavailable; local certificate delivery remains available", "reason", err.Error())
		}
	}()
}

func waitForLANCertificateShareRequest(ctx context.Context, session string) bool {
	const approval = "share-ca-v1\n"
	marker := filepath.Join(session, "phone-ca-ngrok-request")
	tick := time.NewTicker(250 * time.Millisecond)
	defer tick.Stop()
	for ctx.Err() == nil {
		if string(readLANDownload(marker, int64(len(approval)))) == approval {
			return ctx.Err() == nil
		}
		select {
		case <-ctx.Done():
			return false
		case <-tick.C:
		}
	}
	return false
}

func (a *App) shareLANCertificate(ctx context.Context) error {
	if os.Getenv("NGROK_AUTHTOKEN") == "" {
		return errors.New("NGROK_AUTHTOKEN is unavailable in this deployment")
	}
	tool, err := exec.LookPath("ngrok")
	if err != nil {
		return errors.New("existing ngrok agent is unavailable")
	}
	wait, stopWaiting := context.WithTimeout(ctx, 2*time.Minute)
	defer stopWaiting()
	tick := time.NewTicker(time.Second)
	defer tick.Stop()
	var certificate []byte
	for {
		_, ca, ready := a.readLANConnectionHandoff()
		if ready {
			certificate = ca
			break
		}
		select {
		case <-wait.Done():
			return errors.New("the current LAN deployment receipt was not ready")
		case <-tick.C:
		}
	}
	session := filepath.Dir(a.Config.LANConnectionFile)
	private, err := os.MkdirTemp(session, "ngrok-ca-")
	if err != nil {
		return errors.New("private temporary certificate share unavailable")
	}
	defer os.RemoveAll(private)
	// Keep only the immutable public certificate in scope for the HTTP handler.
	caListener, err := net.Listen("tcp4", "127.0.0.1:0")
	if err != nil {
		return errors.New("cannot open loopback certificate listener")
	}
	defer caListener.Close()
	upstream := "http://" + caListener.Addr().String()
	server := &http.Server{Handler: publicCAHandler(certificate), ReadHeaderTimeout: 3 * time.Second,
		ReadTimeout: 5 * time.Second, WriteTimeout: 5 * time.Second, IdleTimeout: 10 * time.Second}
	go func() { _ = server.Serve(caListener) }()
	defer server.Close()

	agentListener, err := net.Listen("tcp4", "127.0.0.1:0")
	if err != nil {
		return errors.New("cannot allocate ngrok agent port")
	}
	agentAddr := agentListener.Addr().String()
	_ = agentListener.Close()
	config := filepath.Join(private, "agent.yml")
	if err = os.WriteFile(config, fmt.Appendf(nil, "version: 3\nagent:\n  web_addr: %q\n  update_check: false\n", agentAddr), 0600); err != nil {
		return errors.New("cannot write isolated ngrok configuration")
	}
	shared, cancel := context.WithTimeout(ctx, 10*time.Minute)
	defer cancel()
	if !ngrokConfigHealthy(shared, tool, config) {
		return errors.New("ngrok agent configuration did not pass its capability check")
	}
	command := exec.CommandContext(shared, tool, "http", upstream, "--inspect=false", "--config", config)
	command.Env = ngrokAgentEnvironment()
	if err = command.Start(); err != nil {
		return errors.New("cannot start the isolated ngrok agent")
	}
	exited := make(chan struct{})
	go func() { _ = command.Wait(); close(exited) }()
	defer func() { cancel(); <-exited }()

	origin, err := verifyNgrokCertificateEndpoint(shared, exited, agentAddr, upstream, certificate)
	if err != nil {
		return err
	}
	download := origin + publicCAPath
	staged := filepath.Join(private, "url")
	if err = os.WriteFile(staged, []byte(download+"\n"), 0600); err != nil {
		return errors.New("cannot stage the verified certificate URL")
	}
	certificateURLFile := filepath.Join(session, "phone-ca-ngrok-url")
	if err = os.Rename(staged, certificateURLFile); err != nil {
		return errors.New("cannot publish the verified certificate URL")
	}
	defer os.Remove(certificateURLFile)
	slog.Info("仅公开实例 CA（ngrok 最长 10 分钟）", "url", download)
	select {
	case <-shared.Done():
	case <-exited:
	}
	return nil
}

func ngrokConfigHealthy(ctx context.Context, tool, config string) bool {
	probe, cancel := context.WithTimeout(ctx, 8*time.Second)
	defer cancel()
	version := exec.CommandContext(probe, tool, "version")
	version.Env = ngrokAgentEnvironment()
	result, err := version.Output()
	if err != nil || !strings.HasPrefix(string(result), "ngrok version ") {
		return false
	}
	check := exec.CommandContext(probe, tool, "config", "check", "--config", config)
	check.Env = ngrokAgentEnvironment()
	return check.Run() == nil
}

func ngrokAgentEnvironment() []string {
	env := make([]string, 0, 10)
	for _, key := range []string{"PATH", "HOME", "USERPROFILE", "APPDATA", "LOCALAPPDATA", "SystemRoot",
		"TMP", "TEMP", "TMPDIR", "NGROK_AUTHTOKEN"} {
		if value, exists := os.LookupEnv(key); exists {
			env = append(env, key+"="+value)
		}
	}
	return env
}

func verifyNgrokCertificateEndpoint(ctx context.Context, exited <-chan struct{}, agentAddr, upstream string, certificate []byte) (string, error) {
	probe, cancel := context.WithTimeout(ctx, 35*time.Second)
	defer cancel()
	client := &http.Client{Timeout: 3 * time.Second, CheckRedirect: func(*http.Request, []*http.Request) error {
		return http.ErrUseLastResponse
	}}
	tick := time.NewTicker(time.Second)
	defer tick.Stop()
	for {
		body := getNgrokResource(probe, client, "http://"+agentAddr+"/api/endpoints", 16384, false)
		if origin := ngrokPublicCertificateOrigin(body, upstream); origin != "" {
			got := getNgrokResource(probe, client, origin+publicCAPath, int64(len(certificate)), true)
			if bytes.Equal(got, certificate) {
				return origin, nil
			}
		}
		select {
		case <-probe.Done():
			return "", errors.New("public HTTPS certificate verification timed out")
		case <-exited:
			return "", errors.New("ngrok exited before the public certificate was verified")
		case <-tick.C:
		}
	}
}

func ngrokPublicCertificateOrigin(body []byte, upstream string) string {
	var state struct {
		Endpoints []struct {
			URL      string `json:"url"`
			Upstream struct {
				URL string `json:"url"`
			} `json:"upstream"`
		} `json:"endpoints"`
	}
	if json.Unmarshal(body, &state) != nil || len(state.Endpoints) != 1 {
		return ""
	}
	endpoint := state.Endpoints[0]
	if endpoint.Upstream.URL != upstream {
		return ""
	}
	origin, err := url.Parse(endpoint.URL)
	if err != nil || origin.Scheme != "https" || origin.User != nil || origin.RawQuery != "" ||
		origin.Fragment != "" || (origin.Path != "" && origin.Path != "/") ||
		(origin.Port() != "" && origin.Port() != "443") || !strings.Contains(origin.Hostname(), ".") {
		return ""
	}
	if _, err = netip.ParseAddr(origin.Hostname()); err == nil {
		return ""
	}
	return "https://" + origin.Host
}

func getNgrokResource(ctx context.Context, client *http.Client, address string, limit int64, public bool) []byte {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, address, nil)
	if err != nil {
		return nil
	}
	if public {
		req.Header.Set("ngrok-skip-browser-warning", "true")
	}
	res, err := client.Do(req)
	if err != nil {
		return nil
	}
	defer res.Body.Close()
	if res.StatusCode != http.StatusOK {
		return nil
	}
	body, err := io.ReadAll(io.LimitReader(res.Body, limit+1))
	if err != nil || int64(len(body)) > limit {
		return nil
	}
	return body
}
