package jobsim

import (
	"fmt"
	"io"
	"net/http"
	"net/netip"
	"net/url"
	"strings"

	"github.com/skip2/go-qrcode"
)

const websiteEntryQRPrefix = "/website/entry-qr/"

func newWebsiteEntryQRHandler(configuredURL string) http.HandlerFunc {
	origin := strings.TrimSuffix(configuredURL, "/")
	canonical := deploymentAdminOrigin(origin)
	images := make(map[string]string, 3)
	if canonical != "" {
		address, _ := url.Parse(origin)
		ip, _ := netip.ParseAddr(address.Hostname())
		if origin == "https://"+address.Host && !ip.IsUnspecified() && !strings.ContainsAny(address.Host, "*;\\") {
			for filename, route := range map[string]string{"website.svg": "/website/", "admin.svg": "/admin/", "client.svg": "/"} {
				image := websiteEntryQRImage(origin + route)
				if image == "" {
					clear(images)
					break
				}
				images[filename] = image
			}
		}
	}
	return func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Cache-Control", "no-store")
		image := images[strings.TrimPrefix(r.URL.Path, websiteEntryQRPrefix)]
		if image == "" || r.TLS == nil || deploymentAdminOrigin("https://"+r.Host) != canonical ||
			(r.Method != http.MethodGet && r.Method != http.MethodHead) || r.URL.ForceQuery || r.URL.RawQuery != "" {
			http.NotFound(w, r)
			return
		}
		w.Header().Set("Content-Type", "image/svg+xml")
		if r.Method == http.MethodGet {
			_, _ = io.WriteString(w, image)
		}
	}
}

func websiteEntryQRImage(address string) string {
	qr, err := qrcode.New(address, qrcode.Highest)
	if err != nil {
		return ""
	}
	bitmap := qr.Bitmap()
	size := len(bitmap)
	var svg strings.Builder
	fmt.Fprintf(&svg, `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" width="%d" height="%d"><rect width="100%%" height="100%%" fill="white"/><path fill="black" shape-rendering="crispEdges" d="`, size, size, size*8, size*8)
	for y, row := range bitmap {
		for x, dark := range row {
			if dark {
				fmt.Fprintf(&svg, "M%d %dh1v1h-1z", x, y)
			}
		}
	}
	svg.WriteString(`"/>`)
	// Match Web/Public/Logo.svg. Reserve only the very center of the high-correction QR.
	markSize := (size - 8) / 6
	center := (size - markSize) / 2
	fmt.Fprintf(&svg, `<rect x="%d" y="%d" width="%d" height="%d" fill="white"/>`, center-1, center-1, markSize+2, markSize+2)
	fmt.Fprintf(&svg, `<svg x="%d" y="%d" width="%d" height="%d" viewBox="0 0 48 48" fill="none">
  <defs>
    <linearGradient id="blue" x1="0" y1="0" x2=".8" y2=".95">
      <stop stop-color="#73e9ff"/><stop offset=".55" stop-color="#2995ff"/><stop offset="1" stop-color="#2462ef"/>
    </linearGradient>
  </defs>
  <path fill="url(#blue)" d="M23.5 2C11 2 1.3 10.8 1.3 22.5c0 5.5 2.2 10 6 13.6l-2.1 9.2 11.5-3.6c2.2.7 4.5 1.1 7 1.1 13 0 22.9-8.7 22.9-20.3S36.6 2 23.5 2Z"/>
  <path fill="#fff" d="M9.7 22.3 36.5 11 28 33l-7.2-6.6 11.4-11.8L17.5 25Z"/>
  <path fill="#cff5ff" d="m17.5 25 1.1 7 3.6-4.5-1.4-1.1 11.4-11.8Z"/>
</svg></svg>`, center, center, markSize, markSize)
	return svg.String()
}
