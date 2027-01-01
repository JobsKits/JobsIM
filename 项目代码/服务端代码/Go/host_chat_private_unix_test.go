//go:build !windows

package jobsim

import (
	"os"
	"path/filepath"
	"testing"
)

func TestHostChatDebugFileUnixPermissions(t *testing.T) {
	path := filepath.Join(t.TempDir(), "host-chat-debug-owner")
	if err := os.WriteFile(path, []byte("fixture"), 0600); err != nil {
		t.Fatal(err)
	}
	for _, mode := range []os.FileMode{0600, 0400, 0644} {
		if err := os.Chmod(path, mode); err != nil {
			t.Fatal(err)
		}
		content, err := readPrivateHostChatDebugFile(path, 100)
		if mode == 0644 && err == nil {
			t.Fatal("accepted a file readable by other users")
		}
		if mode != 0644 && (err != nil || string(content) != "fixture") {
			t.Fatalf("private file %o was rejected: %v", mode, err)
		}
	}
	link := path + ".link"
	if err := os.Symlink(path, link); err != nil {
		t.Fatal(err)
	}
	if _, err := readPrivateHostChatDebugFile(link, 100); err == nil {
		t.Fatal("accepted a link as private host chat material")
	}
}
