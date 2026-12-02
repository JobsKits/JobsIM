#!/bin/zsh
# shell: zsh
# Created by Jobs on 2026年11月14日，星期六.
DEFAULT_ACTION="run"
# 初始化当前解释器、项目路径和实例参数。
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

initialize() {
    setopt NO_NOMATCH PIPE_FAIL
    set -eu
    umask 077
    SCRIPT_DIR="${${(%):-%x}:A:h}"
    REPO="${SCRIPT_DIR}/../../../.."; REPO="${REPO:A}"
    resolve_web_source
    REPO_ID="$(printf '%s' "$REPO" | shasum -a 256 | cut -c1-16)"
    read_instance_reference
    STATE="${JOBS_IM_DEPLOY_STATE:-$HOME/Library/Application Support/JobsIM/Instances/$REPO_ID}"
    DEFAULT_INSTANCE_STATE="$STATE"
    if [[ -n "${JOBS_IM_DEPLOY_STATE:-}" ]]; then DEFAULT_INSTANCE_STATE=""; fi
    NATS_TOKEN_OVERRIDE="${JOBS_IM_NATS_TOKEN_FILE:-}"
    NATS_URL_OVERRIDE="${JOBS_IM_NATS_URL:-}"
    default_instance_ports
    NATS_MAX_FILE="${JOBS_IM_NATS_MAX_FILE_BYTES:-536870912}"; NATS_MAX_MEMORY="${JOBS_IM_NATS_MAX_MEMORY_BYTES:-33554432}"
    PUBLIC_HOST="${JOBS_IM_PUBLIC_HOST:-127.0.0.1}"
    ACTION="$DEFAULT_ACTION"; YES=0; NO_BACKUP=0; RUN_ACTIVE=0; LOCK_HELD=0; CLEANING=0
    EXPLICIT_STATE=0; HOST_READY_ID=""; HOST_PORT_BASE=0
    RUN_DIR=""; LOG_FILE="/dev/null"; FZF_EXECUTABLE=""; TUNNEL_PID=""; BROWSER_MENU_PID=""; QR_PAGE=""; QR_BINARY=""; DATA_CHOICE=""; DEPLOY_MODE=""; PUBLIC_URL=""; LOCAL_ACCESS=private; CLOUDFLARED_EXECUTABLE=""
    LAN_CERT=""; NGROK_CA_SHARE=""
    NGROK_SHARE_TOKEN="${NGROK_AUTHTOKEN:-}"
    unset NGROK_AUTHTOKEN
    discover_roles
}
# 只识别两种完整工程布局，旧路径只在当前 Web 目录不存在时使用。
resolve_web_source() {
    WEB_SOURCE="$REPO/代码/项目代码/项目代码/Web"
    if [[ ! -e "$WEB_SOURCE" && ! -L "$WEB_SOURCE" ]]; then
        WEB_SOURCE="$REPO/代码/项目代码/前端/Web"
    fi
}
require_web_source() {
    local source_file
    for source_file in "$WEB_SOURCE/package.json" "$WEB_SOURCE/package-lock.json" "$WEB_SOURCE/vite.config.ts" \
        "$REPO/代码/项目官网/index.html" "$REPO/代码/项目官网/style.css" "$REPO/代码/项目官网/signal-valley.webp" \
        "$REPO/代码/项目代码/后端/Go/go.mod" "$REPO/代码/项目代码/后端/Go/cmd/jobsimd/main.go"; do
        if [[ ! -f "$source_file" || "${source_file:A}" != "$source_file" ]]; then
            print -u2 "部署源码缺失或含软链接：$source_file"
            return 2
        fi
    done
}
# 从当前Go入口读取端口顺序；治理沿用既有identity数据库，journal保持独立集群。
discover_roles() {
    local raw role
    raw="$(sed -n 's/^[[:space:]]*roles := \[\]string{\(.*\)}/\1/p' "$REPO/代码/项目代码/后端/Go/cmd/jobsimd/main.go" | tr '", ' '   ')"
    SERVICES=(${=raw}); ROLES=()
    (( ${#SERVICES[@]} > 0 )) || { print -u2 '无法从Go入口取得角色顺序，拒绝猜测端口。'; return 2; }
    for role in "${SERVICES[@]}"; do
        [[ "$role" =~ '^[a-z][a-z_]*$' ]] || return 2
        [[ "$role" == journal || "$role" == governance ]] || ROLES+=("$role")
    done
    [[ " ${SERVICES[*]} " == *' sync '* && " ${SERVICES[*]} " == *' journal '* ]] || { print -u2 '当前源码缺sync/journal角色；不发布不完整编排。'; return 2; }
}
# 仅生成展示；不把URL着色写回机器可读配置。
# 地址只在显示副本着色；同一行的其它文字与日志保留原状。
jobsim_display_text() {
    local color="$1" style="$2" log_path="${3:-/dev/null}"
    JOBSIM_DISPLAY_LOG="$log_path" LC_ALL=en_US.UTF-8 /usr/bin/awk -v color="$color" -v style="$style" '
    # URL 范围只在展示文本上识别；不会改写真实请求或输出数据。
    function urlInit() {
      urlPattern = "[A-Za-z][A-Za-z0-9+.-]*://[^[:space:]<>\"" sprintf("%c", 39) esc "]+"
      urlPunctuationCount = split("，|。|；|：|！|？|、|（|）|【|】|《|》|「|」|『|』|“|”|‘|’", urlPunctuation, "\\|")
    }
    function urlCount(value, token, total, idx) {
      total = 0
      for (idx = 1; idx <= length(value); idx++) if (substr(value, idx, 1) == token) total++
      return total
    }
    function urlTrim(value, idx, at, last) {
      for (idx = 1; idx <= urlPunctuationCount; idx++) {
        at = index(value, urlPunctuation[idx])
        if (at) value = substr(value, 1, at - 1)
      }
      while (length(value)) {
        last = substr(value, length(value), 1)
        if (index(".,;:!?", last) > 0 || (last == ")" && urlCount(value, ")") > urlCount(value, "(")) ||
            (last == "]" && urlCount(value, "]") > urlCount(value, "[")) || (last == "}" && urlCount(value, "}") > urlCount(value, "{"))) {
          value = substr(value, 1, length(value) - 1)
        } else break
      }
      return value
    }
    function urlClean(value, preserve, output, token, start, size) {
      gsub(esc "\\][^" esc sprintf("%c", 7) "]*(" sprintf("%c", 7) "|" esc "\\\\)", "", value)
      output = ""
      while (match(value, esc "\\[[0-?]*[ -/]*[@-~]")) {
        start = RSTART; size = RLENGTH; token = substr(value, start, size)
        output = output substr(value, 1, start - 1)
        if (preserve && token ~ /m$/) output = output token
        value = substr(value, start + size)
      }
      return output value
    }
    # 保存原 SGR 的有效序列；RGB 中的零值不能误认为整体复位。
    function urlTrack(tokens, token, code, idx, total, reset, fields) {
      while (match(tokens, esc "\\[[0-9;:]*m")) {
        token = substr(tokens, RSTART, RLENGTH)
        tokens = substr(tokens, RSTART + RLENGTH)
        code = substr(token, 3, length(token) - 3); reset = (code == "")
        total = split(code, fields, ";")
        for (idx = 1; idx <= total; idx++) {
          if (fields[idx] == "0") reset = 1
          if ((fields[idx] == "38" || fields[idx] == "48" || fields[idx] == "58") && idx < total) {
            if (fields[idx + 1] == "2") idx += 4
            else if (fields[idx + 1] == "5") idx += 2
          }
        }
        if (reset) urlActive = ""
        urlActive = urlActive token
      }
    }
    # 用可见字符位置映射原 SGR，URL 内已有样式也会重新覆为绿下划线。
    function urlRender(value, output, visible, rest, key, at, size, token, idx, offset, url, inURL) {
      value = urlClean(value, color)
      if (!color) return value
      for (key in urlStyles) delete urlStyles[key]
      for (key in urlStarts) delete urlStarts[key]
      for (key in urlEnds) delete urlEnds[key]
      visible = ""; rest = value
      while (match(rest, esc "\\[[0-9;:]*m")) {
        at = RSTART; size = RLENGTH; token = substr(rest, at, size)
        visible = visible substr(rest, 1, at - 1)
        urlStyles[length(visible) + 1] = urlStyles[length(visible) + 1] token
        rest = substr(rest, at + size)
      }
      visible = visible rest; rest = visible; offset = 0
      while (match(rest, urlPattern)) {
        at = RSTART; size = RLENGTH; url = urlTrim(substr(rest, at, size))
        urlStarts[offset + at] = 1; urlEnds[offset + at + length(url) - 1] = 1
        offset += at + length(url) - 1; rest = substr(visible, offset + 1)
      }
      output = ""; inURL = 0
      for (idx = 1; idx <= length(visible) + 1; idx++) {
        if (idx in urlStyles) {
          token = urlStyles[idx]; output = output token; urlTrack(token)
          if (inURL) output = output esc "[32;4m"
        }
        if (idx > length(visible)) break
        if (idx in urlStarts) { output = output esc "[32;4m"; inURL = 1 }
        output = output substr(visible, idx, 1)
        if (idx in urlEnds) { output = output esc "[0m" urlActive; inURL = 0 }
      }
      return output
    }
    BEGIN { esc = sprintf("%c", 27); urlInit(); logPath = ENVIRON["JOBSIM_DISPLAY_LOG"] }
    {
      clean = urlClean($0, 0)
      if (logPath != "" && logPath != "/dev/null") { print clean >> logPath; fflush(logPath) }
      if (color) {
        urlActive = ""
        print urlRender(esc "[" style "m" $0 esc "[0m")
      } else print clean
      fflush()
    }'
}
jobsim_display_color() {
    [[ -t 1 && -z "${NO_COLOR+x}" && -n "${TERM:-}" && "$TERM" != dumb &&
       "${PLAIN_OUTPUT:-0}" != 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]] &&
       ! env | LC_ALL=C grep -qiE '^(SOURCETREE|SOURCE_TREE)'
}
show_endpoint() {
    log_message '0' "$1"
}
# 恢复只读布局不执行脚本；显式进程环境仍由操作者优先选择。
load_restore_layout() {
    local layout="$STATE/restore-layout.conf" key value format=""
    [[ -e "$layout" ]] || return 0
    [[ -f "$layout" && ! -L "$layout" ]] || { print -u2 '恢复布局须为普通文件。'; return 2; }
    local seen="|" count=0
    while IFS='=' read -r key value; do
        [[ -n "$key" && "$seen" != *"|$key|"* ]] || { print -u2 '恢复布局为空键或重复键。'; return 2; }
        seen+="$key|"; (( count+=1 ))
        case "$key" in
            format) [[ "$value" == 1 ]] || return 2; format=1 ;;
            main_port|journal_port|https_port|role_port|nats_port) [[ "$value" =~ '^[1-9][0-9]{0,4}$' ]] || return 2
                case "$key" in
                    main_port) [[ -n "${JOBS_IM_PG_PORT:-}" ]] || MAIN_PORT="$value" ;;
                    journal_port) [[ -n "${JOBS_IM_JOURNAL_PORT:-}" ]] || JOURNAL_PORT="$value" ;;
                    https_port) [[ -n "${JOBS_IM_HTTPS_PORT:-}" ]] || HTTPS_PORT="$value" ;;
                    role_port) [[ -n "${JOBS_IM_INTERNAL_PORT:-}" ]] || ROLE_PORT="$value" ;;
                    nats_port) [[ -n "${JOBS_IM_NATS_PORT:-}" ]] || NATS_PORT="$value" ;;
                esac ;;
            public_host) [[ "$value" =~ '^[A-Za-z0-9][A-Za-z0-9.-]*$' ]] || return 2; [[ -n "${JOBS_IM_PUBLIC_HOST:-}" ]] || PUBLIC_HOST="$value" ;;
            *) print -u2 '恢复布局含未知字段。'; return 2 ;;
        esac
    done < "$layout"
    [[ "$format" == 1 && $count == 7 ]] || { print -u2 '恢复布局字段不完整。'; return 2; }
}
# 校验显式动作、私密目录、端口与保护范围。
default_instance_ports() {
    MAIN_PORT="${JOBS_IM_PG_PORT:-16543}"; JOURNAL_PORT="${JOBS_IM_JOURNAL_PORT:-16544}"
    HTTPS_PORT="${JOBS_IM_HTTPS_PORT:-9443}"; ROLE_PORT="${JOBS_IM_INTERNAL_PORT:-18101}"
    NATS_PORT="${JOBS_IM_NATS_PORT:-4222}"
}
# 保留持久调试实例的端口编号，首次仅为未指定的角色挑空闲区间。
load_host_chat_ports() {
    local receipt="$STATE/host-chat-ports" https main journal broker roles extra port candidate first last attempt
    if [[ -e "$receipt" || -L "$receipt" ]]; then
        [[ -f "$receipt" && ! -L "$receipt" && -O "$receipt" ]] || return 2
        IFS=' ' read -r https main journal broker roles extra < "$receipt" || return $?
        [[ -z "$extra" && "${JOBS_IM_HTTPS_PORT:-$https}/${JOBS_IM_PG_PORT:-$main}/${JOBS_IM_JOURNAL_PORT:-$journal}/${JOBS_IM_NATS_PORT:-$broker}/${JOBS_IM_INTERNAL_PORT:-$roles}" == "$https/$main/$journal/$broker/$roles" ]] || { print -u2 '宿主调试实例端口与已保存的归属不一致。'; return 2; }
        HTTPS_PORT="$https"; MAIN_PORT="$main"; JOURNAL_PORT="$journal"; NATS_PORT="$broker"; ROLE_PORT="$roles"
        return 0
    fi
    [[ "$ACTION" == host-run && "$EXPLICIT_STATE/$YES" == 1/1 ]] || return 0
    [[ -z "${JOBS_IM_HTTPS_PORT:-}" || -z "${JOBS_IM_PG_PORT:-}" || -z "${JOBS_IM_JOURNAL_PORT:-}" || -z "${JOBS_IM_NATS_PORT:-}" || -z "${JOBS_IM_INTERNAL_PORT:-}" ]] || return 0
    for port in "${JOBS_IM_HTTPS_PORT:-0}" "${JOBS_IM_PG_PORT:-0}" "${JOBS_IM_JOURNAL_PORT:-0}" "${JOBS_IM_NATS_PORT:-0}" "${JOBS_IM_INTERNAL_PORT:-0}"; do
        [[ "$port" == 0 || "$port" =~ '^[1-9][0-9]{0,4}$' ]] || return 2
    done
    if (( HOST_PORT_BASE == 0 )); then
        local occupied
        occupied="$( { /usr/sbin/lsof -nP -iTCP -sTCP:LISTEN -Fn 2>/dev/null || true; } | awk '/^n/ { sub(/^.*:/, ""); if ($0 ~ /^[0-9]+$/) print }' | tr '\n' ' ')"
        for attempt in {1..128}; do
            candidate=$((20000 + RANDOM % 18000))
            first="$candidate"; last=$((candidate + 3 + ${#SERVICES[@]}))
            if [[ -n "${JOBS_IM_INTERNAL_PORT:-}" ]] && (( ROLE_PORT <= last && ROLE_PORT + ${#SERVICES[@]} - 1 >= first )); then continue; fi
            for port in "${JOBS_IM_HTTPS_PORT:-0}" "${JOBS_IM_PG_PORT:-0}" "${JOBS_IM_JOURNAL_PORT:-0}" "${JOBS_IM_NATS_PORT:-0}"; do
                if (( port >= first && port <= last )); then continue 2; fi
            done
            for (( port=first; port<=last; port++ )); do
                [[ " $occupied" != *" $port "* ]] || continue 2
            done
            HOST_PORT_BASE="$candidate"
            break
        done
        (( HOST_PORT_BASE != 0 )) || { print -u2 '未找到宿主调试可用端口区间。'; return 2; }
    fi
    HTTPS_PORT="${JOBS_IM_HTTPS_PORT:-$HOST_PORT_BASE}"
    MAIN_PORT="${JOBS_IM_PG_PORT:-$((HOST_PORT_BASE + 1))}"
    JOURNAL_PORT="${JOBS_IM_JOURNAL_PORT:-$((HOST_PORT_BASE + 2))}"
    NATS_PORT="${JOBS_IM_NATS_PORT:-$((HOST_PORT_BASE + 3))}"
    ROLE_PORT="${JOBS_IM_INTERNAL_PORT:-$((HOST_PORT_BASE + 4))}"
}
parse_arguments() {
    if (( $# > 0 )) && [[ "$1" != --* ]]; then ACTION="$1"; shift; fi
    while (( $# > 0 )); do
        case "$1" in
            --yes) YES=1; shift ;;
            --no-backup) NO_BACKUP=1; shift ;;
            --state) (( $# >= 2 )) || return 2; STATE="$2"; EXPLICIT_STATE=1; shift 2 ;;
            --check) ACTION=check; shift ;;
            --plan) ACTION=plan; shift ;;
            --mode) (( $# >= 2 )) || return 2; DEPLOY_MODE="$2"; shift 2 ;;
            --help) ACTION="help"; shift ;;
            *) print -u2 "未知参数：$1"; return 2 ;;
        esac
    done
    [[ -z "$DEPLOY_MODE" || "$ACTION" == check || "$ACTION" == plan || "$ACTION" == status ]] || { print -u2 '--mode仅供只读计划，正常部署须经fzf选择。'; return 2; }
    configure_instance_paths
}
# Use the selected instance for database, broker, backup and recovery paths together.
configure_instance_paths() {
    [[ "$STATE" == /* && "$STATE" != / && "$STATE" != "$HOME" && ! -L "$STATE" ]] || { print -u2 'state须为独立、非符号链接的绝对目录。'; return 2; }
    [[ "$STATE" != *$'\t'* && "$STATE" != *$'\n'* && "$STATE" != *$'\r'* ]] || return 2
    if [[ "$ACTION" == host-run || ( "$ACTION" == run && ( -n "$DEPLOY_MODE" || "$STATE" != "$DEFAULT_INSTANCE_STATE" ) ) ]]; then
        if [[ -e "$STATE/.Deployment/undeploy" ]]; then print -u2 '此实例已有反部署断点或受保护journal遗留；不得重新初始化业务库，请续原反部署或选择全新state。'; return 2; fi
        if [[ -f "$STATE/Application/restore.pending" ]]; then print -u2 '隔离恢复尚未完成；按原operation继续，当前实例不启动。'; return 2; fi
    fi
    default_instance_ports
    load_restore_layout
    load_host_chat_ports || return $?
    BACKUPS="${JOBS_IM_BACKUP_DIR:-$HOME/Documents/JobsIMBackups/${STATE:t}}"
    RECOVERY="${JOBS_IM_RECOVERY_DIR:-${STATE:h}/RecoveryKeys/${STATE:t}}"
    assert_plain_ancestry "$STATE"; assert_plain_ancestry "$BACKUPS"; assert_plain_ancestry "$RECOVERY"
    STATE="${STATE:A}"; BACKUPS="${BACKUPS:A}"; RECOVERY="${RECOVERY:A}"
    local private_path
    for private_path in "$STATE" "$BACKUPS" "$RECOVERY"; do
        [[ "$private_path" == /* && "$private_path" != "$REPO" && "$private_path" != "$REPO"/* && ! -L "$private_path" ]] || { print -u2 '实例、归档和恢复钥须为源码外的独立绝对目录。'; return 2; }
    done
    [[ "$STATE" != *"'"* && "$STATE" != *$'\n'* && "$STATE" != *$'\r'* ]] || { print -u2 'state不接受单引号或换行，避免PG启动参数歧义。'; return 2; }
    [[ "$BACKUPS" != "$STATE" && "$BACKUPS" != "$STATE"/* && "$RECOVERY" != "$STATE" && "$RECOVERY" != "$STATE"/* && "$RECOVERY" != "$BACKUPS" && "$RECOVERY" != "$BACKUPS"/* && "$BACKUPS" != "$RECOVERY"/* ]] || { print -u2 '数据、加密备份与解密私钥必须在彼此独立的目录。'; return 2; }
    for value in "$MAIN_PORT" "$JOURNAL_PORT" "$HTTPS_PORT" "$ROLE_PORT" "$NATS_PORT"; do
        [[ "$value" =~ '^[1-9][0-9]{0,4}$' ]] && (( value > 1024 && value < 65536 )) || { print -u2 '端口须为1025～65535的整数。'; return 2; }
    done
    ROLE_LAST=$((ROLE_PORT+${#SERVICES[@]}-1))
    (( ROLE_LAST < 65536 )) || { print -u2 '动态角色端口越界。'; return 2; }
    [[ "$NATS_MAX_FILE" =~ '^[1-9][0-9]{0,12}$' && "$NATS_MAX_MEMORY" =~ '^[1-9][0-9]{0,12}$' ]] && (( NATS_MAX_FILE >= 536870912 && NATS_MAX_MEMORY >= 33554432 )) || { print -u2 'NATS资源下限为磁盘512MiB／内存32MiB，可显式调大。'; return 2; }
    NATS_CONFIG="$STATE/Secrets/nats.conf"; NATS_STORE="$STATE/Application/JetStream"
    JOBS_IM_NATS_TOKEN_FILE="${NATS_TOKEN_OVERRIDE:-$STATE/Secrets/nats.token}"
    [[ "$JOBS_IM_NATS_TOKEN_FILE" == "$STATE/Secrets/"* && "$JOBS_IM_NATS_TOKEN_FILE" != *'/../'* && ! -L "$JOBS_IM_NATS_TOKEN_FILE" ]] || { print -u2 'NATS token文件须在本实例Secrets内且不是链接。'; return 2; }
    JOBS_IM_NATS_URL="${NATS_URL_OVERRIDE:-nats://127.0.0.1:$NATS_PORT}"
    [[ "$JOBS_IM_NATS_URL" == "nats://127.0.0.1:$NATS_PORT" ]] || { print -u2 '本入口只管理匹配端口的loopback NATS；不接管外部broker。'; return 2; }
    export JOBS_IM_NATS_URL JOBS_IM_NATS_TOKEN_FILE
    [[ "$PUBLIC_HOST" =~ '^[A-Za-z0-9][A-Za-z0-9.-]*$' ]] || { print -u2 '公开主机须为DNS名或IPv4，不含协议、端口或换行。'; return 2; }
}
# 只读检查本平台所需的既有工具。
find_tools() {
    [[ "$(uname -s)" == Darwin ]] || { print -u2 '此入口仅支持MacOS。'; return 2; }
    local -a go_candidates
    local candidate
    GO_TOOL=""
    read_go_candidates
    for candidate in "${go_candidates[@]}"; do
        if tool_healthy go "$candidate"; then GO_TOOL="$candidate"; break; fi
    done
    PG_BIN="${JOBS_IM_PG_BIN:-}"
    if [[ -z "$PG_BIN" ]]; then
        for candidate in "$HOME"/Library/Caches/JobsIM/Toolchains/PostgresApp-*/Postgres.app/Contents/Versions/18/bin(N) "$HOME/Library/Application Support/JobsIM"/Toolchains/PostgresApp-*/Postgres.app/Contents/Versions/18/bin(N); do PG_BIN="$candidate"; done
        if [[ -z "$PG_BIN" ]]; then local pg="$(command -v pg_ctl || true)"; [[ -z "$pg" ]] || PG_BIN="${pg:h}"; fi
    fi
    [[ -x "$GO_TOOL" && -x "$PG_BIN/initdb" && -x "$PG_BIN/pg_ctl" && -x "$PG_BIN/psql" && -x "$PG_BIN/pg_dump" ]] || { print -u2 '缺受管Go或PG18工具；通过JOBS_IM_GO/JOBS_IM_PG_BIN指定，当前入口不全局安装。'; return 2; }
    OPENSSL="${JOBS_IM_OPENSSL:-$(command -v openssl || true)}"
    [[ -x "$OPENSSL" ]] && command -v curl >/dev/null || { print -u2 '缺OpenSSL、curl或Node/npm。'; return 2; }
    "$GO_TOOL" version
    "$PG_BIN/pg_ctl" --version
    "$OPENSSL" version
    if (( ${PREPARING_TOOLS:-0} == 0 )); then
        select_native_node "" || return $?
        [[ -n "$NODE_NATIVE_PATH" ]] || { print -u2 '缺少可用的 Node/npm，请核对 JOBS_IM_NODE 或本机工具。'; return 2; }
        export PATH="${NODE_NATIVE_PATH:h}:$PATH"
        node --version
    fi
    find_nats
}
# 只发现既有工具；缺失时失败，不运行包管理器或网络安装。
find_nats() {
    NATS_BIN="${JOBS_IM_NATS_BIN:-$(command -v nats-server || true)}"
    [[ "$NATS_BIN" != *'://'* && "$NATS_BIN" != *$'\n'* && "$NATS_BIN" != *$'\r'* ]] || { print -u2 'NATS工具须为本地可执行路径；无效输入不回显。'; return 2; }
    if [[ -z "$NATS_BIN" ]]; then
        local -a candidates; candidates=("$HOME/Library/Application Support/JobsIM/Toolchains"/NATS-v*/nats-server-*/nats-server(N))
        (( ${#candidates} != 1 )) || NATS_BIN="${candidates[1]}"
    fi
    if [[ -z "$NATS_BIN" && "${PREPARING_TOOLS:-0}" == 1 ]]; then NC="$(command -v nc || true)"; return 0; fi
    [[ -n "$NATS_BIN" && -x "$NATS_BIN" ]] || { print -u2 "缺nats-server：检查位置=${NATS_BIN:-PATH及用户受管NATS目录}；用JOBS_IM_NATS_BIN指定已有可执行文件，不自动brew/远程安装。"; return 2; }
    NATS_BIN="${NATS_BIN:A}"; NC="$(command -v nc || true)"
    [[ -x "$NC" ]] || { print -u2 '缺nc，无法做有界NATS认证就绪检查。'; return 2; }
    "$NATS_BIN" --version
}
# 拒绝其他项目或无收据的非空实例。
assert_owner() {
    if [[ -n "${REF_ID:-}" && "$STATE" == "$DEFAULT_INSTANCE_STATE" ]]; then
        [[ -f "$STATE/Application/instance.json" && ! -L "$STATE/Application/instance.json" ]] || { print -u2 '本机引用对应的原实例缺失，保留引用，不生成替代身份。'; return 2; }
        local bound
        bound="$(sed -n 's/.*"deploymentId":[[:space:]]*"\([^"]*\)".*/\1/p' "$STATE/Application/instance.json")"
        [[ "$bound" == "$REF_DEPLOYMENT" ]] || { print -u2 '本机引用与原部署身份不同，拒绝操作。'; return 2; }
    fi
    if [[ -e "$STATE/owner" ]]; then
        [[ -f "$STATE/owner" && ! -L "$STATE/owner" && -O "$STATE/owner" && "$(sed -n '2p' "$STATE/owner")" == "$(id -u)" ]] || { print -u2 '实例收据用户或文件归属不匹配，拒绝操作。'; return 2; }
        local former actual
        former="$(sed -n '1p' "$STATE/owner")"
        if [[ "$former" != "$REPO" ]]; then
            actual="$(sed -n 's/.*"deploymentId":[[:space:]]*"\([^"]*\)".*/\1/p' "$STATE/Application/instance.json")"
            [[ -n "$REF_ID" && "$STATE" == "$DEFAULT_INSTANCE_STATE" && "$former" == /* && ! -e "$former" && ! -L "$former" && "$actual" == "$REF_DEPLOYMENT" && -f "$STATE/Application/instance.json" && ! -L "$STATE/Application/instance.json" ]] || { print -u2 '实例属于其他路径且没有匹配的本机搬迁引用，拒绝接管。'; return 2; }
            RELOCATE_OWNER=1
            print '检测到工作树移动；只读动作保留原收据，确认运行／停止后接续原实例。'
        fi
    elif [[ -d "$STATE" && -n "$(ls -A "$STATE")" ]]; then
        print -u2 '既有非空state没有归属收据，拒绝接管。'; return 2
    fi
}
# 本机引用只存公开实例ID；随工作树移动，Git克隆仍各自初始化。
read_instance_reference() {
    REF_ID=""; REF_DEPLOYMENT=""; RELOCATE_OWNER=0
    REF_DIR="$REPO/.jobsim-local"; REF_FILE="$REF_DIR/instance.ref"
    [[ -e "$REF_DIR" || -L "$REF_DIR" ]] || return 0
    [[ -d "$REF_DIR" && ! -L "$REF_DIR" && -O "$REF_DIR" ]] || { print -u2 '本机实例引用目录归属不明，拒绝使用。'; return 2; }
    [[ "$(stat -f %Lp "$REF_DIR")" == 700 ]] || { print -u2 '本机实例引用目录须为私有目录。'; return 2; }
    [[ -e "$REF_FILE" || -L "$REF_FILE" ]] || return 0
    [[ -f "$REF_FILE" && ! -L "$REF_FILE" && -O "$REF_FILE" ]] || { print -u2 '本机实例引用必须是本人普通文件。'; return 2; }
    [[ "$(stat -f %Lp "$REF_DIR")" == 700 && "$(stat -f %Lp "$REF_FILE")" == 600 ]] || { print -u2 '本机实例引用须为私有目录及文件。'; return 2; }
    local format uid extra
    format="$(sed -n '1p' "$REF_FILE")"; REF_ID="$(sed -n '2p' "$REF_FILE")"
    REF_DEPLOYMENT="$(sed -n '3p' "$REF_FILE")"; uid="$(sed -n '4p' "$REF_FILE")"
    extra="$(sed -n '5,$p' "$REF_FILE")"
    [[ "$format" == JobsIM-instance-ref-v1 && "$uid" == "$(id -u)" && -z "$extra" && "$REF_ID" =~ ^[0-9a-f]{16}$ && "$REF_DEPLOYMENT" =~ ^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$ ]] || { print -u2 '本机实例引用格式或用户不匹配，保留原件。'; return 2; }
    REPO_ID="$REF_ID"
}
# 只在获得锁和操作确认后转移路径收据；绝不改变实例或CA。
apply_owner_relocation() {
    (( RELOCATE_OWNER == 1 )) || return 0
    (( LOCK_HELD == 1 )) || { print -u2 '缺实例锁，拒绝转移路径收据。'; return 2; }
    local previous next
    previous="$(mktemp "$STATE/owner-relocation.XXXXXX")"
    cp -p -- "$STATE/owner" "$previous"
    next="$(mktemp "$STATE/owner-new.XXXXXX")"
    printf '%s\n%s\n' "$REPO" "$(id -u)" > "$next"
    mv -- "$next" "$STATE/owner"
    RELOCATE_OWNER=0
    print '已保留旧归属凭据并接续原实例；部署身份、CA及数据未改变。'
}
# 默认实例的公开引用不包含密钥，也不写入分发版本。
write_instance_reference() {
    [[ "$STATE" == "$DEFAULT_INSTANCE_STATE" ]] || return 0
    local deployment="$1" next
    [[ -z "$REF_DEPLOYMENT" || "$REF_DEPLOYMENT" == "$deployment" ]] || { print -u2 '本机引用与服务端部署身份不同，拒绝替换。'; return 2; }
    [[ ! -L "$REF_DIR" ]] || return 2
    mkdir -p -- "$REF_DIR"
    [[ -d "$REF_DIR" && -O "$REF_DIR" ]] || return 2
    next="$(mktemp "$REF_DIR/.instance-ref.XXXXXX")"
    printf 'JobsIM-instance-ref-v1\n%s\n%s\n%s\n' "$REPO_ID" "$deployment" "$(id -u)" > "$next"
    mv -- "$next" "$REF_FILE"
}
# 路径任一级是链接时保留，不在规范化时悄悄改变清理目标。
assert_plain_ancestry() {
    local candidate="$1"
    while [[ "$candidate" != / && -n "$candidate" ]]; do
        [[ ! -L "$candidate" ]] || { print -u2 '私有路径含软链接，保留并拒绝处理。'; return 2; }
        candidate="${candidate:h}"
    done
}
# 本轮设备号只用于确认对象仍在已识别的挂载卷内。
resource_stat_identity() {
    /usr/bin/stat -f '%d:%i' "$1"
}
origin_volume_uuid() {
    local device uuid
    device="$(/bin/df -P "$STATE" | /usr/bin/awk 'NR == 2 { print $1 }')" || return 2
    [[ "$device" =~ '^/dev/disk[0-9]+(s[0-9]+)*$' ]] || return 2
    uuid="$(/usr/sbin/diskutil info -plist "$device" | /usr/bin/plutil -extract VolumeUUID raw -o - -)" || return 2
    uuid="${(U)uuid}"
    [[ "$uuid" =~ '^[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}$' ]] || return 2
    print -r -- "$uuid"
}
resource_identity() {
    local actual
    actual="$(resource_stat_identity "$1")" || return 2
    [[ "${actual%%:*}" == "$ORIGIN_DEVICE" ]] || return 2
    print -r -- "${ORIGIN_VOLUME:-$ORIGIN_DEVICE}:${actual#*:}"
}
# 原点只在首次确认部署时建立，旧内容记录为复用，不能追认为可删除。
origin_begin() {
    local existed="$1" entry actual identity
    if [[ -e "$STATE/.Deployment" || -L "$STATE/.Deployment" ]]; then
        origin_upgrade
        return $?
    fi
    actual="$(resource_stat_identity "$STATE")" || return 2
    ORIGIN_DEVICE="${actual%%:*}"
    ORIGIN_LEGACY_DEVICE=""
    ORIGIN_VOLUME="$(origin_volume_uuid)" || { print -u2 '无法识别state所在卷的UUID；保留资料。'; return 2; }
    identity="${ORIGIN_VOLUME}:${actual#*:}"
    mkdir -- "$STATE/.Deployment" || return $?
    chmod 700 "$STATE" "$STATE/.Deployment" || return $?
    printf 'JobsIM-resources-v2\n%s\n%s\n%s\n%s\n' "$(id -u)" "$STATE" "$identity" "$existed" > "$STATE/.Deployment/origin" || return $?
    : > "$STATE/.Deployment/resources.tsv" || return $?
    for entry in "$STATE"/*(DN); do
        [[ "${entry:t}" == .Deployment || "${entry:t}" == Lock ]] && continue
        [[ ! -L "$entry" ]] || { print -u2 '原点包含链接；保留现场，不进入部署。'; return 2; }
        origin_record reused "${entry:t}" || return $?
    done
}
# 校验原点元数据及实例目录，绝不source状态文件。
origin_load() {
    local allow_legacy_drift="${1:-0}" directory="$STATE/.Deployment" file
    for file in "$directory" "$directory/origin" "$directory/resources.tsv"; do
        [[ -e "$file" && ! -L "$file" && -O "$file" ]] || { print -u2 '缺可验证原点清单；保留资源，反部署未完成。'; return 2; }
    done
    [[ -d "$directory" && -f "$directory/origin" && -f "$directory/resources.tsv" ]] || return 2
    local format recorded actual recorded_inode
    format="$(sed -n '1p' "$directory/origin")"
    recorded="$(sed -n '4p' "$directory/origin")"
    recorded_inode="${recorded#*:}"
    actual="$(resource_stat_identity "$STATE")" || return 2
    [[ "$(sed -n '2p' "$directory/origin")" == "$(id -u)" && "$(sed -n '3p' "$directory/origin")" == "$STATE" && "$recorded_inode" == "${actual#*:}" ]] || { print -u2 '原点用户、state路径或inode不同；保留全部资源。'; return 2; }
    ORIGIN_DEVICE="${actual%%:*}"
    ORIGIN_VOLUME=""
    ORIGIN_LEGACY_DEVICE=""
    case "$format" in
        JobsIM-resources-v1)
            [[ "$recorded" =~ '^[0-9]+:[0-9]+$' ]] || return 2
            ORIGIN_LEGACY_DEVICE="${recorded%%:*}"
            if [[ "$ORIGIN_LEGACY_DEVICE" != "$ORIGIN_DEVICE" ]]; then
                [[ "$allow_legacy_drift" == 1 && ! -e "$directory/undeploy" && ! -L "$directory/undeploy" ]] || { print -u2 '旧原点设备号不匹配，无法接续原清理快照；保留资源。'; return 2; }
            fi
            ;;
        JobsIM-resources-v2)
            ORIGIN_VOLUME="$(origin_volume_uuid)" || { print -u2 '无法识别state所在卷的UUID；保留资料。'; return 2; }
            [[ "${recorded%%:*}" == "$ORIGIN_VOLUME" ]] || { print -u2 '原点卷UUID不同；保留全部资源。'; return 2; }
            ORIGIN_LEGACY_DEVICE="$(sed -n '6p' "$directory/origin")"
            [[ -z "$ORIGIN_LEGACY_DEVICE" || "$ORIGIN_LEGACY_DEVICE" == <-> ]] || return 2
            ;;
        *) print -u2 '原点收据版本不受支持；保留资料。'; return 2 ;;
    esac
    local disposition relative kind identity extra
    while IFS=$'\t' read -r disposition relative kind identity extra; do
        [[ "$disposition" == created || "$disposition" == reused ]] || return 2
        [[ -n "$relative" && "$relative" != */* && "$relative" != . && "$relative" != .. && "$relative" != .Deployment && "$relative" != Lock && "$relative" != *$'\r'* && -z "$extra" ]] || return 2
        [[ "$kind" == d || "$kind" == f ]] && [[ "${identity#*:}" == <-> ]] || return 2
        if [[ -n "$ORIGIN_VOLUME" && "$identity" == "$ORIGIN_VOLUME:"* ]]; then continue; fi
        [[ -n "$ORIGIN_LEGACY_DEVICE" && "$identity" == "$ORIGIN_LEGACY_DEVICE:"* ]] || return 2
    done < "$directory/resources.tsv"
    [[ "$(cut -f2 "$directory/resources.tsv" | LC_ALL=C sort | uniq -d | wc -l | tr -d ' ')" == 0 ]] || return 2
}
# 设备号变化时核对顶层登记及已绑定的业务实例，再原子更新原点。
origin_upgrade() {
    origin_load 1 || return $?
    local directory="$STATE/.Deployment" recorded existed next identity deployment instance="$STATE/Application/instance.json"
    if [[ -n "$ORIGIN_VOLUME" || -e "$directory/undeploy" || -L "$directory/undeploy" ]]; then return 0; fi
    [[ "${LOCK_HELD:-0}" == 1 && "$(cat "$STATE/Lock/pid" 2>/dev/null)" == "$$" ]] || return 2
    if [[ "$ORIGIN_LEGACY_DEVICE" != "$ORIGIN_DEVICE" ]]; then
        origin_verify_top_level || return $?
        [[ -f "$directory/deployment" && ! -L "$directory/deployment" && -O "$directory/deployment" && -f "$instance" && ! -L "$instance" && -O "$instance" ]] || { print -u2 '旧原点缺可验证的部署身份；保留资料。'; return 2; }
        deployment="$(cat "$directory/deployment")" || return 2
        [[ "$deployment" =~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' && "$(/usr/bin/plutil -extract deploymentId raw -o - "$instance")" == "$deployment" ]] || { print -u2 '旧原点与当前部署身份不符；保留资料。'; return 2; }
    fi
    ORIGIN_VOLUME="$(origin_volume_uuid)" || { print -u2 '无法识别state所在卷的UUID；保留旧收据。'; return 2; }
    identity="$(resource_identity "$STATE")" || return 2
    recorded="$(sed -n '4p' "$directory/origin")" || return 2
    [[ "${identity#*:}" == "${recorded#*:}" ]] || return 2
    existed="$(sed -n '5p' "$directory/origin")"
    [[ "$existed" == 0 || "$existed" == 1 ]] || return 2
    next="$(mktemp "$directory/.origin.XXXXXX")" || return $?
    if ! printf 'JobsIM-resources-v2\n%s\n%s\n%s\n%s\n%s\n' "$(id -u)" "$STATE" "$identity" "$existed" "$ORIGIN_LEGACY_DEVICE" > "$next" || ! mv -- "$next" "$directory/origin"; then
        rm -f -- "$next"
        return 2
    fi
    print '实例原点已迁移到卷UUID和inode。'
}
# 只登记入口刚创建的顶层命名空间；复用对象保留其原始身份。
origin_record() {
    local disposition="$1" relative="$2" kind=f entry="$STATE/$2" next identity
    [[ "$relative" != */* && "$relative" != *$'\t'* && "$relative" != *$'\n'* && -e "$entry" && ! -L "$entry" && -O "$entry" ]] || return 2
    [[ ! -d "$entry" ]] || kind=d
    [[ -d "$entry" || -f "$entry" ]] || return 2
    identity="$(resource_identity "$entry")" || return 2
    if cut -f2 "$STATE/.Deployment/resources.tsv" | grep -Fqx -- "$relative"; then
        [[ "$(awk -F '\t' -v name="$relative" '$2==name{print $1}' "$STATE/.Deployment/resources.tsv")" == created ]] || return 0
        next="$(mktemp "$STATE/.Deployment/.resources.XXXXXX")"
        awk -F '\t' -v name="$relative" '$2!=name' "$STATE/.Deployment/resources.tsv" > "$next"
        printf 'created\t%s\t%s\t%s\n' "$relative" "$kind" "$identity" >> "$next"
        mv -- "$next" "$STATE/.Deployment/resources.tsv"
    else
        printf '%s\t%s\t%s\t%s\n' "$disposition" "$relative" "$kind" "$identity" >> "$STATE/.Deployment/resources.tsv"
    fi
}
# 既有目录不扩大归属；新目录创建后立即记入本实例原点。
origin_directory() {
    local relative="$1"
    if [[ ! -e "$STATE/$relative" ]]; then
        mkdir -- "$STATE/$relative"
        origin_record created "$relative"
    fi
    [[ -d "$STATE/$relative" && ! -L "$STATE/$relative" && -O "$STATE/$relative" ]] || return 2
}
# 保留不可随业务反部署销毁的独立journal及匹配密钥。
resource_protected() {
    if [[ "$DATA_CHOICE" == preserve && ( "$1" == MainDatabase || "$1" == Application ) ]]; then return 0; fi
    case "$1" in JournalDatabase|Secrets|TLS|owner) return 0;; *) return 1;; esac
}
# 旧登记的设备号只标识历史行，当前对象须位于已核验的卷上且inode一致。
origin_verify_top_level() {
    local disposition relative kind identity extra entry actual
    while IFS=$'\t' read -r disposition relative kind identity extra; do
        entry="$STATE/$relative"
        if [[ ! -e "$entry" && ! -L "$entry" && -f "$STATE/.Deployment/undeploy/phase" ]]; then continue; fi
        if [[ ! -L "$entry" && -O "$entry" ]] && { [[ "$kind" == d && -d "$entry" ]] || [[ "$kind" == f && -f "$entry" ]]; }; then
            actual="$(resource_identity "$entry")" || return 2
            [[ "${actual#*:}" == "${identity#*:}" ]] && continue
        fi
        print -u2 "资源身份变化，保留：$relative"
        return 2
    done < "$STATE/.Deployment/resources.tsv"
    for entry in "$STATE"/*(DN); do
        relative="${entry:t}"
        [[ "$relative" == .Deployment || "$relative" == Lock ]] && continue
        cut -f2 "$STATE/.Deployment/resources.tsv" | grep -Fqx -- "$relative" || { print -u2 "未知顶层对象，保留并停止：$relative"; return 2; }
    done
}
# 未知顶层、链接、所有者变化或根对象替换均在停机和清理前拒绝。
origin_verify_tree() {
    origin_load "${1:-0}" || return $?
    origin_verify_top_level || return $?
    local list entry
    list="$(mktemp "${TMPDIR:-/tmp/}JobsIM-tree-check.XXXXXX")"
    if ! /usr/bin/find -P "$STATE" -print0 > "$list"; then rm -- "$list"; return 2; fi
    while IFS= read -r -d '' entry; do
        [[ ! -L "$entry" && -O "$entry" && ( -f "$entry" || -d "$entry" ) && "$entry" != *$'\n'* && "$entry" != *$'\t'* && "$entry" != *$'\r'* ]] || { rm -- "$list"; print -u2 '实例树含链接、特殊文件、控制字符或未知所有者，保留并停止。'; return 2; }
    done < "$list"
    rm -- "$list"
}
# 运行成功才绑定公开部署身份，原点不随重启改成另一实例。
origin_bind_deployment() {
    local deployment="$1" previous=""
    [[ ! -f "$STATE/.Deployment/deployment" ]] || previous="$(cat "$STATE/.Deployment/deployment")"
    [[ -z "$previous" || "$previous" == "$deployment" ]] || { print -u2 '原点部署身份改变，拒绝接续。'; return 2; }
    printf '%s\n' "$deployment" > "$STATE/.Deployment/deployment"
}
# 每个交互层显式区分取消、错误及实际选择，忽略调用方fzf默认选项。
pick_operation() {
    local prompt="$1" header="$2" result code=0
    shift 2
    result="$(printf '%s\n' "$@" | FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' "$FZF_EXECUTABLE" --no-sort --no-multi --layout=reverse --no-height --border --delimiter=$'\t' --with-nth=2 --bind='up:up,down:down,tab:down,btab:up' --prompt="$prompt > " --header="$header")" || code=$?
    (( code == 0 )) || { (( code == 1 || code == 130 )) && return 130; return "$code"; }
    [[ -n "$result" ]] || return 130
    SELECTED_OPERATION="${result%%$'\t'*}"
}
# 最终回车只确认已显示的确切范围；yes、非空输入和EOF均不替代此确认。
confirm_cleanup() {
    if [[ "$DATA_CHOICE" == preserve ]]; then
        print "将撤回原点登记的程序与运行资料：$STATE"
        print '保留业务数据库与 Application 业务资料。确认范围后，可选择是否归零业务表。'
    else
        print "将清理原点中本实例新建的程序、业务数据库和运行资料：$STATE"
    fi
    print '保留：独立JournalDatabase、Application/instance.json、Secrets、TLS、归属审计、共享工具链、源码、外置备份和恢复钥。'
    print "数据方式：$DATA_CHOICE；未知、复用或并发变化对象均保留并报告未完成。"
    local answer
    jobs_prompt_print '按回车执行以上清理；输入任意文字或输入结束取消：'
    IFS= read -r answer || return 130
    [[ -z "$answer" ]] || return 130
}
# 备份覆盖的应用、媒体和匹配钥以同一冷态摘要绑定，独立于PG物理页的正常启动变化。
backup_source_fingerprint() {
    /usr/bin/tar -cf - -C "$STATE" Application TLS Secrets | shasum -a 256 | cut -d' ' -f1
}
# 逐项记录冷态文件摘要和目录身份；目录采用depth顺序供精确删除。
undeploy_snapshot() {
    local work="$STATE/.Deployment/undeploy" disposition relative kind identity extra entry entry_identity path_list hash size mode
    mkdir -- "$work"
    : > "$work/plan.tsv"
    while IFS=$'\t' read -r disposition relative kind identity extra; do
        [[ "$disposition" == created ]] || continue
        resource_protected "$relative" && continue
        path_list="$(mktemp "$work/.paths.XXXXXX")"
        /usr/bin/find -P "$STATE/$relative" -depth -print0 > "$path_list" || return $?
        while IFS= read -r -d '' entry; do
            case "${entry#$STATE/}" in Application|Application/instance.json) continue;; esac
            hash=-; size=-; kind=d
            [[ ! -L "$entry" && -O "$entry" ]] || return 2
            entry_identity="$(resource_identity "$entry")" || { rm -- "$path_list"; print -u2 '清理对象不在已核验的卷上；保留资料。'; return 2; }
            if [[ -f "$entry" ]]; then kind=f; size="$(stat -f %z "$entry")"; hash="$(resource_digest "$entry")"; fi
            mode="$(stat -f %Lp "$entry")"
            printf '%s\t%s\t%s\t%s\t%s\t%s\n' "${entry#$STATE/}" "$kind" "$entry_identity" "$mode" "$size" "$hash" >> "$work/plan.tsv"
        done < "$path_list"
        rm -- "$path_list"
    done < "$STATE/.Deployment/resources.tsv"
    printf '%s\n' "$DATA_CHOICE" > "$work/data-choice"
    if [[ "$DATA_CHOICE" == backup ]]; then
        printf '%s\n' "$SOURCE_BACKUP_DIGEST" > "$work/source.sha256"
        printf '%s\n' "$LAST_BACKUP_FILE" > "$work/backup.path"
        shasum -a 256 "$LAST_BACKUP_FILE" | cut -d' ' -f1 > "$work/backup.sha256"
    fi
    print prepared > "$work/phase"
}
# 重查快照所有对象及目录全集；已删除项只在持久deleting阶段允许缺失。
undeploy_verify_plan() {
    origin_verify_tree || return $?
    local work="$STATE/.Deployment/undeploy" relative kind identity mode size hash entry phase disposition extra list child
    phase="$(cat "$work/phase")"
    [[ "$phase" == prepared || "$phase" == deleting ]] || return 2
    if [[ "$(cat "$work/data-choice")" == backup ]]; then
        local archive="$(cat "$work/backup.path")"
        [[ -f "$archive" && ! -L "$archive" && "$(shasum -a 256 "$archive" | cut -d' ' -f1)" == "$(cat "$work/backup.sha256")" ]] || { print -u2 '原备份不再匹配，保留源数据。'; return 2; }
        if [[ "$phase" == prepared ]]; then [[ "$(backup_source_fingerprint)" == "$(cat "$work/source.sha256")" ]] || { print -u2 '已备份来源在确认窗口发生变化；保留源与原归档。'; return 2; }; fi
    fi
    while IFS=$'\t' read -r relative kind identity mode size hash; do
        [[ "$relative" != Application && "$relative" != Application/instance.json ]] || return 2
        [[ "$relative" != /* && "$relative" != ../* && "$relative" != *'/../'* && "$relative" != .Deployment* && "$relative" != Lock* ]] || return 2
        entry="$STATE/$relative"
        if [[ ! -e "$entry" && ! -L "$entry" && "$phase" == deleting ]]; then continue; fi
        [[ -e "$entry" && ! -L "$entry" && -O "$entry" && "$(resource_identity "$entry")" == "$identity" && "$(stat -f %Lp "$entry")" == "$mode" ]] || { print -u2 "确认快照已变化，保留：$relative"; return 2; }
        if [[ "$kind" == f ]]; then
            [[ -f "$entry" && "$(stat -f %z "$entry")" == "$size" && "$(resource_digest "$entry")" == "$hash" ]] || { print -u2 "确认后文件内容变化，保留：$relative"; return 2; }
        else [[ "$kind" == d && -d "$entry" ]] || return 2; fi
    done < "$work/plan.tsv"
    cut -f1 "$work/plan.tsv" > "$work/planned-paths"
    while IFS=$'\t' read -r disposition relative kind identity extra; do
        [[ "$disposition" == created && -e "$STATE/$relative" ]] || continue
        resource_protected "$relative" && continue
        list="$(mktemp "$work/.scan.XXXXXX")"
        /usr/bin/find -P "$STATE/$relative" -print0 > "$list" || return $?
        while IFS= read -r -d '' child; do
            case "${child#$STATE/}" in Application|Application/instance.json) continue;; esac
            grep -Fqx -- "${child#$STATE/}" "$work/planned-paths" || { rm -- "$list"; print -u2 '确认后目录新增对象，保留并停止。'; return 2; }
        done < "$list"
        rm -- "$list"
    done < "$STATE/.Deployment/resources.tsv"
}
# 删除前再次核每个原对象，只按快照unlink/rmdir，不递归删除未知树。
undeploy_delete_plan() {
    undeploy_verify_plan || return $?
    local relative kind identity mode size hash entry work="$STATE/.Deployment/undeploy"
    print deleting > "$work/phase"
    while IFS=$'\t' read -r relative kind identity mode size hash; do
        resource_protected "${relative%%/*}" && continue
        entry="$STATE/$relative"
        [[ -e "$entry" || -L "$entry" ]] || continue
        [[ ! -L "$entry" && "$(resource_identity "$entry")" == "$identity" ]] || return 2
        if [[ "$kind" == f ]]; then
            [[ "$(resource_digest "$entry")" == "$hash" ]] || return 2
            /bin/rm -- "$entry"
        else /bin/rmdir -- "$entry"; fi
    done < "$work/plan.tsv"
    remove_instance_reference
    print complete-protected-retained > "$work/phase"
    print '反部署清理已完成所列可清资源；独立journal、匹配密钥及原点/复用资料仍保留，整体结果为partial。'
}
# 只移除与本次原点部署身份相同的本机引用。
remove_instance_reference() {
    [[ "$STATE" == "$DEFAULT_INSTANCE_STATE" ]] || return 0
    [[ -e "$REF_FILE" || -L "$REF_FILE" ]] || return 0
    local deployment="$(cat "$STATE/.Deployment/deployment" 2>/dev/null || true)"
    [[ -n "$deployment" && -f "$REF_FILE" && ! -L "$REF_FILE" && -O "$REF_FILE" && "$(sed -n '2p' "$REF_FILE")" == "$REPO_ID" && "$(sed -n '3p' "$REF_FILE")" == "$deployment" && "$(sed -n '4p' "$REF_FILE")" == "$(id -u)" ]] || { print -u2 '本机引用不匹配，保留引用；反部署未完成。'; return 2; }
    /bin/rm -- "$REF_FILE"
    /bin/rmdir -- "$REF_DIR" 2>/dev/null || true
}
# 反部署分开选择仅停保留和清理，断点恢复不重新备份或扩大原清理范围。
undeploy_instance() {
    [[ -d "$STATE" ]] || { print '此state尚未创建，没有反部署对象。'; return 0; }
    assert_owner
    origin_verify_tree 1 || return $?
    confirm_action
    prepare_selector
    find_tools
    pick_operation '反部署' '默认仅停止并保留；Esc取消，不删除数据。' $'retain\t仅停止并保留全部资料' $'cleanup\t进入反部署清理' || return $?
    case "$SELECTED_OPERATION" in
        retain)
            acquire_lock || return $?
            origin_upgrade || return $?
            RUN_ACTIVE=1
            stop_backend || return $?; stop_tunnel || return $?; stop_nats || return $?; stop_clusters || return $?
            RUN_ACTIVE=0; release_lock
            print '本实例已停止；数据及所有原点资源保留。'
            return 0 ;;
        cleanup) ;;
        *) return 2 ;;
    esac
    local work="$STATE/.Deployment/undeploy" phase=""
    if [[ -f "$work/phase" ]]; then
        phase="$(cat "$work/phase")"
        if [[ "$phase" == complete-protected-retained ]]; then print '此前清理已完成可清范围；受保护资料保留，结果仍为partial。'; return 0; fi
        [[ "$phase" == prepared || "$phase" == deleting ]] || { print -u2 '清理断点不完整，保留现场。'; return 2; }
        [[ -f "$work/data-choice" && ! -L "$work/data-choice" && -O "$work/data-choice" ]] || return 2
        DATA_CHOICE="$(cat "$work/data-choice")" || return $?
        [[ "$DATA_CHOICE" == backup || "$DATA_CHOICE" == clear || "$DATA_CHOICE" == preserve ]] || return 2
        acquire_lock
        undeploy_verify_plan || return $?
        confirm_cleanup || return $?
        undeploy_delete_plan || return $?
        release_lock
        return 0
    fi
    [[ ! -e "$work" && ! -L "$work" ]] || { print -u2 '存在未封存清理准备目录，保留并停止；不重新初始化。'; return 2; }
    DATA_CHOICE=preserve
    confirm_cleanup || return $?
    source "$REPO/部署/公共组件/数据库数据归零/macos.sh" || return $?
    source "$REPO/部署/公共组件/数据库数据归零/reset.sh" || return $?
    RESET_KEEP_LOCK=1 jobsim_reset_maybe undeploy || return $?
    (( LOCK_HELD == 1 )) || acquire_lock || return $?
    [[ ! -e "$work" && ! -L "$work" ]] || { print -u2 '反部署检查点已变化，请沿原计划重试。'; return 2; }
    origin_upgrade || return $?
    RUN_ACTIVE=1
    stop_backend || return $?; stop_tunnel || return $?; stop_nats || return $?
    stop_clusters || return $?; RUN_ACTIVE=0
    origin_verify_tree || return $?
    undeploy_snapshot || return $?
    undeploy_delete_plan || return $?
    release_lock
}

# 下载校验、稳定版本、引导工具与有界子进程复用Jobs维修平台已验证结构。
hash_file() {
  if command -v shasum >/dev/null 2>&1; then shasum -a 256 "$1" | awk '{print $1}';
  elif command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | awk '{print $1}';
  else fail '缺少系统SHA256工具，不能跳过下载校验。'; fi
}
# 官方归档逐次有界获取；网络故障持续重试，摘要/权限/来源错误直接停止。
download_verified() {
  local source_url="$1" target_file="$2" expected="$3" actual code http_code delay=1
  local transfer_log="$2.transfer.log" headers="$2.headers"
  case "$source_url" in https://*) ;; *) fail '官方来源必须为HTTPS。';; esac
  require_host_space 0 "${target_file:h}" || return $?
  log_message '0;34' "来源｜$source_url"
  log_message '0;34' "目标｜$target_file"
  while :; do
    if [ -f "$target_file.part" ] && [ "$(hash_file "$target_file.part")" = "$expected" ]; then mv "$target_file.part" "$target_file" || fail '无法保存校验后的归档。'; return 0; fi
    code=0; http_code=''
    if command -v curl >/dev/null 2>&1; then
      : > "$headers" || return $?
      run_dependency_command "$target_file.http" --download "$target_file.part" "$headers" curl --fail --location --silent --show-error --stderr "$transfer_log" --dump-header "$headers" --connect-timeout 10 --speed-limit 1024 --speed-time 45 --max-filesize "$HOST_ALLOWANCE" --continue-at - --write-out '%{http_code}' --output "$target_file.part" "$source_url" || code=$?
      http_code="$(cat "$target_file.http" 2>/dev/null || true)"
      [ "$code" -lt 128 ] || exit "$code"
      if [ "$code" != 0 ]; then
        require_host_space 0 "${target_file:h}" || return $?
        if [ "$code" = 23 ] || grep -Eiq 'no space left|disk quota exceeded|failure writing output|failed writing (body|received data)' "$transfer_log" 2>/dev/null; then
          fail "无法写入下载目标，已停止重试。详见 $transfer_log"
        fi
        case "$code:$http_code" in
          33:*|*:416) : > "$target_file.part";;
          6:*|7:*|18:*|28:*|35:*|52:*|55:*|56:*|*:408|*:429|*:5[0-9][0-9]) ;;
          *) fail "下载被拒绝或本机条件不满足（curl=$code，HTTP=$http_code）；不使用部分文件。";;
        esac
      fi
      if [[ -f "$transfer_log" ]]; then cat "$transfer_log" >> "$LOG_FILE" || return $?; fi
    elif command -v wget >/dev/null 2>&1; then
      : > "$transfer_log" || return $?
      run_dependency_command "$target_file.http" --download "$target_file.part" "$transfer_log" wget --no-verbose --output-file="$transfer_log" --server-response --continue --timeout=30 --tries=1 -O "$target_file.part" "$source_url" || code=$?
      [ "$code" -lt 128 ] || exit "$code"
      cat "$transfer_log" >> "$LOG_FILE"
      http_code="$(awk '/HTTP\/[0-9.]+ [0-9][0-9][0-9]/{value=$2} END{print value}' "$transfer_log")"
      if [ "$code" != 0 ]; then
        case "$code:$http_code" in
          4:*|*:408|*:429|*:5[0-9][0-9]) ;;
          *) fail "下载被拒绝或本机条件不满足（wget=$code，HTTP=$http_code）；不使用部分文件。";;
        esac
      fi
    else fail '系统缺少curl/wget；请按本系统文档准备基础下载命令。'; fi
    if [ "$code" = 0 ]; then
      actual="$(hash_file "$target_file.part")"
      [ "$actual" = "$expected" ] || fail "SHA256不匹配，停止使用下载文件：$target_file.part"
      mv "$target_file.part" "$target_file" || fail '无法保存已校验归档。'
      return 0
    fi
    require_host_space 0 "${target_file:h}" || return $?
    dependency_retry_wait "$delay" "官方归档暂未获取完成"
    require_host_space 0 "${target_file:h}" || return $?
    [ "$delay" -ge 15 ] || delay=$((delay * 2)); [ "$delay" -le 15 ] || delay=15
  done
}
# 只为缺失工具读取本仓锁定清单并安装到机器环境缓存。
install_cached_tool() {
  local tool="$1" row="${2:-}" version filename expected source_url kind cache archive staging candidate tool_directory version_directory download_directory
  [ -n "$row" ] || row="$(awk -F '\t' -v t="$tool" -v o="$PLATFORM_OS" -v a="$PLATFORM_ARCH" '$1==t&&$2==o&&$3==a{print;exit}' "$PROJECT_DIR/部署/deploy-tools.lock.tsv")"
  [ -n "$row" ] || fail "缺少${tool}的$PLATFORM_OS/${PLATFORM_ARCH}官方锁定包。"
  version="$(printf '%s\n' "$row" | cut -f4)"; filename="$(printf '%s\n' "$row" | cut -f5)"
  expected="$(printf '%s\n' "$row" | cut -f6)"; source_url="$(printf '%s\n' "$row" | cut -f7)"; kind="$(printf '%s\n' "$row" | cut -f8)"
  case "$tool" in go) tool_directory=Go; version_directory="go$version";; fzf) tool_directory=Fzf; version_directory="$version";; cloudflared) tool_directory=Cloudflared; version_directory="$version";; esac
  cache="$PROJECT_ENV_DIR/Tools/$tool_directory/$version_directory/$PLATFORM_LABEL-$PLATFORM_ARCH"
  [ ! -L "$ENV_ROOT" ] && [ ! -L "$PROJECT_ENV_DIR/Tools/$tool_directory" ] && [ ! -L "$PROJECT_ENV_DIR/Tools/$tool_directory/$version_directory" ] && [ ! -L "$cache" ] || fail '工具缓存目录是软链接，拒绝跟随到项目外。'
  [ ! -L "$cache/go" ] && [ ! -L "$cache/go/bin" ] && [ ! -L "$cache/$tool" ] || fail '工具缓存内部存在软链接，需先人工核对。'
  if [ "$tool" = go ]; then candidate="$cache/go/bin/go"; else candidate="$cache/$tool"; fi
  if tool_healthy "$tool" "$candidate"; then
    if [ -z "${DEPENDENCY_RESOLVER:-}" ] || tool_meets_version "$tool" "$candidate" "$version"; then TOOL_RESULT="$candidate"; return 0; fi
  fi
  mkdir -p "$(dirname "$cache")" || fail '工具缓存目录不可写。'
  [ ! -L "$PROJECT_ENV_DIR/Downloads" ] || fail '下载缓存目录是软链接，拒绝跟随。'
  mkdir -p "$PROJECT_ENV_DIR/Downloads" || fail '无法创建机器下载缓存。'
  download_directory="$(mktemp -d "$PROJECT_ENV_DIR/Downloads/$tool-$version-$PLATFORM_LABEL-$PLATFORM_ARCH.XXXXXXXX")" || fail '无法创建独立下载目录。'
  archive="$download_directory/$filename"; staging="$download_directory/Extract"
  download_verified "$source_url" "$archive" "$expected"
  mkdir -p "$staging" || fail '无法创建独立解包目录。'
  case "$kind" in
    tar.gz|tgz) local expanded_bytes="$(/usr/bin/gzip -dc "$archive" | wc -c | tr -d ' ')"; require_host_space "$expanded_bytes" "$staging" || return $?; command -v tar >/dev/null 2>&1 || fail '缺少系统tar。'; tar -xzf "$archive" -C "$staging" >> "$LOG_FILE" 2>&1 || fail "解包${tool}失败。";;
    binary) require_host_space "$(stat -f %z "$archive")" "$staging" || return $?; cp "$archive" "$staging/$tool" || fail '无法保存工具。';;
    *) fail "此Shell入口不处理归档类型：$kind";;
  esac
  if [ "$tool" = go ]; then candidate="$staging/go/bin/go"; else candidate="$staging/$tool"; fi
  [ -f "$candidate" ] && [ ! -L "$candidate" ] || fail '归档缺少预期普通可执行文件。'
  chmod u+x "$candidate" || fail '无法赋予本次工具执行位。'
  tool_healthy "$tool" "$candidate" || fail "安装后${tool}健康复检失败。"
  if [ -n "${DEPENDENCY_RESOLVER:-}" ]; then tool_meets_version "$tool" "$candidate" "$version" || fail "安装后${tool}版本不达标。"; fi
  printf '%s\n' "$expected" > "$staging/artifact.sha256"
  hash_file "$candidate" > "$staging/executable.sha256"
  if [ -e "$cache" ]; then mv "$cache" "$RUN_DIR/tool-before-$tool" || fail '无法保留原损坏工具缓存。'; fi
  mv "$staging" "$cache" || fail '工具缓存安装失败。'
  if [ "$tool" = go ]; then TOOL_RESULT="$cache/go/bin/go"; else TOOL_RESULT="$cache/$tool"; fi
  log_message '0;34' "已准备｜$tool $version｜来源 $source_url"
}
# 仅按本轮PID、启动时间与命令快照回收下载/检查子树。
stop_dependency_tree() {
  local pid="$1" identity="$2" child child_identity
  [ "$pid" != "$$" ] || return 0
  [ -n "$identity" ] && [ "$(LC_ALL=C ps -p "$pid" -o lstart= -o command= 2>/dev/null)" = "$identity" ] || return 0
  for child in $(LC_ALL=C ps -axo pid=,ppid= | awk -v parent="$pid" '$2==parent{print $1}'); do
    [ "$(LC_ALL=C ps -p "$pid" -o lstart= -o command= 2>/dev/null)" = "$identity" ] || return 0
    [ "$(LC_ALL=C ps -p "$child" -o ppid= 2>/dev/null | tr -d ' ')" = "$pid" ] || continue
    child_identity="$(LC_ALL=C ps -p "$child" -o lstart= -o command= 2>/dev/null)"
    stop_dependency_tree "$child" "$child_identity"
  done
  [ "$(LC_ALL=C ps -p "$pid" -o lstart= -o command= 2>/dev/null)" = "$identity" ] || return 0
  kill -TERM "$pid" 2>/dev/null || true
  sleep .1
  if [ "$(LC_ALL=C ps -p "$pid" -o lstart= -o command= 2>/dev/null)" = "$identity" ]; then kill -KILL "$pid" 2>/dev/null || true; fi
}
# 工作进程先登记再启动命令，父入口异常退出时独立收回本轮子树。
dependency_command_worker() {
  local owner="$1" owner_identity="$2" output="$3" worker child='' child_started='' result=0
  shift 3
  if [ -n "${ZSH_VERSION:-}" ]; then zmodload zsh/system || return 1; worker="${sysparams[pid]}";
  elif [ -n "${BASHPID:-}" ]; then worker="$BASHPID";
  else worker="$(exec /bin/sh -c 'printf "%s" "$PPID"')"; fi
  [ -n "$worker" ] && [ "$worker" != "$owner" ] || return 2
  [ ! -L "$RUN_DIR/dependency-workers.tsv" ] || return 1
  printf '%s\t%s\n' "$worker" "$(LC_ALL=C ps -p "$worker" -o lstart= -o command= 2>/dev/null)" >> "$RUN_DIR/dependency-workers.tsv" || return 1
  DEPENDENCY_WORKER_PID="$worker"; DEPENDENCY_WORKER_CHILD=''; DEPENDENCY_WORKER_STARTED=''
  dependency_worker_finish() {
    trap - EXIT
    trap '' HUP INT TERM
    local identity
    local owned="${DEPENDENCY_WORKER_CHILD:-}"
    if [ -n "$owned" ] && [ "$(LC_ALL=C ps -p "$owned" -o ppid= 2>/dev/null | tr -d ' ')" = "$DEPENDENCY_WORKER_PID" ] && [ "$(LC_ALL=C ps -p "$owned" -o lstart= 2>/dev/null)" = "$DEPENDENCY_WORKER_STARTED" ]; then
      identity="$(LC_ALL=C ps -p "$owned" -o lstart= -o command= 2>/dev/null)"
      stop_dependency_tree "$owned" "$identity"
    fi
    [ -z "$owned" ] || wait "$owned" 2>/dev/null || true
  }
  trap 'dependency_worker_finish' EXIT
  trap 'exit 129' HUP
  trap 'exit 130' INT
  trap 'exit 143' TERM
  "$@" > "$output" 2>> "$LOG_FILE" &
  child=$!
  child_started="$(LC_ALL=C ps -p "$child" -o lstart= 2>/dev/null)"
  DEPENDENCY_WORKER_CHILD="$child"; DEPENDENCY_WORKER_STARTED="$child_started"
  while kill -0 "$child" 2>/dev/null; do
    [ "$(LC_ALL=C ps -p "$owner" -o lstart= -o command= 2>/dev/null)" = "$owner_identity" ] || return 129
    sleep .2
  done
  if wait "$child"; then result=0; else result=$?; fi
  child=''; DEPENDENCY_WORKER_CHILD=''
  return "$result"
}
dependency_download_size() {
  LC_ALL=C awk '
    tolower($1) ~ /^http\/[0-9.]+$/ { status=$2; length_header=""; range_total="" }
    tolower($1)=="content-length:" && $2 ~ /^[1-9][0-9]*\r?$/ { length_header=$2; sub(/\r$/, "", length_header) }
    tolower($1)=="content-range:" && tolower($2)=="bytes" && $3 ~ /^[0-9]+-[0-9]+\/[1-9][0-9]*\r?$/ {
      range_total=$3; sub(/^.*\//, "", range_total); sub(/\r$/, "", range_total)
    }
    END {
      if (status==206 && range_total!="") print range_total
      if (status==200 && length_header!="") print length_header
    }
  ' "$1"
}
# 断点与新收到的字节都在同一文件，按 HTTP 返回的完整长度计算。
render_dependency_download() {
  local partial="$1" headers="$2" bytes=0 total='' fraction
  if [[ -f "$partial" ]]; then bytes="$(/usr/bin/stat -f %z "$partial" 2>/dev/null)" || bytes=0; fi
  if [[ -s "$headers" ]]; then total="$(dependency_download_size "$headers")" || total=''; fi
  if [[ "$total" == <-> ]] && (( total > 0 && total <= HOST_ALLOWANCE )); then
    fraction=$(( bytes >= total ? 10000 : bytes * 10000 / total ))
    printf '\r\033[K下载 %d.%02d%%' "$((fraction / 100))" "$((fraction % 100))" >&2
  elif (( bytes > 0 )); then
    printf '\r\033[K已下载 %d 字节' "$bytes" >&2
  else
    printf '\r\033[K正在连接下载来源…' >&2
  fi
}
# 只在交互终端刷新，日志保留结果和原始下载错误。
run_dependency_command() {
  local output="$1" owner_identity worker result=0 partial='' headers='' started=$SECONDS
  local DEPENDENCY_PROGRESS_VISIBLE=0
  shift
  if [[ "${1:-}" == --download ]]; then
    partial="$2"; headers="$3"; shift 3
    if [[ -t 2 && -n "${TERM:-}" && "$TERM" != dumb ]]; then DEPENDENCY_PROGRESS_VISIBLE=1; fi
  fi
  owner_identity="$(LC_ALL=C ps -p "$$" -o lstart= -o command= 2>/dev/null)"
  dependency_command_worker "$$" "$owner_identity" "$output" "$@" &
  worker=$!
  while (( DEPENDENCY_PROGRESS_VISIBLE )) && kill -0 "$worker" 2>/dev/null; do
    render_dependency_download "$partial" "$headers"
    sleep 1
  done
  wait "$worker" || result=$?
  if (( DEPENDENCY_PROGRESS_VISIBLE )); then
    if (( result == 0 )); then
      render_dependency_download "$partial" "$headers"
      printf '\n' >&2
    else
      printf '\r\033[K' >&2
    fi
    DEPENDENCY_PROGRESS_VISIBLE=0
  fi
  if [[ -n "$partial" ]] && (( result == 0 )); then
    printf '依赖下载｜传输结束，用时 %ds，正在核对完整性。\n' "$((SECONDS - started))" >> "$LOG_FILE" || return 1
  fi
  return "$result"
}
# 下载/查询产物封存前，先停止本轮仍存活的短作业。
cleanup_dependency_commands() {
  local pid identity
  [ -n "${RUN_DIR:-}" ] && [ -f "$RUN_DIR/dependency-workers.tsv" ] && [ ! -L "$RUN_DIR/dependency-workers.tsv" ] || return 0
  while IFS=$'\t' read -r pid identity; do
    case "$pid" in ''|*[!0-9]*) continue;; esac
    stop_dependency_tree "$pid" "$identity"
  done < "$RUN_DIR/dependency-workers.tsv"
}
# 只给可重试的网络获取等待退避，校验与参数错误直接停止。
dependency_retry_wait() {
  local seconds="$1" reason="$2"
  log_message '1;33' "$reason；${seconds}秒后继续获取，Ctrl+C可取消。"
  run_dependency_command "$RUN_DIR/dependency-wait.out" sleep "$seconds" || exit "$?"
}
# 用本轮私有副本查询和构建，源工程的模块锁始终不写入。
prepare_module_copy() {
  local source="$1" name="$2" directory="$RUN_DIR/module-manifests/$2"
  [ -f "$source/go.mod" ] || fail "缺少模块清单：$source/go.mod"
  mkdir -p "$directory" || fail '无法创建本轮模块清单目录。'
  cp "$source/go.mod" "$directory/module.mod" || fail '无法复制模块清单。'
  if [ -f "$source/go.sum" ]; then cp "$source/go.sum" "$directory/module.sum" || fail '无法复制模块校验锁。'; fi
  MODULE_MODFILE="$directory/module.mod"
}
# 部署构建不读取工作树的Git状态，避免本机过滤器影响编译。
prepare_dependency_resolver() {
  local source="$PROJECT_DIR/部署/公共组件/依赖版本"
  prepare_module_copy "$source" resolver
  DEPENDENCY_RESOLVER="$RUN_DIR/dependency-versions"
  log_message '0;34' '依赖检查｜准备本轮官方稳定版本解析器；不会修改源码或全局工具。'
  GOROOT= GOWORK=off GOTOOLCHAIN=local GOTELEMETRY=off run_deploy_stage '编译工具版本解析器' "$source" run_dependency_command "$RUN_DIR/dependency-build.out" "$GO_EXECUTABLE" build -buildvcs=false -mod=readonly -modfile="$MODULE_MODFILE" -o "$DEPENDENCY_RESOLVER" . || fail "版本解析器构建失败，详见 $LOG_FILE"
}
# 读取实际稳定版号，拒绝把开发版或预发布输出当作稳定工具。
tool_version() {
  local tool="$1" candidate="$2" info
  case "$tool" in
    go) info="$(GOROOT= GOTOOLCHAIN=local GOTELEMETRY=off "$candidate" version 2>/dev/null)" || return 1; printf '%s\n' "$info" | sed -nE 's/^go version go([0-9]+\.[0-9]+(\.[0-9]+)?)([[:space:]].*)?$/\1/p';;
    fzf) info="$(FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' "$candidate" --version 2>/dev/null)" || return 1; printf '%s\n' "$info" | sed -nE 's/^([0-9]+\.[0-9]+(\.[0-9]+)?)([[:space:]].*)?$/\1/p';;
    cloudflared) info="$("$candidate" --version 2>/dev/null)" || return 1; printf '%s\n' "$info" | sed -nE 's/^cloudflared version ([0-9]+\.[0-9]+(\.[0-9]+)?)([[:space:]].*)?$/\1/p';;
    *) return 1;;
  esac
}
# 编译器最低兼容版本以实际后端模块为准。
minimum_go_version() {
    awk '$1 == "go" {print $2; exit}' "$REPO/代码/项目代码/后端/Go/go.mod"
}
# 引导和离线动作尚未准备外部版本解析器，直接比较稳定数字版本。
version_meets_numeric_floor() {
    [[ "$1" =~ '^[0-9]+\.[0-9]+(\.[0-9]+)?$' && "$2" =~ '^[0-9]+\.[0-9]+(\.[0-9]+)?$' ]] || return 1
    awk -v installed="$1" -v minimum="$2" 'BEGIN {
        split(installed, actual, ".")
        split(minimum, required, ".")
        for (i = 1; i <= 3; i++)
            if (actual[i]+0 != required[i]+0) exit !(actual[i]+0 > required[i]+0)
        exit 0
    }'
}
# 显式配置优先。否则读取本机稳定入口和受管目录，版本由可执行文件报告。
read_go_candidates() {
    local explicit="${JOBS_IM_GO:-}"
    if [[ -n "$explicit" ]]; then
        [[ "$explicit" == /* ]] || explicit="$REPO/$explicit"
        go_candidates=("$explicit")
        return 0
    fi
    go_candidates=(
        "$(command -v go 2>/dev/null || true)"
        /opt/homebrew/opt/go/bin/go /usr/local/opt/go/bin/go
        "$HOME/Library/Application Support/JobsIM/Toolchains"/go*/go/bin/go(N)
        "$HOME/Library/Caches/JobsIM/Toolchains"/go*/go/bin/go(N)
        "$HOME/Library/Application Support/JobsIM/Toolchains"/Go/go*/*/go/bin/go(N)
    )
}
# 比较器用退出码区分旧版本与非法输入，不把旧版当解析器故障。
tool_at_least() {
  local installed="$1" target="$2" result code
  if result="$("$DEPENDENCY_RESOLVER" --compare "$installed" --at-least "$target" 2>> "$LOG_FILE")"; then
    [ "$result" = 1 ] || fail '版本比较器返回异常。'
    return 0
  else
    code=$?
    if [ "$code" = 1 ] && [ "$result" = 0 ]; then return 1; fi
    fail '无法可靠比较工具版本，停止部署。'
  fi
}
# 只有当前功能与实际稳定版本同时达标，候选工具才可复用。
tool_meets_version() {
  local tool="$1" candidate="$2" target="$3" version
  tool_healthy "$tool" "$candidate" || return 1
  case "$candidate" in "$PROJECT_ENV_DIR"/Tools/*)
    local cache_root="${candidate%/*}"
    [ "$tool" != go ] || cache_root="${candidate%/go/bin/go}"
    [ -f "$cache_root/executable.sha256" ] && [ "$(cat "$cache_root/executable.sha256")" = "$(hash_file "$candidate")" ] || return 1;;
  esac
  version="$(tool_version "$tool" "$candidate")" || return 1
  [ -n "$version" ] && tool_at_least "$version" "$target"
}
# 每次正常部署重新查官方稳定发行版，只有临时网络失败持续重试。
resolve_latest_asset() {
  local tool="$1" row code delay=1 expected_url
  local -a arguments
  arguments=(--tool "$tool" --os "$PLATFORM_OS" --arch "$PLATFORM_ARCH" --locked-manifest "$PROJECT_DIR/部署/deploy-tools.lock.tsv")
  if [[ "$tool" == go ]]; then
    local minimum="$(minimum_go_version)"
    [[ "$minimum" =~ '^[0-9]+\.[0-9]+(\.[0-9]+)?$' ]] || fail '后端 go.mod 缺少有效的 Go 最低版本。'
    arguments+=(--minimum-go "$minimum")
  fi
  while :; do
    if run_dependency_command "$RUN_DIR/dependency-latest-$tool.tsv" "$DEPENDENCY_RESOLVER" "${arguments[@]}"; then row="$(cat "$RUN_DIR/dependency-latest-$tool.tsv")"; break; else code=$?; fi
    [ "$code" -lt 128 ] || exit "$code"
    [ "$code" = 75 ] || fail "官方${tool}版本或摘要无法确认，停止部署；详见日志。"
    dependency_retry_wait "$delay" "官方${tool}版本查询暂未完成"
    [ "$delay" -ge 15 ] || delay=$((delay * 2)); [ "$delay" -le 15 ] || delay=15
  done
  [ "$(printf '%s\n' "$row" | awk -F '\t' 'NF==8{n++} END{print n+0}')" = 1 ] && [ "$(printf '%s\n' "$row" | wc -l | tr -d ' ')" = 1 ] || fail '官方版本解析行格式不完整。'
  IFS=$'\t' read -r RESOLVED_TOOL RESOLVED_OS RESOLVED_ARCH RESOLVED_VERSION RESOLVED_FILENAME RESOLVED_SHA RESOLVED_URL RESOLVED_KIND <<RESOLVED_ASSET
$row
RESOLVED_ASSET
  [ "$RESOLVED_TOOL/$RESOLVED_OS/$RESOLVED_ARCH" = "$tool/$PLATFORM_OS/$PLATFORM_ARCH" ] || fail '官方版本平台或架构与本机不符。'
  printf '%s\n' "$RESOLVED_VERSION" | grep -Eq '^[0-9]+\.[0-9]+(\.[0-9]+)?$' || fail '官方版本不是稳定数字版本。'
  if [ "$RESOLVED_KIND" = unsupported ]; then
    [ "$RESOLVED_FILENAME/$RESOLVED_SHA/$RESOLVED_URL" = '-/-/-' ] || fail '不支持的平台资产返回格式异常。'
  else
    case "$RESOLVED_KIND" in tar.gz|tgz|binary) ;; tar.xz) [[ "$tool" == node ]] || fail '仅Node支持官方tar.xz归档。';; *) fail '官方资产归档类型与本Shell平台不符。';; esac
    printf '%s\n' "$RESOLVED_SHA" | grep -Eq '^[a-fA-F0-9]{64}$' || fail '官方资产缺少可信SHA256。'
    case "$RESOLVED_FILENAME" in ''|*/*|*\\*|*:*|.|..) fail '官方资产文件名无效。';; esac
    case "$tool" in go) expected_url="https://go.dev/dl/$RESOLVED_FILENAME";; fzf) expected_url="https://github.com/junegunn/fzf/releases/download/v$RESOLVED_VERSION/$RESOLVED_FILENAME";; cloudflared) expected_url="https://github.com/cloudflare/cloudflared/releases/download/$RESOLVED_VERSION/$RESOLVED_FILENAME";; node) expected_url="https://nodejs.org/dist/v$RESOLVED_VERSION/$RESOLVED_FILENAME";; nats-server) expected_url="https://github.com/nats-io/nats-server/releases/download/v$RESOLVED_VERSION/$RESOLVED_FILENAME";; *) fail '未知工具资产来源，拒绝采用。';; esac
    [ "$RESOLVED_URL" = "$expected_url" ] || fail '官方资产来源与稳定版本不匹配。'
  fi
  RESOLVED_ROW="$row"
}
# 从显式、PATH与所有版本缓存择新；不覆盖显式文件或系统公共工具。
resolve_latest_tool() {
  local tool="$1" explicit='' initial='' candidate version current_version best='' best_version='' directory relative target row kind
  local -a go_candidates
  resolve_latest_asset "$tool"
  target="$RESOLVED_VERSION"; row="$RESOLVED_ROW"; kind="$RESOLVED_KIND"
  case "$tool" in
    go) explicit="${JOBS_IM_GO:-}"; initial="${GO_EXECUTABLE:-}"; directory=Go; relative=go/bin/go; read_go_candidates;;
    fzf) explicit="${WB_FZF_BIN:-}"; initial="${FZF_EXECUTABLE:-}"; directory=Fzf; relative=fzf;;
    cloudflared) explicit="${WB_CLOUDFLARED_BIN:-}"; initial="${CLOUDFLARED_EXECUTABLE:-}"; directory=Cloudflared; relative=cloudflared;;
  esac
  [ -n "$initial" ] || initial="$(command -v "$tool" 2>/dev/null || true)"
  current_version="$(tool_version "$tool" "$initial" 2>/dev/null || true)"
  log_message '0;34' "工具版本｜$tool｜当前 ${current_version:-未安装或不可识别}｜官方稳定目标 $target"
  if [ -n "$explicit" ]; then
    case "$explicit" in /*) ;; *) explicit="$PROJECT_DIR/$explicit";; esac
    tool_meets_version "$tool" "$explicit" "$target" || fail "显式${tool}未达到官方稳定目标${target}或功能不兼容；请更新显式配置，原文件保留。"
    best="$explicit"
  else
    [ "$kind" != unsupported ] || fail "官方${tool} ${target}未提供$PLATFORM_OS/${PLATFORM_ARCH}成品；仅可显式指定匹配的原生新版工具。"
    for candidate in "$initial" "$(command -v "$tool" 2>/dev/null || true)" "${go_candidates[@]}" "$ENV_ROOT/$directory"/*/"$PLATFORM_LABEL-$PLATFORM_ARCH/$relative" "$PROJECT_ENV_DIR/Tools/$directory"/*/"$PLATFORM_LABEL-$PLATFORM_ARCH/$relative"; do
      tool_meets_version "$tool" "$candidate" "$target" || continue
      version="$(tool_version "$tool" "$candidate")"
      if [ -z "$best" ] || tool_at_least "$version" "$best_version"; then best="$candidate"; best_version="$version"; fi
    done
    if [ -z "$best" ]; then install_cached_tool "$tool" "$row"; best="$TOOL_RESULT"; fi
    tool_meets_version "$tool" "$best" "$target" || fail "${tool}采用版本复检未达到官方目标，停止部署。"
  fi
  version="$(tool_version "$tool" "$best")"
  log_message '0;34' "采用工具｜$tool $version｜$best"
  case "$tool" in go) GO_EXECUTABLE="$best";; fzf) FZF_EXECUTABLE="$best";; cloudflared) CLOUDFLARED_EXECUTABLE="$best";; esac
}
# 菜单引导完成后，最终构建与运行统一采用重新核验的稳定版本。
prepare_latest_tools() {
  resolve_latest_tool go
  resolve_latest_tool fzf
  # cloudflared在本机健康后按显式公开请求单独准备，失败不终止本机服务。
}
# 仅报告当前模块路径可更新版本，不升级业务库或发现换路径的新主版本。
check_module_updates() {
  local name="$1" source="$2" code output="$RUN_DIR/module-updates-$1.txt" seconds="${WB_DEPENDENCY_CHECK_TIMEOUT_SECONDS:-30}"
  case "$seconds" in ''|*[!0-9]*) fail 'WB_DEPENDENCY_CHECK_TIMEOUT_SECONDS须为1..300秒。';; esac
  [ "$seconds" -ge 1 ] && [ "$seconds" -le 300 ] || fail '业务依赖检查超时须为1..300秒。'
  prepare_module_copy "$source" "$name-check"
  log_message '0;34' "业务依赖检查｜$name｜最多${seconds}秒，仅检查当前模块路径；源码依赖锁保持不变。"
  if (configure_go_module_source && GOROOT= run_deploy_stage "检查 $name 依赖" "$source" run_dependency_command "$output" "$DEPENDENCY_RESOLVER" --module-report --go-bin "$GO_EXECUTABLE" --module-dir "$source" --modfile "$MODULE_MODFILE" --timeout-seconds "$seconds"); then
    if [ -s "$output" ]; then
      log_message '1;33' "业务库可更新｜$name｜需单独升级与回归："
      awk -F '\t' 'NF==3{printf "%s %s -> %s\n",$1,$2,$3}' "$output" | tee -a "$LOG_FILE"
    else log_message '0;34' "业务依赖检查完成｜${name}当前模块路径未报告更新；未检查换路径的新主版本。"; fi
  else
    code=$?
    [ "$code" = 3 ] || fail "业务依赖检查的参数、路径或源码锁校验失败（$name，退出码$code）；停止核对。" "$code"
    log_message '1;33' "业务依赖检查未完成或超时｜$name｜按现有锁构建，不视为已确认最新；详见日志。"
  fi
}
# 后端和二维码各自独立检查，客户端工具链不在本部署中暗中升级。
check_business_dependencies() {
  check_module_updates backend "$PROJECT_DIR/代码/项目代码/后端/Go"
  if [[ "${DEPLOY_MODE:-}" != local || "${LOCAL_ACCESS:-private}" != private ]]; then
    check_module_updates qr "$PROJECT_DIR/部署/公共组件/地址二维码"
  fi
}

# 对实际调用的工具执行最小版本和必要参数健康检查。
tool_healthy() {
  local tool="$1" candidate="$2" info minimum
  [ -n "$candidate" ] && [ -x "$candidate" ] || return 1
  case "$tool" in
    go)
      info="$(tool_version go "$candidate")" || return 1
      minimum="$(minimum_go_version)" || return 1
      version_meets_numeric_floor "$info" "$minimum";;
    fzf) FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' "$candidate" --version >/dev/null 2>&1 && FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' "$candidate" --help 2>/dev/null | grep -- '--expect' >/dev/null &&
      printf 'jobsim-selector-probe\n' | FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' "$candidate" --no-height --bind='ctrl-c:print(__jobsim_interrupt)+accept' --filter=jobsim-selector-probe >/dev/null 2>&1;;
    cloudflared)
      "$candidate" --version >/dev/null 2>&1 || return 1
      info="$("$candidate" tunnel --help 2>/dev/null)" || return 1
      [[ "$info" == *--url* && "$info" == *--config* && "$info" == *--protocol* && "$info" == *--no-autoupdate* &&
         "$info" == *--origin-ca-pool* && "$info" == *--origin-server-name* ]];;
    *) return 1;;
  esac
}
# 选择模式前只读复用健康fzf；缺失时放本次会话，不改旧部署清单。
prepare_fzf() {
  local candidate="${WB_FZF_BIN:-$(command -v fzf 2>/dev/null || true)}" previous_env="$PROJECT_ENV_DIR" project_id
  if tool_healthy fzf "$candidate"; then FZF_EXECUTABLE="$candidate"; return 0; fi
  project_id="$(printf '%s' "$PROJECT_DIR" | cksum | awk '{print $1}')"
  for candidate in "$ENV_ROOT/Projects/JobsIM/$project_id"/Tools/Fzf/*/"$PLATFORM_LABEL-$PLATFORM_ARCH"/fzf; do
    if tool_healthy fzf "$candidate"; then FZF_EXECUTABLE="$candidate"; return 0; fi
  done
  PROJECT_ENV_DIR="$RUN_DIR/bootstrap-environment"
  install_cached_tool fzf
  FZF_EXECUTABLE="$TOOL_RESULT"
  PROJECT_ENV_DIR="$previous_env"
}
# 发现可用Go，显式配置错误时不擅自更换到其它版本。
prepare_go() {
  local candidate minimum
  local -a go_candidates
  minimum="$(minimum_go_version)"
  [[ "$minimum" =~ '^[0-9]+\.[0-9]+(\.[0-9]+)?$' ]] || fail '后端 go.mod 缺少有效的 Go 最低版本。'
  read_go_candidates
  for candidate in "${go_candidates[@]}"; do
    if tool_healthy go "$candidate"; then GO_EXECUTABLE="$candidate"; return 0; fi
  done
  [[ -z "${JOBS_IM_GO:-}" ]] || fail "JOBS_IM_GO 指定的工具不可用，或低于后端 go.mod 要求的 Go $minimum。"
  install_cached_tool go; GO_EXECUTABLE="$TOOL_RESULT"
}
# 为本地模式复用健康cloudflared，缺失时校验安装锁定版本。

# 输出纯文本审计并只给实际终端加颜色，不改调用方或系统配置。
log_message() {
    local style="$1" message="$2" color=0
    jobsim_display_color && color=1
    printf '%s\n' "$message" | jobsim_display_text "$color" "$style" "${LOG_FILE:-/dev/null}"
}
# 串行输出真实构建内容和计时，只有完整行之间才能重绘。
render_deploy_stage() (
    local started="$1" chunk read_result elapsed last=-1 visible=0 line_start=1
    trap - EXIT ZERR
    trap '(( ! visible )) || printf "\r\033[K"' EXIT
    trap 'exit 129' HUP
    trap 'exit 130' INT
    trap 'exit 143' TERM
    while :; do
        if sysread -t 1 chunk; then
            if (( visible )); then
                printf '\r\033[K'
                visible=0
            fi
            printf '%s' "$chunk" || return 1
            if [[ "$chunk" == *$'\n' ]]; then line_start=1; else line_start=0; fi
        else
            read_result=$?
            (( read_result == 4 )) || break
            (( line_start )) || continue
            elapsed=$((SECONDS-started))
            (( elapsed != last )) || continue
            if (( COLUMNS > 0 && COLUMNS < 24 )); then
                printf '\r\033[K%ds' "$elapsed" || return 1
            else
                printf '\r\033[K进行中，已用 %d 秒' "$elapsed" || return 1
            fi
            visible=1
            last="$elapsed"
        fi
    done
    # 补齐末尾未换行的输出，让阶段结果从下一行开始。
    if (( ! line_start )); then printf '\n'; fi
    return 0
)
# 交互终端显示实时计时，审计日志只写起止并保留构建原退出码。
run_deploy_stage() {
    setopt localoptions pipefail
    local label="$1" directory="$2" started=$SECONDS result=0 elapsed
    shift 2
    log_message '1;31' "部署阶段｜$label｜开始"
    if [[ -t 0 && -t 1 && -t 2 && -n "${TERM:-}" && "${TERM:-}" != dumb &&
          -z "${NO_COLOR+x}" && "${PLAIN_OUTPUT:-0}" != 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]] &&
          zmodload -F zsh/system b:sysread; then
        (cd -- "$directory" && "$@") 2>&1 | render_deploy_stage "$started" || result="${pipestatus[1]}"
    else
        (cd -- "$directory" && "$@") || result=$?
    fi
    elapsed=$((SECONDS-started))
    if (( result == 0 )); then
        log_message '0;32' "部署阶段｜$label｜完成，用时 $elapsed 秒"
    else
        log_message '1;31' "部署阶段｜$label｜退出码 $result，用时 $elapsed 秒"
    fi
    return "$result"
}
# 工具准备失败立即退出，既有实例不被当作新部署成功。
fail() { log_message '1;31' "$1"; exit "${2:-2}"; }
# 模块获取继承当前进程的显式策略，不写Go全局环境。
configure_go_module_source() { return 0; }
# 交互后的工具与诊断仅放本轮机器私有会话，默认实例和源码不写入引导缓存。
prepare_session_context() {
    [[ -z "$RUN_DIR" ]] || return 0
    local base="${TMPDIR:-/tmp/}"
    RUN_DIR="$(mktemp -d "${base%/}/JobsIM-deploy-session.XXXXXX")"
    RUN_DIR="${RUN_DIR:A}"
    LOG_FILE="$RUN_DIR/deploy.log"; : > "$LOG_FILE"
    PROJECT_DIR="$REPO"; ENV_ROOT="$HOME/Library/Application Support/JobsIM/Toolchains"
    PROJECT_ENV_DIR="$RUN_DIR/bootstrap-environment"
    PLATFORM_OS=darwin; PLATFORM_LABEL=MacOS
    case "$(uname -m)" in arm64) PLATFORM_ARCH=arm64;; x86_64) PLATFORM_ARCH=amd64;; *) fail '当前架构无可验证工具路线。';; esac
    WB_FZF_BIN="${JOBS_IM_FZF_BIN:-}"
    WB_CLOUDFLARED_BIN="${JOBS_IM_CLOUDFLARED_BIN:-}"
    WB_DEPENDENCY_CHECK_TIMEOUT_SECONDS="${JOBS_IM_DEPENDENCY_CHECK_TIMEOUT_SECONDS:-30}"
    print "本轮工具检查与诊断：$RUN_DIR"
}
# 选择器自动发现健康候选，缺失才按可验证锁引导到本轮目录。
prepare_selector() {
    prepare_session_context
    prepare_fzf
}
# 只取 Mac 的 Wi-Fi 私有 IPv4，避免选中 VPN、回环或公网接口。
wifi_lan_ip() {
    local interface ip
    interface="$(LC_ALL=C /usr/sbin/networksetup -listallhardwareports | /usr/bin/awk '/^Hardware Port: Wi-Fi$/ { getline; print $2; exit }')" || return 2
    [[ "$interface" =~ '^en[0-9]+$' ]] || return 2
    ip="$(/usr/sbin/ipconfig getifaddr "$interface")" || return 2
    print -r -- "$ip" | /usr/bin/awk -F. '
        NF == 4 && $0 ~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/ &&
        $2 <= 255 && $3 <= 255 && $4 <= 255 &&
        ($1 == 10 || ($1 == 172 && $2 >= 16 && $2 <= 31) || ($1 == 192 && $2 == 168)) {
            print; valid = 1
        }
        END { if (!valid) exit 2 }
    '
}
# 首屏和模式确认均在接管旧服务之前，取消不会停止既有实例。
select_im_mode() {
    prepare_selector
    NGROK_CA_SHARE=""
    pick_operation '部署模式' '↑/↓选择、回车确认；Esc取消。' $'local\t本地调试（同一 Wi-Fi 真机）' $'server\t正式上线（正式 HTTPS）' || return $?
    DEPLOY_MODE="$SELECTED_OPERATION"
    if [[ "$DEPLOY_MODE" == local ]]; then
        LOCAL_ACCESS=lan
        PUBLIC_HOST="$(wifi_lan_ip)" || { print -u2 '未获取 Mac Wi-Fi 的私有 IPv4，请先让手机和 Mac 接入同一 Wi-Fi 网络。'; return 2; }
        JOBS_IM_PUBLIC_URL="https://$PUBLIC_HOST:$HTTPS_PORT"
        log_message '0' '同一 Wi-Fi 真机调试只开放实例 HTTPS 网关。健康检查通过后显示手机设置。'
        pick_operation '本地证书交付' '默认使用局域网及设备文件传输；Esc取消部署。' $'lan\t局域网和设备文件传输' $'ngrok\t另行确认 ngrok 临时分享公开 CA' || return $?
        if [[ "$SELECTED_OPERATION" == ngrok ]]; then
            local answer
            jobs_prompt_print 'ngrok 仅公开本轮 CA 证书，最长 10 分钟，须核对完整 SHA256。按回车确认公开，其它输入或输入结束保留局域网交付：'
            if IFS= read -r answer && [[ -z "$answer" ]]; then NGROK_CA_SHARE=1; fi
        fi
    elif [[ "$DEPLOY_MODE" == server ]]; then
        local server_url="${JOBS_IM_PUBLIC_URL:-}"
        if [[ -z "$server_url" ]]; then jobs_prompt_print '服务器HTTPS origin（例如https://chat.example.com，无路径；空输入取消）：'; IFS= read -r server_url || return 130; fi
        [[ "$server_url" =~ '^https://[A-Za-z0-9][A-Za-z0-9.-]*(:[1-9][0-9]{0,4})?/?$' ]] || { print -u2 '服务器模式必须提供明确HTTPS origin。'; return 2; }
        JOBS_IM_PUBLIC_URL="${server_url%/}"
        local authority="${JOBS_IM_PUBLIC_URL#https://}"
        PUBLIC_HOST="${authority%%:*}"
        if [[ "$authority" == *:* ]] && (( ${authority##*:} > 65535 )); then
            print -u2 '正式 HTTPS 端口超过 65535。'
            return 2
        fi
        case "${PUBLIC_HOST:l}" in localhost|127.*|0.0.0.0) print -u2 '正式上线需要可达的服务器地址。'; return 2 ;; esac
        if [[ "$STATE" == "$DEFAULT_INSTANCE_STATE" ]]; then STATE="$STATE-server"; fi
        log_message '0' "正式上线实例目录：$STATE"
        print '服务器模式使用正式反向代理和证书，须核验外部 HTTPS 信任链及实例身份。'
    else
        return 2
    fi
}

# 用同一进程的 PATH 验证 Node 与 npm，避免通过旧 Cellar 路径固定工具。
native_node_version() {
    local candidate="$1" version bin="${1:h}"
    [[ -x "$candidate" && -x "$bin/npm" ]] || return 1
    version="$("$candidate" --version 2>/dev/null)" || return 1
    [[ "$version" =~ '^v[0-9]+\.[0-9]+\.[0-9]+$' ]] || return 1
    PATH="$bin:$PATH" "$bin/npm" --version >/dev/null 2>&1 || return 1
    print -r -- "${version#v}"
}
select_native_node() {
    local target="$1" candidate version engine minimum toolchains="${ENV_ROOT:-$HOME/Library/Application Support/JobsIM/Toolchains}"
    local -a candidates
    NODE_NATIVE_PATH=""; NODE_NATIVE_VERSION=0.0.0
    if [[ -z "$target" ]]; then
        require_web_source || return $?
        engine="$(/usr/bin/plutil -extract engines.node raw -o - "$WEB_SOURCE/package.json")" || return 2
        [[ "$engine" =~ '^[[:space:]]*>=[[:space:]]*([0-9]+\.[0-9]+\.[0-9]+)[[:space:]]*$' ]] ||
            { print -u2 'Web package.json 缺少可验证的 Node 最低版本。'; return 2; }
        minimum="$match[1]"
    fi
    if [[ -n "${JOBS_IM_NODE:-}" ]]; then
        candidates=("$JOBS_IM_NODE")
    else
        candidates=("$(command -v node || true)"
            "$toolchains"/node-*/bin/node(N)
            /opt/homebrew/opt/node/bin/node /usr/local/opt/node/bin/node)
    fi
    for candidate in "${candidates[@]}"; do
        [[ -n "$candidate" ]] || continue
        candidate="${candidate:a}"
        version="$(native_node_version "$candidate")" || continue
        if [[ -n "$minimum" ]]; then
            version_meets_numeric_floor "$version" "$minimum" || continue
        fi
        if [[ -z "$NODE_NATIVE_PATH" ]]; then NODE_NATIVE_PATH="$candidate"; NODE_NATIVE_VERSION="$version"; fi
        if [[ -z "$target" ]] || tool_at_least "$version" "$target"; then
            NODE_NATIVE_PATH="$candidate"; NODE_NATIVE_VERSION="$version"
            return 0
        fi
    done
    return 0
}
# 在相同支持主版本内核对数据库目标，绝不在部署中跨major升级既有集群。
verify_native_tool_targets() {
    local tool candidate current target latest row kind cache archive extraction selected name
    for tool in node nats-server postgres; do
        resolve_latest_asset "$tool"
        latest="$RESOLVED_VERSION"; target="$latest"; row="$RESOLVED_ROW"; kind="$RESOLVED_KIND"
        case "$tool" in
            node) select_native_node "$target"; candidate="$NODE_NATIVE_PATH"; current="$NODE_NATIVE_VERSION" ;;
            nats-server) candidate="$NATS_BIN"; current="$("$candidate" --version 2>/dev/null | sed -nE 's/.*v([0-9]+\.[0-9]+\.[0-9]+).*/\1/p')" || current=0.0.0 ;;
            postgres) candidate="$PG_BIN/pg_ctl"; current="$("$candidate" --version 2>/dev/null | sed -nE 's/.* ([0-9]+\.[0-9]+).*/\1/p')"; target="$(print -r -- "$row" | cut -f4)" ;;
        esac
        [[ -n "$current" ]] || fail "无法核验当前${tool}版本。"
        if [[ "$tool" == postgres && "${latest%%.*}" != "${current%%.*}" ]]; then
            print "数据库官方最新=$latest；当前受支持主版本=${current%%.*}，现有集群不跨主版本自动升级，兼容补丁目标须单独核对。"
            [[ "${current%%.*}" == 18 ]] || fail 'JobsIM当前部署仅支持既有PG18配套工具；不会把其他major当已适配。'
            continue
        fi
        print "工具核验：$tool；实际=$current；官方目标=$target；时间=$(date -u +%Y-%m-%dT%H:%M:%SZ)；位置=$candidate"
        if tool_at_least "$current" "$target"; then
            if [[ "$tool" == node ]]; then export PATH="${candidate:h}:$PATH"; fi
            continue
        fi
        [[ "$tool" != postgres && "$kind" != unsupported ]] || fail "当前${tool}未达官方目标；缺可验证本平台原生包时须由操作者提供健康候选，不改既有数据库。"
        case "$tool" in node) [[ -z "${JOBS_IM_NODE:-}" ]] || fail '显式 Node 或配套 npm 不可用，或 Node 版本未达标。';; nats-server) [[ -z "${JOBS_IM_NATS_BIN:-}" ]] || fail '显式NATS过旧，保留原文件。';; esac
        cache="$PROJECT_ENV_DIR/Tools/$tool/$target/$PLATFORM_OS-$PLATFORM_ARCH"
        [[ ! -e "$cache" && ! -L "$cache" ]] || fail '目标工具缓存已存在但未通过健康验证，保留不覆盖。'
        mkdir -p "${cache:h}"
        extraction="$(mktemp -d "$RUN_DIR/native-tool.XXXXXX")"
        archive="$extraction/archive"
        download_verified "$RESOLVED_URL" "$archive" "$RESOLVED_SHA" || return $?
        mkdir "$extraction/unpacked"
        local expanded_bytes
        if [[ "$kind" == tar.xz ]]; then
            expanded_bytes="$(/usr/bin/tar -xOf "$archive" | wc -c | tr -d ' ')" || return $?
        else
            expanded_bytes="$(/usr/bin/gzip -dc "$archive" | wc -c | tr -d ' ')" || return $?
        fi
        require_host_space "$expanded_bytes" "$extraction/unpacked" || return $?
        /usr/bin/tar -xf "$archive" -C "$extraction/unpacked" || return $?
        local -a tools
        if [[ "$tool" == node ]]; then tools=("$extraction/unpacked"/node-*/bin/node(N)); else tools=("$extraction/unpacked"/nats-server-*/nats-server(N)); fi
        (( ${#tools} == 1 )) || fail '原生归档没有唯一匹配的工具。'
        selected="${tools[1]}"
        if [[ "$tool" == node ]]; then native_node_version "$selected" || fail '新 Node 或配套 npm 不可运行。'
        else "$selected" --version || fail '新工具不可运行，不采用其他架构。'; fi
        mv -- "$extraction/unpacked" "$cache"
        selected="$cache/${selected#$extraction/unpacked/}"
        if [[ "$tool" == node ]]; then export PATH="${selected:h}:$PATH"; else NATS_BIN="$selected"; fi
    done
}
# 只有选择模式后才查询官方稳定目标；业务锁文件以只读副本检查。
prepare_im_tools() {
    prepare_go
    prepare_dependency_resolver
    prepare_latest_tools
    GO_TOOL="$GO_EXECUTABLE"
    PREPARING_TOOLS=1
    JOBS_IM_GO="$GO_TOOL"
    find_tools
    verify_native_tool_targets || return $?
    PREPARING_TOOLS=0
    check_business_dependencies
}
# 撤销入口亲自移动走的临时顶层条目，不忘记仍存在的对象。
origin_forget_removed() {
    local relative="$1" next
    [[ ! -e "$STATE/$relative" && ! -L "$STATE/$relative" ]] || return 2
    next="$(mktemp "$STATE/.Deployment/.resources.XXXXXX")"
    awk -F '\t' -v name="$relative" '$2!=name' "$STATE/.Deployment/resources.tsv" > "$next"
    mv -- "$next" "$STATE/.Deployment/resources.tsv"
}
# 仅为本次cloudflared清除继承的Tunnel配置，CA校验始终开启。
run_im_quick_client() {
    local name
    for name in ${(f)"$(env | sed -n 's/^\(TUNNEL_[A-Za-z0-9_]*\)=.*/\1/p')"}; do unset "$name"; done
    exec "$CLOUDFLARED_EXECUTABLE" tunnel --config "$RUN_DIR/quick-empty.yml" --no-autoupdate --protocol http2 --url "https://$PUBLIC_HOST:$HTTPS_PORT" --origin-ca-pool "$STATE/TLS/ca.crt" --origin-server-name "$PUBLIC_HOST"
}
# 严格本机健康后建Quick，等实际网址后再重启本轮Go绑定正确的BFF Origin。
start_im_tunnel() {
    [[ "$DEPLOY_MODE" == local && "$LOCAL_ACCESS" == quick ]] || return 0
    print '{}' > "$RUN_DIR/quick-empty.yml"
    run_im_quick_client > "$RUN_DIR/tunnel.log" 2>&1 &
    TUNNEL_PID=$!
    local identity_attempt=0
    while [[ "$(ps -ww -p "$TUNNEL_PID" -o command= 2>/dev/null || true)" != *"$CLOUDFLARED_EXECUTABLE"* && $identity_attempt -lt 20 ]]; do sleep .05; (( identity_attempt+=1 )); done
    print "$TUNNEL_PID" > "$STATE/Processes/tunnel.pid"
    LC_ALL=C ps -p "$TUNNEL_PID" -o lstart= > "$STATE/Processes/tunnel.start"
    ps -ww -p "$TUNNEL_PID" -o command= > "$STATE/Processes/tunnel.command"
    local tries=0 timeout="${JOBS_IM_TUNNEL_START_TIMEOUT:-45}" address=""
    [[ "$timeout" =~ '^[1-9][0-9]{0,2}$' ]] && (( timeout <= 600 )) || return 2
    while (( tries < timeout * 2 )); do
        kill -0 "$TUNNEL_PID" 2>/dev/null || { print -u2 'Quick进程已退出，公网未就绪。'; return 2; }
        address="$(grep -Eo 'https://[a-zA-Z0-9-]+\.trycloudflare\.com' "$RUN_DIR/tunnel.log" | tail -1 || true)"
        [[ -z "$address" ]] || { PUBLIC_URL="$address"; break; }
        sleep .5; (( tries+=1 ))
    done
    [[ -n "$address" && "$PUBLIC_URL" == "$address" ]] || { print -u2 'Quick网址获取超时，未报告公网成功。'; return 2; }
    stop_backend || return $?
    launch_im_backend "$PUBLIC_URL" || return $?
    verify_public_origin "$PUBLIC_URL" || return $?
    log_message '1;31' "本轮临时公网 HTTPS 地址：$PUBLIC_URL:443"
}
# 只停止本轮登记且启动身份和完整命令相符的隧道。
stop_tunnel() {
    [[ -f "$STATE/Processes/tunnel.pid" ]] || return 0
    local pid="$(cat "$STATE/Processes/tunnel.pid")" started command
    [[ "$pid" == <-> ]] || return 2
    process_live "$pid" || return 0
    started="$(LC_ALL=C ps -p "$pid" -o lstart= 2>/dev/null || true)"
    command="$(ps -ww -p "$pid" -o command= 2>/dev/null || true)"
    [[ -n "$started" && "$started" == "$(cat "$STATE/Processes/tunnel.start")" && "$command" == "$(cat "$STATE/Processes/tunnel.command")" && "$command" == *"--origin-ca-pool $STATE/TLS/ca.crt"* ]] || { print -u2 '隧道PID身份不符，保留进程。'; return 2; }
    kill -TERM "$pid"
    local attempts=0
    while process_live "$pid" && (( attempts < 50 )); do sleep .1; (( attempts+=1 )); done
    ! process_live "$pid" || return 2
}
# 通过本机解析覆盖验证证书真实SAN，不要求正式域名证书包含127.0.0.1。
local_api_json() {
    local route="$1" timeout="${2:-5}"
    local origin_ip=127.0.0.1
    [[ "${LOCAL_ACCESS:-private}" != lan && "${LOCAL_ACCESS:-private}" != quick ]] || origin_ip="$PUBLIC_HOST"
    curl --noproxy '*' --fail --silent --show-error --cacert "$STATE/TLS/ca.crt" --resolve "$PUBLIC_HOST:$HTTPS_PORT:$origin_ip" --max-time "$timeout" "${@:3}" "https://$PUBLIC_HOST:$HTTPS_PORT$route"
}
# 用真实部署URL启动同一个Go候选，身份、PG与NATS均不重新初始化。
launch_im_backend() {
    local url="$1" ready=0 count=0 pid
    local listen_ip=127.0.0.1 certificate="$STATE/TLS/server.crt"
    local lan_connection_file='' ngrok_share='' ngrok_token=''
    local host_chat_config="${JOBS_IM_HOST_CHAT_CONFIG:-}"
    local -a host_chat_flags=()
    if [[ "$ACTION" == host-run ]]; then
        host_chat_config=''
        host_chat_flags=(--host-chat-debug)
    fi
    if [[ "${LOCAL_ACCESS:-private}" == lan || "${LOCAL_ACCESS:-private}" == quick ]]; then
        [[ -n "${LAN_CERT:-}" && "$(wifi_lan_ip)" == "$PUBLIC_HOST" ]] || { print -u2 'Wi-Fi 地址已变更或局域网证书缺失，请重新选择真机联调。'; return 2; }
        listen_ip="$PUBLIC_HOST"
        certificate="$LAN_CERT"
        if [[ "$LOCAL_ACCESS" == lan ]]; then
            lan_connection_file="$RUN_DIR/phone-connection.json"
            ngrok_share="${NGROK_CA_SHARE:-}"
            if [[ "$ngrok_share" == 1 ]]; then ngrok_token="${NGROK_SHARE_TOKEN:-}"; fi
        fi
    fi
    local web="$WEB_RUNTIME/site"
    local -a registration_flags=()
    if [[ "$DEPLOY_MODE" == local && "${LOCAL_ACCESS:-private}" != quick ]]; then
        registration_flags=(--local-test-registration)
    fi
    NGROK_AUTHTOKEN="$ngrok_token" JOBS_IM_NGROK_CA_SHARE="$ngrok_share" JOBS_IM_LAN_CONNECTION_FILE="$lan_connection_file" JOBS_IM_HOST_CHAT_CONFIG="$host_chat_config" JOBS_IM_JOURNAL_DATABASE_URL="$JOBS_IM_JOURNAL_DATABASE_URL" JOBS_IM_PUBLIC_URL="$url" "$STATE/Bin/JobsIMd" --service all --addr "$listen_ip:$HTTPS_PORT" --internal-base-port "$ROLE_PORT" --state-dir "$STATE/Application" --tls-cert "$certificate" --tls-key "$STATE/TLS/server.key" --web-dir "$web" "${registration_flags[@]}" "${host_chat_flags[@]}" > "$STATE/Logs/server.log" 2>&1 &
    pid=$!; SERVER_PID="$pid"
    print "$pid" > "$STATE/Processes/server.pid"
    LC_ALL=C ps -p "$pid" -o lstart= > "$STATE/Processes/server.start"
    while (( count < 60 )); do
        if local_api_json /api/health 1 >/dev/null 2>&1; then ready=1; break; fi
        kill -0 "$pid" 2>/dev/null || break
        sleep .5; (( count+=1 ))
    done
    (( ready == 1 )) || { print -u2 "本次服务未通过严格TLS健康，见$STATE/Logs/server.log"; return 2; }
}
im_qr_available() {
    [[ "${DEPLOY_MODE:-}" != local || "${LOCAL_ACCESS:-private}" == lan || -n "${PUBLIC_URL:-}" ]]
}
# 只有手机可达的范围才构建二维码。
prepare_im_qr() {
    if ! im_qr_available; then
        expire_im_qr
        return 0
    fi
    QR_BINARY="$RUN_DIR/address-qr"
    if ! GOTOOLCHAIN=local run_deploy_stage '编译二维码编码器' "$REPO/部署/公共组件/地址二维码" "$GO_TOOL" build -buildvcs=false -mod=readonly -o "$QR_BINARY" .; then
        QR_BINARY=""; print -u2 '二维码编码器构建失败；服务保留，完整URL仍可用。'; return 0
    fi
    render_im_qr
}
# 从本轮已编译的编码器渲染，重新读取终端尺寸，不启动图形预览。
render_im_qr() {
    local url="${PUBLIC_URL:-${JOBS_IM_PUBLIC_URL:-https://$PUBLIC_HOST:$HTTPS_PORT}}" width=0 height=0 size
    local -a dimensions display_options; display_options=()
    if [[ -t 1 ]]; then
        size="$(/bin/stty size < /dev/tty 2>/dev/null || true)"; dimensions=(${=size})
        if (( ${#dimensions} == 2 )) && [[ "${dimensions[1]}" == <-> && "${dimensions[2]}" == <-> ]]; then height="${dimensions[1]}"; width="${dimensions[2]}"; fi
        if (( width == 0 )); then width="${COLUMNS:-0}"; [[ "$width" == <-> ]] || width=0; fi
        if [[ "${TERM:-dumb}" != dumb && -n "${TERM:-}" && -z "${NO_COLOR+x}" ]]; then display_options+=(--ansi); fi
    fi
    local label=用户端 qr_url="$url/"
    if [[ "${LOCAL_ACCESS:-private}" == lan ]]; then label=同一Wi-Fi真机调试; qr_url="$url"; fi
    local -a entries; entries=(--entry "$label|$qr_url" --entry "后端管理|$url/admin/" --entry "项目官网|$url/website/")
    local display="$RUN_DIR/qr-display.tmp"
    "$QR_BINARY" --output-dir "$RUN_DIR/AccessQR" --title 'JobsIM访问入口' "${entries[@]}" --terminal-width "$width" --terminal-height "$height" "${display_options[@]}" > "$display" 2>&1 || { print -u2 '二维码生成失败；保留URL，业务继续。'; return 0; }
    /usr/bin/sed -E $'s/\033\\[[0-9;]*[[:alpha:]]//g' "$display" > "$RUN_DIR/qr-output.txt"
    if [[ -t 1 ]]; then cat "$display"; else cat "$RUN_DIR/qr-output.txt"; fi
    /bin/rm -- "$display"
    [[ ! -f "$RUN_DIR/AccessQR/index.html" ]] || QR_PAGE="$RUN_DIR/AccessQR/index.html"
    if [[ -t 1 ]]; then
        if /usr/bin/grep -Fq '终端二维码（' "$RUN_DIR/qr-output.txt"; then
            print '二维码保留在终端供查看；按回车打开运行菜单，Esc可收起菜单。'
        else
            print '按回车打开运行菜单，可在放大终端后选择「在终端显示二维码」。'
        fi
    fi
}
# 穿透失败或晚退时撤销公网展示，严格恢复同一本轮Go的本机Origin，不重建数据库。
recover_private_after_tunnel() {
    stop_browser_menu
    expire_im_qr
    stop_tunnel || { print -u2 '无法证明原隧道已停，拒绝宣称已恢复局域网；保留现场。'; return 2; }
    if [[ -f "$STATE/connection.json" && ! -L "$STATE/connection.json" && -O "$STATE/connection.json" ]]; then
        printf '{"status":"unavailable"}\n' > "$STATE/connection.json" || return $?
    fi
    TUNNEL_PID=""; PUBLIC_URL=""
    LOCAL_ACCESS=lan
    stop_backend || return $?
    rm -f -- "$RUN_DIR/phone-connection.json" || return $?
    NGROK_CA_SHARE=""
    launch_im_backend "$JOBS_IM_PUBLIC_URL" || return $?
    write_connection || return $?
    show_im_web_entries || return $?
    prepare_im_qr
    print '公开入口已撤销；已严格恢复局域网 HTTPS。'
}
# Preflight on the deployment host before a public tunnel can be created.
cloudflare_network_ready() {
    local edge reachable=0
    for edge in region1.v2.argotunnel.com region2.v2.argotunnel.com; do
        if "$NC" -vz -G 4 -w 4 "$edge" 7844; then reachable=1; break; fi
    done
    (( reachable == 1 )) || return 2
    curl --noproxy '*' --silent --show-error --max-time 8 --output /dev/null https://api.trycloudflare.com/
}
# 先核对本机健康，独立确认后才准备穿透工具及网络。
attempt_public_access() {
    local answer=""
    [[ "${LOCAL_ACCESS:-private}" == lan ]] || return 0
    local_api_json /api/health 5 >/dev/null || { print -u2 '局域网严格 HTTPS 健康未通过；未启动穿透。'; return 0; }
    print '此操作将公开本轮JobsIM用户入口；仅使用合成资料。'
    jobs_prompt_print '按回车同意公开；其它输入或输入结束取消：'
    IFS= read -r answer || return 0
    [[ -z "$answer" ]] || return 0
    if [[ -z "${CLOUDFLARED_EXECUTABLE:-}" ]]; then
        if (
            CLEANING=1; RUN_ACTIVE=0; LOCK_HELD=0
            resolve_latest_tool cloudflared || exit $?
            printf '%s\n' "$CLOUDFLARED_EXECUTABLE" > "$RUN_DIR/cloudflared-selected"
        ); then
            CLOUDFLARED_EXECUTABLE="$(cat "$RUN_DIR/cloudflared-selected")"
        else
            print '穿透工具或官方来源准备未完成；局域网服务继续，详见本轮工具日志。'
            return 0
        fi
    fi
    if ! tool_healthy cloudflared "$CLOUDFLARED_EXECUTABLE" ||
       ! cloudflare_network_ready >> "$RUN_DIR/quick-preflight.log" 2>&1; then
        print "穿透工具能力或网络检查未通过；局域网服务继续。诊断：$RUN_DIR/quick-preflight.log"
        return 0
    fi
    LOCAL_ACCESS=quick
    if start_im_tunnel && write_connection && show_im_web_entries; then
        expire_im_qr; prepare_im_qr
        print '本轮临时公网 HTTPS 健康通过。'
    else
        recover_private_after_tunnel || return $?
    fi
}

# 已存在的TLS只核对不覆盖；服务器模式要求明确的URL、证书、私钥与信任链。
prepare_server_tls() {
    local cert="${JOBS_IM_TLS_CERT:-}" key="${JOBS_IM_TLS_KEY:-}" ca="${JOBS_IM_TLS_CA:-}" item
    for item in "$cert" "$key" "$ca"; do
        [[ -n "$item" && -f "$item" && ! -L "$item" ]] || { print -u2 '服务器模式需JOBS_IM_TLS_CERT/JOBS_IM_TLS_KEY/JOBS_IM_TLS_CA指定真实证书及匹配私钥/信任链。'; return 2; }
    done
    local -a host_check; host_check=(-verify_hostname "$PUBLIC_HOST")
    [[ ! "$PUBLIC_HOST" =~ '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$' ]] || host_check=(-verify_ip "$PUBLIC_HOST")
    "$OPENSSL" verify -x509_strict -purpose sslserver "${host_check[@]}" -CAfile "$ca" -untrusted "$cert" "$cert" || return $?
    [[ "$("$OPENSSL" x509 -in "$cert" -pubkey -noout | "$OPENSSL" pkey -pubin -outform DER | shasum -a 256)" == "$("$OPENSSL" pkey -in "$key" -pubout -outform DER | shasum -a 256)" ]] || { print -u2 '服务器证书与私钥不匹配。'; return 2; }
    if [[ -n "$(ls -A "$STATE/TLS")" ]]; then
        cmp -s "$cert" "$STATE/TLS/server.crt" && cmp -s "$key" "$STATE/TLS/server.key" && cmp -s "$ca" "$STATE/TLS/ca.crt" || { print -u2 '服务器TLS与既有实例不同；原信任和密钥保留，需单独轮换。'; return 2; }
    else
        cp -- "$cert" "$STATE/TLS/server.crt"
        cp -- "$key" "$STATE/TLS/server.key"
        cp -- "$ca" "$STATE/TLS/ca.crt"
        chmod 600 "$STATE/TLS"/*
    fi
}
# 地址变化或退出让本轮离线二维码失效，不再把旧网址当有效入口。
expire_im_qr() {
    if [[ -n "${QR_PAGE:-}" && -x "${QR_BINARY:-}" ]]; then
        "$QR_BINARY" --expire --output-dir "${QR_PAGE:h}" >/dev/null 2>&1 || print -u2 '二维码失效标记失败；勿继续使用本轮旧码。'
    fi
    QR_PAGE=""
}
# 用部署者的默认信任验证浏览器实际访问的地址。
browser_im_web_entry_ready() {
    local url="$1" http_status
    [[ "$url" == https://* ]] || return 2
    http_status="$(/usr/bin/env -u CURL_CA_BUNDLE -u SSL_CERT_FILE -u SSL_CERT_DIR \
        /usr/bin/curl --disable --proto '=https' --noproxy '*' --fail --silent \
        --connect-timeout 3 --max-time 5 --output /dev/null --write-out '%{http_code}' "$url")" || return $?
    [[ "$http_status" == 200 ]]
}
# 部署探测另有实例 CA，这里只引导使用者自行配置钥匙串。
show_im_browser_trust_help() {
    local url="$1" certificate="$STATE/TLS/ca.crt" fingerprint
    log_message '0' "浏览器信任检查未通过。HTTPS 地址：$url"
    if [[ "$DEPLOY_MODE" == local && -z "$PUBLIC_URL" && -f "$certificate" ]]; then
        fingerprint="$("$OPENSSL" x509 -in "$certificate" -noout -fingerprint -sha256 | cut -d= -f2)"
        log_message '0' "实例公开 CA：$certificate"
        log_message '0' "CA SHA-256：$fingerprint"
        log_message '0' '请在运行菜单打开钥匙串访问，将该证书导入「登录」。核对 SHA-256 后为该证书设置信任（安全套接字层 SSL），再从运行菜单打开网页。'
    else
        log_message '0' '请核对域名、服务证书有效期及完整证书链，再从运行菜单打开网页。'
    fi
}
open_im_web_entry() {
    local url="${PUBLIC_URL:-$JOBS_IM_PUBLIC_URL}$1"
    if ! browser_im_web_entry_ready "$url"; then
        show_im_browser_trust_help "$url"
        return 1
    fi
    open "$url" || log_message '0' "浏览器打开失败，请复制：$url"
}
# 检查 Web 运行资产的 HTTPS 路由并打印实际地址。
show_im_web_entries() {
    local origin="${PUBLIC_URL:-$JOBS_IM_PUBLIC_URL}" route http_status
    for route in / /admin/ /website/ /website/signal-valley.webp; do
        if [[ -n "$PUBLIC_URL" ]]; then
            http_status="$(curl --fail --silent --show-error --max-time 5 --output /dev/null --write-out '%{http_code}' "$origin$route")" || return $?
        else
            http_status="$(local_api_json "$route" 5 --output /dev/null --write-out '%{http_code}')" || return $?
        fi
        if [[ "$http_status" != 200 ]]; then
            print -u2 "页面 HTTPS 校验失败（HTTP $http_status）：$origin$route"
            return 2
        fi
    done
    log_message '0' "前端 Web：$origin/"
    log_message '0' "后端管理：$origin/admin/"
    log_message '0' "项目官网：$origin/website/"
}
# 菜单独占备用屏，避免窗口缩放将旧边框卷入主缓冲；仍只登记本轮进程身份。
start_im_browser_menu() {
    local sent_device sent_install sent_folder
    local menu_file="$RUN_DIR/menu.tsv" header='回车执行选中操作；Esc收起菜单；Ctrl+C停止本轮服务。'
    if [[ "$DEPLOY_MODE" == server || "${LOCAL_ACCESS:-private}" == lan || -n "$PUBLIC_URL" ]]; then
        header+=' 手机导入地址见终端上方的 connection.json。'
    fi
    printf 'web\t打开前端 Web\nadmin\t打开后端管理\nwebsite\t打开项目官网\n' > "$menu_file"
    if [[ "$DEPLOY_MODE" == local && -z "$PUBLIC_URL" ]]; then
        printf 'trust-browser\t打开钥匙串访问（本机 HTTPS 信任）\n' >> "$menu_file"
    fi
    if [[ "$DEPLOY_MODE" == server ]]; then
        printf 'server\t服务器配置入口\n' >> "$menu_file"
    elif [[ "${LOCAL_ACCESS:-private}" == lan ]]; then
        printf 'lan\t局域网用户端\niphone\t重新发送 iPhone 联调文件\n' >> "$menu_file"
        if [[ -f "$RUN_DIR/iphone-delivered.tsv" ]] &&
           IFS=$'\t' read -r sent_device sent_install sent_folder < "$RUN_DIR/iphone-delivered.tsv" &&
           [[ "$sent_folder" =~ '^JobsIM-LAN-[A-Za-z0-9]{8}$' ]]; then
            header+=" iPhone 文件见 JobsIM → $sent_folder。"
        fi
    fi
    if [[ "$DEPLOY_MODE" == local ]]; then
        [[ "$LOCAL_ACCESS" != lan ]] || printf 'retry\t开启临时穿透（需另行确认公开）\n' >> "$menu_file"
        printf 'diag\t查看穿透诊断\n' >> "$menu_file"
    fi
    printf 'stop\t停止本轮服务并保留资料\n' >> "$menu_file"
    [[ -z "$PUBLIC_URL" ]] || printf 'public\t公网用户端\n' >> "$menu_file"
    if im_qr_available && [[ -n "$QR_PAGE" ]]; then printf 'qr\t在终端显示二维码\n' >> "$menu_file"; fi
    printf 'pause\t收起菜单（服务继续，回车重开）\n' >> "$menu_file"
    FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' "$FZF_EXECUTABLE" --no-sort --no-multi --delimiter=$'\t' --with-nth=2 --no-height --border --bind='up:up,down:down,ctrl-c:print(__jobsim_interrupt)+accept' --prompt='打开网页 > ' --header="$header" < "$menu_file" > "$RUN_DIR/menu-result" &
    BROWSER_MENU_PID=$!
    BROWSER_MENU_IDENTITY="$(LC_ALL=C ps -p "$BROWSER_MENU_PID" -o lstart= -o command= 2>/dev/null || true)"
}
# 同一会话只运行一个有界探测，后台文字写日志，避开 fzf 备用屏。
start_iphone_handoff_probe() {
    local controller="$$"
    (
        trap - EXIT ZERR
        trap 'exit 0' INT TERM HUP
        IPHONE_HANDOFF_MONITOR_PID="$controller"
        handoff_lan_files_to_iphone poll
    ) > "$RUN_DIR/iphone-probe-output" 2>&1 &
    IPHONE_HANDOFF_PID=$!
    IPHONE_HANDOFF_IDENTITY="$(LC_ALL=C ps -p "$IPHONE_HANDOFF_PID" -o lstart= -o ppid= -o command= 2>/dev/null || true)"
}
stop_iphone_handoff_probe() {
    [[ -n "${IPHONE_HANDOFF_PID:-}" ]] || return 0
    if [[ -n "${IPHONE_HANDOFF_IDENTITY:-}" &&
          "$(LC_ALL=C ps -p "$IPHONE_HANDOFF_PID" -o lstart= -o ppid= -o command= 2>/dev/null || true)" == "$IPHONE_HANDOFF_IDENTITY" ]]; then
        kill -TERM "$IPHONE_HANDOFF_PID" 2>/dev/null || true
    fi
    wait "$IPHONE_HANDOFF_PID" 2>/dev/null || true
    IPHONE_HANDOFF_PID=""
}
# 菜单与实际服务一起监控，浏览器失败或收起不丢失服务生命周期。
monitor_im_session() {
    local paused=0 input code result next_iphone_probe=$(( SECONDS + 10 ))
    if [[ -t 1 && -n "${QR_PAGE:-}" ]]; then paused=1; fi
    while kill -0 "$SERVER_PID" 2>/dev/null; do
        if [[ "$DEPLOY_MODE" == local && "${LOCAL_ACCESS:-private}" == lan ]] && (( SECONDS >= next_iphone_probe )); then
            if [[ -z "${IPHONE_HANDOFF_PID:-}" ]] || ! process_live "$IPHONE_HANDOFF_PID"; then
                if [[ -n "${IPHONE_HANDOFF_PID:-}" ]]; then wait "$IPHONE_HANDOFF_PID" 2>/dev/null || true; fi
                start_iphone_handoff_probe
            fi
            next_iphone_probe=$(( SECONDS + 10 ))
        fi
        if [[ -n "$TUNNEL_PID" ]] && ! process_live "$TUNNEL_PID"; then
            print '穿透进程已退出，撤销旧公网地址并恢复本机。'
            recover_private_after_tunnel || return $?
            paused=0
            if [[ -t 1 && -n "${QR_PAGE:-}" ]]; then paused=1; fi
        fi
        if [[ -n "$BROWSER_MENU_PID" ]]; then
            if ! kill -0 "$BROWSER_MENU_PID" 2>/dev/null; then
                code=0; wait "$BROWSER_MENU_PID" || code=$?
                BROWSER_MENU_PID=""
                result="$(cat "$RUN_DIR/menu-result")"
                # fzf 原始输入模式会消费 Ctrl+C；显式标记才退出会话，Esc 仍仅收起。
                [[ "${result%%$'\n'*}" != __jobsim_interrupt ]] || return 130
                if (( code != 0 )) || [[ -z "$result" ]]; then paused=1
                else
                    case "${result%%$'\t'*}" in
                        server|lan) open_im_web_entry / || paused=1 ;;
                        trust-browser)
                            if [[ "$DEPLOY_MODE" == local && -z "$PUBLIC_URL" ]]; then
                                show_im_browser_trust_help "$JOBS_IM_PUBLIC_URL/website/"
                                open -a 'Keychain Access' || print '可使用 Spotlight 打开「钥匙串访问」。'
                            fi
                            paused=1
                            ;;
                        iphone)
                            stop_iphone_handoff_probe
                            handoff_lan_files_to_iphone retry || log_message '0' 'iPhone 联调文件补送失败。'
                            paused=1
                            ;;
                        public|web) open_im_web_entry / || paused=1 ;;
                        admin) open_im_web_entry /admin/ || paused=1 ;;
                        website) open_im_web_entry /website/ || paused=1 ;;
                        qr)
                            render_im_qr
                            paused=1
                            ;;
                        retry)
                            attempt_public_access || return $?
                            if [[ -t 1 && -n "${QR_PAGE:-}" ]]; then paused=1; fi
                            ;;
                        diag) print "穿透诊断：$RUN_DIR/tunnel.log"; [[ ! -f "$RUN_DIR/tunnel.log" ]] || open "$RUN_DIR/tunnel.log" || print '诊断文件未能打开，日志仍保留。' ;;
                        stop) stop_backend || return $?; return 0 ;;
                        pause) paused=1 ;;
                        *) paused=1 ;;
                    esac
                fi
            fi
        elif [[ -t 0 && $paused == 0 ]]; then start_im_browser_menu
        elif [[ -t 0 ]] && IFS= read -r -t 0.1 input; then paused=0
        fi
        sleep .2
    done
    wait "$SERVER_PID"
}
# 回收菜单仅按本轮完整启动身份，不按名称或终端全局查杀。
stop_browser_menu() {
    if [[ -n "${BROWSER_MENU_PID:-}" && -n "${BROWSER_MENU_IDENTITY:-}" && "$(LC_ALL=C ps -p "$BROWSER_MENU_PID" -o lstart= -o command= 2>/dev/null || true)" == "$BROWSER_MENU_IDENTITY" ]]; then
        kill -TERM "$BROWSER_MENU_PID" 2>/dev/null || true
        wait "$BROWSER_MENU_PID" 2>/dev/null || true
    fi
    BROWSER_MENU_PID=""
}
# 独立守护检测入口/原终端父进程异常退出，复用相同身份核验停止本轮资源。
# 在登记本轮服务前已持锁。主 Shell 异常退出时只回收这轮启动拥有的资源。
start_startup_guardian() {
    local owner="$$" identity parent="$PPID" parent_identity
    identity="$(LC_ALL=C ps -p "$owner" -o lstart= -o command=)" || return 1
    parent_identity="$(LC_ALL=C ps -p "$parent" -o lstart= -o command=)" || return 1
    [[ -n "$identity" && -n "$parent_identity" ]] || return 1
    (
        TRAPEXIT() { return 0; }
        TRAPZERR() { return 0; }
        trap 'exit 0' TERM
        trap '' HUP INT
        while [[ "$(cat "$STATE/Lock/pid" 2>/dev/null || true)" == "$owner" ]]; do
            if [[ "$(LC_ALL=C ps -p "$owner" -o lstart= -o command= 2>/dev/null || true)" != "$identity" ]]; then
                [[ "$(cat "$STATE/Lock/pid" 2>/dev/null || true)" == "$owner" ]] || exit 0
                RUN_ACTIVE=1
                CLEANING=0
                cleanup
                exit 0
            fi
            if [[ "$(LC_ALL=C ps -p "$parent" -o lstart= -o command= 2>/dev/null || true)" != "$parent_identity" ]]; then
                kill -TERM "$owner" 2>/dev/null || true
            fi
            sleep 0.5
        done
    ) </dev/null &
    STARTUP_GUARD_PID=$!
    STARTUP_GUARD_IDENTITY="$(LC_ALL=C ps -p "$STARTUP_GUARD_PID" -o lstart= -o command= 2>/dev/null || true)"
}
stop_startup_guardian() {
    local pid="${STARTUP_GUARD_PID:-}"
    [[ -n "$pid" ]] || return 0
    if [[ -n "${STARTUP_GUARD_IDENTITY:-}" &&
          "$(LC_ALL=C ps -p "$pid" -o lstart= -o command= 2>/dev/null || true)" == "$STARTUP_GUARD_IDENTITY" &&
          "$(ps -p "$pid" -o ppid= 2>/dev/null | tr -d ' ')" == "$$" ]]; then
        kill -TERM "$pid" 2>/dev/null || true
        wait "$pid" 2>/dev/null || true
    fi
    STARTUP_GUARD_PID=""
}
start_session_guardian() {
    local controller="$$" controller_identity parent="$PPID" parent_identity
    controller_identity="$(LC_ALL=C ps -p "$controller" -o lstart= -o command=)"
    parent_identity="$(LC_ALL=C ps -p "$parent" -o lstart= -o command=)"
    (
        TRAPEXIT() { return 0; }
        TRAPZERR() { return 0; }
        trap '' HUP INT TERM
        LOCK_HELD=0
        while [[ "$(LC_ALL=C ps -p "$controller" -o lstart= -o command= 2>/dev/null || true)" == "$controller_identity" && "$(LC_ALL=C ps -p "$parent" -o lstart= -o command= 2>/dev/null || true)" == "$parent_identity" ]]; do sleep .5; done
        # 接管完成前仍由启动守护回收，避免原子切换时两端并发清理。
        [[ "$(cat "$STATE/Lock/pid" 2>/dev/null || true)" != "$controller" ]] || exit 0
        CLEANING=0
        cleanup
    ) &
    GUARDIAN_PID=$!
}

# 展示前台终端生命周期。
terminal_notice() {
    log_message '1;31' '关闭此运行终端，服务将结束'
}
# 展示变更范围并确认，显式自动化授权除外。
confirm_action() {
    print "JobsIM MacOS · $ACTION"
    print "实例：$STATE"
    print "HTTPS=${HTTPS_PORT}；业务PG=${MAIN_PORT}；独立journalPG=${JOURNAL_PORT}；内部角色=${ROLE_PORT}～$ROLE_LAST"
    print '只操作此收据匹配实例；不改系统CA或全局工具。反部署清理还需独立选择和最终回车确认；stop/backup保留数据。'
    print "自托管NATS=127.0.0.1:$NATS_PORT；磁盘上限=$NATS_MAX_FILE；内存上限=$NATS_MAX_MEMORY。"
    [[ "$ACTION" != run ]] || terminal_notice
    if (( YES == 0 )); then
        [[ -t 0 ]] || { print -u2 '非交互执行须显式传--yes；check/plan不需确认。'; return 2; }
        local answer
        jobs_prompt_print '按回车确认，输入任意文字取消：' >&2
        read -r answer || return 130
        [[ -z "$answer" ]] || return 130
    fi
}
# 先持实例锁，再建立或迁移原点和私有状态。
prepare_state() {
    assert_owner || return $?
    [[ ! -L "$STATE" && ( ! -e "$STATE" || -d "$STATE" ) ]] || return 2
    local existed=0
    [[ ! -e "$STATE" ]] || existed=1
    mkdir -p -- "$STATE" || return $?
    [[ -d "$STATE" && ! -L "$STATE" && -O "$STATE" ]] || return 2
    (( LOCK_HELD == 1 )) || acquire_lock || return $?
    origin_begin "$existed" || return $?
    local relative
    for relative in Processes Logs Secrets TLS Application Bin Sockets ToolEnvironment; do origin_directory "$relative"; done
    mkdir -p "$STATE/Sockets/Main" "$STATE/Sockets/Journal"
    if [[ ! -f "$STATE/owner" ]]; then printf '%s\n%s\n' "$REPO" "$(id -u)" > "$STATE/owner"; origin_record created owner; fi
    chmod 700 "$STATE" "$STATE/Secrets" "$STATE/TLS"
}
# 取得本实例生命周期事务锁，不接管未知锁。
acquire_lock() {
    if ! mkdir "$STATE/Lock" 2>/dev/null; then
        print -u2 '已有部署/停止事务锁；不删除锁或接管未知事务。请核对实例Processes和Lock归属。'; return 2
    fi
    LOCK_HELD=1
    printf '%s\n' "$$" > "$STATE/Lock/pid"
}
# 仅释放当前进程拥有的锁。
release_lock() {
    if (( LOCK_HELD == 1 )); then
        [[ "$(cat "$STATE/Lock/pid" 2>/dev/null)" == "$$" ]] && { rm -- "$STATE/Lock/pid"; rmdir "$STATE/Lock"; }
        LOCK_HELD=0
    fi
}
# 按所在卷真实可用字节保留4GiB，不照抄未经压测的机器预算。
require_host_space() {
    local additional="${1:-0}" probe="${2:-$STATE}" available
    [[ "$additional" == <-> ]] || return 2
    while [[ ! -d "$probe" && "$probe" != / ]]; do probe="${probe:h}"; done
    available="$(/bin/df -Pk "$probe" | awk 'END{print $4}')"
    [[ "$available" == <-> ]] || { print -u2 '无法读取实际磁盘余量，停止重型步骤。'; return 2; }
    HOST_ALLOWANCE=$((available*1024-(4*1024*1024*1024)))
    (( HOST_ALLOWANCE >= additional )) || { print -u2 "可用字节不足以保留4GiB及本步预算$additional，保留数据且不清缓存。"; return 2; }
    print "磁盘门禁：实际可用=$((available*1024))；保留=4294967296；本步字节预算=$additional"
}
# 僵尸态已释放句柄和监听端口；不能仅用kill -0误判为仍运行。
process_live() {
    local pid="$1" state
    [[ "$pid" == <-> ]] && kill -0 "$pid" 2>/dev/null || return 1
    state="$(LC_ALL=C ps -p "$pid" -o stat= 2>/dev/null || true)"
    [[ -n "$state" && "${state#${state%%[![:space:]]*}}" != Z* ]]
}
# 原生摘要工具避免对每个数据库文件启动解释器，快照仍逐字节核SHA256。
resource_digest() {
    "${OPENSSL:-/usr/bin/openssl}" dgst -sha256 -r "$1" | cut -d' ' -f1
}
# 核验后端PID、启动时刻与原可执行路径。
process_matches() {
    [[ -f "$STATE/Processes/server.pid" && -f "$STATE/Processes/server.start" ]] || return 1
    local pid="$(cat "$STATE/Processes/server.pid")" start command
    [[ "$pid" == <-> ]] || return 1
    [[ "$(ps -p "$pid" -o uid= 2>/dev/null | tr -d ' ')" == "$(id -u)" ]] || return 1
    start="$(LC_ALL=C ps -p "$pid" -o lstart= 2>/dev/null || true)"
    [[ -n "$start" && "$start" == "$(cat "$STATE/Processes/server.start")" ]] || return 1
    command="$(ps -ww -p "$pid" -o command=)"
    [[ "$command" == *"$STATE/Bin/JobsIMd"* && "$command" == *"$STATE/Application"* ]]
}
# 优雅结束本实例后端，身份不明或超时保留。
stop_backend() {
    if process_matches; then
        local pid="$(cat "$STATE/Processes/server.pid")"
        kill -TERM "$pid"
        local count=0
        while process_live "$pid" && (( count < 70 )); do sleep 0.1; (( count+=1 )); done
        if process_live "$pid"; then print -u2 '服务未按时退出，保留数据和进程，拒绝强杀。'; return 2; fi
    elif [[ -f "$STATE/Processes/server.pid" ]]; then
        local pid="$(cat "$STATE/Processes/server.pid")"
        if [[ "$pid" == <-> ]] && process_live "$pid"; then print -u2 'PID存在但启动身份不匹配，不停止陌生进程。'; return 2; fi
    fi
    if lsof -nP -iTCP:"$HTTPS_PORT" -sTCP:LISTEN >/dev/null 2>&1; then print -u2 '应用端口仍有监听，未证明应用退出；保留broker与数据库。'; return 2; fi
}
# 校验本入口NATS的PID、启动时刻、原工具、配置及摘要；不按名称或端口认领。
nats_process_matches() {
    local name
    for name in pid start binary binary.sha256 config.sha256; do [[ -f "$STATE/Processes/nats.$name" && ! -L "$STATE/Processes/nats.$name" ]] || return 1; done
    local broker_pid="$(cat "$STATE/Processes/nats.pid")" binary="$(cat "$STATE/Processes/nats.binary")" started command
    [[ "$broker_pid" =~ '^[1-9][0-9]*$' && -f "$binary" && ! -L "$binary" && -f "$NATS_CONFIG" && ! -L "$NATS_CONFIG" ]] || return 1
    [[ "$(ps -p "$broker_pid" -o uid= 2>/dev/null | tr -d ' ')" == "$(id -u)" ]] || return 1
    started="$(LC_ALL=C ps -p "$broker_pid" -o lstart= 2>/dev/null || true)"
    [[ -n "$started" && "$started" == "$(cat "$STATE/Processes/nats.start")" ]] || return 1
    [[ "$(shasum -a 256 "$binary" | cut -d' ' -f1)" == "$(cat "$STATE/Processes/nats.binary.sha256")" && "$(shasum -a 256 "$NATS_CONFIG" | cut -d' ' -f1)" == "$(cat "$STATE/Processes/nats.config.sha256")" ]] || return 1
    command="$(ps -ww -p "$broker_pid" -o command=)"
    [[ "$command" == "$binary -c $NATS_CONFIG" ]]
}
# 应用停止后才优雅停止本入口broker；未知身份或超时保留，不强杀。
stop_nats() {
    if nats_process_matches; then
        local broker_pid="$(cat "$STATE/Processes/nats.pid")" count=0
        kill -TERM "$broker_pid"
        while process_live "$broker_pid" && (( count < 100 )); do sleep 0.1; (( count+=1 )); done
        if process_live "$broker_pid"; then print -u2 '本实例NATS未退出；保留JetStream及进程，不强杀。'; return 2; fi
    elif [[ -f "$STATE/Processes/nats.pid" ]]; then
        local broker_pid="$(cat "$STATE/Processes/nats.pid")"
        if [[ "$broker_pid" =~ '^[1-9][0-9]*$' ]] && process_live "$broker_pid"; then print -u2 'NATS PID存在但身份/配置不匹配，不停止。'; return 2; fi
    fi
    if lsof -nP -iTCP:"$NATS_PORT" -sTCP:LISTEN >/dev/null 2>&1; then print -u2 'broker端口仍有监听，保留其下游资源。'; return 2; fi
}
# 将路径编码到NATS字符串；凭据只经私有文件，不进入argv或日志。
nats_quoted() {
    local value="$1"; value="${value//\\/\\\\}"; value="${value//\"/\\\"}"; printf '%s' "$value"
}
# 在确认后的本实例内准备token与配置；既有数据缺钥或配置漂移拒绝覆盖。
prepare_nats() {
    [[ ! -L "$NATS_STORE" && ! -L "$NATS_CONFIG" && "${JOBS_IM_NATS_TOKEN_FILE:h}" == "$STATE/Secrets" ]] || { print -u2 'NATS状态/配置/密钥路径不合格。'; return 2; }
    if [[ ! -f "$JOBS_IM_NATS_TOKEN_FILE" ]]; then
        [[ ! -e "$NATS_CONFIG" && ! -e "$NATS_STORE" ]] || { print -u2 '既有JetStream或配置缺token，不生成替代密钥。'; return 2; }
        "$OPENSSL" rand -hex 32 > "$JOBS_IM_NATS_TOKEN_FILE"
    fi
    [[ ! -L "$JOBS_IM_NATS_TOKEN_FILE" && "$(stat -f '%Lp' "$JOBS_IM_NATS_TOKEN_FILE")" == 600 && "$(stat -f '%u' "$JOBS_IM_NATS_TOKEN_FILE")" == "$(id -u)" ]] || { print -u2 'NATS token须为当前用户0600普通文件。'; return 2; }
    local token="$(cat "$JOBS_IM_NATS_TOKEN_FILE")" quoted_store quoted_pid temporary="$STATE/Secrets/.nats-config-$$"
    [[ "$token" =~ '^[0-9a-f]{64}$' ]] || { print -u2 'NATS token格式无效；不输出或替换原秘密。'; return 2; }
    quoted_store="$(nats_quoted "$NATS_STORE")"; quoted_pid="$(nats_quoted "$STATE/Processes/nats.runtime.pid")"
    printf 'listen: "127.0.0.1:%s"\npid_file: "%s"\nauthorization { token: "%s" }\njetstream { store_dir: "%s", max_file_store: %s, max_memory_store: %s }\n' "$NATS_PORT" "$quoted_pid" "$token" "$quoted_store" "$NATS_MAX_FILE" "$NATS_MAX_MEMORY" > "$temporary"
    unset token
    if [[ -e "$NATS_CONFIG" ]]; then
        if ! cmp -s "$temporary" "$NATS_CONFIG"; then rm -- "$temporary"; print -u2 '既有NATS配置与所选参数不一致；保留原件，需受控变更。'; return 2; fi
        rm -- "$temporary"
    else mv -- "$temporary" "$NATS_CONFIG"; fi
    chmod 600 "$NATS_CONFIG"
    mkdir -p "$NATS_STORE"; chmod 700 "$NATS_STORE"
    "$NATS_BIN" -t -c "$NATS_CONFIG" > "$STATE/Logs/nats-config-check.log" 2>&1 || { print -u2 'NATS私有配置校验失败；错误日志仅留本实例私有目录。'; return 2; }
}
# 用token经标准输入做PING；认证内容不进入nc参数或输出。
nats_ready() {
    local token="$(cat "$JOBS_IM_NATS_TOKEN_FILE")" response
    response="$(printf 'CONNECT {"auth_token":"%s","verbose":true}\r\nPING\r\n' "$token" | "$NC" -w 1 127.0.0.1 "$NATS_PORT" 2>/dev/null)" || true
    unset token
    [[ "$response" == *PONG* && "$response" == *'"jetstream":true'* && "$response" != *'-ERR'* ]]
}
# 启动受管broker并在任何业务启动前验证认证就绪。
start_nats() {
    prepare_nats
    "$NATS_BIN" -c "$NATS_CONFIG" > "$STATE/Logs/nats.log" 2>&1 &
    local broker_pid=$! count=0
    print "$broker_pid" > "$STATE/Processes/nats.pid"
    LC_ALL=C ps -p "$broker_pid" -o lstart= > "$STATE/Processes/nats.start"
    print -r -- "$NATS_BIN" > "$STATE/Processes/nats.binary"
    shasum -a 256 "$NATS_BIN" | cut -d' ' -f1 > "$STATE/Processes/nats.binary.sha256"
    shasum -a 256 "$NATS_CONFIG" | cut -d' ' -f1 > "$STATE/Processes/nats.config.sha256"
    while (( count < 20 )); do
        if nats_process_matches && nats_ready; then return 0; fi
        kill -0 "$broker_pid" 2>/dev/null || break
        sleep 0.2; (( count+=1 ))
    done
    print -u2 'NATS认证未就绪，拒绝启动应用；保留数据与私有日志。'; return 2
}
# 记录冷态broker归档范围；从未启用时明确为空，不把PG导出写成broker备份。
write_nats_backup_manifest() {
    local destination="$1"
    if [[ -d "$NATS_STORE" && -f "$NATS_CONFIG" && -f "$JOBS_IM_NATS_TOKEN_FILE" ]]; then
        [[ -f "$STATE/Processes/nats.pid" && -f "$STATE/Processes/nats.config.sha256" ]] || { print -u2 'NATS原归属收据缺失，不能证明broker已停，保留原件。'; return 2; }
        local original_pid="$(cat "$STATE/Processes/nats.pid")"
        [[ "$original_pid" =~ '^[1-9][0-9]*$' ]] && ! process_live "$original_pid" || { print -u2 'NATS原PID未证实退出，拒绝冷态归档。'; return 2; }
        [[ "$(shasum -a 256 "$NATS_CONFIG" | cut -d' ' -f1)" == "$(cat "$STATE/Processes/nats.config.sha256")" ]] || { print -u2 'NATS配置偏离原收据，保留并拒绝标完整。'; return 2; }
        printf 'component=NATS JetStream\nstate=stopped-before-archive\nstore=Application/JetStream\nconfig=Secrets/nats.conf\ntoken=Secrets/%s\nrestore=offline verification required; not tested by archive listing\n' "${JOBS_IM_NATS_TOKEN_FILE:t}" > "$destination"
    elif [[ -e "$NATS_STORE" || -e "$NATS_CONFIG" ]]; then print -u2 'NATS备份范围材料不完整，拒绝标完整归档。'; return 2
    else printf 'component=NATS JetStream\nstate=never-initialized\nstoreIncluded=false\n' > "$destination"; fi
}
# 读取物理PostgreSQL集群标识。
cluster_identity() { "$PG_BIN/pg_controldata" "$1" | awk -F: '/Database system identifier/{gsub(/ /,"",$2);print $2}'; }
# 核对当前数据目录与原集群收据。
check_cluster() {
    local name="$1" data="$2"
    [[ -f "$data/PG_VERSION" ]] || return 1
    [[ -f "$STATE/Processes/$name.cluster" && "$(cluster_identity "$data")" == "$(cat "$STATE/Processes/$name.cluster")" ]] || { print -u2 "$name 集群身份不符，拒绝控制。"; return 2; }
}
# 仅停止收据匹配的本实例数据库。
stop_clusters() {
    local name data
    for name in Journal Main; do
        data="$STATE/${name}Database"
        if [[ -f "$data/PG_VERSION" ]]; then
            check_cluster "$name" "$data" || return $?
            if "$PG_BIN/pg_ctl" -D "$data" status >/dev/null 2>&1; then "$PG_BIN/pg_ctl" -D "$data" -m fast -w -t 30 stop; fi
        fi
    done
}
# 检查所有动态角色及依赖端口，不接管占用者。
check_ports() {
    local -a ports; ports=("$HTTPS_PORT" "$MAIN_PORT" "$JOURNAL_PORT" "$NATS_PORT")
    local i port
    for (( i=0; i<${#SERVICES[@]}; i++ )); do ports+=("$((ROLE_PORT+i))"); done
    local -a unique_ports; unique_ports=("${(@u)ports}")
    [[ "${#ports}" == "${#unique_ports}" ]] || { print -u2 '端口配置重复。'; return 2; }
    for port in "${ports[@]}"; do
        if lsof -nP -iTCP:"$port" -sTCP:LISTEN >/dev/null 2>&1; then print -u2 "端口${port}已被占用，不接管。"; return 2; fi
    done
}
# 仅向当前PG子进程传递操作员凭据。
pg_operator() {
    local port="$1" database="$2"; shift 2
    PGPASSWORD="$(cat "$STATE/Secrets/operator.password")" "$PG_BIN/psql" -X -v ON_ERROR_STOP=1 -h 127.0.0.1 -p "$port" -U jobsim_operator -d "$database" "$@"
}
# 准备并验真业务与独立journal集群。
prepare_clusters() {
    RUN_ACTIVE=1
    local name port data
    if [[ ! -f "$STATE/Secrets/operator.password" ]]; then
        [[ ! -f "$STATE/MainDatabase/PG_VERSION" && ! -f "$STATE/JournalDatabase/PG_VERSION" ]] || { print -u2 '数据库已存在但操作密钥缺失，拒绝重置。'; return 2; }
        "$OPENSSL" rand -hex 32 > "$STATE/Secrets/operator.password" || return $?
    fi
    for name in Main Journal; do
        data="$STATE/${name}Database"; port="$MAIN_PORT"; [[ "$name" == Main ]] || port="$JOURNAL_PORT"
        if [[ ! -f "$data/PG_VERSION" ]]; then
            origin_directory "${name}Database" || return $?
            "$PG_BIN/initdb" -D "$data" -U jobsim_operator --pwfile="$STATE/Secrets/operator.password" --auth-local=trust --auth-host=scram-sha-256 --encoding=UTF8 --locale=C > "$STATE/Logs/init-$name.log" || return $?
            cluster_identity "$data" > "$STATE/Processes/$name.cluster" || return $?
        fi
        check_cluster "$name" "$data" || return $?
        if ! "$PG_BIN/pg_ctl" -D "$data" status >/dev/null 2>&1; then
            # 客户端均走回环TCP；禁用Unix socket以避开MacOS的路径字节上限。
            "$PG_BIN/pg_ctl" -D "$data" -l "$STATE/Logs/pg-$name.log" -w -t 30 -o "-p $port -h 127.0.0.1 -k '' -c max_connections=80 -c shared_buffers=128MB -c fsync=on -c full_page_writes=on -c synchronous_commit=on" start || return $?
        fi
    done
    RUN_ACTIVE=1
}
# 按当前源码创建所属域库及最小用户。
prepare_databases() {
    local role password exists
    local -a all_roles; all_roles=("${ROLES[@]}" journal)
    for role in "${all_roles[@]}"; do
        local port="$MAIN_PORT"; [[ "$role" != journal ]] || port="$JOURNAL_PORT"
        if [[ ! -f "$STATE/Secrets/$role.password" ]]; then
            exists="$(pg_operator "$port" postgres -Atc "SELECT 1 FROM pg_roles WHERE rolname='jobsim_$role'")"
            [[ -z "$exists" ]] || { print -u2 "${role}密钥缺失，不重置既有角色。"; return 2; }
            "$OPENSSL" rand -hex 32 > "$STATE/Secrets/$role.password"
        fi
        password="$(cat "$STATE/Secrets/$role.password")"
        exists="$(pg_operator "$port" postgres -Atc "SELECT 1 FROM pg_roles WHERE rolname='jobsim_$role'")"
        if [[ -z "$exists" ]]; then pg_operator "$port" postgres -q -c "CREATE ROLE jobsim_$role LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE PASSWORD '$password'"; fi
        exists="$(pg_operator "$port" postgres -Atc "SELECT 1 FROM pg_database WHERE datname='jobsim_$role'")"
        if [[ -z "$exists" ]]; then pg_operator "$port" postgres -q -c "CREATE DATABASE jobsim_$role OWNER jobsim_$role"; fi
        pg_operator "$port" "jobsim_$role" -q -c "GRANT EXECUTE ON FUNCTION pg_control_system() TO jobsim_$role"
        export "JOBS_IM_${role:u}_DATABASE_URL=postgresql://jobsim_$role:$password@127.0.0.1:$port/jobsim_$role?sslmode=disable"
    done
    JOBS_IM_DATABASE_URL="$JOBS_IM_IDENTITY_DATABASE_URL"; export JOBS_IM_DATABASE_URL
    # Governance schema stays in the identity database covered by identity.dump.
    JOBS_IM_GOVERNANCE_DATABASE_URL="$JOBS_IM_IDENTITY_DATABASE_URL"; export JOBS_IM_GOVERNANCE_DATABASE_URL
}
# 准备实例专用TLS材料，不覆盖既有信任根。
prepare_tls() {
    if [[ "$DEPLOY_MODE" == server ]]; then prepare_server_tls; return $?; fi
    if [[ -f "$STATE/TLS/server.crt" && -f "$STATE/TLS/server.key" && -f "$STATE/TLS/ca.crt" ]]; then
        "$OPENSSL" verify -x509_strict -purpose sslserver -CAfile "$STATE/TLS/ca.crt" "$STATE/TLS/server.crt" >/dev/null || { print -u2 '现有TLS证书未通过严格验证；保留CA、指纹与原文件，需区分CA与服务端证书：CA有效才可原CA重签，CA缺陷需受控信任迁移。'; return 2; }
        "$OPENSSL" x509 -in "$STATE/TLS/server.crt" -checkend 86400 -noout >/dev/null || { print -u2 '证书将到期；需受控轮换，当前入口不重置信任根。'; return 2; }
        return
    fi
    [[ -z "$(ls -A "$STATE/TLS")" ]] || { print -u2 'TLS材料不完整或存在未知内容，保留全部原件并停止。'; return 2; }
    local tls_stage="$(mktemp -d "$STATE/.TLS-pending.XXXXXX")"
    [[ -n "$tls_stage" && -d "$tls_stage" ]] || return 2
    origin_record created "${tls_stage:t}"
    "$OPENSSL" req -x509 -newkey rsa:3072 -nodes -days 365 -keyout "$tls_stage/ca.key" -out "$tls_stage/ca.crt" -subj '/CN=JobsIM Local Instance CA' -addext 'basicConstraints=critical,CA:TRUE' -addext 'keyUsage=critical,keyCertSign,cRLSign' -addext 'subjectKeyIdentifier=hash' > "$STATE/Logs/tls.log" 2>&1 || return $?
    "$OPENSSL" req -new -newkey rsa:2048 -nodes -keyout "$tls_stage/server.key" -out "$tls_stage/server.csr" -subj "/CN=$PUBLIC_HOST" >> "$STATE/Logs/tls.log" 2>&1 || return $?
    printf 'subjectAltName=DNS:localhost,IP:127.0.0.1,IP:10.0.2.2\n' > "$tls_stage/server.ext"
    if [[ "$PUBLIC_HOST" != 127.0.0.1 && "$PUBLIC_HOST" != localhost ]]; then
        if [[ "$PUBLIC_HOST" =~ '^[0-9.]+$' ]]; then print "subjectAltName=DNS:localhost,IP:127.0.0.1,IP:10.0.2.2,IP:$PUBLIC_HOST" > "$tls_stage/server.ext"; else print "subjectAltName=DNS:localhost,IP:127.0.0.1,IP:10.0.2.2,DNS:$PUBLIC_HOST" > "$tls_stage/server.ext"; fi
    fi
    printf 'basicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth\nsubjectKeyIdentifier=hash\nauthorityKeyIdentifier=keyid,issuer\n' >> "$tls_stage/server.ext"
    "$OPENSSL" x509 -req -in "$tls_stage/server.csr" -CA "$tls_stage/ca.crt" -CAkey "$tls_stage/ca.key" -CAcreateserial -days 90 -out "$tls_stage/server.crt" -extfile "$tls_stage/server.ext" >> "$STATE/Logs/tls.log" 2>&1 || return $?
    "$OPENSSL" verify -x509_strict -purpose sslserver -CAfile "$tls_stage/ca.crt" "$tls_stage/server.crt" >> "$STATE/Logs/tls.log" 2>&1 || return $?
    # 生成或验真失败只留下私有pending；实例锁内提交前再次确认目标为空。
    rmdir -- "$STATE/TLS" || return $?
    mv -n -- "$tls_stage" "$STATE/TLS" || return $?
    origin_forget_removed "${tls_stage:t}"
    origin_record created TLS
    [[ -f "$STATE/TLS/server.crt" && ! -e "$tls_stage" ]] || { print -u2 'TLS提交发生并发变化，保留材料并停止。'; return 2; }
}
# 同一 CA 签发本轮 Wi-Fi IP 证书，原信任根和常用证书保持原样。
prepare_lan_tls() {
    [[ "$LOCAL_ACCESS" == lan ]] || return 0
    local tls="$STATE/TLS" stage serial
    LAN_CERT="$tls/server.crt"
    if "$OPENSSL" verify -x509_strict -purpose sslserver -verify_ip "$PUBLIC_HOST" -CAfile "$tls/ca.crt" "$LAN_CERT" >/dev/null 2>&1; then return 0; fi
    [[ -f "$tls/ca.key" && ! -L "$tls/ca.key" && -O "$tls/ca.key" && ! -L "$tls/server.key" ]] || { print -u2 '原实例缺少可用 CA 签名材料，无法签发 Wi-Fi 地址证书。'; return 2; }
    stage="$(mktemp -d "$RUN_DIR/lan-tls.XXXXXX")" || return $?
    serial="$("$OPENSSL" rand -hex 16)" || return $?
    "$OPENSSL" req -new -key "$tls/server.key" -out "$stage/server.csr" -subj '/CN=JobsIM LAN Debug' >> "$LOG_FILE" 2>&1 || return $?
    printf 'subjectAltName=IP:%s\nbasicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth\nsubjectKeyIdentifier=hash\nauthorityKeyIdentifier=keyid,issuer\n' "$PUBLIC_HOST" > "$stage/server.ext" || return $?
    "$OPENSSL" x509 -req -in "$stage/server.csr" -CA "$tls/ca.crt" -CAkey "$tls/ca.key" -set_serial "0x$serial" -days 7 -extfile "$stage/server.ext" -out "$stage/server.crt" >> "$LOG_FILE" 2>&1 &&
        "$OPENSSL" verify -x509_strict -purpose sslserver -verify_ip "$PUBLIC_HOST" -CAfile "$tls/ca.crt" "$stage/server.crt" >> "$LOG_FILE" 2>&1 || { print -u2 "局域网证书签发或校验失败，详见 $LOG_FILE"; return 2; }
    LAN_CERT="$stage/server.crt"
}
# 独立构建后端，前端产物等待部署地址验证。
build_backend() {
    require_host_space 0 "$STATE" || return $?
    GOTOOLCHAIN=local run_deploy_stage '编译 Go 后端' "$REPO/代码/项目代码/后端/Go" "$GO_TOOL" build -buildvcs=false -trimpath -o "$STATE/Bin/JobsIMd.new" ./cmd/jobsimd || return $?
    mv -- "$STATE/Bin/JobsIMd.new" "$STATE/Bin/JobsIMd"
}
prepare_web_runtime() {
    WEB_RUNTIME="$(mktemp -d "$STATE/WebDist.XXXXXX")" || return $?
    origin_record created "${WEB_RUNTIME:t}"
}
build_web() {
    local receipt="${1:-}" ca="${2:-}" candidate="$WEB_RUNTIME/.candidate"
    require_web_source || return $?
    run_deploy_stage '检查 Web 类型' "$WEB_SOURCE" node "$WEB_SOURCE/node_modules/typescript/bin/tsc" --noEmit || return $?
    JOBS_IM_FRONTEND_BUILD_RECEIPT="$receipt" JOBS_IM_FRONTEND_PUBLIC_CA_FILE="$ca" run_deploy_stage '编译 Web 客户端' "$WEB_SOURCE" node "$WEB_SOURCE/node_modules/vite/bin/vite.js" build --outDir "$candidate" || return $?
    local asset
    for asset in index.html website/index.html website/style.css website/signal-valley.webp; do
        [[ -f "$candidate/$asset" && ! -L "$candidate/$asset" ]] || { print -u2 "Web运行资产不完整：$asset"; return 2; }
    done
    if [[ -n "$receipt" ]]; then
        [[ -f "$candidate/frontend-build.json" && ! -L "$candidate/frontend-build.json" ]] || return 2
        tar -czf "$RUN_DIR/.frontend-web.tar.gz" -C "$candidate" . &&
            mv -- "$RUN_DIR/.frontend-web.tar.gz" "$RUN_DIR/frontend-web.tar.gz" || return $?
        log_message '0' "Web 构建归档：$RUN_DIR/frontend-web.tar.gz"
        mv -- "$candidate" "$WEB_RUNTIME/site"
        return $?
    fi
    local entry
    for entry in "$candidate"/*(D); do [[ "${entry:t}" == index.html ]] || mv -- "$entry" "$WEB_RUNTIME/" || return $?; done
    mv -- "$candidate/index.html" "$WEB_RUNTIME/index.html" && rmdir "$candidate"
}
# 对比本机身份和公网系统信任链；公网响应不能指向其他部署。
verify_public_origin() {
    local url="$1" local_json local_id remote_id
    local_json="$(local_api_json /api/bootstrap)" || return $?
    local_id="$(print -r -- "$local_json" | /usr/bin/plutil -extract deploymentId raw -expect string -o - -)" || return $?
    curl --fail --silent --show-error --max-time 10 "$url/api/health" > "$RUN_DIR/public-health.json" || return $?
    curl --fail --silent --show-error --max-time 10 "$url/api/bootstrap" > "$RUN_DIR/public-bootstrap.json" || return $?
    remote_id="$(/usr/bin/plutil -extract deploymentId raw -expect string -o - "$RUN_DIR/public-bootstrap.json")" || return $?
    [[ "$local_id" == "$remote_id" ]] || { print -u2 '公开入口身份与本机实例不符。'; return 2; }
}
# 只在原生支持双倍字高的终端另画两行，普通可复制行和日志保留。
show_large_debug_origin() {
    local url="$1" dimensions rows columns
    { [[ -t 0 && -t 1 && -z "${NO_COLOR+x}" && -n "${TERM:-}" && "$TERM" != dumb &&
         "${PLAIN_OUTPUT:-0}" != 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]] &&
         ! env | LC_ALL=C grep -qiE '^(SOURCETREE|SOURCE_TREE)'; } || return 0
    [[ -z "${TMUX:-}${STY:-}" ]] && { [[ "${TERM_PROGRAM:-}" == Apple_Terminal ]] || [[ "${XTERM_VERSION:-}" == "XTerm("* && "${TERM:-}" == xterm* ]]; } || return 0
    dimensions="$(stty size </dev/tty 2>/dev/null)" || return 0
    read -r rows columns <<< "$dimensions"
    [[ "$rows" =~ '^[0-9]{1,4}$' && "$columns" =~ '^[0-9]{1,4}$' ]] || return 0
    (( rows >= 3 && columns > 2 * ${#url} )) || return 0
    printf '\r\033#3\033[32;4m%s\033[0m\r\n\033#4\033[32;4m%s\033[0m\r\n\033#5' "$url" "$url"
}
# 只在实际严格 HTTPS 就绪并确认实例身份后生成公开构建输入。
write_frontend_build_receipt() {
    local url="$1" mode=debug label='本地调试（同一 Wi-Fi）' exposed="$1" response deployment receipt_id stage recorded actual
    [[ "$ACTION" != host-run ]] || label='宿主调试（本机回环）'
    if [[ "$DEPLOY_MODE" == server ]]; then
        verify_public_origin "$url" || return $?
        mode=online; label='正式上线'
    fi
    [[ "${url#https://}" == *:* ]] || exposed="$url:443"
    response="$(local_api_json /api/bootstrap)" || return $?
    deployment="$(print -r -- "$response" | /usr/bin/plutil -extract deploymentId raw -expect string -o - -)" || return $?
    receipt_id="$(/usr/bin/plutil -extract deploymentId raw -expect string -o - "$STATE/Application/instance.json")" || return $?
    [[ "$deployment" =~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' && "$deployment" == "$receipt_id" ]] || { print -u2 'HTTPS 实例身份与部署收据不符。'; return 2; }
    [[ ! -L "$STATE/frontend-build.json" && ( ! -e "$STATE/frontend-build.json" || ( -f "$STATE/frontend-build.json" && -O "$STATE/frontend-build.json" ) ) ]] || return 2
    if [[ -e "$STATE/frontend-build.json" ]]; then
        recorded="$(awk -F '\t' '$2=="frontend-build.json" && $1=="created" {print $4}' "$STATE/.Deployment/resources.tsv")"
        actual="$(resource_identity "$STATE/frontend-build.json")" || return $?
        [[ -n "$recorded" && "${recorded#*:}" == "${actual#*:}" ]] || { print -u2 '前端收据原点不符，保留原文件。'; return 2; }
    fi
    stage="$(mktemp "$STATE/.Deployment/.frontend-build.XXXXXX")" || return $?
    if ! printf '{"mode":"%s","url":"%s","deploymentId":"%s"}\n' "$mode" "$exposed" "$deployment" > "$stage" ||
       ! mv -- "$stage" "$STATE/frontend-build.json"; then
        rm -f -- "$stage"
        return 2
    fi
    origin_record created frontend-build.json || return $?
    log_message '1;31' "部署方式：$label"
    log_message '1;31' "JobsIM HTTPS 网关：$exposed"
    if [[ "$mode" == debug ]]; then show_large_debug_origin "$exposed"; fi
    log_message '0' "前端构建收据：$STATE/frontend-build.json"
    if [[ "$mode" == debug ]]; then log_message '0' "调试公开 CA：$STATE/TLS/ca.crt"; fi
}

# 应用与broker停止后生成范围明确的加密归档。
backup_instance() {
    stop_backend || return $?
    stop_tunnel || return $?
    stop_nats || return $?
    prepare_clusters || return $?
    local bytes=0 directory value
    for directory in MainDatabase JournalDatabase Application Secrets TLS; do
        [[ ! -d "$STATE/$directory" ]] || { value="$(/usr/bin/du -sk "$STATE/$directory" | awk '{print $1}')"; [[ "$value" == <-> ]] || return 2; (( bytes+=value*1024 )); }
    done
    require_host_space "$((bytes*2))" "$BACKUPS" || return $?
    mkdir -p "$BACKUPS" "$RECOVERY" || return $?
    chmod 700 "$BACKUPS" "$RECOVERY" || return $?
    if [[ ! -f "$RECOVERY/key.pem" ]]; then
        [[ ! -e "$RECOVERY/cert.pem" ]] || { print -u2 '恢复密钥材料不完整。'; return 2; }
        "$OPENSSL" req -x509 -newkey rsa:3072 -nodes -days 3650 -keyout "$RECOVERY/key.pem" -out "$RECOVERY/cert.pem" -subj '/CN=JobsIM Backup Recovery' > "$STATE/Logs/backup-key.log" 2>&1 || return $?
    fi
    local staging="$BACKUPS/.staging-$(date +%Y%m%d-%H%M%S)-$$" file="$BACKUPS/JobsIM-$(date +%Y%m%d-%H%M%S)-$$.cms"
    mkdir "$staging" || return $?
    write_nats_backup_manifest "$staging/broker-manifest.txt" || return $?
    local role port
    for role in "${ROLES[@]}" journal; do
        port="$MAIN_PORT"; [[ "$role" != journal ]] || port="$JOURNAL_PORT"
        PGPASSWORD="$(cat "$STATE/Secrets/operator.password")" "$PG_BIN/pg_dump" -h 127.0.0.1 -p "$port" -U jobsim_operator -d "jobsim_$role" --format=custom --file="$staging/$role.dump" || return $?
        "$PG_BIN/pg_restore" --list "$staging/$role.dump" > "$staging/$role.list" || return $?
    done
    tar -czf - -C "$STATE" owner Application TLS Secrets -C "$staging" . | "$OPENSSL" cms -encrypt -aes-256-gcm -binary -outform DER -out "$file" "$RECOVERY/cert.pem" || return $?
    "$OPENSSL" cms -decrypt -binary -inform DER -in "$file" -inkey "$RECOVERY/key.pem" | tar -tzf - > "$file.manifest" || return $?
    grep -Eq '(^|/)broker-manifest.txt$' "$file.manifest" || { print -u2 '解密归档缺broker范围清单，不得清理源数据。'; return 2; }
    for role in "${ROLES[@]}" journal; do grep -Eq "(^|/)$role.dump$" "$file.manifest" || return 2; done
    shasum -a 256 "$file" > "$file.sha256" || return $?
    for role in "${ROLES[@]}" journal; do rm -- "$staging/$role.dump" "$staging/$role.list" || return $?; done
    rm -- "$staging/broker-manifest.txt" || return $?
    rmdir "$staging" || return $?
    LAST_BACKUP_FILE="$file"
    print "已生成并解密验真：$file"
    print "恢复私钥独立保存于：$RECOVERY/key.pem；请另行离线保管。备份不包含这把解密私钥。"
    print '归档含全部域dump、已停JetStream及配置/token；不自动回滚独立journal，归档验真不等于数据库恢复演练。'
}
# 仅向唯一可读写的配对 iPhone 开发版容器交付本轮公开材料。
jobs_im_coredevice() { /usr/bin/xcrun "$@"; }
# 只复用已有的逐文件删除工具，开发工具缺失时保留手机上的旧文件。
find_iphone_file_remover() {
    local tool flutter
    tool="$(whence -p ios-deploy)" || tool=''
    if [[ -x "$tool" ]]; then
        print -r -- "$tool"
        return
    fi
    flutter="$(whence -p flutter)" || return 1
    tool="${flutter:A:h}/cache/artifacts/ios-deploy/ios-deploy"
    [[ -x "$tool" ]] || return 1
    print -r -- "$tool"
}
# 对已配对应用容器只处理同一实例的旧交付，不遍历其它 App 或递归删除。
clean_previous_iphone_handoffs() {
    local work="$1" device="$2" udid="$3" current="$4" receipt_id="$5" fingerprint="$6"
    local tool count index name entry dir old_address old_ca entries child subindex old_url
    local complete=0 removed=0 pending=0
    local root="$work/previous-iphone-files.json" listing="$work/previous-iphone-folder.json"
    local -a domain remove_target
    if [[ ! "$udid" =~ '^([[:xdigit:]]{8}-[[:xdigit:]]{16}|[[:xdigit:]]{40})$' ]] ||
       ! tool="$(find_iphone_file_remover)"; then
        log_message '0' '跳过 iPhone 旧文件清理。当前没有可用的逐文件清理工具或无法确认设备身份。'
        return 0
    fi
    domain=(--device "$device" --domain-type appDataContainer --domain-identifier com.jobs.im)
    remove_target=("$tool" --id "$udid" --bundle_id com.jobs.im --timeout 5 --rm)
    if ! jobs_im_coredevice devicectl device info files "${domain[@]}" --subdirectory Documents --no-recurse --json-output "$root" --timeout 5 >> "$work/devicectl.log" 2>&1 ||
       ! count="$(/usr/bin/plutil -extract result.files raw -expect array -o - "$root" 2>/dev/null)"; then
        log_message '0' '跳过 iPhone 旧文件清理。无法读出 JobsIM 文件目录。'
        return 0
    fi
    for (( index=0; index<count; index++ )); do
        entry="result.files.$index"
        name="$(/usr/bin/plutil -extract "$entry.name" raw -expect string -o - "$root" 2>/dev/null)" || continue
        [[ "$name" != "$current" ]] || continue
        [[ "$name" == connection.json || "$name" =~ '^JobsIM-LAN-[A-Za-z0-9]{8}$' ]] || continue
        [[ "$(/usr/bin/plutil -extract "$entry.resources.isSymbolicLink" raw -expect bool -o - "$root" 2>/dev/null)" == false ]] || { pending=1; continue; }
        dir="$(/usr/bin/plutil -extract "$entry.resources.isDirectory" raw -expect bool -o - "$root" 2>/dev/null)" || { pending=1; continue; }
        if [[ "$name" == connection.json ]]; then
            [[ "$dir" == false ]] || { pending=1; continue; }
            if jobs_im_coredevice devicectl device copy from "${domain[@]}" --source "Documents/$name" --destination "$work/old-root-connection.json" --timeout 5 >> "$work/devicectl.log" 2>&1 &&
               /usr/bin/cmp -s "$work/$current/部署地址.json" "$work/old-root-connection.json" &&
               "${remove_target[@]}" "Documents/$name" >> "$work/devicectl.log" 2>&1; then
                (( removed+=1 ))
            else
                pending=1
            fi
            continue
        fi
        if [[ "$dir" != true ]] ||
           ! jobs_im_coredevice devicectl device info files "${domain[@]}" --subdirectory "Documents/$name" --no-recurse --json-output "$listing" --timeout 5 >> "$work/devicectl.log" 2>&1 ||
           [[ "$(/usr/bin/plutil -extract result.files raw -expect array -o - "$listing" 2>/dev/null)" != 2 ]]; then
            pending=1
            continue
        fi
        old_address=''; old_ca=''
        for subindex in 0 1; do
            child="result.files.$subindex"
            [[ "$(/usr/bin/plutil -extract "$child.resources.isSymbolicLink" raw -expect bool -o - "$listing" 2>/dev/null)" == false &&
               "$(/usr/bin/plutil -extract "$child.resources.isDirectory" raw -expect bool -o - "$listing" 2>/dev/null)" == false ]] || continue
            entries="$(/usr/bin/plutil -extract "$child.name" raw -expect string -o - "$listing" 2>/dev/null)" || continue
            case "$entries" in
                connection.json|部署地址.json) old_address="$entries" ;;
                ca.crt|信任证书.crt) old_ca="$entries" ;;
            esac
        done
        if [[ "$old_address/$old_ca" != connection.json/ca.crt && "$old_address/$old_ca" != 部署地址.json/信任证书.crt ]] ||
           ! mkdir "$work/old-$name" ||
           ! jobs_im_coredevice devicectl device copy from "${domain[@]}" --source "Documents/$name/$old_address" --destination "$work/old-$name/$old_address" --timeout 5 >> "$work/devicectl.log" 2>&1 ||
           ! jobs_im_coredevice devicectl device copy from "${domain[@]}" --source "Documents/$name/$old_ca" --destination "$work/old-$name/$old_ca" --timeout 5 >> "$work/devicectl.log" 2>&1 ||
           ! /usr/bin/cmp -s "$work/$current/信任证书.crt" "$work/old-$name/$old_ca" ||
           ! old_url="$(/usr/bin/plutil -extract url raw -expect string -o - "$work/old-$name/$old_address" 2>/dev/null)" ||
           [[ ! "$old_url" =~ '^https://(10\.([0-9]{1,3}\.){2}|192\.168\.[0-9]{1,3}\.|172\.(1[6-9]|2[0-9]|3[01])\.[0-9]{1,3}\.)[0-9]{1,3}:[0-9]{1,5}$' ]] ||
           ! /usr/bin/cmp -s "$work/old-$name/$old_address" <(
               printf '{"deploymentId":"%s","name":"JobsIM","url":"%s","protocolVersion":"1","caSha256":"%s"}\n' "$receipt_id" "$old_url" "$fingerprint"
           ); then
            pending=1
            continue
        fi
        complete=1
        for child in "$old_address" "$old_ca"; do
            if "${remove_target[@]}" "Documents/$name/$child" >> "$work/devicectl.log" 2>&1; then
                (( removed+=1 ))
            else
                complete=0
                break
            fi
        done
        if (( ! complete )) || ! "${remove_target[@]}" "Documents/$name" >> "$work/devicectl.log" 2>&1; then
            pending=1
        fi
    done
    log_message '0' "iPhone 已清理同一实例的旧交付文件 $removed 份。"
    if (( pending )); then
        log_message '0' '未能核验或清理的旧项目已保留。请以本轮日志中的新目录为准。'
    fi
}
# 用开发工具返回的真实数据容器标识区分重装与应用升级。
iphone_installation_id() {
    local device="$1" file="$2" bundle=com.jobs.im container_path
    jobs_im_coredevice devicectl device info apps --device "$device" --bundle-id "$bundle" --require-container-access --include-container-paths --timeout 6 --json-output "$file" >/dev/null 2>&1 || return 1
    [[ "$(/usr/bin/plutil -extract info.outcome raw -expect string -o - "$file" 2>/dev/null)" == success &&
       "$(/usr/bin/plutil -extract result.apps raw -expect array -o - "$file" 2>/dev/null)" == 1 &&
       "$(/usr/bin/plutil -extract result.apps.0.bundleIdentifier raw -expect string -o - "$file" 2>/dev/null)" == "$bundle" ]] || return 1
    container_path="$(/usr/bin/plutil -extract result.apps.0.dataContainerPath raw -expect string -o - "$file" 2>/dev/null)" || return 1
    [[ "$container_path" =~ '^(/private)?/var/mobile/Containers/Data/Application/[[:xdigit:]]{8}(-[[:xdigit:]]{4}){3}-[[:xdigit:]]{12}/?$' ]] || return 1
    container_path="${container_path%/}"
    print -r -- "${container_path:t}"
}
# 仅记录当轮已验证的目标，不在实例收据持久化手机身份。
iphone_handoff_session_live() {
    [[ -z "${IPHONE_HANDOFF_MONITOR_PID:-}" ]] ||
        { kill -0 "$IPHONE_HANDOFF_MONITOR_PID" 2>/dev/null && process_live "$SERVER_PID"; }
}
iphone_handoff_status() {
    [[ "$1" == poll ]] || log_message '0' "$2"
}
# 同一实例的菜单、补送命令和自动探测共享收据锁，避免并发互清。
handoff_lan_files_to_iphone() {
    [[ "$DEPLOY_MODE" == local && "${LOCAL_ACCESS:-private}" == lan ]] || return 0
    local receipt="$STATE/connection.json" lock_fd result=0
    if [[ ! -f "$receipt" || -L "$receipt" ]] || ! zmodload zsh/system ||
       ! zsystem flock -t 0 -f lock_fd "$receipt" 2>/dev/null; then
        iphone_handoff_status "${1:-initial}" 'iPhone 直传暂未开始：本轮收据不可用或已有一次发送正在运行。'
        return 0
    fi
    send_lan_files_to_iphone "$@" || result=$?
    zsystem flock -u "$lock_fd"
    return "$result"
}
send_lan_files_to_iphone() {
    [[ "$DEPLOY_MODE" == local && "${LOCAL_ACCESS:-private}" == lan ]] || return 0
    local mode="${1:-initial}" work launch_dir payload readback folder device bundle='com.jobs.im' count fingerprint receipt_id size
    local installation previous_device='' previous_install='' previous_folder=''
    local source_json="$STATE/connection.json" source_ca="$STATE/TLS/ca.crt"
    local address_name='部署地址.json' certificate_name='信任证书.crt'
    local device_filter="hardwareProperties.reality = 'physical' AND hardwareProperties.platform = 'iOS' AND hardwareProperties.deviceType = 'iPhone' AND connectionProperties.pairingState = 'paired' AND connectionProperties.tunnelState = 'connected' AND deviceProperties.ddiServicesAvailable = TRUE"
    if [[ ! -f "$source_json" || -L "$source_json" || ! -f "$source_ca" || -L "$source_ca" ]]; then
        iphone_handoff_status "$mode" 'iPhone 自动交付跳过。本轮连接描述或 CA 公钥证书不可用，请核对上方文件路径。'
        return 0
    fi
    local probe="$RUN_DIR/iphone-probe" delivered="$RUN_DIR/iphone-delivered.tsv"
    [[ -n "${RUN_DIR:-}" ]] && mkdir -p "$probe" || return 1
    if ! jobs_im_coredevice --find devicectl >/dev/null 2>&1; then
        iphone_handoff_status "$mode" 'iPhone 直传暂不可用：当前 Xcode 工具不提供 devicectl。'
        return 0
    fi
    if ! jobs_im_coredevice devicectl list devices --filter "$device_filter" --timeout 5 --json-output "$probe/devices.json" > "$probe/devices.log" 2>&1 ||
       [[ "$(/usr/bin/plutil -extract info.outcome raw -expect string -o - "$probe/devices.json" 2>/dev/null)" != success ]] ||
       ! count="$(/usr/bin/plutil -extract result.devices raw -expect array -o - "$probe/devices.json" 2>/dev/null)" ||
       [[ "$count" != 1 ]]; then
        iphone_handoff_status "$mode" 'iPhone 直传等待唯一可用的已配对实体设备。'
        return 0
    fi
    if ! device="$(/usr/bin/plutil -extract result.devices.0.identifier raw -expect string -o - "$probe/devices.json" 2>/dev/null)" ||
       [[ ! "$device" =~ '^[[:xdigit:]]{8}(-[[:xdigit:]]{4}){3}-[[:xdigit:]]{12}$' ]] ||
       ! installation="$(iphone_installation_id "$device" "$probe/apps.json")"; then
        iphone_handoff_status "$mode" 'iPhone 直传等待可访问的 JobsIM 开发版文件容器。'
        return 0
    fi
    if [[ -f "$delivered" ]]; then
        IFS=$'\t' read -r previous_device previous_install previous_folder < "$delivered" || return 1
    fi
    if [[ "$mode" == poll && -n "$previous_device" ]] &&
       [[ "$device" != "$previous_device" || "$installation" == "$previous_install" ]]; then return 0; fi
    iphone_handoff_session_live || return 0
    if ! work="$(mktemp -d "$RUN_DIR/iPhone-handoff.XXXXXXXX")"; then
        log_message '0' 'iPhone 自动交付跳过。暂存目录不可用，请通过上方文件路径传输两份材料。'
        return 0
    fi
    folder="JobsIM-LAN-${work##*.}"
    launch_dir="Documents/$folder"
    payload="$work/$folder"
    readback="$work/readback"
    if ! mkdir "$payload" "$readback" ||
       ! size="$(/usr/bin/stat -f %z "$source_json")" || (( size < 1 || size > 65536 )) ||
       ! size="$(/usr/bin/stat -f %z "$source_ca")" || (( size < 1 || size > 65536 )) ||
       ! cp "$source_json" "$payload/$address_name" ||
       ! "$OPENSSL" x509 -in "$source_ca" -outform PEM -out "$payload/$certificate_name" >> "$work/devicectl.log" 2>&1 ||
       ! /usr/bin/cmp -s "$source_ca" "$payload/$certificate_name"; then
        log_message '0' 'iPhone 自动交付跳过。公开连接描述或单张公开 CA PEM 文件不可用，请核对本轮材料。'
        return 0
    fi
    fingerprint="$("$OPENSSL" x509 -in "$payload/$certificate_name" -noout -fingerprint -sha256 | cut -d= -f2)" || return 1
    receipt_id="$(/usr/bin/plutil -extract deploymentId raw -expect string -o - "$payload/$address_name" 2>/dev/null)" || return 1
    if [[ ! "$fingerprint" =~ '^([[:xdigit:]]{2}:){31}[[:xdigit:]]{2}$' ||
          ! "$receipt_id" =~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' ||
          "$(/usr/bin/plutil -extract deploymentId raw -expect string -o - "$STATE/Application/instance.json" 2>/dev/null)" != "$receipt_id" ||
          "$(/usr/bin/plutil -extract caSha256 raw -expect string -o - "$payload/$address_name" 2>/dev/null)" != "$fingerprint" ||
          "$(/usr/bin/plutil -extract url raw -expect string -o - "$payload/$address_name" 2>/dev/null)" != "https://$PUBLIC_HOST:$HTTPS_PORT" ]]; then
        log_message '0' 'iPhone 自动交付跳过。地址或 CA 指纹与本轮局域网连接不符，请核对本轮材料。'
        return 0
    fi
    local -a domain
    domain=(--device "$device" --domain-type appDataContainer --domain-identifier "$bundle")
    if [[ "$mode" == retry && "$device" == "$previous_device" && "$installation" == "$previous_install" &&
          "$previous_folder" =~ '^JobsIM-LAN-[A-Za-z0-9]{8}$' ]] &&
       jobs_im_coredevice devicectl device copy from "${domain[@]}" --source "Documents/$previous_folder" --destination "$readback/previous" --timeout 8 >> "$work/devicectl.log" 2>&1 &&
       /usr/bin/cmp -s "$payload/$address_name" "$readback/previous/$address_name" &&
       /usr/bin/cmp -s "$payload/$certificate_name" "$readback/previous/$certificate_name" &&
       [[ "$(iphone_installation_id "$device" "$work/apps-after.json")" == "$installation" ]]; then
        log_message '0' "iPhone 已有两份本轮联调文件。打开「文件 → 我的 iPhone → JobsIM → $previous_folder」。"
        return 0
    fi
    if ! jobs_im_coredevice devicectl device info files "${domain[@]}" --subdirectory Documents --no-recurse --filter "name = '$folder'" --timeout 6 --json-output "$work/destination.json" >> "$work/devicectl.log" 2>&1 ||
       [[ "$(/usr/bin/plutil -extract info.outcome raw -expect string -o - "$work/destination.json" 2>/dev/null)" != success ||
          "$(/usr/bin/plutil -extract result.files raw -expect array -o - "$work/destination.json" 2>/dev/null)" != 0 ]]; then
        log_message '0' 'iPhone 自动交付跳过。无法确认独立交付目录可用，请通过上方文件路径传输两份材料。'
        return 0
    fi
    if ! iphone_handoff_session_live ||
       [[ "$(iphone_installation_id "$device" "$work/apps-before.json")" != "$installation" ]] ||
       ! jobs_im_coredevice devicectl device copy to "${domain[@]}" --source "$payload" --destination "$launch_dir" --timeout 10 >> "$work/devicectl.log" 2>&1 ||
       ! jobs_im_coredevice devicectl device copy from "${domain[@]}" --source "$launch_dir" --destination "$readback/$folder" --timeout 8 >> "$work/devicectl.log" 2>&1 ||
       ! /usr/bin/cmp -s "$payload/$address_name" "$readback/$folder/$address_name" ||
       ! /usr/bin/cmp -s "$payload/$certificate_name" "$readback/$folder/$certificate_name" ||
       [[ "$(iphone_installation_id "$device" "$work/apps-after.json")" != "$installation" ]]; then
        log_message '0' "iPhone 自动交付未完成两份文件的回读核验，请通过上方文件路径传输。诊断日志 $work/devicectl.log"
        return 0
    fi
    iphone_handoff_session_live || return 0
    printf '%s\t%s\t%s\n' "$device" "$installation" "$folder" > "$work/delivered.tsv" &&
        mv -f "$work/delivered.tsv" "$delivered" || return 1
    log_message '0' "已向 iPhone 交付并核验 $address_name 和 $certificate_name。打开「文件 → 我的 iPhone → JobsIM → $folder」。"
    local udid
    udid="$(/usr/bin/plutil -extract result.devices.0.hardwareProperties.udid raw -expect string -o - "$probe/devices.json" 2>/dev/null)" || udid=''
    clean_previous_iphone_handoffs "$work" "$device" "$udid" "$folder" "$receipt_id" "$fingerprint"
}
# 仅做同网调试的人工核对，完整 CA 指纹仍用于证书校验。
lan_ca_debug_code() {
    local hex="${1//:/}"
    [[ "$hex" =~ '^[[:xdigit:]]{64}$' ]] || return 1
    printf '%06d\n' "$((16#${hex[1,8]} % 1000000))"
}
log_lan_ca_debug_code() {
    local code
    if code="$(lan_ca_debug_code "$1")"; then
        log_message '1;31' "iOS Debug 同 Wi-Fi 证书联调码：$code"
    fi
}
# 连接步骤同时写入本轮日志，终端只给标题和实际 URL 加样式。
log_phone_setup() {
    local url="$1" fingerprint="$2" downloads_ready="${3:-0}"
    if [[ "$DEPLOY_MODE" == local && "${LOCAL_ACCESS:-private}" == lan ]]; then
        log_message '1;31' 'iPhone 真机设置（手机和 Mac 接入同一 Wi-Fi）'
    elif [[ -n "$PUBLIC_URL" ]]; then
        log_message '1;31' '手机真机设置（本轮临时公网入口）'
    elif [[ "$DEPLOY_MODE" == server ]]; then
        log_message '1;31' '手机设置（服务器部署）'
    else
        [[ "$DEPLOY_MODE" != local ]] || log_message '1;31' 'iPhone 真机联调请选择「本地部署 → 同一 Wi-Fi 真机调试（局域网）」。'
        return 0
    fi
    if [[ "$DEPLOY_MODE" == local && "${LOCAL_ACCESS:-private}" == lan ]]; then
        if [[ "$downloads_ready" == 1 ]]; then
            log_message '0' '手机浏览器已信任本实例 HTTPS 时，可在同一 Wi-Fi 下载这两个文件：'
            log_message '0' "$url/api/deployment/connection.json"
            log_message '0' "$url/api/deployment/ca.crt"
        else
            log_message '1;33' '本轮未启用手机文件下载，可使用下方本机文件。'
        fi
        log_message '0' '浏览器尚未信任本实例时，可使用下面的 iPhone 直传结果，或将这两个本机文件通过 AirDrop 等文件传输方式传到手机：'
        log_message '0' "部署地址文件：$STATE/connection.json"
        log_message '0' "公开 CA 证书：$STATE/TLS/ca.crt"
        log_message '0' '在 JobsIM 登录设置的「服务器连接」选择「导入部署地址」，打开直传的「部署地址.json」或下载、手动传输的 connection.json。也可手工填入下方地址。'
    else
        log_message '0' "把这份公开连接描述传到手机的「文件」：$STATE/connection.json"
        log_message '0' '在 JobsIM 登录设置的「服务器连接」选择「导入部署地址」，打开 connection.json。也可手工填入下方地址。'
    fi
    log_message '0' "$url"
    if [[ "$DEPLOY_MODE" == local && "${LOCAL_ACCESS:-private}" == lan ]]; then
        log_message '0' '在「实例专用证书信任」选择直传的「信任证书.crt」或下载、手动传输的 ca.crt，并与本终端核对 SHA256 指纹。'
        log_message '0' 'iOS Debug 开发版可输入下方六位联调码，也可使用完整 CA 指纹。'
        log_lan_ca_debug_code "$fingerprint"
        log_message '0' "CA SHA256：$fingerprint"
        log_message '0' '重装 JobsIM 后保持此终端开启，脚本会补送，也可在菜单选「重新发送 iPhone 联调文件」。'
        log_message '0' '点「验证并连接」。如果 iOS 提示访问本地网络，选择允许。保持本部署终端开启。'
    else
        log_message '0' '选择「验证并连接」并核对实例身份。'
    fi
}
# 仅展示无秘密连接身份及CA指纹。
write_connection() {
    local url="${PUBLIC_URL:-${JOBS_IM_PUBLIC_URL:-https://$PUBLIC_HOST:$HTTPS_PORT}}" response deployment fingerprint downloads_ready=0
    response="$(local_api_json /api/bootstrap)" || return $?
    deployment="$(print -r -- "$response" | sed -n 's/.*"deploymentId":"\([^"]*\)".*/\1/p')"
    [[ -n "$deployment" ]] || { print -u2 '公开实例身份缺失。'; return 2; }
    fingerprint="$("$OPENSSL" x509 -in "$STATE/TLS/ca.crt" -noout -fingerprint -sha256 | cut -d= -f2)" || return $?
    origin_bind_deployment "$deployment" || return $?
    write_instance_reference "$deployment" || return $?
    if [[ -n "$PUBLIC_URL" ]]; then
        printf '{"deploymentId":"%s","name":"JobsIM","url":"%s","protocolVersion":"1","tlsTrust":"system","originCaSha256":"%s"}\n' "$deployment" "$url" "$fingerprint" > "$STATE/connection.json" || return $?
    else
        printf '{"deploymentId":"%s","name":"JobsIM","url":"%s","protocolVersion":"1","caSha256":"%s"}\n' "$deployment" "$url" "$fingerprint" > "$STATE/connection.json" || return $?
    fi
    origin_record created connection.json || return $?
    if [[ "$DEPLOY_MODE" == local && "${LOCAL_ACCESS:-private}" == lan ]] && publish_lan_downloads >>"$LOG_FILE" 2>&1; then
        downloads_ready=1
    fi
    print "deploymentId：$deployment"
    print "CA SHA256：$fingerprint"
    print "公开连接描述：$STATE/connection.json"
    if [[ "$DEPLOY_MODE" == local && -z "$PUBLIC_URL" ]]; then
        log_message '0' "浏览器首次打开本地 HTTPS 前，请核对指纹并在登录钥匙串中手动信任本实例公开 CA：$STATE/TLS/ca.crt"
    fi
    [[ "$ACTION" == host-run ]] || log_phone_setup "$url" "$fingerprint" "$downloads_ready"
    if im_qr_available; then print '二维码由本项目锁定的本地编码器生成，显示在当前终端。'; fi
}
# 将本轮文件发布给已通过严格 TLS 检查的局域网进程。
publish_lan_downloads() {
    local staged
    [[ -n "$RUN_DIR" ]] || return 1
    staged="$(mktemp "$RUN_DIR/.phone-connection.XXXXXX")" || return $?
    cat -- "$STATE/connection.json" > "$staged" &&
        mv -f -- "$staged" "$RUN_DIR/phone-connection.json" &&
        local_api_json /api/deployment/connection.json 3 >/dev/null &&
        local_api_json /api/deployment/ca.crt 3 >/dev/null
}
# 只打印网关进程验真的本轮证书下载地址；认证不出现在终端或日志。
show_ngrok_ca_share() {
    [[ "${NGROK_CA_SHARE:-}" == 1 ]] || return 0
    local result="$RUN_DIR/phone-ca-ngrok-url" url count=0
    if [[ -n "${NGROK_SHARE_TOKEN:-}" ]] && command -v ngrok >/dev/null 2>&1; then
        log_message '0' '正在等待核验 ngrok 公开 CA 地址，局域网交付已可用。'
        while (( count < 45 )); do
            if [[ -f "$result" && ! -L "$result" && -O "$result" ]]; then
                IFS= read -r url < "$result" || return 0
                if printf '%s\n' "$url" | LC_ALL=C grep -Eq '^https://[A-Za-z0-9][A-Za-z0-9.-]*/ca[.]crt$'; then
                    log_message '1;31' "ngrok 公开 CA（最长 10 分钟）：$url"
                    log_message '0' '导入前与本终端显示的完整 SHA256 核对。'
                    return 0
                fi
                break
            fi
            sleep 1
            count=$((count+1))
        done
    fi
    log_message '0' "ngrok 公开 CA 尚未就绪，可继续使用局域网或设备文件交付。诊断：$STATE/Logs/server.log；如稍后验真，地址写入 $result"
}
# 先核对旧实例与备份，再启动本轮依赖和应用。
run_instance() {
    confirm_action || return $?
    require_web_source || return $?
    if [[ "$ACTION" == host-run ]]; then
        [[ "$EXPLICIT_STATE/$YES" == 1/1 && "$STATE" != "$DEFAULT_INSTANCE_STATE" ]] || { print -u2 '宿主调试须显式确认并指定独立实例目录。'; return 2; }
        if [[ -e "$STATE/owner" ]]; then
            [[ -f "$STATE/host-chat-debug-owner" && ! -L "$STATE/host-chat-debug-owner" && -O "$STATE/host-chat-debug-owner" && "$(< "$STATE/host-chat-debug-owner")" == jobsim-host-chat-debug-v1 ]] || { print -u2 '既有实例没有宿主调试归属，未接管。'; return 2; }
        fi
        DEPLOY_MODE=local; LOCAL_ACCESS=private; PUBLIC_HOST=127.0.0.1
    else
        [[ ! -e "$STATE/host-chat-debug-owner" && ! -L "$STATE/host-chat-debug-owner" ]] || { print -u2 '本目录属于宿主调试实例，请使用 host-run。'; return 2; }
        select_im_mode || return $?
    fi
    configure_instance_paths || return $?
    assert_owner || return $?
    local RESET_COMPLETED=0
    if [[ "$ACTION" != host-run ]]; then
        source "$REPO/部署/公共组件/数据库数据归零/macos.sh" || return $?
        source "$REPO/部署/公共组件/数据库数据归零/reset.sh" || return $?
        RESET_KEEP_LOCK=1 jobsim_reset_maybe deploy || return $?
    fi
    if [[ "$DEPLOY_MODE" == local ]]; then JOBS_IM_PUBLIC_URL="https://$PUBLIC_HOST:$HTTPS_PORT"; fi
    require_host_space 0 "$STATE" || return $?
    if [[ "$ACTION" == host-run ]]; then
        prepare_session_context || return $?
        find_tools || return $?
    else
        prepare_im_tools || return $?
    fi
    prepare_state; apply_owner_relocation
    if [[ -e "$STATE/Application/database-reset.pending" || -L "$STATE/Application/database-reset.pending" ]]; then
        print -u2 '数据库归零尚未全部完成，请重新运行「数据库数据归零」。'
        return 2
    fi
    if [[ "$ACTION" == host-run && ! -f "$STATE/host-chat-debug-owner" ]]; then
        printf '%s\n' 'jobsim-host-chat-debug-v1' > "$STATE/host-chat-debug-owner" || return $?
        origin_record created host-chat-debug-owner || return $?
    fi
    if [[ "$ACTION" == host-run && ! -f "$STATE/host-chat-ports" ]]; then
        printf '%s %s %s %s %s\n' "$HTTPS_PORT" "$MAIN_PORT" "$JOURNAL_PORT" "$NATS_PORT" "$ROLE_PORT" > "$STATE/host-chat-ports" || return $?
        origin_record created host-chat-ports || return $?
    fi
    if [[ "$RESET_COMPLETED" != 1 && -f "$STATE/Application/instance.json" ]]; then backup_instance; stop_clusters; fi
    stop_backend; stop_nats; stop_clusters; check_ports
    start_startup_guardian || return $?
    prepare_clusters; prepare_databases; prepare_tls; prepare_lan_tls; build_backend; prepare_web_runtime
    start_nats
    local configured_url="${JOBS_IM_PUBLIC_URL:-https://$PUBLIC_HOST:$HTTPS_PORT}"
    [[ "$configured_url" == https://* && "$configured_url" != *'?'* && "$configured_url" != *'#'* ]] || { print -u2 '服务器公开URL必须为明确HTTPS origin。'; return 2; }
    launch_im_backend "$configured_url"
    write_frontend_build_receipt "$configured_url" || return $?
    local public_ca=''
    [[ "$DEPLOY_MODE" != local ]] || public_ca="$STATE/TLS/ca.crt"
    printf 'project=%s\nuid=%s\npg_main=%s\npg_journal=%s\nhttps=%s\nrole_base=%s\n' "$REPO" "$(id -u)" "$MAIN_PORT" "$JOURNAL_PORT" "$HTTPS_PORT" "$ROLE_PORT" > "$STATE/receipt.txt"
    origin_record created receipt.txt
    write_connection
    build_web "$STATE/frontend-build.json" "$public_ca" || return $?
    if [[ "$ACTION" == host-run ]]; then
        publish_host_chat_ready || return $?
        terminal_notice
        start_session_guardian
        release_lock
        stop_startup_guardian
        wait "$SERVER_PID"
        return $?
    fi
    show_im_web_entries || return $?
    show_ngrok_ca_share
    handoff_lan_files_to_iphone || log_message '0' 'iPhone 自动交付未完成，请通过上方文件路径传输两份公开材料。'
    terminal_notice
    prepare_im_qr
    start_session_guardian
    release_lock
    stop_startup_guardian
    if [[ -z "${SSH_CONNECTION:-}" && "$(/usr/bin/stat -f %u /dev/console)" == "$EUID" ]]; then
        open_im_web_entry /website/ || true
    fi
    monitor_im_session
}
# 只有实际网关可按本轮 CA 返回当前组件时，才交付宿主连接材料。
publish_host_chat_ready() {
    local pending="$STATE/Application/host-chat-pending.json" target="$STATE/host-chat-ready.json" url ca
    local widget="$WEB_SOURCE/Public/JobsIMHostChat.js"
    [[ -f "$pending" && ! -L "$pending" && -O "$pending" && "$(stat -f '%Lp' "$pending")" == 600 ]] || { print -u2 '未找到本轮私有宿主接入收据。'; return 2; }
    url="$(/usr/bin/plutil -extract url raw -expect string -o - "$pending")" || return $?
    ca="$(/usr/bin/plutil -extract caFile raw -expect string -o - "$pending")" || return $?
    [[ "$url" == "https://127.0.0.1:$HTTPS_PORT" && "$ca" == "$STATE/TLS/ca.crt" ]] || { print -u2 '宿主调试收据与本轮 TLS 地址不一致。'; return 2; }
    [[ -f "$widget" && "${widget:A}" == "$widget" ]] || { print -u2 "宿主聊天组件缺失或含软链接：$widget"; return 2; }
    local_api_json /JobsIMHostChat.js 5 > "$RUN_DIR/host-chat-widget.js" || return $?
    cmp -s "$RUN_DIR/host-chat-widget.js" "$widget" || { print -u2 'JobsIM 网关提供的宿主组件与当前源码不一致。'; return 2; }
    [[ ! -L "$target" && ( ! -e "$target" || ( -f "$target" && -O "$target" ) ) ]] || return 2
    mv -f -- "$pending" "$target" || return $?
    HOST_READY_ID="$(stat -f '%d:%i' "$target")" || return $?
    print "宿主调试已就绪。私有连接收据：$target"
}
# 用现有自有 LAN 后端处理重装后的首连，不启动或停止服务。
sync_running_iphone() {
    local receipt="$STATE/connection.json" url owner_id server_command fingerprint
    assert_owner || return $?
    if [[ ! -f "$STATE/owner" || ! -f "$receipt" || -L "$receipt" ]] || ! process_matches; then
        print -u2 '没有已归属的运行中 JobsIM 实例，无法补送 iPhone 文件。'
        return 2
    fi
    PUBLIC_HOST="$(wifi_lan_ip)" || return $?
    url="https://$PUBLIC_HOST:$HTTPS_PORT"
    SERVER_PID="$(cat "$STATE/Processes/server.pid")"
    server_command="$(LC_ALL=C ps -ww -p "$SERVER_PID" -o command= 2>/dev/null)" || return $?
    if [[ "$(/usr/bin/plutil -extract url raw -expect string -o - "$receipt" 2>/dev/null)" != "$url" ]] ||
       [[ "$server_command" != *" --addr $PUBLIC_HOST:$HTTPS_PORT "* ||
          "$server_command" != *" --tls-cert "*"/lan-tls."*"/server.crt --tls-key "* ]]; then
        print -u2 '当前会话并非本机 Wi-Fi 局域网部署，未向手机写入文件。'
        return 2
    fi
    DEPLOY_MODE=local; LOCAL_ACCESS=lan
    OPENSSL="${JOBS_IM_OPENSSL:-$(whence -p openssl)}"
    [[ -x "$OPENSSL" ]] || { print -u2 '找不到 OpenSSL，无法核对 CA。'; return 2; }
    prepare_session_context || return $?
    local_api_json /api/health 4 >/dev/null || return $?
    local_api_json /api/bootstrap 4 > "$RUN_DIR/iphone-bootstrap.json" || return $?
    owner_id="$(/usr/bin/plutil -extract deploymentId raw -expect string -o - "$receipt" 2>/dev/null)" || return $?
    [[ "$owner_id" == "$(/usr/bin/plutil -extract deploymentId raw -expect string -o - "$RUN_DIR/iphone-bootstrap.json" 2>/dev/null)" ]] ||
        { print -u2 '健康实例身份与连接收据不符，未向手机写入文件。'; return 2; }
    log_message '0' "$url"
    fingerprint="$("$OPENSSL" x509 -in "$STATE/TLS/ca.crt" -noout -fingerprint -sha256 | cut -d= -f2)" || return $?
    log_lan_ca_debug_code "$fingerprint"
    log_message '0' "CA SHA256：$fingerprint"
    IPHONE_HANDOFF_MONITOR_PID="$$"
    handoff_lan_files_to_iphone retry || return $?
    [[ -f "$RUN_DIR/iphone-delivered.tsv" ]] || { print -u2 "本轮尚未补送成功；日志：$LOG_FILE"; return 2; }
}
# 只读发现工具、归属和状态，不初始化资源。
read_only() {
    print "动作=${ACTION}；不会创建state、启动/停止服务、生成密钥或安装环境。"
    assert_owner
    print "源码=$REPO"
    print "state=$STATE"
    print "HTTPS=${HTTPS_PORT}；独立PG=$MAIN_PORT/${JOURNAL_PORT}；内部端口=${ROLE_PORT}～$ROLE_LAST"
    print '当前是单机原生开发切片：两独立PG集群、按角色数据库与用户、TLS、WebDist；不宣称完整生产／强保护／RPO0。'
    if process_matches; then print '匹配本实例后端仍运行。'; else print '没有已匹配的本实例后端。'; fi
    print '本实例NATS：'; show_endpoint "$JOBS_IM_NATS_URL"
    print "JetStream=$NATS_STORE；token仅私有文件。"
    if nats_process_matches; then print '匹配本实例NATS运行中。'; else print '没有匹配的本实例NATS。'; fi
}
# 按反依赖顺序回收本轮资源并保留数据。
cleanup() {
    local result=$?
    (( ${CLEANING:-0} == 0 )) || return 0
    CLEANING=1
    if (( ${DEPENDENCY_PROGRESS_VISIBLE:-0} )); then printf '\r\033[K' >&2; fi
    stop_startup_guardian
    set +e
    local host_ready="${STATE:-}/host-chat-ready.json"
    if [[ -n "${HOST_READY_ID:-}" && -f "$host_ready" && ! -L "$host_ready" && -O "$host_ready" && "$(stat -f '%d:%i' "$host_ready" 2>/dev/null)" == "$HOST_READY_ID" ]]; then
        rm -f -- "$host_ready"
    fi
    stop_iphone_handoff_probe
    if (( RUN_ACTIVE == 1 )); then
        if [[ -d "$STATE/Lock" && "$(cat "$STATE/Lock/pid" 2>/dev/null)" != "$$" ]]; then
            print '服务退出；已将PG收尾交给持锁的本实例控制事务。'
        else
            if stop_backend && stop_tunnel && stop_nats; then stop_clusters; else print -u2 '应用或broker未证实停止，保留其下游资源。'; fi
        fi
    fi
    RUN_ACTIVE=0
    stop_browser_menu
    expire_im_qr
    cleanup_dependency_commands
    release_lock
    return "$result"
}
# 保留业务退出码并执行精确收尾。
TRAPEXIT() { cleanup; }
# 错误路径复用收尾，避免递归清理。
TRAPZERR() {
    local result=$?
    if (( ${CLEANING:-0} == 1 )); then return 0; fi
    cleanup
    exit "$result"
}
# 中断只处理本轮资源。
TRAPINT() { cleanup; exit 130; }
# 终止信号只处理本轮资源。
TRAPTERM() { cleanup; exit 143; }
# 终端断开只处理本轮资源。
TRAPHUP() { cleanup; exit 143; }
# 展示入口能力；只读动作不需要交互，也不做任何初始化写入。
show_script_intro() {
    print 'JobsIM部署/反部署：本地同 Wi-Fi 调试／正式上线；undeploy仅按原点清理，独立journal/密钥默认保留；stop/backup为运维子动作。'
}
# 按已经解析的模式编排业务，未知归属始终保留。
dispatch_action() {
    case "$ACTION" in
        check|plan|status) read_only ;;
        run|host-run) run_instance ;;
        sync-iphone) sync_running_iphone ;;
        undeploy) undeploy_instance ;;
        reset-database)
            source "$REPO/部署/公共组件/数据库数据归零/macos.sh" || return $?
            source "$REPO/部署/公共组件/数据库数据归零/reset.sh" || return $?
            find_database_reset_tools || return $?
            jobsim_reset_main
            ;;
        stop|backup)
            find_tools; assert_owner; [[ -f "$STATE/owner" ]] || { print '本实例尚未创建；没有停止或清理任何资源。'; return 0; }
            confirm_action; prepare_state; apply_owner_relocation
            RUN_ACTIVE=1
            if [[ "$ACTION" == backup || "$NO_BACKUP" == 0 ]]; then backup_instance; else stop_backend; fi
            stop_nats; stop_clusters; RUN_ACTIVE=0; release_lock
            print '本实例已停止；数据库、对象、CA/私钥、独立journal与既有备份均保留。'
            ;;
        help) print '用法：部署／反部署JobsIM.command check|plan|status|run|host-run|undeploy|backup|stop|reset-database|sync-iphone [--state 绝对目录] [--yes] [--no-backup]；host-run 仅用于已确认的隔离宿主调试实例。' ;;
        *) print -u2 '未知动作；使用--help。'; return 2 ;;
    esac
}
# 唯一入口按展示、配置、参数和业务依次收口。
main() {
    show_script_intro "$@" # 展示本入口能力与只读边界。
    initialize # 解析脚本位置、持久目录和当前源码角色。
    parse_arguments "$@" # 校验显式参数、端口和实例边界。
    dispatch_action # 由选定动作执行只读检查或确认后的生命周期。
}
main "$@"
