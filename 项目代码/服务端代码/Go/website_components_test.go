package jobsim

import (
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestWebsiteComponentSites(t *testing.T) {
	const kits = "/website/JobsIMKits/"
	const db = "/website/JobsMobileDB/"
	const origin = "https://jobsim.example"
	root := t.TempDir()
	app := App{Role: "gateway", Config: Config{PublicURL: origin, WebDir: root}}
	handler := app.Handler()
	write := func(path, data string) {
		t.Helper()
		name := filepath.Join(root, filepath.FromSlash(path))
		if err := os.MkdirAll(filepath.Dir(name), 0700); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(name, []byte(data), 0600); err != nil {
			t.Fatal(err)
		}
	}
	request := func(method, target string, code int) *httptest.ResponseRecorder {
		t.Helper()
		w := httptest.NewRecorder()
		handler.ServeHTTP(w, httptest.NewRequest(method, target, nil))
		if w.Code != code {
			t.Fatalf("%s %s: got %d, want %d", method, target, w.Code, code)
		}
		return w
	}
	write("/index.html", "client")
	for _, path := range []string{"/website/", kits, db} {
		request(http.MethodGet, origin+path, http.StatusNotFound)
		write(path+"index.html", path)
		bare := strings.TrimSuffix(path, "/")
		redirect := request(http.MethodGet, origin+bare, http.StatusPermanentRedirect)
		if redirect.Header().Get("Location") != path {
			t.Fatalf("%s redirects to %q", bare, redirect.Header().Get("Location"))
		}
		request(http.MethodGet, "http://jobsim.example"+bare, http.StatusNotFound)
		request(http.MethodGet, "http://jobsim.example"+path, http.StatusNotFound)
		request(http.MethodPost, origin+path, http.StatusNotFound)
		w := request(http.MethodGet, origin+path, http.StatusOK)
		if w.Body.String() != path || w.Header().Get("Cache-Control") != "no-store" ||
			!strings.Contains(w.Header().Get("Content-Security-Policy"), "script-src 'self'") {
			t.Fatalf("incorrect page or policy for %s: %v", path, w.Header())
		}
		head := request(http.MethodHead, origin+path, http.StatusOK)
		if head.Body.Len() != 0 {
			t.Fatal("HEAD returned a body for " + path)
		}
	}

	for _, path := range []string{
		kits + "kit.svg", kits + "postcard.svg", kits + "site.css", kits + "site.js", kits + "languages.js",
		kits + "report-help.js", db + "report-help.js",
		db + "site.css", db + "Dist/main.js", db + "Dist/layers.js", db + "Dist/THREE-LICENSE.txt",
		db + "Dist/Example.cpp.txt", db + "Dist/Support.hpp.txt", db + "Dist/jmdb.h.txt",
	} {
		write(path, path)
		w := request(http.MethodGet, origin+path, http.StatusOK)
		if w.Body.String() != path || (strings.HasSuffix(path, ".txt") && w.Header().Get("Content-Type") != "text/plain; charset=utf-8") {
			t.Fatalf("incorrect resource or type for %s: %v", path, w.Header())
		}
	}
	request(http.MethodHead, "http://jobsim.example"+db+"Dist/main.js", http.StatusNotFound)
	request(http.MethodGet, origin+kits+"missing", http.StatusNotFound)
	for _, path := range []string{
		"/internal-notes.txt", kits + "debug.js", db + "Dist/secret.txt", db + "Dist/main.js.map",
		"/website/report-help.js", kits + "report-help.js.map", db + "Dist/report-help.js",
		db + "Results/0.json", db + "Results/07.json", db + "Results/old.json", db + "Results/8.json",
	} {
		write(path, "private")
		request(http.MethodGet, origin+path, http.StatusNotFound)
	}
	index := db + "Results/latest.json"
	report := db + "Results/7.json"
	write(report, "{}")
	for _, metadata := range []string{`{"batch":0}`, `{"batch":`, `{"batch":8}`} {
		write(index, metadata)
		request(http.MethodGet, origin+report, http.StatusNotFound)
	}
	write(index, `{"batch":7}`)
	request(http.MethodGet, origin+index, http.StatusOK)
	request(http.MethodGet, origin+report, http.StatusOK)
	request(http.MethodGet, origin+db+"Results/07.json", http.StatusNotFound)
	request(http.MethodGet, origin+db+"Results/8.json", http.StatusNotFound)

	t.Run("linked sample", func(t *testing.T) {
		path := db + "Dist/Example.cpp.txt"
		name := filepath.Join(root, filepath.FromSlash(path))
		if err := os.Remove(name); err != nil {
			t.Fatal(err)
		}
		if err := os.Symlink(filepath.Join(root, "internal-notes.txt"), name); err != nil {
			t.Skipf("symlink unavailable: %v", err)
		}
		request(http.MethodGet, origin+path, http.StatusNotFound)
	})
}
