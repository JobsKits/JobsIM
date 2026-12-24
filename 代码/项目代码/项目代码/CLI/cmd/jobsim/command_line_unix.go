// command_line_unix.go
// JobsIM
// Created by Jobs on 2026年12月24日，星期四.

//go:build !windows

package main

func enableTerminalOutput() func() {
	return func() {}
}
