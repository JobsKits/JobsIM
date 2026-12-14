package jobsim

import (
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

func TestWebsiteEntryQRRoutes(t *testing.T) {
	app := App{Role: "gateway", Config: Config{PublicURL: "https://jobsim.example:443", WebDir: "/absent"}}
	handler := app.Handler()
	for _, entry := range []string{"website.svg", "admin.svg", "client.svg"} {
		r := httptest.NewRequest(http.MethodGet, "https://jobsim.example"+websiteEntryQRPrefix+entry, nil)
		r.Header.Set("X-Forwarded-Host", "attacker.example")
		w := httptest.NewRecorder()
		handler.ServeHTTP(w, r)
		if w.Code != http.StatusOK || w.Header().Get("Content-Type") != "image/svg+xml" ||
			w.Header().Get("Cache-Control") != "no-store" ||
			!strings.Contains(w.Body.String(), `fill="url(#blue)"`) ||
			!strings.Contains(w.Body.String(), `fill="#fff" d="M9.7 22.3 36.5 11 28 33`) {
			t.Fatalf("%s: status=%d, headers=%v", entry, w.Code, w.Header())
		}
		if strings.Contains(w.Body.String(), "attacker.example") {
			t.Fatalf("%s contains an untrusted host", entry)
		}
	}
	r := httptest.NewRequest(http.MethodHead, "https://jobsim.example"+websiteEntryQRPrefix+"website.svg", nil)
	w := httptest.NewRecorder()
	handler.ServeHTTP(w, r)
	if w.Code != http.StatusOK || w.Body.Len() != 0 {
		t.Fatalf("HEAD: status=%d, body=%d bytes", w.Code, w.Body.Len())
	}
}

func TestWebsiteEntryQRRejectsUnverifiedRequests(t *testing.T) {
	for _, tc := range []struct{ origin, request string }{
		{"https://jobsim.example", "http://jobsim.example/website/entry-qr/website.svg"},
		{"https://jobsim.example", "https://attacker.example/website/entry-qr/website.svg"},
		{"https://jobsim.example", "https://jobsim.example/website/entry-qr/website.svg?url=https://attacker.example"},
		{"https://jobsim.example", "https://jobsim.example/website/entry-qr/invalid.svg"},
		{"https://user:secret@jobsim.example", "https://jobsim.example/website/entry-qr/website.svg"},
		{"https://jobsim.example#", "https://jobsim.example/website/entry-qr/website.svg"},
		{"https://jobsim.example?", "https://jobsim.example/website/entry-qr/website.svg"},
		{"https://jobsim.example:9443", "https://jobsim.example/website/entry-qr/website.svg"},
	} {
		r := httptest.NewRequest(http.MethodGet, tc.request, nil)
		w := httptest.NewRecorder()
		newWebsiteEntryQRHandler(tc.origin)(w, r)
		if w.Code != http.StatusNotFound || strings.Contains(w.Body.String(), "<svg") {
			t.Fatalf("unexpected QR for %s: status=%d", tc.request, w.Code)
		}
	}
}
