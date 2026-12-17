//go:build !darwin && !linux && !windows

// Created by Jobs on 2026年12月16日，星期三.
package localprofile

import (
	"errors"
	"os"
)

func SafeEntry(os.FileInfo) bool { return false }

func publishExclusive(*os.Root, string, string) error { return errProfile }

func LockAuthDirectory(string) (func(), error) {
	return nil, errors.New("authentication locks are unavailable on this platform")
}
