// command_line_windows.go
// JobsIM
// Created by Jobs on 2026年12月24日，星期四.

package main

import (
	"os"

	"golang.org/x/sys/windows"
)

// x/term enables virtual-terminal input. Older console hosts may still need
// virtual-terminal output for cursor movement and ANSI colors.
func enableTerminalOutput() func() {
	saved := make(map[windows.Handle]uint32)
	for _, stream := range []*os.File{os.Stdout, os.Stderr} {
		handle := windows.Handle(stream.Fd())
		var mode uint32
		if windows.GetConsoleMode(handle, &mode) == nil && mode&windows.ENABLE_VIRTUAL_TERMINAL_PROCESSING == 0 {
			if windows.SetConsoleMode(handle, mode|windows.ENABLE_VIRTUAL_TERMINAL_PROCESSING) == nil {
				saved[handle] = mode
			}
		}
	}
	return func() {
		for handle, mode := range saved {
			_ = windows.SetConsoleMode(handle, mode)
		}
	}
}
