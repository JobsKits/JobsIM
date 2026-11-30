#!/bin/zsh
# shell: zsh
# Created by Jobs on 2026年11月18日，星期三.
YES=0
PREPARE_ONLY=0
SCRIPT_DIR=""
REPO=""
GO_TOOL=""
PRODUCT=""

# 仅解析有限的本机入口选项，不接受远端命令或实例路径。
# Waiting prompts use red bold only in an interactive terminal.
jobs_prompt_print() {
    if [ -t 0 ] && [ -t 1 ] && [ -z "${NO_COLOR+x}" ] &&
       [ -n "${TERM:-}" ] && [ "${TERM:-}" != dumb ] &&
       [ "${PLAIN_OUTPUT:-0}" != 1 ] && [ "${IS_SOURCETREE_RUNTIME:-0}" != 1 ] &&
       ! env | LC_ALL=C grep -iE '^(SOURCETREE|SOURCE_TREE)' >/dev/null; then
        printf '\033[1;31m%s\033[0m' "$1"
    else
        printf '%s' "$1"
    fi
}

parse_arguments() {
    while (( $# > 0 )); do
        case "$1" in
            --yes) YES=1 ;;
            --prepare-only) PREPARE_ONLY=1 ;;
            --help) print '用法：启动演示控制面.command [--yes] [--prepare-only]；默认保持前台，Ctrl+C只停止专属demo并保留数据。'; return 10 ;;
            *) print -u2 '未知选项；不接受任意命令、端口或实例路径。'; return 2 ;;
        esac
        shift
    done
}
# 第一次明确同意后才准备私有CA和当前产品。
show_intro_and_confirm() {
    print 'JobsIM Mac原生演示控制面'
    print '准备当前Go后端＋Web；不常驻Node，不使用Docker/VM。'
    print '控制HTTPS19544、业务HTTPS19543、双PG19545/19546、NATS19547、角色19560～19568。'
    print '仅本机私有LAN，固定NativeDemo-v1；不会操作默认9443、系统CA或现有其他实例。'
    print 'iPhone开关只能幂等启动固定demo；无远程停止/删库。退出本窗口停止本demo并保留资料/CA。'
    print '工具与模块只复用本机已有缓存；缺依赖时明确失败，不联网下载。'
    if (( YES == 0 )); then
        [[ -t 0 ]] || { print -u2 '需要本机终端确认；自动化须显式--yes。'; return 2; }
        local answer
        jobs_prompt_print '按回车同意准备并开放本机LAN演示控制面，非空或EOF取消：'
        IFS= read -r answer || return 130
        [[ -z "$answer" ]] || return 130
    fi
}
# 从入口自身解析相对源码与现有用户级工具链。
initialize() {
    setopt NO_NOMATCH PIPE_FAIL
    set -eu
    umask 077
    SCRIPT_DIR="${${(%):-%x}:A:h}"
    REPO="${SCRIPT_DIR}/../../../.."; REPO="${REPO:A}"
    [[ -f "$REPO/代码/项目代码/后端/Go/go.mod" ]] || { print -u2 '缺同目录布局下的JobsIM源码。'; return 2; }
    local minimum candidate
    local -a candidates
    minimum="$(awk '$1 == "go" {print $2; exit}' "$REPO/代码/项目代码/后端/Go/go.mod")"
    [[ "$minimum" =~ '^[0-9]+\.[0-9]+(\.[0-9]+)?$' ]] || { print -u2 '后端 go.mod 缺少有效的 Go 最低版本。'; return 2; }
    if [[ -n "${JOBS_IM_GO:-}" ]]; then
        candidate="$JOBS_IM_GO"
        [[ "$candidate" == /* ]] || candidate="$REPO/$candidate"
        candidates=("$candidate")
    else
        candidates=(
            "$(command -v go 2>/dev/null || true)"
            /opt/homebrew/opt/go/bin/go /usr/local/opt/go/bin/go
            "$HOME/Library/Application Support/JobsIM/Toolchains"/go*/go/bin/go(N)
            "$HOME/Library/Application Support/JobsIM/Toolchains"/Go/go*/*/go/bin/go(N)
        )
    fi
    for candidate in "${candidates[@]}"; do
        [[ -x "$candidate" ]] || continue
        if GOROOT= GOTOOLCHAIN=local GOTELEMETRY=off "$candidate" version 2>/dev/null | awk -v minimum="$minimum" '
            /^go version go[0-9]+\.[0-9]+(\.[0-9]+)?[[:space:]]/ {
                split(substr($3, 3), actual, ".")
                split(minimum, required, ".")
                for (i = 1; i <= 3; i++)
                    if (actual[i]+0 != required[i]+0) exit !(actual[i]+0 > required[i]+0)
                exit 0
            }
            { exit 1 }
        '; then
            GO_TOOL="$candidate"
            break
        fi
    done
    [[ -n "$GO_TOOL" ]] || { print -u2 "缺少满足后端 go.mod 的 Go $minimum 或更新版；请检查本机工具链。"; return 2; }
    export JOBS_IM_GO="$GO_TOOL"
    local available="$(/bin/df -k "$REPO" | /usr/bin/awk 'NR==2 {print $4}')"
    [[ "$available" == <-> ]] && (( available >= 5242880 )) || { print -u2 '可用空间不足5GiB；保留4GiB底线，未启动服务。'; return 2; }
}
# 每次在唯一新目录构建可追溯控制器，不覆盖正在使用的旧产品。
prepare_product() {
    local products="${SCRIPT_DIR:h}/Products"
    mkdir -p "$products"
    local build_dir="$(mktemp -d "$products/build.XXXXXXXX")"
    PRODUCT="$build_dir/JobsIMDemoHost"
    (cd "$REPO/代码/项目代码/后端/Go" && GOROOT= GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off GOMAXPROCS=2 "$GO_TOOL" build -p 1 -o "$PRODUCT" ./cmd/jobsimdemo) || return $?
    shasum -a 256 "$PRODUCT" > "$PRODUCT.sha256"
    "$PRODUCT" prepare || return $?
}
# 唯一入口保留前台生命周期，prepare-only不监听控制端口。
main() {
    local result=0
    parse_arguments "$@" || { result=$?; (( result == 10 )) && return 0; return "$result"; }
    show_intro_and_confirm || return $?
    initialize || return $?
    prepare_product || return $?
    (( PREPARE_ONLY == 0 )) || return 0
    exec "$PRODUCT" serve
}

main "$@"
