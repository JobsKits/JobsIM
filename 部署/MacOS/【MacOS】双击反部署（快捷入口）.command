#!/bin/zsh
# shell: zsh
# 快捷入口：只定位并转交唯一实现。
main() {
    local script_dir="${${(%):-%x}:A:h}"
    if (( $# == 0 )); then
        # 双击默认恢复彩色和终端二维码，仅对本次转交生效。
        local -x JOBS_IM_DEPLOY_COLOR="${JOBS_IM_DEPLOY_COLOR:-always}"
        set -- undeploy
    fi
    exec "$script_dir/【MacOS】反部署.command/【MacOS】反部署.command" "$@"
}
main "$@"
