//go:build windows

package jobsim

import (
	"os"
	"path/filepath"
	"testing"

	"golang.org/x/sys/windows"
)

func TestHostChatDebugFileWindowsACL(t *testing.T) {
	path := filepath.Join(t.TempDir(), "host-chat-debug-owner")
	if err := os.WriteFile(path, []byte("fixture"), 0600); err != nil {
		t.Fatal(err)
	}
	user, err := windows.GetCurrentProcessToken().GetTokenUser()
	if err != nil {
		t.Fatal(err)
	}
	sid := user.User.Sid.String()
	setACL := func(extra string) {
		t.Helper()
		descriptor, err := windows.SecurityDescriptorFromString("D:P(A;;FA;;;" + sid + ")" + extra)
		if err != nil {
			t.Fatal(err)
		}
		dacl, _, err := descriptor.DACL()
		if err != nil {
			t.Fatal(err)
		}
		err = windows.SetNamedSecurityInfo(path, windows.SE_FILE_OBJECT,
			windows.OWNER_SECURITY_INFORMATION|windows.DACL_SECURITY_INFORMATION|windows.PROTECTED_DACL_SECURITY_INFORMATION,
			user.User.Sid, nil, dacl, nil)
		if err != nil {
			t.Fatal(err)
		}
	}
	setACL("")
	if content, err := readPrivateHostChatDebugFile(path, 100); err != nil || string(content) != "fixture" {
		t.Fatalf("private NTFS file was rejected: %v", err)
	}
	setACL("(A;;FR;;;WD)")
	if _, err := readPrivateHostChatDebugFile(path, 100); err == nil {
		t.Fatal("accepted a file readable by Everyone")
	}
}
