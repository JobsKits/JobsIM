// rtc_ice.go
// JobsIM
// Created by Jobs on 2026年12月3日，星期四.

package jobsim

import (
	"bytes"
	"crypto/hmac"
	"crypto/sha1"
	"encoding/base64"
	"fmt"
	"io"
	"net/http"
	"net/netip"
	"net/url"
	"os"
	"strconv"
	"strings"
	"time"
)

type rtcICEConfig struct {
	stun, turn []string
	secret     []byte
}

type rtcICEServer struct {
	URLs       []string `json:"urls"`
	Username   string   `json:"username,omitempty"`
	Credential string   `json:"credential,omitempty"`
}

// ConfigureRTC loads the local operator's ICE endpoints and optional coturn REST secret.
func ConfigureRTC(config *Config, endpoints, secretFile string) error {
	var ice rtcICEConfig
	if endpoints != "" {
		for i, endpoint := range strings.Split(endpoints, ",") {
			endpoint = strings.TrimSpace(endpoint)
			turn, valid := rtcICEEndpoint(endpoint)
			if i >= 8 || !valid {
				return fmt.Errorf("invalid ICE endpoint in JOBS_IM_RTC_ICE_URLS at position %d", i+1)
			}
			if turn {
				ice.turn = append(ice.turn, endpoint)
			} else {
				ice.stun = append(ice.stun, endpoint)
			}
		}
	}
	if len(ice.turn) != 0 {
		info, err := os.Lstat(secretFile)
		if err != nil || !info.Mode().IsRegular() || info.Size() < 32 || info.Size() > 258 {
			return fmt.Errorf("TURN endpoints require a private, regular JOBS_IM_RTC_TURN_SECRET_FILE")
		}
		f, err := os.Open(secretFile)
		if err != nil {
			return fmt.Errorf("TURN endpoints require a readable JOBS_IM_RTC_TURN_SECRET_FILE")
		}
		defer f.Close()
		opened, err := f.Stat()
		if err != nil || !os.SameFile(info, opened) || !opened.Mode().IsRegular() || !syncPrivateTokenFile(opened, f) {
			return fmt.Errorf("JOBS_IM_RTC_TURN_SECRET_FILE must be a private regular file")
		}
		secret, err := io.ReadAll(io.LimitReader(f, 259))
		secret = bytes.TrimSuffix(bytes.TrimSuffix(secret, []byte("\n")), []byte("\r"))
		if err != nil || len(secret) < 32 || len(secret) > 256 || bytes.ContainsAny(secret, "\r\n\x00") {
			return fmt.Errorf("JOBS_IM_RTC_TURN_SECRET_FILE must contain one 32 to 256 byte secret")
		}
		ice.secret = secret
	}
	config.rtcICE = ice
	return nil
}

func rtcICEEndpoint(endpoint string) (turn, valid bool) {
	u, err := url.Parse(endpoint)
	if err != nil || u.Opaque == "" || u.Host != "" || u.Fragment != "" || u.ForceQuery ||
		strings.ContainsAny(endpoint, "@/%#\\") {
		return false, false
	}
	switch u.Scheme {
	case "turn", "turns":
		turn = true
	case "stun", "stuns":
	default:
		return false, false
	}
	if u.RawQuery != "" && (!turn || u.RawQuery != "transport=tcp" && (u.Scheme != "turn" || u.RawQuery != "transport=udp")) {
		return false, false
	}
	address, err := url.Parse("//" + u.Opaque)
	if err != nil || address.Host == "" || address.User != nil || address.Path != "" || strings.HasSuffix(address.Host, ":") {
		return false, false
	}
	if port := address.Port(); port != "" {
		if n, err := strconv.ParseUint(port, 10, 16); err != nil || n == 0 {
			return false, false
		}
	}
	host := address.Hostname()
	if ip, err := netip.ParseAddr(host); err == nil {
		return turn, ip.Is6() == strings.HasPrefix(address.Host, "[")
	}
	if len(host) == 0 || len(host) > 253 || strings.HasPrefix(address.Host, "[") {
		return false, false
	}
	for label := range strings.SplitSeq(strings.TrimSuffix(host, "."), ".") {
		if len(label) == 0 || len(label) > 63 || label[0] == '-' || label[len(label)-1] == '-' {
			return false, false
		}
		for _, c := range label {
			if !(c >= 'a' && c <= 'z' || c >= 'A' && c <= 'Z' || c >= '0' && c <= '9' || c == '-') {
				return false, false
			}
		}
	}
	return turn, true
}

func (ice rtcICEConfig) servers(userID string, now time.Time) []rtcICEServer {
	servers := make([]rtcICEServer, 0, 2)
	if len(ice.stun) != 0 {
		servers = append(servers, rtcICEServer{URLs: ice.stun})
	}
	if len(ice.turn) != 0 {
		user := strconv.FormatInt(now.Add(rtcMaximumDuration+5*time.Minute).Unix(), 10) + ":" + userID
		// coturn's REST authentication requires HMAC-SHA1, independent of WebRTC's media encryption.
		mac := hmac.New(sha1.New, ice.secret)
		mac.Write([]byte(user))
		servers = append(servers, rtcICEServer{URLs: ice.turn, Username: user, Credential: base64.StdEncoding.EncodeToString(mac.Sum(nil))})
	}
	return servers
}

func (a *App) rtcICE(w http.ResponseWriter, r *http.Request) error {
	w.Header().Set("Cache-Control", "no-store")
	u, err := a.current(r)
	if err != nil {
		return err
	}
	conversation := r.URL.Query().Get("conversationId")
	if !validObjectID(conversation) || conversation != strings.ToLower(conversation) {
		return fail(400, "VIDEO_CALL_INVALID", "Invalid private conversation identity")
	}
	if _, _, err := a.rtcMember(r, u.ID, conversation); err != nil {
		return err
	}
	respond(w, 200, map[string][]rtcICEServer{"iceServers": a.Config.rtcICE.servers(u.ID, time.Now())})
	return nil
}
