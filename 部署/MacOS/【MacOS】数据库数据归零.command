#!/bin/zsh
# Created by Jobs on 2026年11月28日，星期六.
main() {
    local script_dir="${${(%):-%x}:A:h}"
    exec "$script_dir/【MacOS】部署.command/【MacOS】部署.command" reset-database "$@"
}
main "$@"
