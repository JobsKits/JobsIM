package jobsim

import (
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/sha256"
	"crypto/x509"
	"encoding/json"
	"encoding/pem"
	"fmt"
	"math/big"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestLANConnectionDownloads(t *testing.T) {
	root := t.TempDir()
	state := filepath.Join(root, "Application")
	tlsDir := filepath.Join(root, "TLS")
	for _, dir := range []string{state, tlsDir} {
		if err := os.Mkdir(dir, 0700); err != nil {
			t.Fatal(err)
		}
	}
	caKey, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	cert := &x509.Certificate{
		SerialNumber:          big.NewInt(1),
		IsCA:                  true,
		BasicConstraintsValid: true,
		KeyUsage:              x509.KeyUsageCertSign,
	}
	der, err := x509.CreateCertificate(rand.Reader, cert, cert, &caKey.PublicKey, caKey)
	if err != nil {
		t.Fatal(err)
	}
	ca := pem.EncodeToMemory(&pem.Block{Type: "CERTIFICATE", Bytes: der})
	caFile := filepath.Join(tlsDir, "ca.crt")
	connectionFile := filepath.Join(root, "phone-connection.json")
	writeFile := func(path string, content []byte) {
		t.Helper()
		if err := os.WriteFile(path, content, 0600); err != nil {
			t.Fatal(err)
		}
	}
	writeFile(caFile, ca)
	app := &App{Role: "gateway", Config: Config{
		DeploymentID:      "test-instance",
		StateDir:          state,
		LANConnectionFile: connectionFile,
		PublicURL:         "https://192.168.30.50:9443",
	}}
	mux := http.NewServeMux()
	app.lanConnectionDownloads(mux)
	check := func(origin, filename string, code int) *httptest.ResponseRecorder {
		t.Helper()
		res := httptest.NewRecorder()
		request := httptest.NewRequest(http.MethodGet, origin+lanDownloadPrefix+filename, nil)
		request.RemoteAddr = "192.168.30.11:50000"
		mux.ServeHTTP(res, request)
		if res.Code != code {
			t.Fatalf("%s %s returned %d (wanted %d)", origin, filename, res.Code, code)
		}
		return res
	}
	origin := app.Config.PublicURL
	check(origin, "connection.json", http.StatusNotFound)
	check(origin, "ca.crt", http.StatusNotFound)
	digest := fmt.Sprintf("%X", sha256.Sum256(der))
	receipt := map[string]string{
		"deploymentId": "test-instance", "name": "JobsIM", "url": origin,
		"protocolVersion": "1", "caSha256": digest, "otherField": "must not be exposed",
	}
	publish := func() {
		wire, err := json.Marshal(receipt)
		if err != nil {
			t.Fatal(err)
		}
		writeFile(connectionFile, wire)
	}
	publish()
	response := check(origin, "connection.json", http.StatusOK)
	if response.Header().Get("Cache-Control") != "no-store" ||
		response.Header().Get("Content-Disposition") != `attachment; filename="connection.json"` ||
		strings.Contains(response.Body.String(), receipt["otherField"]) {
		t.Fatalf("unsafe connection response: %v %s", response.Header(), response.Body)
	}
	response = check(origin, "ca.crt", http.StatusOK)
	if response.Body.String() != string(ca) ||
		response.Header().Get("Content-Disposition") != `attachment; filename="ca.crt"` {
		t.Fatal("CA download must contain the exact public certificate")
	}
	check("http://192.168.30.50:9443", "ca.crt", http.StatusNotFound)
	check("https://192.168.30.51:9443", "ca.crt", http.StatusNotFound)
	check(origin, "ca.key", http.StatusNotFound)
	receipt["url"] = "https://192.168.30.51:9443"
	publish()
	check(origin, "connection.json", http.StatusNotFound)
	receipt["url"] = origin
	receipt["caSha256"] = strings.Repeat("0", 64)
	publish()
	check(origin, "ca.crt", http.StatusNotFound)
	receipt["caSha256"] = digest
	publish()
	writeFile(caFile, append(append([]byte{}, ca...), []byte("unrelated-data")...))
	check(origin, "ca.crt", http.StatusNotFound)

	for _, host := range []string{"https://127.0.0.1:9443", "https://example.com:9443"} {
		app.Config.PublicURL = host
		mux = http.NewServeMux()
		app.lanConnectionDownloads(mux)
		check(host, "connection.json", http.StatusNotFound)
	}
	app.Config.LANConnectionOrigin = origin
	app.Config.PublicURL = "https://fixture.trycloudflare.com"
	writeFile(caFile, ca)
	mux = http.NewServeMux()
	app.lanConnectionDownloads(mux)
	check(origin, "ca.crt", http.StatusOK)
	check(app.Config.PublicURL, "connection.json", http.StatusNotFound)
	for _, forwardedHeader := range []string{"CF-Connecting-IP", "CF-Ray", "Forwarded", "X-Forwarded-For"} {
		request := httptest.NewRequest(http.MethodGet, origin+lanDownloadPrefix+"ca.crt", nil)
		request.RemoteAddr = "192.168.30.50:50000"
		request.Header.Set(forwardedHeader, "198.51.100.10")
		response := httptest.NewRecorder()
		mux.ServeHTTP(response, request)
		if response.Code != http.StatusNotFound {
			t.Fatalf("forwarded request via %s received LAN files: %d", forwardedHeader, response.Code)
		}
	}
	request := httptest.NewRequest(http.MethodGet, origin+lanDownloadPrefix+"ca.crt", nil)
	request.RemoteAddr = "198.51.100.10:50000"
	response = httptest.NewRecorder()
	mux.ServeHTTP(response, request)
	if response.Code != http.StatusNotFound {
		t.Fatalf("public peer received LAN files: %d", response.Code)
	}
	app.Config.PublicURL = origin
	app.Config.LANConnectionFile = ""
	mux = http.NewServeMux()
	app.lanConnectionDownloads(mux)
	check(origin, "connection.json", http.StatusNotFound)
}
