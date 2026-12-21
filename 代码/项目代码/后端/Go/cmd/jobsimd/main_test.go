package main

import "testing"

func TestLocalRegistrationRequiresDirectLocalOrigin(t *testing.T) {
	for _, test := range []struct {
		label, address, origin string
		allowed                bool
	}{
		{"loopback", "127.0.0.1:9443", "https://127.0.0.1:9443", true},
		{"lan", "192.168.1.15:9443", "https://192.168.1.15:9443", true},
		{"demo", "10.0.0.15:19543", "https://10.0.0.15:19543", true},
		{"developer-http", "127.0.0.1:8443", "http://localhost:8443", false},
		{"native-https", "[::1]:9443", "https://localhost:9443", true},
		{"configured-public-tunnel", "192.168.1.15:9443", "https://fixture.trycloudflare.com", false},
		{"public-listener", "203.0.113.8:9443", "https://203.0.113.8:9443", false},
		{"all-interfaces", "0.0.0.0:9443", "https://192.168.1.15:9443", false},
		{"other-port", "192.168.1.15:9443", "https://192.168.1.15:8443", false},
		{"other-private-host", "192.168.1.15:9443", "https://192.168.1.16:9443", false},
		{"unexpected-http", "192.168.1.15:9443", "http://192.168.1.15:9443", false},
		{"invalid-origin", "127.0.0.1:9443", "%", false},
	} {
		t.Run(test.label, func(t *testing.T) {
			if actual := localRegistrationAllowed(test.address, test.origin); actual != test.allowed {
				t.Fatalf("got %t, want %t", actual, test.allowed)
			}
		})
	}
}
