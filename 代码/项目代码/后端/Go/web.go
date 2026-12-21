package jobsim

import (
	"encoding/json"
	"net"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"strconv"
	"strings"
)

func isWebsiteTextAsset(path string) bool {
	switch path {
	case "/website/JobsMobileDB/Dist/THREE-LICENSE.txt", "/website/JobsMobileDB/Dist/Example.cpp.txt",
		"/website/JobsMobileDB/Dist/Support.hpp.txt", "/website/JobsMobileDB/Dist/jmdb.h.txt":
		return true
	}
	return false
}

// 部署目录即使残留其他批次，也只公开本次构建索引指向的测评。
func isPublishedMobileDBReport(root, path string) bool {
	const results = "website/JobsMobileDB/Results/"
	file, ok := strings.CutPrefix(path, "/"+results)
	if !ok || !strings.HasSuffix(file, ".json") {
		return false
	}
	batch, err := strconv.ParseUint(strings.TrimSuffix(file, ".json"), 10, 53)
	if err != nil || batch == 0 || file != strconv.FormatUint(batch, 10)+".json" {
		return false
	}
	dir, err := os.OpenRoot(root)
	if err != nil {
		return false
	}
	defer dir.Close()
	data, err := dir.ReadFile(results + "latest.json")
	var index struct {
		Batch uint64 `json:"batch"`
	}
	return err == nil && json.Unmarshal(data, &index) == nil && index.Batch == batch
}

func isWebsiteAsset(path string) bool {
	switch path {
	case "/website/space.css", "/website/earth.js", "/website/Stars.svg", "/website/Layers.svg",
		"/website/style.css", "/website/website.js", "/website/translations.js",
		"/website/diagram-viewport.js", "/website/page-jump.css", "/website/page-jump.js",
		"/website/Globe.svg",
		"/website/JobsIMKits/kit.svg", "/website/JobsIMKits/postcard.svg", "/website/JobsIMKits/site.css",
		"/website/JobsIMKits/site.js", "/website/JobsIMKits/languages.js", "/website/JobsIMKits/report-help.js",
		"/website/JobsMobileDB/report-help.js",
		"/website/JobsMobileDB/site.css", "/website/JobsMobileDB/Results/latest.json",
		"/website/JobsMobileDB/Dist/main.js", "/website/JobsMobileDB/Dist/layers.js",
		"/website/deployment-flowcharts.json", "/website/architecture-flowcharts.json", "/website/mermaid.min.js":
		return true
	default:
		return isWebsiteTextAsset(path)
	}
}

func (a *App) webHandler() http.Handler {
	entryQR := newWebsiteEntryQRHandler(a.Config.PublicURL)
	connectSources := "'self'"
	if origin, err := url.Parse(a.Config.PublicURL); err == nil && origin.Hostname() != "" && !strings.ContainsAny(origin.Host, "*;") && origin.User == nil && origin.Path == "" && origin.RawQuery == "" && origin.Fragment == "" {
		if origin.Scheme == "https" {
			connectSources += " wss://" + origin.Host + syncLivePath
		} else if origin.Scheme == "http" && a.Config.InsecureLoopback && (origin.Hostname() == "localhost" || net.ParseIP(origin.Hostname()).IsLoopback()) {
			connectSources += " ws://" + origin.Host + syncLivePath
		}
	}
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if strings.HasPrefix(r.URL.Path, websiteEntryQRPrefix) {
			entryQR(w, r)
			return
		}
		if r.Method != "GET" && r.Method != "HEAD" {
			http.NotFound(w, r)
			return
		}
		if r.TLS == nil && (r.URL.Path == "/website" || strings.HasPrefix(r.URL.Path, "/website/")) {
			http.NotFound(w, r)
			return
		}
		for _, segment := range strings.Split(r.URL.Path, "/") {
			if strings.HasPrefix(segment, ".") {
				http.NotFound(w, r)
				return
			}
		}
		root, e := filepath.EvalSymlinks(a.Config.WebDir)
		if e != nil {
			http.NotFound(w, r)
			return
		}
		root, e = filepath.Abs(root)
		if e != nil {
			http.NotFound(w, r)
			return
		}
		asset := strings.TrimPrefix(r.URL.Path, "/")
		switch r.URL.Path {
		case "/admin", "/admin/":
			asset = "index.html"
		case "/website", "/website/JobsIMKits", "/website/JobsMobileDB":
			http.Redirect(w, r, r.URL.Path+"/", http.StatusPermanentRedirect)
			return
		case "/website/", "/website/JobsIMKits/", "/website/JobsMobileDB/":
			asset += "index.html"
		default:
			if strings.HasPrefix(r.URL.Path, "/website/") && !isWebsiteAsset(r.URL.Path) && !isPublishedMobileDBReport(root, r.URL.Path) {
				http.NotFound(w, r)
				return
			}
		}
		name := filepath.Join(root, filepath.FromSlash(asset))
		info, e := os.Stat(name)
		if e != nil {
			if filepath.Ext(r.URL.Path) != "" || strings.HasPrefix(r.URL.Path, "/website/") {
				http.NotFound(w, r)
				return
			}
			name = filepath.Join(root, "index.html")
			info, e = os.Stat(name)
		} else if info.IsDir() {
			if r.URL.Path != "/" {
				http.NotFound(w, r)
				return
			}
			name = filepath.Join(root, "index.html")
			info, e = os.Stat(name)
		}
		if e != nil || !info.Mode().IsRegular() {
			http.NotFound(w, r)
			return
		}
		real, e := filepath.EvalSymlinks(name)
		if e != nil || (strings.HasPrefix(r.URL.Path, "/website/") && real != name) {
			http.NotFound(w, r)
			return
		}
		relative, e := filepath.Rel(root, real)
		if e != nil || relative == ".." || strings.HasPrefix(relative, ".."+string(filepath.Separator)) {
			http.NotFound(w, r)
			return
		}
		allowed := map[string]bool{".html": true, ".js": true, ".css": true, ".json": true, ".png": true, ".jpg": true, ".jpeg": true, ".gif": true, ".webp": true, ".svg": true, ".ico": true, ".woff": true, ".woff2": true, ".ttf": true}
		if isWebsiteTextAsset(r.URL.Path) {
			w.Header().Set("Content-Type", "text/plain; charset=utf-8")
		} else if !allowed[strings.ToLower(filepath.Ext(real))] {
			http.NotFound(w, r)
			return
		}
		w.Header().Set("Content-Security-Policy", "default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; media-src 'self' blob:; connect-src "+connectSources+"; object-src 'none'; frame-ancestors 'none'; base-uri 'self'")
		if filepath.Ext(real) == ".html" {
			w.Header().Set("Cache-Control", "no-store")
		}
		http.ServeFile(w, r, real)
	})
}
