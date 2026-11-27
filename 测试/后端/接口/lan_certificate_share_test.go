package jobsim

import (
	"net/http/httptest"
	"testing"
)

func TestNgrokCertificateOnly(t *testing.T) {
	const certificate = "one public certificate"
	handler := publicCAHandler([]byte(certificate))
	for _, request := range []struct {
		method string
		path   string
		body   string
		code   int
	}{
		{"GET", "/ca.crt", certificate, 200},
		{"HEAD", "/ca.crt", "", 200},
		{"GET", "/", "404 page not found\n", 404},
		{"GET", "/api/health", "404 page not found\n", 404},
		{"GET", "/ca.key", "404 page not found\n", 404},
		{"GET", "/connection.json", "404 page not found\n", 404},
		{"GET", "/%63a.crt", "404 page not found\n", 404},
		{"POST", "/ca.crt", "404 page not found\n", 404},
	} {
		response := httptest.NewRecorder()
		handler.ServeHTTP(response, httptest.NewRequest(request.method, request.path, nil))
		if response.Code != request.code || response.Body.String() != request.body {
			t.Fatalf("%s %s returned %d %q", request.method, request.path, response.Code, response.Body)
		}
		if request.code == 200 && response.Header().Get("Cache-Control") != "no-store" {
			t.Fatal("temporary certificate cached")
		}
	}
}

func TestNgrokCertificateEndpointIdentity(t *testing.T) {
	const endpoint = `{"endpoints":[{"url":"https://example.ngrok.app/","upstream":{"url":"http://127.0.0.1:3000"}}]}`
	if got := ngrokPublicCertificateOrigin([]byte(endpoint), "http://127.0.0.1:3000"); got != "https://example.ngrok.app" {
		t.Fatalf("expected matching endpoint, got %q", got)
	}
	if got := ngrokPublicCertificateOrigin([]byte(endpoint), "http://127.0.0.1:3001"); got != "" {
		t.Fatalf("unexpected upstream accepted: %q", got)
	}
	const nonPublic = `{"endpoints":[{"url":"https://127.0.0.1/","upstream":{"url":"http://127.0.0.1:3000"}}]}`
	if got := ngrokPublicCertificateOrigin([]byte(nonPublic), "http://127.0.0.1:3000"); got != "" {
		t.Fatalf("loopback endpoint accepted: %q", got)
	}
}
