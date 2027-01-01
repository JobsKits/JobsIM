#!/bin/zsh
# shell: zsh
# JobsRelayKits · MacOS · 反部署
# 内置状态和生命周期管理。仅操作当前用户私有实例，不接管其它程序。
PLATFORM=darwin
DEFAULT_ACTION=stop
MODE=debug
SITE=0
PREPARE=0
RECONFIGURE=0
CHECK_ONLY=0
OFFLINE=0
INTERACTIVE=0
LOCKED=0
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
        note 'JobsRelayKits · 反部署 · 当前用户范围，不会修改系统路由或防火墙。'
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
            --status|--stop|--remove|--rollback|--backup|--drain|--resume)
                [[ -z "$op_arg" ]] || fail '操作冲突'
                op_arg=$arg; ACTION=${arg#--} ;;
            --help) printf '%s\n' '反部署 · --instance=名称 · --debug | --production · --check | --stop | --remove | --status | --backup | --drain | --resume'; exit 0 ;;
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

lock_instance() {
    local owner pid stamp lock
    lock="$BASE/.$MODE.lock"
    mkdir -p "$BASE" || fail '不能创建用户实例目录'
    [[ -z "$INSTANCE" || ( -O "$ROOT" && -O "$ROOT/nodes" && ! -L "$ROOT/nodes" ) ]] || fail '节点父目录归属异常'
    [[ -O "$BASE" && ! -L "$BASE" && ! -L "$DATA" ]] || fail '目录归属或链接异常'
    if ! mkdir "$lock" 2>/dev/null; then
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
    LOCKED=1
}

unlock_instance() {
    local lock="$BASE/.$MODE.lock"
    if (( LOCKED )); then
        if [[ -f "$lock/owner" && "$(cat "$lock/owner")" == "$$:"* ]]; then
            rm -f -- "$lock/owner" && rmdir "$lock" || printf '锁目录有变化，保留现场\n' >&2
        fi
        LOCKED=0
    fi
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

cleanup() {
    local rc="$1"
    trap - EXIT TERM HUP INT
    unlock_instance
    exit "$rc"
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
        *) fail '请改用部署入口' ;;
    esac
}

main() {
    initialize
    parse_args "$@"
    if [[ -e "$DATA" || -L "$DATA" ]]; then
        [[ -O "$DATA" && ! -L "$DATA" && -f "$DATA/owner" && ! -L "$DATA/owner" &&
           "$(cat "$DATA/owner")" == "$OWNER_KEY" ]] || fail '节点归属或运行模式不符'
    fi
    if (( CHECK_ONLY )); then validate_host; note "只读实例检查 · $DATA"; if [[ -f "$DATA/current" ]]; then verify_release "$(release_at current)" || fail "校验失败"; else note "无已登记实例"; fi; return 0; fi
    validate_host
    trap 'cleanup $?' EXIT
    trap 'exit 130' INT TERM HUP
    if [[ ! -e "$DATA" && "$ACTION" != deploy ]]; then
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
    dispatch
}

main "$@"
