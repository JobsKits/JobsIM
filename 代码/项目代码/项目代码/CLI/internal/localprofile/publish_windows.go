// Created by Jobs on 2026年12月16日，星期三.
package localprofile

import (
	"os"
	"path/filepath"

	"golang.org/x/sys/windows"
)

func publishExclusive(dir *os.Root, staged, name string) error {
	source, err := windows.UTF16PtrFromString(filepath.Join(dir.Name(), staged))
	if err != nil {
		return err
	}
	target, err := windows.UTF16PtrFromString(filepath.Join(dir.Name(), name))
	if err != nil {
		return err
	}
	return windows.MoveFileEx(source, target, windows.MOVEFILE_WRITE_THROUGH)
}
