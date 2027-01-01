#!/bin/zsh
# shell: zsh
# JobsRelayKits · MacOS · 部署
# 内置状态和生命周期管理。仅操作当前用户私有实例，不接管其它程序。
PLATFORM=darwin
DEFAULT_ACTION=deploy
MODE=debug
SITE=0
PREPARE=0
RECONFIGURE=0
CHECK_ONLY=0
OFFLINE=0
INTERACTIVE=0
LOCKED=0
PORTS_LOCKED=0
COMMITTED=0
BUILD_PID=''
RUN_PID=''
GUARD_PID=''
STAGE=''
OLD=''
SERVICE_TOUCHED=0
OLD_RUNNING=0
DRAINED_BY_US=0
WAS_DRAINING=false
GREEN=''
RED=''
CLEAR=''
URL_STYLE=''

note() { printf '%s%s%s\n' "$GREEN" "$*" "$CLEAR"; }
fail() { printf '失败 · %s\n' "$*" >&2; exit 1; }
prompt() { printf '%s%s%s' "$RED" "$*" "$CLEAR" >&2; }
exists() { command -v "$1" >/dev/null 2>&1; }

initialize() {
    setopt NO_NOMATCH
    set -u
    set -o pipefail
    umask 077
    SCRIPT_DIR=$(cd -P -- "$(dirname -- "${(%):-%x}")" && pwd -P) || exit 1
    PROJECT=$(cd -P -- "$SCRIPT_DIR/../../.." && pwd -P) || exit 1
    if [[ -n ${JOBS_DEPLOY_ROOT:-} && -z ${JR_BUNDLE:-} ]]; then
        [[ "$JOBS_DEPLOY_ROOT" == /* ]] || fail 'JOBS_DEPLOY_ROOT 需要项目根目录的绝对路径'
        PROJECT=$(cd -P -- "$JOBS_DEPLOY_ROOT" && pwd -P) || fail '项目根目录不可用'
    fi
    SOURCE="$PROJECT/项目代码"
    WEB="$PROJECT/.官网"
    BASE=${JR_HOME:-"$HOME/.local/share/JobsRelayKits"}
    case "$BASE" in /*) ;; *) fail 'JR_HOME 必须为绝对路径' ;; esac
    [[ "$BASE" != / && "$BASE" != *$'\n'* && ! -L "$BASE" ]] || fail '用户数据目录无效'
    if [[ -t 1 && -n ${TERM:-} && $TERM != dumb && -z ${NO_COLOR+x} && -z ${SOURCETREE+x} ]]; then
        GREEN=$'\033[32m'
        RED=$'\033[1;31m'
        CLEAR=$'\033[0m'
        URL_STYLE=$'\033[4;32m'
    fi
    export PATH="$HOME/.cargo/bin:$PATH:/opt/homebrew/bin:/usr/local/bin"
}

pick() {
    # 选择结果由命令替换捕获，菜单使用终端输入和提示通道。
    [[ -t 0 && -t 2 ]] || return 1
    local -a clean=(env -u FZF_DEFAULT_COMMAND -u FZF_DEFAULT_OPTS_FILE -u FZF_DEFAULT_OPTS)
    exists fzf && "${clean[@]}" fzf --version >/dev/null || fail '请先安装 fzf 或指定命令行参数'
    local header="$1"
    shift
    printf '%s\n' "$@" | "${clean[@]}" \
        fzf --no-sort --layout=reverse --prompt='› ' --bind='tab:down,shift-tab:up' \
        --color='header:red:bold' --header="$header · ↑↓ 选择，回车确认，Esc / Ctrl+C 退出"
}

confirm() {
    local ans
    [[ -t 0 ]] || fail '需要交互终端和明确确认'
    prompt "$1，输入 YES 确认："
    IFS= read -r ans && [[ "$ans" == YES ]] || fail '未确认，已取消'
}

interactive() {
    local answer choice
    INTERACTIVE=1
    while :; do
        note 'JobsRelayKits · 部署 · 当前用户范围，不会修改系统路由或防火墙。'
        note '部署会检查工具链、编译程序，或验证预构建包。反部署默认只停止。'
        prompt '空回车继续，Ctrl+C 取消：'
        IFS= read -r answer || exit 130
        [[ -z "$answer" ]] || continue
        choice=$(pick '选择目标环境' '本机调试' '服务器线上' '只读体检' '上一步') || exit 130
        case "$choice" in
            '本机调试') MODE=debug ;;
            '服务器线上') MODE=production ;;
            '只读体检') CHECK_ONLY=1; return ;;
            *) continue ;;
        esac
        if [[ $DEFAULT_ACTION == deploy ]]; then
            choice=$(pick '选择部署内容' '中继与组网工具' '同时构建官网' '检查当前实例' '上一步') || exit 130
            case "$choice" in
                '中继与组网工具') SITE=0 ;;
                '同时构建官网') SITE=1 ;;
                '检查当前实例') ACTION=status ;;
                *) continue ;;
            esac
        else
            choice=$(pick '反部署范围' '仅停止并保留' '备份并移除实例' '上一步') || exit 130
            case "$choice" in
                '仅停止并保留') ACTION=stop ;;
                '备份并移除实例') ACTION=remove ;;
                *) continue ;;
            esac
        fi
        return
    done
}

# 原实例保留原路径与服务名。命名节点的管理动作不从当前终端继承其他节点的端口。
select_instance() {
    local requested="$1" selected="$2" LC_ALL=C
    INSTANCE=''
    ROOT="$BASE"
    OWNER_KEY='JobsRelayKits/1'
    MODE_KEY="$MODE"
    LABEL="com.jobs.jobsrelaykits.$MODE"
    if [[ "$selected" == 1 || -n ${JR_INSTANCE+x} ]]; then
        [[ "$selected" != 1 || -z ${JR_INSTANCE+x} || "$requested" == "${JR_INSTANCE:-}" ]] ||
            fail 'JR_INSTANCE 与命令行节点不一致'
        if [[ "$selected" == 1 ]]; then INSTANCE=$requested; else INSTANCE=$JR_INSTANCE; fi
        [[ "$INSTANCE" =~ ^[a-z][a-z0-9-]{0,31}$ && "$INSTANCE" != *- ]] ||
            fail '节点名用 1 至 32 位小写字母、数字和连字符，字母开头，末尾不能是连字符'
        case "$INSTANCE" in
            default|aux|con|nul|prn|com[1-9]|lpt[1-9]) fail '保留节点名' ;;
        esac
        BASE="$ROOT/nodes/$INSTANCE"
        [[ ! -L "$ROOT/nodes" && ! -L "$BASE" ]] || fail '拒绝链接节点目录'
        OWNER_KEY="$OWNER_KEY/$INSTANCE/$MODE"
        MODE_KEY="$MODE/$INSTANCE"
        LABEL="$LABEL.$INSTANCE"
    fi
}

# 只读取本项目原生 init 输出的五个顶层数字字段，不输出或执行配置内容。
node_ports() {
    LC_ALL=C awk '
        /^  "(port|api_port|tls_port|min_port|max_port)": [0-9]+,?$/ {
            split($0, parts, "\"")
            values[parts[2]] = $2 + 0
            count++
        }
        END {
            if (count != 5) exit 1
            print values["port"], values["api_port"], values["tls_port"], values["min_port"], values["max_port"]
        }' "$1/config.json"
}

validate_ports() {
    local p api tls low high extra n
    read -r p api tls low high extra <<< "$1"
    [[ -z "$extra" ]] || return 1
    for n in "$p" "$api" "$tls" "$low" "$high"; do
        [[ "$n" =~ ^[1-9][0-9]{0,4}$ ]] && (( n <= 65535 )) || return 1
    done
    (( low >= 1024 && low <= high && p != api && p != tls && api != tls )) || return 1
    for n in "$p" "$api" "$tls"; do (( n < low || n > high )) || return 1; done
}

configure_ports() {
    local given='' current='' base=${JR_PORT_BASE:-} supplied
    supplied="${JR_PORT+x}${JR_API_PORT+x}${JR_TLS_PORT+x}${JR_MIN_PORT+x}${JR_MAX_PORT+x}"
    if [[ -n ${JR_PORT_BASE+x} ]]; then
        [[ -z "$supplied" && "$base" =~ ^[1-9][0-9]{3,4}$ ]] && (( base >= 1024 && base <= 65426 )) ||
            fail 'JR_PORT_BASE 需要 1024 至 65426 的整数，不能同时设置五项端口'
        given="$base $((base+1)) $((base+2)) $((base+10)) $((base+109))"
    elif [[ "$supplied" == xxxxx || ( -z "$INSTANCE" && -n "$supplied" ) ]]; then
        if [[ -n "$INSTANCE" ]]; then
            local supplied_port
            for supplied_port in "$JR_PORT" "$JR_API_PORT" "$JR_TLS_PORT" "$JR_MIN_PORT" "$JR_MAX_PORT"; do
                [[ "$supplied_port" =~ ^[1-9][0-9]{0,4}$ ]] || fail '命名节点需要五项有效端口'
            done
        fi
        given="${JR_PORT:-3478} ${JR_API_PORT:-7080} ${JR_TLS_PORT:-5349} ${JR_MIN_PORT:-49152} ${JR_MAX_PORT:-51999}"
    elif [[ -n "$supplied" ]]; then
        fail '命名节点需要完整的五项端口，或只设置 JR_PORT_BASE'
    fi
    if [[ -f "$DATA/current" && ( -n "$INSTANCE" || "$MODE" == production ) ]]; then
        local rel
        rel=$(release_at current) && verify_release "$rel" && current=$(node_ports "$rel") || fail '无法确认现有节点端口'
    fi
    if [[ "$MODE" == production && -n "$current" && $RECONFIGURE == 0 ]]; then
        [[ -z "$INSTANCE" || -z "$given" || "$current" == "$given" ]] || fail '调整线上节点端口需要 --reconfigure'
        given=$current
    fi
    [[ -n "$given" ]] || given=$current
    [[ -n "$given" || -z "$INSTANCE" ]] || fail '初始化命名节点请设置 JR_PORT_BASE 或完整五项端口'
    [[ -n "$given" ]] || given='3478 7080 5349 49152 51999'
    validate_ports "$given" || fail '监听端口或转发范围无效、重叠'
    read -r JR_PORT JR_API_PORT JR_TLS_PORT JR_MIN_PORT JR_MAX_PORT <<< "$given"
    export JR_API_PORT JR_PORT JR_TLS_PORT JR_MIN_PORT JR_MAX_PORT
}

# 任一方向的监听与转发区间相交都算冲突。停止后仍保留端口，移除后释放。
disjoint_ports() {
    local p api tls low high q other_api other_tls start end n
    read -r p api tls low high <<< "$1"
    read -r q other_api other_tls start end <<< "$2"
    (( high < start || end < low )) || return 1
    for n in "$p" "$api" "$tls"; do
        (( n != q && n != other_api && n != other_tls && (n < start || n > end) )) || return 1
    done
    for n in "$q" "$other_api" "$other_tls"; do (( n < low || n > high )) || return 1; done
}

check_peer_ports() {
    local proposed="$1" dir mode data owner id rel ports
    [[ ! -L "$ROOT/nodes" ]] || fail '拒绝链接节点目录'
    for dir in "$ROOT" "$ROOT"/nodes/*; do
        [[ "$dir" != "$BASE" || -n "$INSTANCE" ]] || continue
        [[ ! -L "$dir" ]] || fail '节点目录是链接'
        [[ -d "$dir" ]] || continue
        for mode in debug production; do
            data="$dir/$mode"
            [[ "$data" != "$DATA" && ( -e "$data/current" || -L "$data/current" ) ]] || continue
            owner='JobsRelayKits/1'
            [[ "$dir" == "$ROOT" ]] || owner="$owner/${dir##*/}/$mode"
            [[ ! -L "$data" && ! -L "$data/current" && ! -L "$data/owner" && -f "$data/current" &&
               -f "$data/owner" && "$(cat "$data/owner")" == "$owner" ]] || fail "无法核实相邻实例 $data"
            IFS= read -r id < "$data/current" && [[ "$id" =~ ^build\.[a-zA-Z0-9]+$ ]] || fail '相邻版本索引损坏'
            rel="$data/$id"
            [[ ! -L "$rel" && -f "$rel/config.json" && ! -L "$rel/config.json" && -f "$rel/config.json.sha256" &&
               ! -L "$rel/config.json.sha256" && "$(digest "$rel/config.json")" == "$(cat "$rel/config.json.sha256")" ]] &&
                ports=$(node_ports "$rel") && validate_ports "$ports" || fail "相邻节点端口不可验证 $data"
            disjoint_ports "$proposed" "$ports" || fail "监听端口或转发范围与 $data 冲突，原实例未切换"
        done
    done
}

parse_args() {
    ACTION=$DEFAULT_ACTION
    local mode_arg='' op_arg='' arg instance_arg='' instance_set=0
    if (( $# == 0 )); then
        [[ -t 0 ]] || fail '非交互环境请显式选择 --check、--debug 或 --production'
        interactive
    fi
    for arg in "$@"; do
        case "$arg" in
            --instance=*)
                (( ! instance_set )) || fail '不能重复指定节点'
                instance_arg=${arg#*=}; instance_set=1 ;;
            --debug|--production)
                [[ -z "$mode_arg" ]] || fail '模式冲突'
                mode_arg=$arg; MODE=${arg#--} ;;
            --check) CHECK_ONLY=1 ;;
            --site) SITE=1 ;;
            --prepare) PREPARE=1 ;;
            --reconfigure) RECONFIGURE=1 ;;
            --offline) OFFLINE=1 ;;
            --status|--stop|--remove|--restart|--restore|--rollback|--backup|--drain|--resume)
                [[ -z "$op_arg" ]] || fail '操作冲突'
                op_arg=$arg; ACTION=${arg#--} ;;
            --help)
                printf '%s\n' 'JobsRelayKits · 部署' \
                    '--check [--site] 只读体检' \
                    '--debug | --production 选择隔离实例，默认本机。--instance=名称 或 JR_INSTANCE，初次设置 JR_PORT_BASE' \
                    '--site 构建官网，--prepare 补齐依赖，--offline 禁止构建时获取' \
                    '--status | --stop | --drain | --resume | --backup | --restart | --restore | --rollback | --remove' \
                    '--reconfigure 重新初始化线上配置并轮换凭据'
                exit 0 ;;
            *) fail "不支持的参数 $arg" ;;
        esac
    done
    if (( CHECK_ONLY == 0 && INTERACTIVE == 0 )) && [[ $ACTION == deploy && -z "$mode_arg" ]]; then
        fail '部署必须指定 --debug 或 --production'
    fi
    [[ "$DEFAULT_ACTION" != stop || "$ACTION" != rollback ]] || fail '回滚请用部署入口'
    select_instance "$instance_arg" "$instance_set"
    DATA="$BASE/$MODE"
    WORK="$BASE/cache-$(uname -m)"
    if [[ -f "$WORK/active-rust" && ! -L "$WORK/active-rust" ]]; then
        local pinned
        IFS= read -r pinned < "$WORK/active-rust" || fail '用户级 Rust 记录损坏'
        if [[ "$pinned" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && -x "$WORK/rust-$pinned/cargo/bin/cargo" ]]; then
            export RUSTUP_HOME="$WORK/rust-$pinned/rustup" CARGO_HOME="$WORK/rust-$pinned/cargo"
            export PATH="$CARGO_HOME/bin:$PATH" RUSTUP_TOOLCHAIN="$pinned"
        fi
    fi
    LOG_FILE="$DATA/relay.log"
}

digest() {
    if exists sha256sum; then sha256sum <"$1" | awk '{print $1}'
    else shasum -a 256 <"$1" | awk '{print $1}'; fi
}

fetch() {
    curl -q -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 6 --max-time 75 --retry 2 "$@"
}

usable_rust() {
    exists rustc && exists cargo && cargo --version >/dev/null &&
        rustc --version | awk -F'[ .]' 'NR==1 {ok=($2>1||($2==1&&$3>=89))} END {exit !ok}'
}

version_report() {
    local latest='' raw='' node_latest=''
    if (( OFFLINE == 0 )) && exists curl; then
        raw=$(curl -q -fsS --proto '=https' --max-time 6 https://static.rust-lang.org/dist/channel-rust-stable.toml 2>/dev/null) &&
            latest=$(printf '%s\n' "$raw" | awk '/^\[pkg.rust\]$/{r=1} r&&/^version = /&&!found{gsub(/"/,"",$3);print $3;found=1}')
        if (( SITE )); then
            node_latest=$(curl -q -fsS --proto '=https' --max-time 6 https://nodejs.org/dist/index.tab 2>/dev/null |
                awk 'NR>1&&$10!="-"&&!found{print $1;found=1}')
        fi
    fi
    printf 'Rust 官方稳定版 %s · 本机 %s · 最低 1.89\n' "${latest:-未知}" "$(rustc --version 2>/dev/null || echo 缺失)"
    if (( SITE )); then
        printf 'Node.js 官方 LTS %s · 本机 %s\n' "${node_latest:-未知}" "$(node --version 2>/dev/null || echo 缺失)"
    fi
    LATEST=$latest
}

prepare_tools() {
    local target arch installer sha install_dir
    if (( PREPARE == 0 && INTERACTIVE && ! OFFLINE )); then
        local choice
        choice=$(pick '准备依赖' '复用可用工具链' '安装缺项或获取稳定版 Rust' '上一步') || exit 130
        case "$choice" in
            '安装缺项或获取稳定版 Rust') PREPARE=1 ;;
            '上一步') exit 130 ;;
        esac
    fi
    (( PREPARE )) || return 0
    (( ! OFFLINE )) || fail '离线模式不能下载'
    exists curl || fail '准备环境需要系统 curl'
    if ! exists c++; then
        fail '请先准备 Xcode Command Line Tools，再重试'
    fi
    [[ "$LATEST" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail '未能核实 Rust 稳定版'
    arch=$(uname -m)
    case "$arch" in arm64|aarch64) arch=aarch64 ;; x86_64) ;; *) fail '此架构请预装 Rust' ;; esac
    target="$arch-apple-darwin"
    install_dir="$WORK/rust-$LATEST"
    mkdir -p "$install_dir" || fail '无法创建用户工具目录'
    export RUSTUP_HOME="$install_dir/rustup" CARGO_HOME="$install_dir/cargo"
    export PATH="$CARGO_HOME/bin:$PATH"
    if [[ ! -x "$CARGO_HOME/bin/rustc" ]]; then
        installer="$install_dir/rustup-init.$$"
        local url="https://static.rust-lang.org/rustup/dist/$target/rustup-init"
        printf '用户级 Rust · %s → %s\n' "$url" "$install_dir"
        fetch "$url" -o "$installer" && sha=$(fetch "$url.sha256" | awk 'NR==1{print $1}') &&
            [[ -n "$sha" && "$sha" == "$(digest "$installer")" ]] || fail 'Rust 安装包校验失败，未执行'
        chmod 700 "$installer" && "$installer" -y --no-modify-path --profile minimal \
            --default-toolchain "$LATEST" || fail 'Rust 安装失败'
        rm -f -- "$installer"
    fi
    export RUSTUP_TOOLCHAIN="$LATEST"
    usable_rust || fail 'Rust 工具链复验失败'
    printf '%s\n' "$LATEST" > "$WORK/.rust.$$" && mv "$WORK/.rust.$$" "$WORK/active-rust" || fail '工具记录写入失败'
}

validate_host() {
    local dist
    if [[ $PLATFORM == darwin ]]; then
        [[ $(uname -s) == Darwin ]] || fail '请使用目标系统对应的入口'
    else
        [[ $(uname -s) == Linux && -r /etc/os-release ]] || fail '需要目标 Linux 主机'
        dist=$(awk -F= '/^ID=/{gsub(/"/,"",$2);print $2}' /etc/os-release)
        [[ "$dist" == "$PLATFORM" ]] || fail "当前系统 $dist 与 $PLATFORM 不符"
    fi
}

preflight() {
    validate_host
    configure_ports
    check_peer_ports "$JR_PORT $JR_API_PORT $JR_TLS_PORT $JR_MIN_PORT $JR_MAX_PORT"
    printf '服务名 %s · 转发范围 %s 至 %s\n' "$LABEL" "$JR_MIN_PORT" "$JR_MAX_PORT"
    printf 'JobsRelayKits · %s · %s · %s\n' "$MODE" "$(uname -smr)" "$DATA"
    printf '节点 UDP/TCP %s · 本机 API %s · TLS %s\n' "$JR_PORT" "$JR_API_PORT" "$JR_TLS_PORT"
    df -h "$PROJECT" | tail -1
    exists shasum || exists sha256sum || fail '缺少 SHA-256 校验工具'
    if [[ $MODE == production ]]; then
        exists launchctl && launchctl print "gui/$(id -u)" >/dev/null || fail '需要活跃的 MacOS 登录会话'
        if [[ ! -f "$DATA/current" || $RECONFIGURE == 1 ]]; then
            [[ -n ${JR_RELAY_IP:-} && -r ${JR_CERT:-} && -r ${JR_KEY:-} &&
               ${JR_CERT:-} == /* && ${JR_KEY:-} == /* ]] || fail '线上需 JR_RELAY_IP 和可读的绝对路径 JR_CERT、JR_KEY'
            openssl x509 -in "$JR_CERT" -checkend 0 -noout || fail '证书已过期或无效'
        fi
    elif [[ ${JR_RELAY_IP:-127.0.0.1} != 127.0.0.1 || -n ${JR_PUBLIC_IP:-} ]]; then
        fail '调试仅允许回环地址'
    fi
    if [[ -z ${JR_BUNDLE:-} ]]; then
        version_report
        if (( ! CHECK_ONLY )); then prepare_tools; fi
        usable_rust || fail '缺少可用 Rust 1.89+ 和 Cargo，请重新选择 --prepare'
        c++ --version | sed -n '1p' || fail '需要 C++17 工具链'
        for unit in relay mesh; do
            [[ -f "$SOURCE/$unit/Cargo.toml" && -f "$SOURCE/$unit/Cargo.lock" ]] || fail "缺少 $unit 清单或锁文件"
        done
        if (( SITE )); then
            node --version && node -e 'process.exit(Number(process.versions.node.split(".")[0]) < 20 ? 1 : 0)' && npm --version && [[ -f "$WEB/package-lock.json" ]] || fail '官网需要 Node.js、npm 与锁文件'
        fi
    else
        local bin expected
        for bin in jobs-relay jobs-mesh; do
            if [[ $bin == jobs-relay ]]; then expected=${JR_RELAY_SHA256:-}
            else expected=${JR_MESH_SHA256:-}; fi
            [[ "$JR_BUNDLE" == /* && -f "$JR_BUNDLE/$bin" && -n "$expected" &&
               "$expected" == "$(digest "$JR_BUNDLE/$bin")" ]] || fail "预构建包 $bin 缺失或摘要不匹配"
        done
        (( ! SITE )) || fail '官网构建请使用源码模式'
    fi
    note '环境体检通过，尚未验证转发'
}

# 不复用 PID 或端口猜测归属。记录启动时间并核对启动参数。
birth() { LC_ALL=C ps -p "$1" -o lstart= 2>/dev/null; }

owned() {
    local proc="$1" born="$2" release="$3" cmd
    [[ "$proc" =~ ^[1-9][0-9]*$ && -n "$born" && "$born" == "$(birth "$proc")" ]] || return 1
    cmd=$(ps -ww -p "$proc" -o command= 2>/dev/null) || return 1
    [[ "$cmd" == "$release/jobs-relay serve --config $release/config.json" ||
       "$cmd" == "$release/jobs-relay serve --config $release/config.json "* ]]
}

release_at() {
    local key
    IFS= read -r key < "$DATA/$1" || return 1
    [[ ! -L "$DATA/$1" && "$key" =~ ^build\.[a-zA-Z0-9]+$ && -d "$DATA/$key" && ! -L "$DATA/$key" ]] || return 1
    printf '%s' "$DATA/$key"
}

verify_release() {
    local rel="$1" item
    [[ -d "$rel" && ! -L "$rel" && ! -L "$rel/site" ]] || return 1
    for item in jobs-relay jobs-mesh config.json ports; do
        [[ -f "$rel/$item" && ! -L "$rel/$item" && ! -L "$rel/$item.sha256" && -s "$rel/$item.sha256" &&
           "$(digest "$rel/$item")" == "$(cat "$rel/$item.sha256")" ]] || return 1
    done
    local prod=false
    [[ "$MODE" != production ]] || prod=true
    grep -Eq "\"production\"[[:space:]]*:[[:space:]]*$prod([[:space:]]|,|})" "$rel/config.json"
}

select_release() {
    local rel="$1"
    verify_release "$rel" || return 1
    read -r JR_PORT JR_API_PORT JR_TLS_PORT < "$rel/ports" || return 1
    if [[ -d "$rel/site" ]]; then export JR_SITE_DIR="$rel/site"; else unset JR_SITE_DIR; fi
}

write_pointer() {
    [[ ! -L "$DATA/$1" && ! -d "$DATA/$1" && ! -e "$DATA/.$1.$$" && ! -L "$DATA/.$1.$$" ]] || return 1
    printf '%s\n' "${2##*/}" > "$DATA/.$1.$$" &&
        mv -f -- "$DATA/.$1.$$" "$DATA/$1"
}

lock_instance() {
    local owner pid stamp lock
    lock=${1:-"$BASE/.$MODE.lock"}
    mkdir -p "$BASE" || fail '不能创建用户实例目录'
    [[ -z "$INSTANCE" || ( -O "$ROOT" && -O "$ROOT/nodes" && ! -L "$ROOT/nodes" ) ]] || fail '节点父目录归属异常'
    [[ -O "$BASE" && ! -L "$BASE" && ! -L "$DATA" ]] || fail '目录归属或链接异常'
    # 不同节点并发启动时等待交接窗口，随后基于最新的 current 重新判定。
    local acquired=0 attempt=0
    while (( attempt < 120 )); do
        if mkdir "$lock" 2>/dev/null; then acquired=1; break; fi
        (( $# )) || break
        sleep 0.25
        attempt=$((attempt+1))
    done
    if (( ! acquired )); then
        [[ -f "$lock/owner" && ! -L "$lock" ]] || fail '有操作在初始化，稍后重试'
        owner=$(cat "$lock/owner")
        pid=${owner%%:*}
        stamp=${owner#*:}
        [[ "$pid" =~ ^[1-9][0-9]*$ && -n "$stamp" ]] || fail '操作锁损坏，请核查'
        [[ "$(birth "$pid")" != "$stamp" ]] || fail "另一个操作正在执行 (PID $pid)"
        mkdir "$lock/.claim" 2>/dev/null || fail '另一个操作正在接管'
        if [[ "$owner" != "$(cat "$lock/owner")" ]]; then
            rmdir "$lock/.claim"
            fail '操作锁已更新'
        fi
        mv "$lock" "$lock.stale.$$" && mkdir "$lock" || fail '遗锁交接失败'
    fi
    printf '%s:%s\n' "$$" "$(birth "$$")" > "$lock/owner" || fail '无法标记操作归属'
    if (( $# )); then PORTS_LOCKED=1; else LOCKED=1; fi
}

release_lock() {
    local lock="$1"
    if [[ -f "$lock/owner" && "$(cat "$lock/owner")" == "$$:"* ]]; then
        rm -f -- "$lock/owner" && rmdir "$lock" || printf '锁目录有变化，保留现场\n' >&2
    fi
}

unlock_instance() {
    if (( PORTS_LOCKED )); then release_lock "$ROOT/.ports.lock"; PORTS_LOCKED=0; fi
    if (( LOCKED )); then release_lock "$BASE/.$MODE.lock"; LOCKED=0; fi
}

run_stage() {
    local label="$1" start=$SECONDS frames='|/-\' i=0 rc
    shift
    printf '%s · 详细输出见本机 build.log\n' "$label"
    "$@" >> "$DATA/build.log" 2>&1 &
    BUILD_PID=$!
    if [[ -t 1 ]]; then
        while kill -0 "$BUILD_PID" 2>/dev/null; do
            printf '\r%s · %ss %s' "$label" "$((SECONDS - start))" "${frames:$((i % 4)):1}"
            i=$((i+1))
            sleep 0.3
        done
        printf '\r'
    fi
    wait "$BUILD_PID"; rc=$?
    BUILD_PID=''
    (( rc == 0 )) || fail "$label 未完成，见 $DATA/build.log"
    note "$label 完成 · $((SECONDS - start))s"
}

build_release() {
    local unit item
    local -a flags=()
    (( OFFLINE )) && flags+=(--offline)
    STAGE=$(mktemp -d "$DATA/build.XXXXXXXX") || fail '不能创建独立版本目录'
    if [[ -n ${JR_BUNDLE:-} ]]; then
        for item in jobs-relay jobs-mesh; do
            install -m 700 "$JR_BUNDLE/$item" "$STAGE/$item" || fail '制品复制失败'
        done
        [[ "$(digest "$STAGE/jobs-relay")" == "$JR_RELAY_SHA256" &&
           "$(digest "$STAGE/jobs-mesh")" == "$JR_MESH_SHA256" ]] || fail '制品复制后校验失败'
    else
        for unit in relay mesh; do
            run_stage "编译 jobs-$unit" cargo build --locked --release \
                --manifest-path "$SOURCE/$unit/Cargo.toml" --target-dir "$WORK/$unit" "${flags[@]}"
            install -m 700 "$WORK/$unit/release/jobs-$unit" "$STAGE/jobs-$unit" || fail '编译产物缺失'
        done
        if (( SITE )); then
            local site_build="$WORK/web-$MODE"
            mkdir -p "$site_build" || fail '官网临时目录不可用'
            site_build=$(mktemp -d "$site_build/src.XXXXXXXX") || fail '无法隔离官网源码'
            mkdir "$site_build/.官网" || fail '无法建立官网源码目录'
            (cd "$WEB" && tar --exclude='./node_modules' --exclude='./dist' --exclude='./.git' -cf - .) |
                (cd "$site_build/.官网" && tar -xf -) || fail '官网源码缺失'
            local original="$PWD"
            cd "$site_build/.官网" || fail '无法进入官网临时目录'
            run_stage '准备官网依赖' npm ci --no-audit --no-fund "${flags[@]}"
            run_stage '构建官网' env JOBS_RELAY_ROOT="$PROJECT" npm run build
            cd "$original" || fail '无法返回原目录'
            [[ -s "$site_build/Build/Website/index.html" ]] && cp -R "$site_build/Build/Website" "$STAGE/site" || fail '官网构建产物缺失'
            find "$site_build" -depth -delete || fail '无法清理本轮官网临时目录'
        fi
    fi
    run_stage '设备组网回归' "$STAGE/jobs-mesh" demo
    unset JR_SITE_DIR
    if [[ -d "$STAGE/site" ]]; then export JR_SITE_DIR="$STAGE/site"; fi
    if [[ "$MODE" == production && -n "$OLD" && $RECONFIGURE == 0 ]]; then
        cp "$OLD/config.json" "$STAGE/config.json" && cp "$OLD/ports" "$STAGE/ports" || fail '复用线上配置失败'
        [[ -d "$OLD/site" && ! -d "$STAGE/site" ]] && fail '上次已启用官网，取消时需要 --reconfigure'
    else
        local -a init_args=(init --config "$STAGE/config.json")
        [[ "$MODE" == production ]] && init_args+=(--production)
        "$STAGE/jobs-relay" "${init_args[@]}" >/dev/null || fail '初始化配置失败'
        printf '%s %s %s\n' "$JR_PORT" "$JR_API_PORT" "$JR_TLS_PORT" > "$STAGE/ports" || fail '端口清单写入失败'
    fi
    for item in config.json jobs-relay jobs-mesh ports; do
        digest "$STAGE/$item" > "$STAGE/$item.sha256" || fail "生成 $item 校验失败"
    done
    verify_release "$STAGE" || fail '版本自检不通过'
}

stop_debug() {
    local rel="$1" proc born n
    [[ -f "$rel/pid" ]] || return 0
    proc=$(cat "$rel/pid")
    born=$(cat "$rel/birth") || return 1
    [[ "$proc" =~ ^[1-9][0-9]*$ ]] || return 1
    if ! kill -0 "$proc" 2>/dev/null; then return 0; fi
    owned "$proc" "$born" "$rel" || return 1
    kill -TERM "$proc" || return 1
    for n in {1..40}; do
        owned "$proc" "$born" "$rel" || return 0
        sleep 0.2
    done
    return 1
}

watch_parent() {
    local main_pid="$1" expected="$2" child="$3" start="$4" rel="$5"
    trap - EXIT INT TERM HUP
    while owned "$child" "$start" "$rel"; do
        if [[ "$(birth "$main_pid")" != "$expected" ]]; then
            owned "$child" "$start" "$rel" && kill -TERM "$child"
            return
        fi
        sleep 1
    done
}

start_release() {
    local rel="$1" born
    select_release "$rel" || return 1
    if [[ $MODE == production ]]; then hosted_start "$rel"; return $?; fi
    "$rel/jobs-relay" serve --config "$rel/config.json" >>"$LOG_FILE" 2>&1 &
    RUN_PID=$!
    born=$(birth "$RUN_PID") || return 1
    printf '%s\n' "$RUN_PID" > "$rel/pid" && printf '%s\n' "$born" > "$rel/birth" || return 1
    watch_parent "$$" "$(birth "$$")" "$RUN_PID" "$born" "$rel" </dev/null >/dev/null 2>&1 &
    GUARD_PID=$!
}

probe() {
    local rel="$1" n
    select_release "$rel" || return 1
    for n in {1..12}; do
        if [[ $MODE == debug ]]; then
            owned "$(cat "$rel/pid")" "$(cat "$rel/birth")" "$rel" || return 1
        fi
        local -a guards=()
        if [[ $MODE == production ]]; then
            hosted_state "$rel" || { sleep 0.4; continue; }
            guards+=(--production)
        fi
        if "$rel/jobs-relay" check --config "$rel/config.json" "${guards[@]}" 2>/dev/null; then
            if [[ -d "$rel/site" ]]; then
                curl -q -fs --noproxy '*' --max-time 4 -o /dev/null "http://127.0.0.1:$JR_API_PORT/site/" || return 1
            fi
            return 0
        fi
        sleep 0.4
    done
    return 1
}

# 排空时查看存量即可，探针需要新分配，会被已排空的节点主动拒绝。
read_node_state() {
    local rel="$1" snapshot fields
    select_release "$rel" || return 1
    if [[ $MODE == debug ]]; then
        owned "$(cat "$rel/pid")" "$(cat "$rel/birth")" "$rel" || return 1
    else
        hosted_state "$rel" || return 1
    fi
    snapshot=$("$rel/jobs-relay" status --config "$rel/config.json") || return 1
    fields=$(printf '%s\n' "$snapshot" | awk -F'[,{}]' '
        {
            for (i=1;i<=NF;i++) {
                entry=$i
                gsub(/[[:space:]]/, "", entry)
                if (entry ~ /^"draining":(true|false)$/) { sub(/^"draining":/, "", entry); drain=entry; d++ }
                if (entry ~ /^"active":[0-9]+$/) { sub(/^"active":/, "", entry); count=entry; a++ }
            }
        }
        END { if (a!=1 || d!=1) exit 1; print drain, count }
    ') || return 1
    draining=${fields%% *}
    active=${fields#* }
}

inspect_release() {
    local rel="$1" draining active
    read_node_state "$rel" || return 1
    printf '{"draining":%s,"active":%s}\n' "$draining" "$active"
    [[ $draining != true ]] || return 0
    probe "$rel" && report "$rel"
}

report() {
    local rel="$1" addr url
    note '节点本机探针已通过'
    if [[ $MODE == production ]]; then
        printf '线上服务已通过节点自检，当前用户会话托管。公网仍待异机验收。\n{"acceptance":"pending-external"}\n'
    fi
    for addr in / /demo /site/; do
        [[ "$addr" != /demo || $MODE == debug ]] || continue
        [[ "$addr" != /site/ || -d "$rel/site" ]] || continue
        url="http://127.0.0.1:$JR_API_PORT$addr"
        if curl -q -fs --noproxy '*' --max-time 4 -o /dev/null "$url"; then
            case "$addr" in
                /) printf '本机运维\n' ;;
                /demo) printf '本机浏览器示例\n' ;;
                /site/) printf '本机官网\n' ;;
            esac
            printf '%s%s%s\n' "$URL_STYLE" "$url" "$CLEAR"
            if [[ "$addr" == /site/ && "$MODE" == debug ]] && (( INTERACTIVE )); then
                open "$url" || printf '请复制上方地址打开官网\n'
            fi
        fi
    done
    printf '运行日志 · %s\n' "$LOG_FILE"
}

# 注册当前登录会话的 launchd 作业。已占用的同名作业必须可核验。
# 返回 0 代表归属已核实，3 代表无注册。权限或查询错误不能当作停机。
hosted_state() {
    local rel="$1" domain="gui/$(id -u)" details rc
    details=$(LC_ALL=C launchctl print "$domain/$LABEL" 2>&1)
    rc=$?
    if (( rc != 0 )); then
        [[ "$details" == *'Could not find service'* ]] && launchctl print "$domain" >/dev/null 2>&1 && return 3
        return 1
    fi
    [[ -n "$rel" ]] || return 1
    printf '%s\n' "$details" | sed 's/^[[:space:]]*//' | grep -Fx "program = $rel/jobs-relay" >/dev/null &&
        printf '%s\n' "$details" | sed 's/^[[:space:]]*//' | grep -Fx "$rel/config.json" >/dev/null
}

hosted_stop() {
    local rel="$1" target="gui/$(id -u)/$LABEL" rc
    hosted_state "$rel"; rc=$?
    (( rc != 3 )) || return 0
    (( rc == 0 )) && launchctl bootout "$target" || return 1
    hosted_state "$rel"; [[ $? == 3 ]]
}

hosted_start() {
    local rel="$1" plist="$1/job.plist" domain="gui/$(id -u)"
    launchctl print "$domain/$LABEL" >/dev/null 2>&1 && return 1
    [[ ! -L "$plist" ]] || return 1
    /usr/bin/plutil -create xml1 "$plist" &&
    /usr/bin/plutil -insert Label -string "$LABEL" "$plist" &&
    /usr/bin/plutil -insert RunAtLoad -bool true "$plist" &&
    /usr/bin/plutil -insert KeepAlive -bool true "$plist" &&
    /usr/bin/plutil -insert StandardOutPath -string "$LOG_FILE" "$plist" &&
    /usr/bin/plutil -insert StandardErrorPath -string "$LOG_FILE" "$plist" &&
    /usr/bin/plutil -insert Program -string "$rel/jobs-relay" "$plist" &&
    /usr/bin/plutil -insert ProgramArguments -array "$plist" &&
    /usr/bin/plutil -insert ProgramArguments.0 -string "$rel/jobs-relay" "$plist" &&
    /usr/bin/plutil -insert ProgramArguments.1 -string serve "$plist" &&
    /usr/bin/plutil -insert ProgramArguments.2 -string --config "$plist" &&
    /usr/bin/plutil -insert ProgramArguments.3 -string "$rel/config.json" "$plist" &&
    /usr/bin/plutil -insert ProgramArguments.4 -string --production "$plist" || return 1
    if [[ -d "$rel/site" ]]; then
        /usr/bin/plutil -insert EnvironmentVariables -dictionary "$plist" &&
        /usr/bin/plutil -insert EnvironmentVariables.JR_SITE_DIR -string "$rel/site" "$plist" || return 1
    fi
    launchctl bootstrap "$domain" "$plist"
}

# 快照仅含程序、配置和静态页面。进程身份、托管描述与日志不能用于恢复。
copy_payload() {
    local rel="$1" target="$2" item
    verify_release "$rel" || return 1
    for item in jobs-relay jobs-mesh config.json ports; do
        cp "$rel/$item" "$rel/$item.sha256" "$target/" || return 1
    done
    if [[ -d "$rel/site" ]]; then
        cp -R "$rel/site" "$target/site" || return 1
    fi
    verify_release "$target"
}

payload_hash() {
    local rel="$1"
    (
        cd "$rel" || exit 1
        printf '%s\n' "$MODE_KEY"
        for name in jobs-relay jobs-mesh config.json ports; do digest "$name" || exit 1; done
        if [[ -d site ]]; then
            [[ -z "$(find site ! -type d ! -type f -print)" ]] || exit 1
            find site -type f -print | LC_ALL=C sort | while IFS= read -r name; do
                printf '%s\n' "$name"
                digest "$name" || exit 1
            done
        fi
    ) | if exists sha256sum; then sha256sum | awk '{print $1}'; else shasum -a 256 | awk '{print $1}'; fi
}

backup_release() {
    local rel="$1" out target original copied marker
    [[ -n "$rel" ]] && verify_release "$rel" || fail '没有可校验版本'
    out="$BASE/backups/$MODE"
    [[ ! -L "$BASE/backups" && ! -L "$out" && ! -L "$out/latest" && ! -d "$out/latest" ]] || fail '备份目录归属异常'
    original=$(payload_hash "$rel") && mkdir -p "$out" &&
        target=$(mktemp -d "$out/saved.XXXXXXXX") || fail '无法创建备份'
    copy_payload "$rel" "$target" && copied=$(payload_hash "$target") &&
        [[ -n "$original" && "$copied" == "$original" && "$copied" == "$(payload_hash "$rel")" ]] ||
        fail '备份校验失败，原始数据保留'
    marker=$(mktemp "$out/.latest.XXXXXXXX") &&
        printf '%s %s\n' "${target##*/}" "$copied" > "$marker" &&
        mv -f -- "$marker" "$out/latest" || fail '未能提交已验备份索引'
    BACKUP_HASH="$original"
    printf '已备份当前版本及配置到 %s。外部证书、设备密钥需另行保管。\n' "$target"
}

stop_release() {
    local rel="$1"
    [[ -n "$rel" ]] || return 0
    if [[ $MODE == production ]]; then
        hosted_stop "$rel"
    else
        stop_debug "$rel"
    fi
}

restore_backup() {
    local out="$BASE/backups/$MODE" key expected src
    [[ ! -L "$BASE/backups" && ! -L "$out" && -f "$out/latest" && ! -L "$out/latest" ]] &&
        IFS=' ' read -r key expected < "$out/latest" || fail '无本机此模式的可验证备份'
    [[ "$key" =~ ^saved\.[a-zA-Z0-9]+$ && "$expected" =~ ^[a-f0-9]{64}$ ]] || fail '备份索引损坏'
    src="$out/$key"
    verify_release "$src" && [[ "$(payload_hash "$src")" == "$expected" ]] || fail '备份内容已变化，未触及运行实例'
    confirm "从 $src 恢复程序及旧凭据，请确认版本和密钥仍可使用"
    STAGE=$(mktemp -d "$DATA/build.XXXXXXXX") &&
        copy_payload "$src" "$STAGE" && [[ "$(payload_hash "$STAGE")" == "$expected" ]] ||
        fail '备份复制或复检失败'
}

# current 是提交点。写入失败时，恢复原 previous，防止丢失上一份可回滚版本。
commit_release() {
    local prior=''
    [[ "$OLD" != "$STAGE" ]] || return 0
    if [[ -n "$OLD" ]]; then
        if [[ -f "$DATA/previous" ]]; then
            prior=$(release_at previous) || return 1
        fi
        write_pointer previous "$OLD" || return 1
    fi
    if ! write_pointer current "$STAGE"; then
        if [[ -n "$prior" ]]; then write_pointer previous "$prior" || fail '回滚索引未能恢复'
        elif [[ -n "$OLD" ]]; then rm -f -- "$DATA/previous"; fi
        return 1
    fi
}

prepare_handoff() {
    local rc old_hash new_hash
    hosted_state "$OLD"; rc=$?
    if (( rc == 3 )); then return 0; fi
    [[ $rc == 0 && -n "$OLD" ]] || fail '同名服务归属不明或无法查询托管状态，未切换'
    if [[ "$ACTION" == deploy && $RECONFIGURE == 0 ]]; then
        old_hash=$(payload_hash "$OLD") && new_hash=$(payload_hash "$STAGE") || fail '无法核对发布内容'
        if [[ "$old_hash" == "$new_hash" ]]; then
            inspect_release "$OLD" || fail '相同版本未通过检查，保留现场。确认后可使用 --restart'
            note '线上版本、配置和静态资源未变化，复用现有服务，不切换版本。'
            exit 0
        fi
    fi
    # 仅回退本次接管前确实健康的实例。原先关停的实例不得因失败被重新启动。
    read_node_state "$OLD" || fail '未确认原服务状态，未切换。服务失联时先核查并显式停止'
    OLD_RUNNING=1
    WAS_DRAINING="$draining"
    if [[ "$draining" == false ]]; then
        "$OLD/jobs-relay" drain --config "$OLD/config.json" --production >/dev/null || fail '原服务排空失败'
        DRAINED_BY_US=1
    fi
    local n
    for n in {1..15}; do
        read_node_state "$OLD" || fail '原服务状态失联'
        [[ "$draining" == true ]] || fail '排空状态被更改，停止切换'
        [[ "$active" != 0 ]] || return 0
        sleep 1
    done
    fail '仍有活动分配，已取消切换，请稍后重试'
}

cleanup() {
    local rc="$1"
    trap - EXIT TERM HUP INT
    if [[ -n "$BUILD_PID" ]]; then kill -TERM "$BUILD_PID" 2>/dev/null || :; fi
    if [[ -n "$RUN_PID" ]]; then
        [[ ! -f "$STAGE/pid" || "$(cat "$STAGE/pid")" != "$RUN_PID" ]] || stop_debug "$STAGE" || printf '无法核对进程身份，未强制停止\n' >&2
        [[ -z "$GUARD_PID" ]] || wait "$GUARD_PID" 2>/dev/null || :
    fi
    if (( DRAINED_BY_US && ! SERVICE_TOUCHED )); then
        hosted_state "$OLD" && "$OLD/jobs-relay" resume --config "$OLD/config.json" --production >/dev/null ||
            printf '未能恢复原节点接收新分配，请核查\n' >&2
    fi
    if (( SERVICE_TOUCHED && ! COMMITTED )) && [[ $MODE == production ]]; then
        if ! hosted_stop "$STAGE"; then
            printf '候选服务归属不明，未强制停止或覆盖，请核查\n' >&2
        elif (( OLD_RUNNING )); then
            if start_release "$OLD" && probe "$OLD"; then
                if [[ "$WAS_DRAINING" == true ]]; then
                    "$OLD/jobs-relay" drain --config "$OLD/config.json" --production >/dev/null ||
                        printf '请核查原有排空状态\n' >&2
                fi
                note '已恢复并复验原线上服务'
            else
                printf '未确认原服务恢复，请核查日志\n' >&2
            fi
        fi
    fi
    unlock_instance
    exit "$rc"
}

debug_wait() {
    local choose
    note '关闭此运行终端，服务将结束'
    if (( INTERACTIVE )); then
        while kill -0 "$RUN_PID" 2>/dev/null; do
            choose=$(pick '运行菜单' '收起菜单' '复核转发' '最近日志' '停止服务') || choose='收起菜单'
            case "$choose" in
                '停止服务') return ;;
                '复核转发') inspect_release "$STAGE" || fail '服务检查失败' ;;
                '最近日志') tail -20 "$LOG_FILE" ;;
                *) prompt '回车重开菜单，Ctrl+C 停止：'; IFS= read -r choose || return ;;
            esac
        done
    fi
    local code=0
    wait "$RUN_PID" || code=$?
    if (( code != 0 && code != 143 )); then exit "$code"; fi
}

dispatch() {
    local rel
    if [[ -L "$DATA/current" || ( -e "$DATA/current" && ! -f "$DATA/current" ) ]]; then
        fail '当前发布索引类型异常'
    fi
    if [[ -f "$DATA/current" ]]; then
        OLD=$(release_at current) && verify_release "$OLD" || fail '当前发布文件有变化，保留现场'
    fi
    case "$ACTION" in
        status)
            [[ -n "$OLD" ]] && inspect_release "$OLD" || fail '未部署、身份不符或探针未通过'
            return ;;
        drain|resume)
            [[ -n "$OLD" ]] || fail '没有已登记实例'
            if [[ $MODE == debug ]]; then
                owned "$(cat "$OLD/pid")" "$(cat "$OLD/birth")" "$OLD" || fail '该实例已停止或身份不符'
            else
                hosted_state "$OLD" || fail '托管服务未运行或归属不符'
            fi
            "$OLD/jobs-relay" "$ACTION" --config "$OLD/config.json" || fail '管理请求失败'
            return ;;
        backup) backup_release "$OLD"; return ;;
        stop|remove)
            if [[ -z "$OLD" ]]; then
                if [[ $MODE == production ]]; then
                    hosted_state ""; [[ $? == 3 ]] || fail '无本机发布索引，无法确认同名服务已停止'
                fi
                note '没有已登记实例'; return
            fi
            if [[ "$ACTION" == remove ]]; then
                confirm "将备份并移出当前实例 $DATA，缓存及外部文件保留"
                backup_release "$OLD"
            fi
            stop_release "$OLD" || fail '未核实进程归属，已保留'
            if [[ "$ACTION" == remove ]]; then
                [[ "$BACKUP_HASH" == "$(payload_hash "$OLD")" ]] || fail '停机后内容与备份不一致，保留原实例'
                local archive
                archive=$(mktemp -d "$BASE/removed.XXXXXXXX") &&
                    mv -- "$DATA" "$archive/$MODE" || fail '移除未完成，保留备份'
                note "已移出实例，历史文件仍保留在 $archive"
            else note '本实例已停止，保留配置和历史版本'; fi
            return ;;
        restart)
            [[ -n "$OLD" ]] || fail '尚无已验证版本'
            STAGE=$OLD
            [[ "$MODE" != production ]] || confirm "原配置重启 $STAGE"
            ;;
        restore) restore_backup ;;
        rollback)
            [[ -n "$OLD" ]] && STAGE=$(release_at previous) && verify_release "$STAGE" || fail '找不到可校验的上一版'
            confirm "回滚至 $STAGE（配置与凭据也会切换）"
            ;;
        deploy)
            mkdir -p "$WORK" || fail '不能创建构建缓存'
            if [[ $MODE == production ]]; then
                printf '目标 %s，线上模式只在当前用户会话托管。\n' "$(hostname)"
                if [[ -n "$OLD" && $RECONFIGURE == 0 ]]; then
                    printf '复用已验线上配置。更换地址、证书或凭据须 --reconfigure。\n'
                fi
                confirm '将启用对外中继。请先核实证书、防火墙、监听及转发范围'
            fi
            build_release ;;
    esac
    [[ ! -L "$DATA/previous" && ! -d "$DATA/previous" ]] || fail '上一版本索引异常'
    # 构建期间允许并发。仅在端口复核、交接和提交期间串行，防止两个新节点同时认领。
    lock_instance "$ROOT/.ports.lock"
    local proposed
    proposed=$(node_ports "$STAGE") && validate_ports "$proposed" || fail '候选节点端口异常'
    check_peer_ports "$proposed"
    [[ "$MODE" != production ]] || prepare_handoff
    stop_release "$OLD" || fail '无法核实原进程，未接管'
    SERVICE_TOUCHED=1
    start_release "$STAGE" && probe "$STAGE" ||
        fail "启动或业务探针失败，未提交。请检查端口和日志 $LOG_FILE"
    commit_release || fail '提交新版本失败'
    COMMITTED=1
    unlock_instance
    report "$STAGE"
    if [[ "$MODE" == debug ]]; then debug_wait; fi
}

main() {
    initialize
    parse_args "$@"
    if [[ -e "$DATA" || -L "$DATA" ]]; then
        [[ -O "$DATA" && ! -L "$DATA" && -f "$DATA/owner" && ! -L "$DATA/owner" &&
           "$(cat "$DATA/owner")" == "$OWNER_KEY" ]] || fail '节点归属或运行模式不符'
    fi
    if (( CHECK_ONLY )); then preflight; return 0; fi
    validate_host
    trap 'cleanup $?' EXIT
    trap 'exit 130' INT TERM HUP
    if [[ ! -e "$DATA" && "$ACTION" != deploy && "$ACTION" != restore ]]; then
        if [[ "$ACTION" == stop || "$ACTION" == remove ]]; then
            if [[ $MODE == production ]]; then
                hosted_state ""; [[ $? == 3 ]] || fail '未找到本机实例，无法确认同名服务已停止'
            fi
            note '没有已登记实例'; return 0
        fi
        fail '没有此实例'
    fi
    lock_instance
    if [[ ! -e "$DATA" ]]; then
        mkdir "$DATA" && printf '%s\n' "$OWNER_KEY" > "$DATA/owner" || fail '无法创建实例'
    fi
    [[ -O "$DATA" && -f "$DATA/owner" && ! -L "$DATA/owner" &&
        "$(cat "$DATA/owner")" == "$OWNER_KEY" ]] || fail '拒绝接管未知实例'
    if [[ "$ACTION" == deploy ]]; then preflight; fi
    dispatch
}

main "$@"
