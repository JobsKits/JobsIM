// Created by Jobs on 2026年12月16日，星期三.
package localprofile

import (
	"os"

	"golang.org/x/sys/unix"
)

func publishExclusive(dir *os.Root, staged, name string) error {
	parent, err := dir.Open(".")
	if err != nil {
		return err
	}
	defer parent.Close()
	fd := int(parent.Fd())
	return unix.Renameat2(fd, staged, fd, name, unix.RENAME_NOREPLACE)
}
