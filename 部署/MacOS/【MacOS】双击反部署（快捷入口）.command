#!/bin/zsh
# shell: zsh
# 快捷入口：只定位并转交唯一实现。
main() {
    local script_dir="${${(%):-%x}:A:h}"
    if (( $# == 0 )); then set -- undeploy; fi
    exec "$script_dir/【MacOS】反部署.command/【MacOS】反部署.command" "$@"
}
main "$@"
