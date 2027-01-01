package jobsim

import (
	"bytes"
	"crypto/sha256"
	"crypto/x509"
	"encoding/hex"
	"encoding/json"
	"encoding/pem"
	"io"
	"net/http"
	"net/netip"
	"net/url"
	"os"
	"path/filepath"
	"strings"
)

const lanDownloadPrefix = "/api/deployment/"

type lanConnectionReceipt struct {
	DeploymentID    string `json:"deploymentId"`
	Name            string `json:"name"`
	URL             string `json:"url"`
	ProtocolVersion string `json:"protocolVersion"`
	CASHA256        string `json:"caSha256"`
}

func (a *App) lanConnectionOrigin() *url.URL {
	configured := a.Config.LANConnectionOrigin
	if configured == "" {
		configured = a.Config.PublicURL
	}
	origin, err := url.Parse(configured)
	if err != nil || !filepath.IsAbs(a.Config.LANConnectionFile) || !filepath.IsAbs(a.Config.StateDir) {
		return nil
	}
	addr, err := netip.ParseAddr(origin.Hostname())
	if err != nil || !addr.Is4() || !addr.IsPrivate() || origin.Port() == "" ||
		configured != "https://"+origin.Host {
		return nil
	}
	return origin
}

func (a *App) lanConnectionDownloads(mux *http.ServeMux) {
	origin := a.lanConnectionOrigin()
	if origin == nil {
		return
	}

	serve := func(w http.ResponseWriter, r *http.Request) {
		// Restrict handoff to private clients reaching the LAN listener directly.
		peer, err := netip.ParseAddrPort(r.RemoteAddr)
		ip := peer.Addr().Unmap()
		if r.TLS == nil || r.Host != origin.Host || err != nil || !(ip.IsPrivate() || ip.IsLoopback()) ||
			r.Header.Get("CF-Connecting-IP") != "" || r.Header.Get("CF-Ray") != "" ||
			r.Header.Get("Forwarded") != "" || r.Header.Get("X-Forwarded-For") != "" {
			http.NotFound(w, r)
			return
		}
		receipt, ca, ok := a.readLANConnectionHandoff()
		if !ok {
			http.NotFound(w, r)
			return
		}
		w.Header().Set("Cache-Control", "no-store")
		switch r.URL.Path {
		case lanDownloadPrefix + "connection.json":
			w.Header().Set("Content-Disposition", `attachment; filename="connection.json"`)
			w.Header().Set("Content-Type", "application/json")
			_ = json.NewEncoder(w).Encode(receipt)
		case lanDownloadPrefix + "ca.crt":
			w.Header().Set("Content-Disposition", `attachment; filename="ca.crt"`)
			w.Header().Set("Content-Type", "application/octet-stream")
			_, _ = w.Write(ca)
		default:
			http.NotFound(w, r)
		}
	}
	mux.HandleFunc("GET "+lanDownloadPrefix+"connection.json", serve)
	mux.HandleFunc("GET "+lanDownloadPrefix+"ca.crt", serve)
}

func (a *App) readLANConnectionHandoff() (lanConnectionReceipt, []byte, bool) {
	var receipt lanConnectionReceipt
	origin := a.lanConnectionOrigin()
	if origin == nil {
		return receipt, nil, false
	}
	body := readLANDownload(a.Config.LANConnectionFile, 4096)
	if json.Unmarshal(body, &receipt) != nil || receipt.DeploymentID != a.Config.DeploymentID ||
		receipt.DeploymentID == "" || receipt.URL != origin.String() ||
		receipt.Name == "" || (receipt.Name != "JobsIM" && receipt.Name != a.Config.Name) ||
		receipt.ProtocolVersion != "1" {
		return receipt, nil, false
	}
	body = readLANDownload(filepath.Join(filepath.Dir(a.Config.StateDir), "TLS", "ca.crt"), 16384)
	block, rest := pem.Decode(body)
	if block == nil || block.Type != "CERTIFICATE" || len(block.Headers) != 0 || len(bytes.TrimSpace(rest)) != 0 ||
		!bytes.HasPrefix(body, []byte("-----BEGIN CERTIFICATE-----")) {
		return receipt, nil, false
	}
	ca, err := x509.ParseCertificate(block.Bytes)
	if err != nil || !ca.IsCA {
		return receipt, nil, false
	}
	digest := sha256.Sum256(ca.Raw)
	if !strings.EqualFold(strings.ReplaceAll(receipt.CASHA256, ":", ""), hex.EncodeToString(digest[:])) {
		return receipt, nil, false
	}
	return receipt, body, true
}

func readLANDownload(path string, limit int64) []byte {
	info, err := os.Lstat(path)
	if err != nil || !info.Mode().IsRegular() || info.Size() > limit {
		return nil
	}
	f, err := os.Open(path)
	if err != nil {
		return nil
	}
	defer f.Close()
	body, err := io.ReadAll(io.LimitReader(f, limit+1))
	if err != nil || int64(len(body)) > limit {
		return nil
	}
	return body
}
