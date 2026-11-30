#!/bin/zsh
# Created by Jobs on 2026年11月28日，星期六.
main() {
    local script_dir="${${(%):-%x}:A:h}"
    exec "$script_dir/Deployment/【MacOS】部署JobsIM.command/【MacOS】部署JobsIM.command" reset-database "$@"
}
main "$@"
