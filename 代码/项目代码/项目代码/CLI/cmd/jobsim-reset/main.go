// Created by Jobs on 2026年12月16日，星期三.
package main

import (
	"flag"
	"fmt"
	"os"

	"jobsim/cli/internal/localreset"
)

func main() {
	phase := flag.String("phase", "", "check 或 apply")
	state := flag.String("state", "", "已核验的调试实例目录")
	deployment := flag.String("deployment", "", "部署标识")
	flag.Parse()
	if flag.NArg() != 0 {
		os.Exit(2)
	}
	count, err := localreset.Run(*phase, *state, *deployment)
	if err != nil {
		fmt.Fprintln(os.Stderr, "本机 CLI 归零失败，", err)
		os.Exit(1)
	}
	action := "待清理"
	if *phase == "apply" {
		action = "已清理"
	}
	fmt.Printf("本实例 CLI SQLite 及附属文件%s %d 个。\n", action, count)
}
