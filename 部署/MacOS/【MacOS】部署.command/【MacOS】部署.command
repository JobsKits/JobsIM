#!/bin/zsh
# shell: zsh
# Created by Jobs on 2026年11月14日，星期六.
DEFAULT_ACTION="run"
typeset -A DEPLOYMENT_RESULT_VALUES
# 提示与日志按实际输出通道判色，进入输入状态前复位。
jobs_prompt_print() {
    if [[ -t 0 ]] && jobsim_display_color; then
        printf '\033[1;31m%s\033[0m' "$1"
    else
        printf '%s' "$1"
    fi
}

# 使用当前终端的行编辑，仅在有上一页时拦截左方向键。
# 退页后等当前按键队列安静，再显示上一页，避免旧回车确认新页面。
jobs_config_drain_input() {
    [[ -t 0 || -t 2 ]] || return 0
    local pending_key='' started=$SECONDS
    while IFS= read -r -s -k 1 -t 0.15 pending_key 2>/dev/null; do
        [[ "$pending_key" != $'\003' && "$pending_key" != $'\004' ]] || return 130
        (( SECONDS - started < 2 )) || return 130
    done
    return 0
}

# 终端的普通、应用光标和带修饰键的左方向键共用返回动作。
jobs_config_bind_left() {
    local keymap="$1" widget="$2" modifier
    bindkey -M "$keymap" $'\e[D' "$widget" &&
        bindkey -M "$keymap" $'\eOD' "$widget" &&
        bindkey -M "$keymap" $'\e\e[D' "$widget" &&
        bindkey -M "$keymap" $'\e\eOD' "$widget" || return 1
    for modifier in {2..8}; do
        bindkey -M "$keymap" $'\e[1;'"$modifier"D "$widget" || return 1
    done
}

jobs_config_back_widget() {
    config_went_back=1
    BUFFER=''
    zle accept-line
}
jobs_config_read() {
    local config_went_back=0 read_status=0 KEYTIMEOUT=30
    JOBS_CONFIG_ANSWER=''
    if [[ ! -t 0 ]]; then
        jobs_prompt_print "$1"
        IFS= read -r JOBS_CONFIG_ANSWER || return 130
        return 0
    fi
    local keymap="jobs-config-$$"
    bindkey -N "$keymap" emacs || return 2
    zle -N jobs-config-back jobs_config_back_widget
    if ! jobs_config_bind_left "$keymap" jobs-config-back; then
        bindkey -D "$keymap"
        zle -D jobs-config-back
        return 2
    fi
    local editor_prompt="${1//\%/%%}"
    if [[ "${2:-1}" == 1 ]]; then editor_prompt+="（← 回到上一页配置） "; fi
    if jobsim_display_color; then editor_prompt="%B%F{red}$editor_prompt%f%b"; fi
    vared -e -p "$editor_prompt" -M "$keymap" -m "$keymap" JOBS_CONFIG_ANSWER || read_status=$?
    bindkey -D "$keymap"
    zle -D jobs-config-back
    if (( config_went_back )); then
        jobs_config_drain_input || return $?
        return 10
    fi
    (( read_status == 0 )) && [[ "$JOBS_CONFIG_ANSWER" != *$'\e'* ]] || return 130
}

initialize() {
    setopt NO_NOMATCH PIPE_FAIL
    set -eu
    umask 077
    ACTION="$DEFAULT_ACTION"; YES=0; NO_BACKUP=0; RUN_ACTIVE=0; LOCK_HELD=0; CLEANING=0
    SCRIPT_DIR="${${(%):-%x}:A:h}"
    REPO="${SCRIPT_DIR}/../../.."; REPO="${REPO:A}"
    if [[ -n "${JOBS_DEPLOY_ROOT:-}" ]]; then
        if [[ "$JOBS_DEPLOY_ROOT" != /* || ! -f "$JOBS_DEPLOY_ROOT/项目代码/服务端代码/Go/go.mod" ]]; then
            print -u2 "JOBS_DEPLOY_ROOT 需指向本期 JobsIM 工程的绝对路径。"
            return 2
        fi
        REPO="$(cd -P -- "$JOBS_DEPLOY_ROOT" && pwd -P)" || return 2
    fi
    resolve_web_source
    REPO_ID="$(printf '%s' "$REPO" | shasum -a 256 | cut -c1-16)"
    read_instance_reference || return $?
    SERVER_INSTANCES="$HOME/Library/Application Support/JobsSoftwareProjects/IMServer/Instances"
    LEGACY_INSTANCES="$HOME/Library/Application Support/JobsIM/Instances"
    ENV_ROOT="$HOME/Library/Developer/JobsServices/IMServer/Toolchains"
    if [[ ! -d "$ENV_ROOT" && -d "$HOME/Library/Application Support/JobsIM/Toolchains" ]]; then
        ENV_ROOT="$HOME/Library/Application Support/JobsIM/Toolchains"
    fi
    STATE="${JOBS_IM_DEPLOY_STATE:-$SERVER_INSTANCES/$REPO_ID}"
    if [[ -z "${JOBS_IM_DEPLOY_STATE:-}" ]] &&
       [[ -e "$LEGACY_INSTANCES/$REPO_ID" || -L "$LEGACY_INSTANCES/$REPO_ID" ]]; then
        STATE="$LEGACY_INSTANCES/$REPO_ID"
    fi
    DEFAULT_INSTANCE_STATE="$STATE"
    if [[ -n "${JOBS_IM_DEPLOY_STATE:-}" ]]; then DEFAULT_INSTANCE_STATE=""; fi
    NATS_TOKEN_OVERRIDE="${JOBS_IM_NATS_TOKEN_FILE:-}"
    NATS_URL_OVERRIDE="${JOBS_IM_NATS_URL:-}"
    default_instance_ports
    NATS_MAX_FILE="${JOBS_IM_NATS_MAX_FILE_BYTES:-536870912}"; NATS_MAX_MEMORY="${JOBS_IM_NATS_MAX_MEMORY_BYTES:-33554432}"
    PUBLIC_HOST="${JOBS_IM_PUBLIC_HOST:-127.0.0.1}"
    EXPLICIT_STATE=0; HOST_READY_ID=""; HOST_PORT_BASE=0
    RUN_DIR=""; LOG_FILE="/dev/null"; FZF_EXECUTABLE=""; TUNNEL_PID=""; BROWSER_MENU_PID=""; QR_PAGE=""; QR_ORIGIN=""; QR_BINARY=""; WEB_ENTRIES_ORIGIN=""; DATA_CHOICE=""; DEPLOY_MODE=""; PUBLIC_URL=""; LOCAL_ACCESS=private; CLOUDFLARED_EXECUTABLE=""
    LAN_PHONE_GUIDE_KEY=""; DEPLOYMENT_RESULT_DEFER=0; PRODUCTION_ADMIN_TOKEN=""; PRODUCTION_ADMIN_RECEIPT=""; PRODUCTION_ADMIN_EXPIRES=0
    LAN_CERT=""; NGROK_CA_SHARE_REQUESTED=0; QUICK_REQUESTED=0
    NGROK_SHARE_TOKEN="${NGROK_AUTHTOKEN:-}"
    unset NGROK_AUTHTOKEN
    discover_roles
}
# 只识别两种完整工程布局，旧路径只在当前 Web 目录不存在时使用。
resolve_web_source() {
    WEB_SOURCE="$REPO/项目代码/大前端代码/PC／Web端代码/Web"
    if [[ ! -e "$WEB_SOURCE" && ! -L "$WEB_SOURCE" ]]; then
        WEB_SOURCE="$REPO/项目代码/前端/Web"
    fi
}
require_web_source() {
    local source_file platform website="$REPO/.官网" mermaid="$WEB_SOURCE/node_modules/mermaid/dist/mermaid.min.js"
    local -a sources=("$WEB_SOURCE/package.json" "$WEB_SOURCE/package-lock.json" "$WEB_SOURCE/vite.config.ts"
        "$REPO/项目代码/服务端代码/Go/go.mod" "$REPO/项目代码/服务端代码/Go/cmd/jobsimd/main.go"
        "$REPO/项目代码/项目依赖/JobsIMKits/项目代码/Web/JobsIMHostChat.js" "$website/index.html" "$website/style.css"
        "$website/space.css" "$website/website.js" "$website/translations.js"
        "$website/diagram-viewport.js" "$website/page-jump.css" "$website/page-jump.js"
        "$website/Stars.svg" "$website/Layers.svg" "$website/Globe.svg" "$website/earth.js"
        "$website/component-sites.mjs"
        "$REPO/项目代码/项目依赖/JobsIMKits/.官网/"{index.html,kit.svg,postcard.svg,site.css,site.js,languages.js,report-help.js}
        "$REPO/项目代码/项目依赖/JobsMobileDB/.官网/Src/page.html.in"
        "$REPO/项目代码/项目依赖/JobsMobileDB/.官网/public/"{site.css,report-help.js,Results/latest.json}
        "$REPO/项目代码/项目依赖/JobsMobileDB/.官网/Src/"{main,layers,languages,measurement}.mjs
        "$REPO/项目代码/项目依赖/JobsMobileDB/项目代码/"{Tests/Example.cpp,Tests/Support.hpp,Include/jmdb.h})
    sources+=("$website/offline.js")
    for source_file in "${sources[@]}"; do
        if [[ ! -f "$source_file" || ! -r "$source_file" || ! -s "$source_file" || "${source_file:A}" != "$source_file" ]]; then
            print -u2 "部署源码缺失或含软链接：$source_file"
            return 2
        fi
    done
    if [[ ! -f "$mermaid" || ! -r "$mermaid" || ! -s "$mermaid" ]]; then
        print -u2 "缺少可用的 Web Mermaid 依赖。请进入 $WEB_SOURCE，按 package-lock.json 刷新依赖：./Scripts/准备环境.command/准备环境.command 或 npm ci。"
        return 2
    fi
    local three
    for three in "$WEB_SOURCE/node_modules/three" "$REPO/项目代码/项目依赖/JobsMobileDB/.官网/node_modules/three"; do
        if [[ -f "$three/package.json" && -r "$three/package.json" && -s "$three/package.json" &&
              -f "$three/LICENSE" && -r "$three/LICENSE" && -s "$three/LICENSE" ]]; then
            # npm 可将依赖安装到外部缓存，但本地包必须来自当前工作树。
            local db="$REPO/项目代码/项目依赖/JobsMobileDB/项目代码/Packages/Web"
            [[ "${db:A}" == "$db" && "$WEB_SOURCE/node_modules/@jobs/mobile-db" -ef "$db" ]] || {
                print -u2 "JobsMobileDB 未指向本工程。请检查 $WEB_SOURCE/node_modules/@jobs/mobile-db。"
                return 2
            }
            for source_file in "$WEB_SOURCE/node_modules"/{typescript/bin/tsc,vite/bin/vite.js} "$db"/{package.json,index.mjs,index.d.ts,vite.cjs,vite.d.ts}; do
                [[ -f "$source_file" && -r "$source_file" && -s "$source_file" ]] || {
                    print -u2 "部署所需 Web 依赖缺失或不可读：$source_file"
                    return 2
                }
            done
            return 0
        fi
    done
    print -u2 "缺少 JobsMobileDB 官网的 Three.js 依赖。请进入 $WEB_SOURCE，运行 ./Scripts/准备环境.command/准备环境.command 刷新 Web 依赖。"
    return 2
}
# 从当前Go入口读取端口顺序；治理沿用既有identity数据库，journal保持独立集群。
discover_roles() {
    local raw role
    raw="$(sed -n 's/^[[:space:]]*roles := \[\]string{\(.*\)}/\1/p' "$REPO/项目代码/服务端代码/Go/cmd/jobsimd/main.go" | tr '", ' '   ')"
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
    # 按可见字符映射 SGR，下载出口链接用蓝下划线，其余链接用绿下划线。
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
        urlStarts[offset + at] = (substr(visible, 1, offset + at - 1) ~ /下载出口 [^[:space:]]+ · $/ ? "[34;4m" : "[32;4m")
        urlEnds[offset + at + length(url) - 1] = 1
        offset += at + length(url) - 1; rest = substr(visible, offset + 1)
      }
      for (key in exitStarts) delete exitStarts[key]
      for (key in exitEnds) delete exitEnds[key]
      rest = visible; offset = 0
      while (match(rest, /(退出码|退出状态码|[Ee]xit [Cc]ode|命令返回)[[:space:]:=：为]*-?[0-9]+/)) {
        at = RSTART; size = RLENGTH; token = substr(rest, at, size)
        match(token, /-?[0-9]+$/); token = substr(token, RSTART)
        offset += at + size - 1
        exitStarts[offset - length(token) + 1] = (token + 0 == 0 ? "[1;32m" : "[1;31m")
        exitEnds[offset] = 1; rest = substr(visible, offset + 1)
      }
      output = ""; inURL = 0
      for (idx = 1; idx <= length(visible) + 1; idx++) {
        if (idx in urlStyles) {
          token = urlStyles[idx]; output = output token; urlTrack(token)
          if (inURL) output = output esc inURL
        }
        if (idx > length(visible)) break
        if (idx in urlStarts) { inURL = urlStarts[idx]; output = output esc inURL }
        if (!inURL && idx in exitStarts) output = output esc exitStarts[idx]
        output = output substr(visible, idx, 1)
        if (!inURL && idx in exitEnds) output = output esc "[0m" urlActive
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
# 每次重新检查输出描述符，避免把外层终端的样式带进管道或日志。
jobsim_display_color() {
    setopt localoptions extendedglob
    local key
    JOBSIM_PLAIN_REASON=''
    [[ -t 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]] || return 1
    # 只匹配导出变量名。环境值中的换行、SOURCETREE 字样不表示由该程序启动。
    for key in ${(k)parameters[(I)(#i)(sourcetree|source_tree)*]}; do
        [[ "${parameters[$key]}" != *-export* ]] || return 1
    done
    if [[ -z "${TERM:-}" || "$TERM" == dumb ]]; then
        JOBSIM_PLAIN_REASON='TERM 为空或 dumb'
    elif [[ "${PLAIN_OUTPUT:-0}" == 1 ]]; then
        JOBSIM_PLAIN_REASON='PLAIN_OUTPUT=1'
    elif [[ "${JOBS_IM_DEPLOY_COLOR:-auto}" == never ]]; then
        JOBSIM_PLAIN_REASON='JOBS_IM_DEPLOY_COLOR=never'
    elif (( ${+NO_COLOR} )) && [[ "${JOBS_IM_DEPLOY_COLOR:-auto}" != always ]]; then
        JOBSIM_PLAIN_REASON='已设置 NO_COLOR，空值也生效'
    fi
    [[ -z "$JOBSIM_PLAIN_REASON" ]]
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
    [[ -z "$DEPLOY_MODE" || "$ACTION" == check || "$ACTION" == plan || "$ACTION" == status ]] || { print -u2 -r -- '--mode仅供只读计划，正常部署须经fzf选择。'; return 2; }
    case "$DEPLOY_MODE" in
        ''|local) ;;
        server) select_server_state || return $? ;;
        *) print -u2 -r -- '--mode 须为 local 或 server。'; return 2 ;;
    esac
    configure_instance_paths
}
# 计划与实际部署使用同一个正式实例，显式路径始终优先。
select_server_state() {
    if [[ "$STATE" == "$DEFAULT_INSTANCE_STATE" && "${EXPLICIT_STATE:-0}" == 0 ]]; then
        STATE="$STATE-server"
        if [[ -n "${SERVER_INSTANCES:-}" ]]; then
            STATE="$SERVER_INSTANCES/$REPO_ID-server"
            if [[ -e "$LEGACY_INSTANCES/$REPO_ID-server" || -L "$LEGACY_INSTANCES/$REPO_ID-server" ]]; then
                [[ ! -e "$STATE" && ! -L "$STATE" ]] || { print -u2 '新旧目录同时存在正式实例，请用 --state 明确选择。'; return 2; }
                STATE="$LEGACY_INSTANCES/$REPO_ID-server"
            fi
        fi
    fi
}
# Use the selected instance for database, broker, backup and recovery paths together.
configure_instance_paths() {
    if [[ "${EXPLICIT_STATE:-0}" == 0 && -n "${SERVER_INSTANCES:-}" && "$STATE" == "$DEFAULT_INSTANCE_STATE" &&
          ( -e "$SERVER_INSTANCES/$REPO_ID" || -L "$SERVER_INSTANCES/$REPO_ID" ) &&
          ( -e "$LEGACY_INSTANCES/$REPO_ID" || -L "$LEGACY_INSTANCES/$REPO_ID" ) ]]; then
        print -u2 '新旧目录同时存在同名实例，请核对原件并用 --state 明确选择。'
        return 2
    fi
    [[ "$STATE" == /* && "$STATE" != / && "$STATE" != "$HOME" && ! -L "$STATE" ]] || { print -u2 'state须为独立、非符号链接的绝对目录。'; return 2; }
    [[ "$STATE" != *$'\t'* && "$STATE" != *$'\n'* && "$STATE" != *$'\r'* ]] || return 2
    if [[ "$ACTION" == host-run || ( "$ACTION" == run && ( -n "$DEPLOY_MODE" || "$STATE" != "$DEFAULT_INSTANCE_STATE" ) ) ]]; then
        if [[ -e "$STATE/.Deployment/undeploy" ]]; then print -u2 '此实例已有反部署断点或受保护journal遗留；不得重新初始化业务库，请续原反部署或选择全新state。'; return 2; fi
        if [[ -f "$STATE/Application/restore.pending" ]]; then print -u2 '隔离恢复尚未完成；按原operation继续，当前实例不启动。'; return 2; fi
    fi
    default_instance_ports
    load_restore_layout || return $?
    load_host_chat_ports || return $?
    BACKUPS="${JOBS_IM_BACKUP_DIR:-$HOME/Documents/JobsIMBackups/${STATE:t}}"
    RECOVERY="${JOBS_IM_RECOVERY_DIR:-${STATE:h}/RecoveryKeys/${STATE:t}}"
    assert_plain_ancestry "$STATE" || return $?
    assert_plain_ancestry "$BACKUPS" || return $?
    assert_plain_ancestry "$RECOVERY" || return $?
    STATE="${STATE:A}"; BACKUPS="${BACKUPS:A}"; RECOVERY="${RECOVERY:A}"
    if [[ -e "$STATE/.Deployment/postgresql-19.pending" || -L "$STATE/.Deployment/postgresql-19.pending" ]]; then
        case "$ACTION" in
            check|plan|status|help|upgrade-postgresql) ;;
            *) print -u2 'PostgreSQL 双库切换尚未完成，请使用原实例的 upgrade-postgresql 接续。'; return 2 ;;
        esac
    fi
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
    jobsim_find_pg_tools initdb pg_ctl pg_controldata psql pg_dump pg_restore || return $?
    [[ -x "$GO_TOOL" ]] || { print -u2 '缺受管 Go 工具，可使用 JOBS_IM_GO 指定。'; return 2; }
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
    local root="${ENV_ROOT:-$HOME/Library/Application Support/JobsIM/Toolchains}" candidate version best='' CACHED_TOOL
    local -a candidates
    NATS_BIN="${JOBS_IM_NATS_BIN:-}"
    [[ "$NATS_BIN" != *'://'* && "$NATS_BIN" != *$'\n'* && "$NATS_BIN" != *$'\r'* ]] || { print -u2 'NATS工具须为本地可执行路径；无效输入不回显。'; return 2; }
    if [[ -z "$NATS_BIN" ]]; then
        candidates=("$(command -v nats-server || true)" "$root"/NATS-v*/nats-server-*/nats-server(N))
        if read_cached_native_tool nats-server; then candidates+=("$CACHED_TOOL"); fi
        for candidate in "${candidates[@]}"; do
            [[ -n "$candidate" && -x "$candidate" ]] || continue
            version="$(tool_version nats-server "$candidate")" || continue
            [[ -n "$version" ]] || continue
            if [[ -z "$best" ]] || version_meets_numeric_floor "$version" "$best"; then
                NATS_BIN="$candidate"
                best="$version"
            fi
        done
    fi
    if [[ -z "$NATS_BIN" && "${PREPARING_TOOLS:-0}" == 1 ]]; then NC="$(command -v nc || true)"; return 0; fi
    [[ -n "$NATS_BIN" && -x "$NATS_BIN" ]] || { print -u2 "缺nats-server：检查位置=${NATS_BIN:-PATH及用户受管NATS目录}；用JOBS_IM_NATS_BIN指定已有可执行文件，不自动brew/远程安装。"; return 2; }
    NATS_BIN="${NATS_BIN:A}"; NC="$(command -v nc || true)"
    [[ -x "$NC" ]] || { print -u2 '缺nc，无法做有界NATS认证就绪检查。'; return 2; }
    "$NATS_BIN" --version
}
# 旧根仍在时，仅接受父仓把原 JobsIM 子模块移到同名分组下的基础版。
relocation_source_allowed() {
    local former="$1" parent marker modules link
    [[ "$former" == /* && ! -L "$former" ]] || return 1
    [[ -e "$former" ]] || return 0
    [[ -d "$former" && -O "$former" && "$former" == */JobsIM &&
       "$REPO" == "$former/JobsIM@1" && ! -L "$REPO" && -O "$REPO" ]] || return 1
    for marker in .git .jobsim-local 项目代码 部署 .需求 代码 需求; do
        [[ ! -e "$former/$marker" && ! -L "$former/$marker" ]] || return 1
    done
    parent="${former%/*}"; modules="$parent/.gitmodules"
    [[ -f "$modules" && ! -L "$modules" && -O "$modules" ]] && command -v git >/dev/null || return 1
    [[ "$(git -C "$REPO" rev-parse --show-toplevel)" == "$REPO" &&
       "$(git -C "$REPO" rev-parse --show-superproject-working-tree)" == "$parent" &&
       "$(git -C "$REPO" symbolic-ref -q HEAD)" == refs/heads/main &&
       "$(git config --file "$modules" --get submodule.JobsIM.path)" == JobsIM/JobsIM@1 &&
       "$(git config --file "$modules" --get submodule.JobsIM.branch)" == main ]] || return 1
    link="$(git -C "$parent" ls-files --stage -- JobsIM/JobsIM@1)" || return 1
    [[ "$link" == "160000 "*$' 0\tJobsIM/JobsIM@1' ]] || return 1
    # 仅凭目录布局和复制的引用不能证明原实例归属。
    [[ ! -e "$STATE/.Deployment/undeploy" && ! -L "$STATE/.Deployment/undeploy" &&
       -O "$STATE/Application/instance.json" && ! -L "$STATE/Application" ]] || return 1
    origin_load 1 || return 1
    [[ -f "$STATE/.Deployment/deployment" && ! -L "$STATE/.Deployment/deployment" &&
       -O "$STATE/.Deployment/deployment" && "$(cat "$STATE/.Deployment/deployment")" == "$REF_DEPLOYMENT" ]] || return 1
    owner_registered
}
# 核对登记的原文件，兼容同卷设备号变化。
owner_registered() {
    local recorded actual
    recorded="$(awk -F '\t' '$2=="owner" && $3=="f"{print $4}' "$STATE/.Deployment/resources.tsv")" || return 1
    actual="$(resource_identity "$STATE/owner")" || return 1
    [[ "${recorded#*:}" == "${actual#*:}" ]]
}
# 拒绝其他项目或无收据的非空实例。
assert_owner() {
    RELOCATE_OWNER=0; RELOCATE_FROM=""
    if [[ -n "${REF_ID:-}" && "$STATE" == "$DEFAULT_INSTANCE_STATE" ]]; then
        if [[ ! -f "$STATE/Application/instance.json" || -L "$STATE/Application/instance.json" ]]; then
            print -u2 "本机引用对应的原实例缺失，保留引用，不生成替代身份。请找回原实例目录：$STATE"
            print -u2 "请保留 .jobsim-local/instance.ref、原恢复密钥及备份目录（含隐藏暂存）：${BACKUPS:-$HOME/Documents/JobsIMBackups/${STATE:t}}"
            return 2
        fi
        local bound
        bound="$(sed -n 's/.*"deploymentId":[[:space:]]*"\([^"]*\)".*/\1/p' "$STATE/Application/instance.json")"
        [[ "$bound" == "$REF_DEPLOYMENT" ]] || { print -u2 '本机引用与原部署身份不同，拒绝操作。'; return 2; }
    fi
    if [[ -e "$STATE/owner" || -L "$STATE/owner" ]]; then
        [[ -f "$STATE/owner" && ! -L "$STATE/owner" && -O "$STATE/owner" && "$(sed -n '2p' "$STATE/owner")" == "$(id -u)" ]] || { print -u2 '实例收据用户或文件归属不匹配，拒绝操作。'; return 2; }
        local former
        former="$(sed -n '1p' "$STATE/owner")"
        if [[ "$former" != "$REPO" ]]; then
            [[ -n "${REF_ID:-}" && "$STATE" == "$DEFAULT_INSTANCE_STATE" &&
               "${EXPLICIT_STATE:-0}" == 0 ]] && relocation_source_allowed "$former" || {
                print -u2 '原工作树仍在或搬迁凭据不匹配，拒绝接管。请核对分期目录、分支和本机实例引用。'
                return 2
            }
            RELOCATE_FROM="$former"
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
    owns_transaction_lock || { print -u2 '缺实例锁，拒绝转移路径收据。'; return 2; }
    local expected="$RELOCATE_FROM" instance="$REF_ID" deployment="$REF_DEPLOYMENT" backup next
    read_instance_reference || return $?
    [[ "$instance" == "$REF_ID" && "$deployment" == "$REF_DEPLOYMENT" ]] || return 2
    assert_owner || return $?
    [[ "$RELOCATE_OWNER" == 1 && "$RELOCATE_FROM" == "$expected" ]] || return 2
    origin_load || return $?
    owner_registered || { print -u2 '原归属文件与登记不符，保留原件。'; return 2; }
    # 留存旧 inode，登记更新失败时可连同原文件身份一起恢复。
    backup="$(mktemp -d "$STATE/.Deployment/owner-relocation.XXXXXX")" || return $?
    ln -- "$STATE/owner" "$backup/owner" || return $?
    next="$backup/next"
    printf '%s\n%s\n' "$REPO" "$(id -u)" > "$next" || return $?
    local identity ledger="$STATE/.Deployment/resources.tsv"
    identity="$(resource_identity "$next")" || return 2
    awk -F '\t' -v OFS='\t' -v id="$identity" '$2=="owner"{$4=id; n++} {print} END{if(n!=1) exit 2}' \
        "$ledger" > "$backup/resources.tsv" || return $?
    owns_transaction_lock && [[ "$backup/owner" -ef "$STATE/owner" ]] && owner_registered || return 2
    mv -- "$next" "$STATE/owner" || return $?
    if ! mv -- "$backup/resources.tsv" "$ledger"; then
        mv -- "$backup/owner" "$STATE/owner" || print -u2 "归属回退失败，请保留现场：$backup"
        return 2
    fi
    RELOCATE_OWNER=0
    print '已保留旧归属凭据并接续原实例；部署身份、CA及数据未改变。'
}
# 只有默认调试实例整个目录缺失时才可另建。此时不写引用，也不接管残留目录。
offer_fresh_local_instance() {
    [[ -n "${REF_ID:-}" && "$STATE" == "$DEFAULT_INSTANCE_STATE" &&
       "$YES" == 0 && "${EXPLICIT_STATE:-0}" == 0 && ! -e "$STATE" && ! -L "$STATE" ]] || return 0
    local base fresh
    for base in "$SERVER_INSTANCES" "$LEGACY_INSTANCES"; do
        [[ ! -e "$base/$REF_ID" && ! -L "$base/$REF_ID" &&
           ! -e "$base/$REF_ID-server" && ! -L "$base/$REF_ID-server" ]] || return 0
    done
    [[ -z "${JOBS_IM_BACKUP_DIR:-}${JOBS_IM_RECOVERY_DIR:-}${NATS_TOKEN_OVERRIDE:-}" ]] || return 0
    pick_operation '原调试实例缺失' '新实例从空数据库开始，使用新证书和新身份。旧备份保留。' 0 \
        $'cancel\t取消，保留原引用' $'fresh\t从零部署新的调试实例' || return $?
    [[ "$SELECTED_OPERATION" == fresh ]] || return 130
    fresh="$(/usr/bin/uuidgen | tr -d '-' | tr 'A-F' 'a-f' | cut -c1-16)" || return 2
    [[ "$fresh" =~ '^[0-9a-f]{16}$' && "$fresh" != "$REF_ID" ]] || return 2
    for base in "$SERVER_INSTANCES/$fresh" "$LEGACY_INSTANCES/$fresh" \
                "$SERVER_INSTANCES/RecoveryKeys/$fresh" "$HOME/Documents/JobsIMBackups/$fresh"; do
        [[ ! -e "$base" && ! -L "$base" ]] || return 2
    done
    PREVIOUS_REF_ID="$REF_ID"; PREVIOUS_DEPLOYMENT="$REF_DEPLOYMENT"
    REF_ID=""; REF_DEPLOYMENT=""; REPO_ID="$fresh"
    STATE="$SERVER_INSTANCES/$fresh"; DEFAULT_INSTANCE_STATE="$STATE"
    configure_instance_paths || return $?
    print "将从零部署到 $STATE。连接资料生成后才切换默认引用。"
}
# 在旧引用上串行核对，若原目录恢复或引用已切换，保留所有文件并停止。
replace_missing_reference() (
    local next="$1" previous="$REF_DIR/previous-$PREVIOUS_REF_ID-$REPO_ID.ref" fd base
    owns_transaction_lock || return 2
    [[ -f "$REF_FILE" && -O "$REF_FILE" && ! -L "$REF_FILE" && ! -e "$previous" && ! -L "$previous" ]] || return 2
    zmodload zsh/system && zsystem flock -t 2 -f fd "$REF_FILE" || return 2
    for base in "$SERVER_INSTANCES" "$LEGACY_INSTANCES"; do
        [[ ! -e "$base/$PREVIOUS_REF_ID" && ! -L "$base/$PREVIOUS_REF_ID" &&
           ! -e "$base/$PREVIOUS_REF_ID-server" && ! -L "$base/$PREVIOUS_REF_ID-server" ]] || return 2
    done
    printf 'JobsIM-instance-ref-v1\n%s\n%s\n%s\n' "$PREVIOUS_REF_ID" "$PREVIOUS_DEPLOYMENT" "$(id -u)" |
        cmp -s - "$REF_FILE" || return 2
    ln -- "$REF_FILE" "$previous" && [[ "$previous" -ef "$REF_FILE" ]] || return 2
    mv -- "$next" "$REF_FILE" || return $?
    print "新调试实例已就绪。原引用保存在 $previous"
)
# 默认实例的公开引用不包含密钥，也不写入分发版本。
write_instance_reference() {
    [[ "${EXPLICIT_STATE:-0}" == 0 && "$STATE" == "$DEFAULT_INSTANCE_STATE" ]] || return 0
    local deployment="$1" next
    [[ -z "$REF_DEPLOYMENT" || "$REF_DEPLOYMENT" == "$deployment" ]] || { print -u2 '本机引用与服务端部署身份不同，拒绝替换。'; return 2; }
    [[ ! -L "$REF_DIR" ]] || return 2
    mkdir -p -- "$REF_DIR"
    [[ -d "$REF_DIR" && -O "$REF_DIR" ]] || return 2
    next="$(mktemp "$REF_DIR/.instance-ref.XXXXXX")" || return $?
    printf 'JobsIM-instance-ref-v1\n%s\n%s\n%s\n' "$REPO_ID" "$deployment" "$(id -u)" > "$next" || return $?
    if [[ -n "${PREVIOUS_REF_ID:-}" ]]; then
        replace_missing_reference "$next" || { print -u2 '原引用或目录发生变化，未切换默认实例。'; return 2; }
        PREVIOUS_REF_ID=""; REF_ID="$REPO_ID"; REF_DEPLOYMENT="$deployment"
    else
        mv -- "$next" "$REF_FILE"
    fi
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
    local prompt="$1" header="$2" allow_back="$3" result code=0
    shift 3
    local -a keys
    keys=(--bind='up:up,down:down,tab:down,btab:up,esc:abort,ctrl-c:abort')
    if [[ "$allow_back" == 1 ]]; then
        keys+=(--expect=left,shift-left,alt-left,ctrl-left,alt-shift-left,ctrl-alt-left,ctrl-shift-left,ctrl-alt-shift-left)
        header="$header ← 回到上一页配置。"
    fi
    SELECTED_OPERATION=''
    result="$(printf '%s\n' "$@" | FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' "$FZF_EXECUTABLE" --no-sort --no-multi --layout=reverse --no-height --border --delimiter=$'\t' --with-nth=2 "${keys[@]}" --prompt="$prompt > " --header="$header")" || code=$?
    local pressed_key="${result%%$'\n'*}"
    if [[ "$allow_back" == 1 && ( "$pressed_key" == left || "$pressed_key" == *-left ) ]] && (( code == 0 || code == 1 )); then
        jobs_config_drain_input || return $?
        return 10
    fi
    (( code == 0 )) || { (( code == 1 || code == 130 )) && return 130; return "$code"; }
    if [[ "$allow_back" == 1 && "$result" == $'\n'* ]]; then result="${result#$'\n'}"; fi
    [[ -n "$result" ]] || return 130
    SELECTED_OPERATION="${result%%$'\t'*}"
}
# 最终回车只确认已显示的确切范围；yes、非空输入和EOF均不替代此确认。
confirm_cleanup() {
    if [[ "$DATA_CHOICE" == preserve ]]; then
        log_message '1;33' "将撤回原点登记的程序与运行资料：$STATE"
        print '保留业务数据库与 Application 业务资料。确认范围后，可选择是否归零业务表。'
    else
        log_message '1;31' "将清理原点中本实例新建的程序、业务数据库和运行资料：$STATE"
    fi
    print '保留：独立JournalDatabase、Application/instance.json、Secrets、TLS、归属审计、共享工具链、源码、外置备份和恢复钥。'
    log_message '1;33' "数据方式：$DATA_CHOICE；未知、复用或并发变化对象均保留并报告未完成。"
    if [[ "${1:-0}" == 1 ]]; then
        jobs_config_read '按回车执行以上清理；输入任意文字或输入结束取消：' || return $?
        [[ -z "$JOBS_CONFIG_ANSWER" ]] || return 130
    else
        local answer
        jobs_prompt_print '按回车执行以上清理；输入任意文字或输入结束取消：'
        IFS= read -r answer || return 130
        [[ -z "$answer" ]] || return 130
    fi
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
            if [[ "$relative" == frontend-build.json && -d "$REPO/.jobsim-local/mobile" ]]; then
                mobile_files clear || print -u2 '移动端构建资料未清理，请核对本期实例归属和 Node 环境。'
            fi
            /bin/rm -- "$entry"
        else /bin/rmdir -- "$entry"; fi
    done < "$work/plan.tsv"
    remove_instance_reference
    print complete-protected-retained > "$work/phase"
    log_message '1;33' '反部署清理已完成所列可清资源；独立journal、匹配密钥及原点/复用资料仍保留，整体结果为partial。'
}
# 只移除与本次原点部署身份相同的本机引用。
remove_instance_reference() {
    [[ "${EXPLICIT_STATE:-0}" == 0 && "$STATE" == "$DEFAULT_INSTANCE_STATE" ]] || return 0
    [[ -e "$REF_FILE" || -L "$REF_FILE" ]] || return 0
    local deployment="$(cat "$STATE/.Deployment/deployment" 2>/dev/null || true)"
    [[ -n "$deployment" && -f "$REF_FILE" && ! -L "$REF_FILE" && -O "$REF_FILE" && "$(sed -n '2p' "$REF_FILE")" == "$REPO_ID" && "$(sed -n '3p' "$REF_FILE")" == "$deployment" && "$(sed -n '4p' "$REF_FILE")" == "$(id -u)" ]] || { print -u2 '本机引用不匹配，保留引用；反部署未完成。'; return 2; }
    /bin/rm -- "$REF_FILE"
    /bin/rmdir -- "$REF_DIR" 2>/dev/null || true
}
# 反部署分开选择仅停保留和清理，断点恢复不重新备份或扩大原清理范围。
undeploy_instance() {
    [[ -d "$STATE" ]] || { print '此state尚未创建，没有反部署对象。'; return 0; }
    assert_owner || return $?
    origin_verify_tree 1 || return $?
    local work="$STATE/.Deployment/undeploy" phase="" page=introduction result
    while true; do
        result=0
        case "$page" in
            introduction)
                confirm_action || return $?
                prepare_selector
                find_tools
                page=operation
                ;;
            operation)
                pick_operation '反部署' '默认仅停止并保留；Esc取消，不删除数据。' "$(( 1 - YES ))" $'retain\t仅停止并保留全部资料' $'cleanup\t进入反部署清理' || result=$?
                case "$result" in
                    10) page=introduction; continue ;;
                    0) ;;
                    *) return "$result" ;;
                esac
                case "$SELECTED_OPERATION" in
                    retain)
                        acquire_lock || return $?
                        origin_upgrade || return $?
                        RUN_ACTIVE=1
                        stop_backend || return $?; stop_tunnel || return $?; stop_nats || return $?; stop_clusters || return $?
                        RUN_ACTIVE=0; release_lock
                        log_message '0;32' '本实例已停止；数据及所有原点资源保留。'
                        return 0
                        ;;
                    cleanup) ;;
                    *) return 2 ;;
                esac
                if [[ -f "$work/phase" ]]; then
                    phase="$(cat "$work/phase")"
                    if [[ "$phase" == complete-protected-retained ]]; then print '此前清理已完成可清范围；受保护资料保留，结果仍为partial。'; return 0; fi
                    [[ "$phase" == prepared || "$phase" == deleting ]] || { print -u2 '清理断点不完整，保留现场。'; return 2; }
                    [[ -f "$work/data-choice" && ! -L "$work/data-choice" && -O "$work/data-choice" ]] || return 2
                    DATA_CHOICE="$(cat "$work/data-choice")" || return $?
                    [[ "$DATA_CHOICE" == backup || "$DATA_CHOICE" == clear || "$DATA_CHOICE" == preserve ]] || return 2
                else
                    [[ ! -e "$work" && ! -L "$work" ]] || { print -u2 '存在未封存清理准备目录，保留并停止；不重新初始化。'; return 2; }
                    phase=''
                    DATA_CHOICE=preserve
                fi
                page=confirm
                ;;
            confirm)
                if [[ -n "$phase" ]]; then
                    acquire_lock || return $?
                    undeploy_verify_plan || return $?
                fi
                confirm_cleanup 1 || result=$?
                case "$result" in
                    10)
                        if [[ -n "$phase" ]]; then release_lock || return $?; fi
                        page=operation
                        continue
                        ;;
                    0) ;;
                    *) return "$result" ;;
                esac
                if [[ -n "$phase" ]]; then
                    undeploy_delete_plan || return $?
                    release_lock
                    return 0
                fi
                page=reset
                ;;
            reset)
                RESET_KEEP_LOCK=1 jobsim_reset_maybe undeploy 1 || result=$?
                case "$result" in
                    10) page=confirm ;;
                    0) break ;;
                    *) return "$result" ;;
                esac
                ;;
        esac
    done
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
# 仅解析公网出口地区，不输出或保存 IP。
jobs_download_region() {
  local trace code=0
  JOBS_ROUTE_REGION="${JOBS_DOWNLOAD_REGION:-}"
  if [ -z "$JOBS_ROUTE_REGION" ]; then
    trace="$(curl -q -fsS --proto '=https' --connect-timeout 2 --max-time 3 --max-filesize 4096 \
      https://www.cloudflare.com/cdn-cgi/trace 2>/dev/null)" || code=$?
    [ "$code" -lt 128 ] || return "$code"
    if [ "$code" -eq 0 ]; then
      JOBS_ROUTE_REGION="$(printf '%s\n' "$trace" | LC_ALL=C awk '/^loc=/{n++; if ($0 ~ /^loc=[A-Z][A-Z]$/) c=substr($0,5)} END{if (n==1) print c}')"
    fi
  fi
  case "$JOBS_ROUTE_REGION" in
    CN|cn) JOBS_ROUTE_REGION=CN ;;
    XX|T1|'') JOBS_ROUTE_REGION=unknown ;;
    [A-Z][A-Z]|overseas|OVERSEAS) JOBS_ROUTE_REGION=overseas ;;
    *) JOBS_ROUTE_REGION=unknown ;;
  esac
}
jobs_download_route_notice() {
  if [ -n "$2" ] && jobsim_display_color >&2; then
    printf '下载出口 %s · \033[34;4m%s\033[0m\n' "$1" "$2" >&2
  else
    printf '下载出口 %s · %s\n' "$1" "${2:-未取得有效样本，沿用原配置}" >&2
  fi
}
# 只查询公网出口地区。包索引做小流量传输探测，失败不重放安装命令。
jobs_package_source() {
  local official="$1" mirror="$2" probe="$3" region
  local origin rate best=0 code
  JOBS_PACKAGE_SOURCE=''
  command -v curl >/dev/null 2>&1 || return 0
  jobs_download_region || return $?
  region="$JOBS_ROUTE_REGION"
  case "$region" in CN) set -- "$mirror" "$official" ;; *) set -- "$official" ;; esac
  for origin in "$@"; do
    code=0
    rate="$( { curl -q -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 2 --max-time 4 \
      --max-filesize 1048576 --speed-limit 32768 --speed-time 3 \
      --write-out '\n%{http_code} %{size_download} %{speed_download} %{time_starttransfer}\n' \
      "$origin/$probe" 2>/dev/null || printf '\nFAILED %s\n' "$?"; } | LC_ALL=C awk '
        /"name"[[:space:]]*:/ || /<a [^>]*href=.*(whl|tar\.gz)/ || /^v[0-9]+\.[0-9]+\.[0-9]+/ {valid=1}
        END{if ($1=="FAILED") exit $2; if (valid && $1==200 && $2>0 && $3>0) print int(($2<16384 && $4<1) ? 65536 : $3)}')" || code=$?
    [ "$code" -lt 128 ] || return "$code"
    [ "$code" -eq 0 ] || continue
    case "$rate" in ''|*[!0-9]*) continue ;; esac
    if [ "$rate" -gt "$best" ]; then best="$rate"; JOBS_PACKAGE_SOURCE="$origin"; fi
    if [ "$rate" -ge 32768 ]; then break; fi
  done
  jobs_download_route_notice "$region" "$JOBS_PACKAGE_SOURCE"
}
# 保留用户 GOENV、私有源、显式空值和离线配置，不改变校验数据库。
jobs_go_source() {
  local config proxy
  [ -z "${GOPROXY+x}" ] || return 0
  config="$(GOTOOLCHAIN=local "$1" env GOENV 2>/dev/null)" || return 0
  if [ "$config" != off ] && [ -f "$config" ]; then
    [ -r "$config" ] && ! grep -q '^GOPROXY=' "$config" || return 0
  fi
  proxy="$(GOTOOLCHAIN=local "$1" env GOPROXY 2>/dev/null)" || return 0
  [ "$proxy" = 'https://proxy.golang.org,direct' ] || return 0
  jobs_package_source https://proxy.golang.org https://goproxy.cn 'golang.org/x/text/@v/list' || return $?
  case "$JOBS_PACKAGE_SOURCE" in
    https://goproxy.cn) export GOPROXY='https://goproxy.cn|https://proxy.golang.org|direct' ;;
    https://proxy.golang.org) export GOPROXY='https://proxy.golang.org|direct' ;;
  esac
}
# 只为有官方 SHA256 锁的 Go / Node 归档切换传输源，校验仍由原流程执行。
jobs_archive_source() {
  local mirror
  JOBS_ARCHIVE_URL="$1" JOBS_ARCHIVE_NEXT='' JOBS_ARCHIVE_SPEED=1024 JOBS_ARCHIVE_SECONDS=45
  command -v curl >/dev/null 2>&1 || return 0
  case "$1" in
    https://go.dev/dl/go[0-9]*.tar.gz) mirror="https://mirrors.aliyun.com/golang/${1##*/}" ;;
    https://nodejs.org/dist/v[0-9]*/node-v*.tar.*) mirror="https://npmmirror.com/mirrors/node/${1#https://nodejs.org/dist/}" ;;
    *) return 0 ;;
  esac
  jobs_download_region || return $?
  if [ "$JOBS_ROUTE_REGION" = CN ]; then
    JOBS_ARCHIVE_URL="$mirror" JOBS_ARCHIVE_NEXT="$1"
  else
    case "$1" in
      https://go.dev/dl/*) JOBS_ARCHIVE_NEXT="https://dl.google.com/go/${1##*/}" ;;
      https://nodejs.org/dist/*) JOBS_ARCHIVE_NEXT="https://nodejs.org/download/release/${1#https://nodejs.org/dist/}" ;;
    esac
  fi
  JOBS_ARCHIVE_SPEED=32768 JOBS_ARCHIVE_SECONDS=20
  jobs_download_route_notice "$JOBS_ROUTE_REGION" "$JOBS_ARCHIVE_URL"
}

jobs_archive_fallback() {
  [ -n "$JOBS_ARCHIVE_NEXT" ] || return 1
  case "$1:${2:-}" in
    5:*|6:*|7:*|16:*|18:*|28:*|33:*|35:*|52:*|55:*|56:*|92:*|22:403|22:404|22:408|22:429|22:5??|22:) ;;
    *) return 1 ;;
  esac
  JOBS_ARCHIVE_URL="$JOBS_ARCHIVE_NEXT" JOBS_ARCHIVE_NEXT='' JOBS_ARCHIVE_SPEED=1024 JOBS_ARCHIVE_SECONDS=45
  printf '下载过慢或不可用，切换到 %s，仍核对官方摘要。\n' "$JOBS_ARCHIVE_URL" >&2
}

# 官方归档逐次有界获取；网络故障持续重试，摘要/权限/来源错误直接停止。
download_verified() {
  local routed=''
  local source_url="$1" target_file="$2" expected="$3" single_attempt="${4:-0}" actual code http_code delay=1
  local transfer_log="$2.transfer.log" headers="$2.headers"
  case "$source_url" in https://*) ;; *) fail '官方来源必须为HTTPS。';; esac
  require_host_space 0 "${target_file:h}" || return $?
  log_message '0;34' "来源｜$source_url"
  log_message '0;34' "目标｜$target_file"
  while :; do
    if [ -f "$target_file.part" ] && [ "$(hash_file "$target_file.part")" = "$expected" ]; then mv "$target_file.part" "$target_file" || fail '无法保存校验后的归档。'; return 0; fi
    if [ -z "$routed" ]; then
      jobs_archive_source "$source_url" || return $?
      source_url="$JOBS_ARCHIVE_URL" routed=1
    fi
    code=0; http_code=''
    if command -v curl >/dev/null 2>&1; then
      : > "$headers" || return $?
      run_dependency_command "$target_file.http" --download "$target_file.part" "$headers" curl -q --proto '=https' --proto-redir '=https' --fail --location --silent --show-error --stderr "$transfer_log" --dump-header "$headers" --connect-timeout 10 --speed-limit "$JOBS_ARCHIVE_SPEED" --speed-time "$JOBS_ARCHIVE_SECONDS" --max-filesize "$HOST_ALLOWANCE" --continue-at - --write-out '%{http_code}' --output "$target_file.part" "$source_url" || code=$?
      http_code="$(cat "$target_file.http" 2>/dev/null || true)"
      [ "$code" -lt 128 ] || exit "$code"
      if [ "$code" != 0 ]; then
        require_host_space 0 "${target_file:h}" || return $?
        if [ "$code" = 23 ] || grep -Eiq 'no space left|disk quota exceeded|failure writing output|failed writing (body|received data)' "$transfer_log" 2>/dev/null; then
          fail "无法写入下载目标，已停止重试。详见 $transfer_log"
        fi
        if jobs_archive_fallback "$code" "$http_code"; then source_url="$JOBS_ARCHIVE_URL"; continue; fi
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
    (( ! single_attempt )) || return "$code"
    dependency_retry_wait "$delay" "官方归档暂未获取完成"
    require_host_space 0 "${target_file:h}" || return $?
    [ "$delay" -ge 15 ] || delay=$((delay * 2)); [ "$delay" -le 15 ] || delay=15
  done
}
# 只为缺失工具读取本仓锁定清单并安装到机器环境缓存。
install_cached_tool() {
  local tool="$1" row="${2:-}" single_attempt="${3:-0}" version filename expected source_url kind
  [ -n "$row" ] || row="$(awk -F '\t' -v t="$tool" -v o="$PLATFORM_OS" -v a="$PLATFORM_ARCH" '$1==t&&$2==o&&$3==a{print;exit}' "$JOBSIM_ASSETS/deploy-tools.lock.tsv")"
  [ -n "$row" ] || fail "缺少${tool}的$PLATFORM_OS/${PLATFORM_ARCH}官方锁定包。"
  version="$(printf '%s\n' "$row" | cut -f4)"; filename="$(printf '%s\n' "$row" | cut -f5)"
  expected="$(printf '%s\n' "$row" | cut -f6)"; source_url="$(printf '%s\n' "$row" | cut -f7)"; kind="$(printf '%s\n' "$row" | cut -f8)"
  if [[ "$tool" == go ]]; then
    jobsim_install_go_cache "$version" "$filename" "$expected" "$source_url" "$single_attempt"
    return $?
  fi
  jobsim_install_native_tool "$tool" "$version" "$filename" "$expected" "$source_url" "$kind" "$single_attempt"
}
# 只读检查与宿主调试都能发现此前安装的工具，不为检查创建文件。
read_cached_native_tool() {
  local root="${ENV_ROOT:-$HOME/Library/Application Support/JobsIM/Toolchains}"
  CACHED_TOOL=''
  [[ -d "$root/Tools/$1" ]] || return 1
  jobsim_cached_native_tool "$@"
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
  local partial="$1" headers="$2" bytes=0 total='' fraction display suffix="${3:-}"
  if [[ -f "$partial" ]]; then bytes="$(/usr/bin/stat -f %z "$partial" 2>/dev/null)" || bytes=0; fi
  if [[ -s "$headers" ]]; then total="$(dependency_download_size "$headers")" || total=''; fi
  if [[ "$total" == <-> ]] && (( total > 0 && total <= HOST_ALLOWANCE )); then
    fraction=$(( bytes >= total ? 10000 : bytes * 10000 / total ))
    printf -v display '%d.%02d%%' "$((fraction / 100))" "$((fraction % 100))"
    if (( COLUMNS <= 0 || COLUMNS > 15 )); then display="下载 $display"; fi
  elif (( COLUMNS > 0 && COLUMNS < 35 )); then
    display="${bytes} B"
  elif (( bytes > 0 )); then
    display="已下载 $bytes 字节"
  else
    display="正在连接下载来源…"
  fi
  printf '\r\033[K%s%s' "$display" "$suffix" >&2
}
# 只在交互终端刷新，日志保留结果和原始下载错误。
run_dependency_command() {
  local output="$1" owner_identity worker result=0 partial='' headers='' started=$SECONDS
  local DEPENDENCY_PROGRESS_VISIBLE=0 frame=1
  local -a turns=('|' '/' '-' '\')
  shift
  if [[ "${1:-}" == --download ]]; then
    partial="$2"; headers="$3"; shift 3
    if deploy_stage_timer_available; then DEPENDENCY_PROGRESS_VISIBLE=1; fi
  fi
  owner_identity="$(LC_ALL=C ps -p "$$" -o lstart= -o command= 2>/dev/null)"
  dependency_command_worker "$$" "$owner_identity" "$output" "$@" &
  worker=$!
  while (( DEPENDENCY_PROGRESS_VISIBLE )) && kill -0 "$worker" 2>/dev/null; do
    render_dependency_download "$partial" "$headers" " $turns[frame]"
    frame=$((frame % 4 + 1))
    sleep 0.2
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
  local source="$JOBSIM_ASSETS/依赖版本"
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
    nats-server) info="$("$candidate" --version 2>/dev/null)" || return 1; printf '%s\n' "$info" | sed -nE 's/^nats-server: v([0-9]+\.[0-9]+\.[0-9]+)$/\1/p';;
    cloudflared) info="$("$candidate" --version 2>/dev/null)" || return 1; printf '%s\n' "$info" | sed -nE 's/^cloudflared version ([0-9]+\.[0-9]+(\.[0-9]+)?)([[:space:]].*)?$/\1/p';;
    *) return 1;;
  esac
}
# 编译器最低兼容版本以实际后端模块为准。
minimum_go_version() {
    awk '$1 == "go" {print $2; exit}' "$REPO/项目代码/服务端代码/Go/go.mod"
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
        "$HOME/Library/Developer/JobsServices/IMServer/Toolchains"/Go/go*/*/go/bin/go(N)
        "$HOME/Library/Application Support/JobsIM/Toolchains"/Go/go*/*/go/bin/go(N)
        "$HOME/Library/Application Support/JobsIM/Toolchains"/go*/go/bin/go(N)
        "$HOME/Library/Caches/JobsIM/Toolchains"/go*/go/bin/go(N)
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
  local tool="$1" candidate="$2" target="$3" version digest=''
  if [[ "$candidate" == "$ENV_ROOT/Tools/$tool/"* ]]; then
    [[ "${candidate:h:h:h:t}" != "$target" ]] || digest="${(L)RESOLVED_SHA}"
    jobsim_native_receipt "$tool" "${candidate:h:h}" "$digest" || return 1
  fi
  tool_healthy "$tool" "$candidate" || return 1
  case "$candidate" in "$PROJECT_ENV_DIR"/Tools/*)
    local cache_root="${candidate%/*}"
    [ "$tool" != go ] || cache_root="${candidate%/go/bin/go}"
    [ -f "$cache_root/executable.sha256" ] && [ "$(cat "$cache_root/executable.sha256")" = "$(hash_file "$candidate")" ] || return 1;;
  esac
  version="$(tool_version "$tool" "$candidate")" || return 1
  if [[ "$tool" == go && "$candidate" == "${ENV_ROOT:-$HOME/Library/Application Support/JobsIM/Toolchains}"/Go/* &&
        "${RESOLVED_TOOL:-}/${RESOLVED_VERSION:-}" == "go/$version" ]]; then
    jobsim_go_cache_receipt "$candidate" "$RESOLVED_SHA" || return 1
  fi
  [ -n "$version" ] && tool_at_least "$version" "$target"
}
# 每次正常部署重新查官方稳定发行版，只有临时网络失败持续重试。
resolve_latest_asset() {
  local tool="$1" single_attempt="${2:-0}" row code delay=1 expected_url label
  local -a arguments
  label="$tool"
  [[ "$tool" != postgres ]] || label=PostgreSQL
  arguments=(--tool "$tool" --os "$PLATFORM_OS" --arch "$PLATFORM_ARCH" --locked-manifest "$JOBSIM_ASSETS/deploy-tools.lock.tsv")
  if [[ "$tool" == go ]]; then
    local minimum="$(minimum_go_version)"
    [[ "$minimum" =~ '^[0-9]+\.[0-9]+(\.[0-9]+)?$' ]] || fail '后端 go.mod 缺少有效的 Go 最低版本。'
    arguments+=(--minimum-go "$minimum")
  fi
  while :; do
    if run_dependency_command "$RUN_DIR/dependency-latest-$tool.tsv" "$DEPENDENCY_RESOLVER" "${arguments[@]}"; then row="$(cat "$RUN_DIR/dependency-latest-$tool.tsv")"; break; else code=$?; fi
    [ "$code" -lt 128 ] || exit "$code"
    [ "$code" = 75 ] || fail "官方 ${label} 版本或摘要无法确认，停止部署；详见日志。"
    (( ! single_attempt )) || return "$code"
    dependency_retry_wait "$delay" "官方 ${label} 版本查询暂未完成"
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
  local tool="$1" single_attempt="${2:-0}" explicit='' initial='' candidate version current_version best='' best_version='' directory relative target row kind
  local -a go_candidates
  resolve_latest_asset "$tool" "$single_attempt" || return $?
  target="$RESOLVED_VERSION"; row="$RESOLVED_ROW"; kind="$RESOLVED_KIND"
  case "$tool" in
    go) explicit="${JOBS_IM_GO:-}"; initial="${GO_EXECUTABLE:-}"; directory=Go; relative=go/bin/go; read_go_candidates;;
    fzf) explicit="${WB_FZF_BIN:-}"; initial="${FZF_EXECUTABLE:-}"; directory=Fzf; relative=fzf;;
    cloudflared) explicit="${WB_CLOUDFLARED_BIN:-}"; initial="${CLOUDFLARED_EXECUTABLE:-}"; directory=Cloudflared; relative=cloudflared;;
  esac
  [ -n "$initial" ] || initial="$(command -v "$tool" 2>/dev/null || true)"
  current_version="$(tool_version "$tool" "$initial" 2>/dev/null || true)"
  if [ -n "$explicit" ]; then
    case "$explicit" in /*) ;; *) explicit="$PROJECT_DIR/$explicit";; esac
    if [[ "$tool" == cloudflared ]] && tool_healthy "$tool" "$explicit" &&
       ! tool_meets_version "$tool" "$explicit" "$target"; then
      initial="$explicit"
      explicit=''
    fi
  fi
  if [ -n "$explicit" ]; then
    tool_meets_version "$tool" "$explicit" "$target" || fail "显式${tool}未达到官方稳定目标${target}或功能不兼容；请更新显式配置，原文件保留。"
    best="$explicit"
  else
    [ "$kind" != unsupported ] || fail "官方${tool} ${target}未提供$PLATFORM_OS/${PLATFORM_ARCH}成品；仅可显式指定匹配的原生新版工具。"
    local CACHED_TOOL=''
    if [[ "$tool" != go ]]; then read_cached_native_tool "$tool" "$target" "$RESOLVED_SHA" || CACHED_TOOL=''; fi
    for candidate in "$initial" "$CACHED_TOOL" "$(command -v "$tool" 2>/dev/null || true)" "${go_candidates[@]}" "$ENV_ROOT/$directory"/*/"$PLATFORM_LABEL-$PLATFORM_ARCH/$relative" "$PROJECT_ENV_DIR/Tools/$directory"/*/"$PLATFORM_LABEL-$PLATFORM_ARCH/$relative"; do
      tool_meets_version "$tool" "$candidate" "$target" || continue
      version="$(tool_version "$tool" "$candidate")"
      if [ -z "$best" ] || tool_at_least "$version" "$best_version"; then best="$candidate"; best_version="$version"; fi
    done
    if [ -z "$best" ]; then
      install_cached_tool "$tool" "$row" "$single_attempt" || return $?
      best="$TOOL_RESULT"
    fi
    tool_meets_version "$tool" "$best" "$target" || fail "${tool}采用版本复检未达到官方目标，停止部署。"
  fi
  version="$(tool_version "$tool" "$best")"
  TOOL_VERSION_ROW="$(tool_version_table_row "$tool" "${current_version:-未安装或不可识别}" "$target" "$version" "$best")"
  case "$tool" in go) GO_EXECUTABLE="$best";; fzf) FZF_EXECUTABLE="$best";; cloudflared) CLOUDFLARED_EXECUTABLE="$best";; esac
}
# 保留原始列值，等全部工具检查结束后按内容决定列宽。
tool_version_table_row() {
    printf '%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" "$5"
}
show_tool_version_table() {
    local table
    table="$(jobsim_render_tool_table "$@")" || return $?
    log_message '0;34' "$table"
}
# 菜单引导完成后，最终构建与运行统一采用重新核验的稳定版本。
prepare_latest_tools() {
    local go_row
    resolve_latest_tool go || return $?
    go_row="$TOOL_VERSION_ROW"
    resolve_latest_tool fzf || return $?
    show_tool_version_table "$go_row" "$TOOL_VERSION_ROW"
    # cloudflared 在本机健康并确认公开后单独准备。
}
# Go 代理缓存用 ! 加小写字母表示原路径或版本中的大写字母。
go_module_cache_key() {
  local LC_ALL=C
  printf '%s\n' "$1" | awk '{
    for (i=1; i<=length($0); i++) {
      c=substr($0,i,1)
      printf "%s", (c ~ /^[A-Z]$/ ? "!" tolower(c) : c)
    }
  }'
}
# 按确切版本更新本轮候选，回归通过后供后端编译使用。
stage_module_updates() {
  local source="$1" report="$2" module current target extra cache coordinate
  local base="$RUN_DIR/module-manifests/backend-check/module.mod"
  local selected="$RUN_DIR/backend-update-versions.txt"
  local -a updates=() archives=()
  while IFS=$'\t' read -r module current target extra; do
    [[ "$module" != -* && "$module" =~ '^[A-Za-z0-9._/-]+$' &&
       "$target" =~ '^v[0-9][A-Za-z0-9.+-]*$' && -n "$current" && -z "$extra" ]] || return 2
    updates+=("$module@$target")
  done < "$report"
  (( ${#updates} > 0 )) || return 2
  (prepare_module_copy "$source" backend-update) || return $?
  local MODULE_MODFILE="$RUN_DIR/module-manifests/backend-update/module.mod"
  cmp -s "$base" "$MODULE_MODFILE" &&
    cmp -s "${base%.mod}.sum" "${MODULE_MODFILE%.mod}.sum" || return 2
  local -x GOROOT='' GOWORK=off GOTOOLCHAIN=local GOTELEMETRY=off GOFLAGS=-buildvcs=false
  cache="$("$GO_EXECUTABLE" env GOMODCACHE 2>>"$LOG_FILE")" || cache=''
  if [[ "$cache" == /* ]]; then
    for coordinate in "${updates[@]}"; do
      module="$(go_module_cache_key "${coordinate%@*}")"
      target="$(go_module_cache_key "${coordinate##*@}")"
      archives+=("$cache/cache/download/$module/@v/$target.zip")
    done
  fi
  run_deploy_stage '更新本轮后端依赖' "$source" --module-progress "${archives[@]}" -- \
    run_dependency_command "$RUN_DIR/backend-update.out" \
    "$GO_EXECUTABLE" get -modfile="$MODULE_MODFILE" "${updates[@]}" || return $?
  run_deploy_stage '核对本轮后端依赖版本' "$source" run_dependency_command "$selected" \
    "$GO_EXECUTABLE" list -m -mod=readonly -modfile="$MODULE_MODFILE" -f '{{.Path}} {{.Version}}{{if .Replace}} replaced{{end}}' all || return $?
  awk -F '\t' '
    FILENAME == ARGV[1] { wanted[$1] = $3; next }
    { count = split($0, row, " "); if (count == 2 && row[1] in wanted && row[2] == wanted[row[1]]) delete wanted[row[1]] }
    END { for (key in wanted) exit 1 }
  ' "$report" "$selected" || return 2
  run_deploy_stage '回归本轮后端依赖' "$source" run_dependency_command "$RUN_DIR/backend-update-test.out" \
    "$GO_EXECUTABLE" test -count=1 -mod=readonly -modfile="$MODULE_MODFILE" ./... || {
      local code=$?
      if [[ -r "$RUN_DIR/backend-update-test.out" ]]; then cat -- "$RUN_DIR/backend-update-test.out" >> "$LOG_FILE" || true; fi
      return "$code"
    }
  run_deploy_stage '持久化后端依赖锁' "$source" "$DEPENDENCY_RESOLVER" --publish-module-update \
    --go-bin "$GO_EXECUTABLE" --module-dir "$source" --modfile "$base" --candidate-modfile "$MODULE_MODFILE"
}
offer_backend_dependency_update() {
  local source="$1" report="$2" answer code
  if [[ "${YES:-0}" == 1 || ! -t 0 || ! -t 1 ]]; then
    log_message '0;34' '已跳过后端依赖更新，按现有源码锁构建。'
    return 0
  fi
  log_message '0;34' '更新通过回归后写入源码 go.mod 与 go.sum，后续部署沿用新版本。'
  jobs_prompt_print '直接回车更新后端依赖，输入任意字符后回车跳过：'
  if ! IFS= read -r answer || [[ -n "$answer" ]]; then
    log_message '0;34' '已跳过后端依赖更新，按现有源码锁构建。'
    return 0
  fi
  if stage_module_updates "$source" "$report"; then
    log_message '0;32' '后端依赖更新及回归通过，已持久写入源码依赖锁。'
  else
    code=$?
    (( code < 128 )) || return "$code"
    log_message '1;33' "后端依赖更新或回归未通过（退出码 $code），本轮按现有源码锁构建。诊断：$LOG_FILE"
  fi
}
# 二维码工具只报告，后端允许在本轮部署前确认候选。
check_module_updates() {
  local name="$1" source="$2" code output="$RUN_DIR/module-updates-$1.txt" seconds="${WB_DEPENDENCY_CHECK_TIMEOUT_SECONDS:-}"
  if [[ -z "$seconds" ]]; then
    seconds=30
    if [[ "$name" == backend ]]; then seconds=45; fi
  fi
  case "$seconds" in ''|*[!0-9]*) fail 'WB_DEPENDENCY_CHECK_TIMEOUT_SECONDS须为1..300秒。';; esac
  [ "$seconds" -ge 1 ] && [ "$seconds" -le 300 ] || fail '业务依赖检查超时须为1..300秒。'
  prepare_module_copy "$source" "$name-check"
  log_message '0;34' "业务依赖检查｜$name｜最多${seconds}秒，仅检查当前模块路径；源码依赖锁保持不变。"
  if (configure_go_module_source && GOROOT= run_deploy_stage "检查 $name 依赖" "$source" run_dependency_command "$output" "$DEPENDENCY_RESOLVER" --module-report --go-bin "$GO_EXECUTABLE" --module-dir "$source" --modfile "$MODULE_MODFILE" --timeout-seconds "$seconds"); then
    if [ -s "$output" ]; then
      log_message '1;33' "业务库可更新｜$name｜需单独升级与回归："
      awk -F '\t' 'NF==3{printf "%s %s -> %s\n",$1,$2,$3}' "$output" | tee -a "$LOG_FILE"
      if [[ "$name" == backend ]]; then offer_backend_dependency_update "$source" "$output" || return $?; fi
    else log_message '0;34' "业务依赖检查完成｜${name}当前模块路径未报告更新；未检查换路径的新主版本。"; fi
  else
    code=$?
    [ "$code" = 3 ] || fail "业务依赖检查的参数、路径或源码锁校验失败（$name，退出码$code）；停止核对。" "$code"
    log_message '1;33' "业务依赖检查未完成或超时｜$name｜按现有锁构建，不视为已确认最新；详见日志。"
  fi
}
# 后端和二维码各自独立检查，客户端工具链不在本部署中暗中升级。
check_business_dependencies() {
  check_module_updates backend "$PROJECT_DIR/项目代码/服务端代码/Go" || return $?
  if [[ "${DEPLOY_MODE:-}" != local || "${LOCAL_ACCESS:-private}" != private ]]; then
    check_module_updates qr "$JOBSIM_ASSETS/地址二维码"
  fi
}

# 对实际调用的工具执行最小版本和必要参数健康检查。
tool_healthy() {
  local tool="$1" candidate="$2" info minimum architecture cache='' reported
  [ -n "$candidate" ] && [ -x "$candidate" ] || return 1
  case "$tool" in
    go)
      architecture="${PLATFORM_ARCH:-$(uname -m)}"
      [[ "$architecture" != x86_64 ]] || architecture=amd64
      if [[ "$candidate" == "${ENV_ROOT:-$HOME/Library/Application Support/JobsIM/Toolchains}"/Go/* ]]; then
        jobsim_go_cache_receipt "$candidate" || return 1
        cache="${candidate%/go/bin/go}"
      fi
      reported="$(GOROOT= GOTOOLCHAIN=local GOTELEMETRY=off "$candidate" version 2>/dev/null)" || return 1
      [[ "$reported" == "go version go"*" darwin/$architecture" ]] || return 1
      [[ -z "$cache" || "$reported" == "go version ${cache:h:t} darwin/$architecture" ]] || return 1
      info="${reported#go version go}"; info="${info% darwin/*}"
      minimum="$(minimum_go_version)" || return 1
      version_meets_numeric_floor "$info" "$minimum";;
    fzf) FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' "$candidate" --version >/dev/null 2>&1 && FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' "$candidate" --help 2>/dev/null | grep -- '--expect' >/dev/null &&
      printf 'jobsim-selector-probe\n' | FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' "$candidate" --no-height --bind='ctrl-c:print(__jobsim_interrupt)+accept' --filter=jobsim-selector-probe >/dev/null 2>&1;;
    cloudflared)
      minimum="$(/usr/bin/file -bL -- "$candidate")" || return 1
      case "${PLATFORM_ARCH:-}:$minimum" in
        arm64:*Mach-O*arm64*|amd64:*Mach-O*x86_64*) ;;
        *) return 1;;
      esac
      minimum="$(tool_version cloudflared "$candidate")" || return 1
      [[ -n "$minimum" ]] || return 1
      info="$("$candidate" tunnel --help 2>/dev/null)" || return 1
      # cloudflared documents --protocol but hides it from tunnel --help.
      [[ "$info" == *--url* && "$info" == *--config* && "$info" == *--no-autoupdate* &&
         "$info" == *--origin-ca-pool* && "$info" == *--origin-server-name* ]];;
    *) return 1;;
  esac
}
# 菜单出现前先找本机可用版本，选定模式后再核对官方稳定版本。
prepare_fzf() {
  local candidate="${WB_FZF_BIN:-$(command -v fzf 2>/dev/null || true)}" CACHED_TOOL project_id
  if tool_healthy fzf "$candidate"; then FZF_EXECUTABLE="$candidate"; return 0; fi
  if read_cached_native_tool fzf; then FZF_EXECUTABLE="$CACHED_TOOL"; return 0; fi
  project_id="$(printf '%s' "$PROJECT_DIR" | cksum | awk '{print $1}')"
  for candidate in "$ENV_ROOT/Projects/JobsIM/$project_id"/Tools/Fzf/*/"$PLATFORM_LABEL-$PLATFORM_ARCH"/fzf; do
    if tool_healthy fzf "$candidate"; then FZF_EXECUTABLE="$candidate"; return 0; fi
  done
  install_cached_tool fzf || return $?
  FZF_EXECUTABLE="$TOOL_RESULT"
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
  install_cached_tool go || return $?
  GO_EXECUTABLE="$TOOL_RESULT"
}
# 为本地模式复用健康cloudflared，缺失时校验安装锁定版本。

# 输出纯文本审计并只给实际终端加颜色，不改调用方或系统配置。
log_message() {
    local style="$1" message="$2" color=0
    jobsim_display_color && color=1
    printf '%s\n' "$message" | jobsim_display_text "$color" "$style" "${LOG_FILE:-/dev/null}"
}
# 在最终结果前缓存已验证的部署字段。
log_deployment_value() {
    local label="$1" value="$2" style="${3:-1}"
    DEPLOYMENT_RESULT_VALUES[$label]="$value"
    [[ "${DEPLOYMENT_RESULT_DEFER:-0}" == 1 ]] && return 0
    log_message "$style" "$label：$value"
}
# Go 不公开 ZIP 总长，进度以已缓存数量和正在写入的归档字节表示。
render_go_module_progress() {
    local since="$1" elapsed="$2" archive partial modified size
    local cached=0 bytes=0
    shift 2
    for archive in "$@"; do
        if [[ -s "$archive" && -s "${archive}hash" ]]; then
            (( cached+=1 ))
            continue
        fi
        for partial in "$archive"<->.tmp(N.); do
            read -r modified size <<< "$(/usr/bin/stat -f '%m %z' "$partial" 2>/dev/null)" || continue
            [[ "$modified" == <-> && "$size" == <-> ]] && (( modified >= since )) || continue
            bytes=$(( bytes + size ))
        done
    done
    if (( COLUMNS > 0 && COLUMNS < 42 )); then
        printf '\r\033[K%d/%d · %ds' "$cached" "$#" "$elapsed"
    elif (( COLUMNS > 0 && COLUMNS < 90 )); then
        printf '\r\033[KZIP %d/%d · %d B · %ds' "$cached" "$#" "$bytes" "$elapsed"
    elif (( bytes > 0 )); then
        printf '\r\033[KGo 依赖下载｜ZIP 缓存 %d/%d｜正在写入 %d 字节｜已用 %d 秒' "$cached" "$#" "$bytes" "$elapsed"
    else
        printf '\r\033[KGo 依赖下载｜ZIP 缓存 %d/%d｜等待下载或校验｜已用 %d 秒' "$cached" "$#" "$elapsed"
    fi
}
# 串行输出真实构建内容和计时，只有完整行之间才能重绘。
render_deploy_stage() (
    local started="$1" limit="${2:-}" since="${3:-}" chunk read_result elapsed last=-1 visible=0 line_start=1
    local frame=1 display='' width=0
    local -a turns=('|' '/' '-' '\')
    local -a archives=("${@[4,-1]}")
    trap - EXIT ZERR
    trap '(( ! visible )) || printf "\r\033[K"' EXIT
    trap 'exit 129' HUP
    trap 'exit 130' INT
    trap 'exit 143' TERM
    while :; do
        if sysread -t 0.2 chunk; then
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
            # 扫描归档最多每秒一次，等待数据时只轮换行尾。
            if (( elapsed != last || width != COLUMNS )); then
                width=$COLUMNS
                if (( ${#archives} > 0 )); then
                    display="$(render_go_module_progress "$since" "$elapsed" "${archives[@]}")" || return 1
                elif [[ -n "$limit" ]]; then
                    if (( width > 0 && width < 27 )); then
                        display=$'\r\033[K'"${elapsed}/${limit}s"
                    else
                        display=$'\r\033[K'"已等待 $elapsed 秒 / $limit 秒"
                    fi
                elif (( width > 0 && width < 27 )); then
                    display=$'\r\033[K'"${elapsed}s"
                else
                    display=$'\r\033[K'"进行中，已用 $elapsed 秒"
                fi
                last="$elapsed"
            fi
            printf '%s %s' "$display" "$turns[frame]" || return 1
            visible=1
            frame=$((frame % 4 + 1))
        fi
    done
    # 补齐末尾未换行的输出，让阶段结果从下一行开始。
    if (( ! line_start )); then printf '\n'; fi
    return 0
)
deploy_stage_timer_available() {
    [[ -t 0 && -t 2 ]] && jobsim_display_color && zmodload -F zsh/system b:sysread
}
# 交互终端显示实时计时，审计日志只写起止并保留构建原退出码。
run_deploy_stage() {
    setopt localoptions pipefail
    local label="$1" directory="$2" started=$SECONDS result=0 elapsed since=''
    local -a archives=()
    shift 2
    if [[ "${1:-}" == --module-progress ]]; then
        shift
        while (( $# > 0 )) && [[ "$1" != -- ]]; do
            archives+=("$1")
            shift
        done
        [[ "${1:-}" == -- ]] || return 2
        shift
        if (( ${#archives} > 0 )); then since="$(/bin/date +%s)"; fi
    fi
    log_message '1;31' "部署阶段｜$label｜开始"
    if deploy_stage_timer_available; then
        (cd -- "$directory" && "$@") 2>&1 | render_deploy_stage "$started" '' "$since" "${archives[@]}" || result="${pipestatus[1]}"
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
    PROJECT_DIR="$REPO"
    ENV_ROOT="${ENV_ROOT:-$HOME/Library/Developer/JobsServices/IMServer/Toolchains}"
    if [[ "$ENV_ROOT" == "$HOME/Library/Developer/JobsServices/IMServer/Toolchains" ]]; then
        assert_plain_ancestry "$ENV_ROOT" || return $?
        mkdir -p -- "${ENV_ROOT:h:h}" || return $?
    fi
    PROJECT_ENV_DIR="$RUN_DIR/bootstrap-environment"
    PLATFORM_OS=darwin; PLATFORM_LABEL=MacOS
    case "$(uname -m)" in arm64) PLATFORM_ARCH=arm64;; x86_64) PLATFORM_ARCH=amd64;; *) fail '当前架构无可验证工具路线。';; esac
    WB_FZF_BIN="${JOBS_IM_FZF_BIN:-}"
    WB_CLOUDFLARED_BIN="${JOBS_IM_CLOUDFLARED_BIN:-}"
    WB_DEPENDENCY_CHECK_TIMEOUT_SECONDS="${JOBS_IM_DEPENDENCY_CHECK_TIMEOUT_SECONDS:-}"
    log_message '1;36' "本轮工具检查与诊断：$RUN_DIR"
}
# 选择器自动发现健康候选，缺失才按可验证锁引导到本轮目录。
prepare_selector() {
    prepare_session_context
    prepare_fzf
}
# 验证私有 IPv4，局域网地址发现与终端扫码共用同一检查。
is_im_private_ipv4() {
    print -r -- "$1" | /usr/bin/awk -F. '
        NF == 4 && $0 ~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/ &&
        $2 <= 255 && $3 <= 255 && $4 <= 255 &&
        ($1 == 10 || ($1 == 172 && $2 >= 16 && $2 <= 31) || ($1 == 192 && $2 == 168)) {
            valid = 1
        }
        END { if (NR != 1 || !valid) exit 2 }
    '
}
# 只取 Mac 的 Wi-Fi 私有 IPv4，避免选中 VPN、回环或公网接口。
wifi_lan_ip() {
    local interface ip
    interface="$(LC_ALL=C /usr/sbin/networksetup -listallhardwareports | /usr/bin/awk '/^Hardware Port: Wi-Fi$/ { getline; print $2; exit }')" || return 2
    [[ "$interface" =~ '^en[0-9]+$' ]] || return 2
    ip="$(/usr/sbin/ipconfig getifaddr "$interface")" || return 2
    is_im_private_ipv4 "$ip" || return $?
    print -r -- "$ip"
}
# 首屏和模式确认均在接管旧服务之前，取消不会停止既有实例。
select_im_mode() {
    local page=mode previous=mode result initial_state="$STATE"
    local initial_url="${JOBS_IM_PUBLIC_URL:-}" initial_host="$PUBLIC_HOST"
    prepare_selector || return $?
    while true; do
        result=0
        case "$page" in
            introduction)
                show_script_intro
                confirm_action || return $?
                page=mode
                ;;
            mode)
                STATE="$initial_state"
                JOBS_IM_PUBLIC_URL="$initial_url"
                PUBLIC_HOST="$initial_host"
                pick_operation '部署模式' '↑/↓选择、回车确认；Esc取消。' "$(( 1 - YES ))" $'local\t本地调试（同一 Wi-Fi 真机）' $'server\t正式上线（正式 HTTPS）' || result=$?
                case "$result" in
                    10) page=introduction; continue ;;
                    0) DEPLOY_MODE="$SELECTED_OPERATION" ;;
                    *) return "$result" ;;
                esac
                case "$DEPLOY_MODE" in
                    local)
                        LOCAL_ACCESS=lan
                        PUBLIC_HOST="$(wifi_lan_ip)" || { print -u2 '未获取 Mac Wi-Fi 的私有 IPv4，请先让手机和 Mac 接入同一 Wi-Fi 网络。'; return 2; }
                        JOBS_IM_PUBLIC_URL="https://$PUBLIC_HOST:$HTTPS_PORT"
                        log_message '0;34' '同一 Wi-Fi 真机调试只开放实例 HTTPS 网关。健康检查通过后显示手机设置。'
                        log_message '1;31' '本地调试访问方式｜请在菜单中用方向键选择，再按回车确认。'
                        page=delivery
                        ;;
                    server) page=server ;;
                    *) return 2 ;;
                esac
                ;;
            delivery)
                QUICK_REQUESTED=0
                pick_operation '本地调试访问方式' '↑/↓ 选择，按回车确认当前项。默认局域网 IP。Esc 取消。' 1 $'lan\t局域网 IP（同网真机，默认）' $'quick\t局域网 IP ＋ 临时 HTTPS 域名（Cloudflare Tunnel）' || result=$?
                case "$result" in
                    10) page=mode ;;
                    0)
                        case "$SELECTED_OPERATION" in
                            quick)
                                QUICK_REQUESTED=1
                                log_message '0;32' '已选本地调试访问方式：局域网和 Cloudflare Tunnel。'
                                ;;
                            lan) log_message '0;32' '已选本地调试访问方式：仅局域网。' ;;
                            *) return 2 ;;
                        esac
                        previous=delivery
                        page=reset
                        ;;
                    *) return "$result" ;;
                esac
                ;;
            server)
                local server_url="$initial_url"
                if [[ -z "$server_url" ]]; then
                    jobs_config_read '服务器HTTPS origin（例如https://chat.example.com，无路径；空输入取消）：' || result=$?
                    case "$result" in
                        10) page=mode; continue ;;
                        0) server_url="$JOBS_CONFIG_ANSWER" ;;
                        *) return "$result" ;;
                    esac
                fi
                [[ "$server_url" =~ '^https://[A-Za-z0-9][A-Za-z0-9.-]*(:[1-9][0-9]{0,4})?/?$' ]] || { print -u2 '服务器模式必须提供明确HTTPS origin。'; return 2; }
                JOBS_IM_PUBLIC_URL="${server_url%/}"
                local authority="${JOBS_IM_PUBLIC_URL#https://}"
                PUBLIC_HOST="${authority%%:*}"
                if [[ "$authority" == *:* ]] && (( ${authority##*:} > 65535 )); then
                    print -u2 '正式 HTTPS 端口超过 65535。'
                    return 2
                fi
                case "${PUBLIC_HOST:l}" in localhost|127.*|0.0.0.0) print -u2 '正式上线需要可达的服务器地址。'; return 2 ;; esac
                select_server_state || return $?
                log_message '1;36' "正式上线实例目录：$STATE"
                print '服务器模式使用正式反向代理和证书，须核验外部 HTTPS 信任链及实例身份。'
                page=reset
                ;;
            reset)
                configure_instance_paths || return $?
                if [[ "$ACTION" == run && "$DEPLOY_MODE" == local && -t 0 ]]; then
                    offer_fresh_local_instance || return $?
                fi
                assert_owner || return $?
                RESET_KEEP_LOCK=1 jobsim_reset_maybe deploy 1 || result=$?
                case "$result" in
                    10) page="$previous" ;;
                    *) return "$result" ;;
                esac
                ;;
        esac
    done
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
        local CACHED_TOOL
        if read_cached_native_tool node "${target:-0.0.0}" "${RESOLVED_SHA:-}"; then
            candidates=("$CACHED_TOOL" "${candidates[@]}")
        fi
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
    local tool candidate current target latest row kind label major CACHED_TOOL
    major="$(jobsim_pg_required_major)" || return $?
    for tool in node nats-server postgres; do
        resolve_latest_asset "$tool"
        latest="$RESOLVED_VERSION"; target="$latest"; row="$RESOLVED_ROW"; kind="$RESOLVED_KIND"
        case "$tool" in
            node) select_native_node "$target"; candidate="$NODE_NATIVE_PATH"; current="$NODE_NATIVE_VERSION" ;;
            nats-server)
                candidate="$NATS_BIN"
                if [[ -z "${JOBS_IM_NATS_BIN:-}" ]]; then
                    if read_cached_native_tool nats-server "$target" "${RESOLVED_SHA:-}"; then
                        candidate="$CACHED_TOOL"
                    elif [[ "$candidate" == "${ENV_ROOT:-$HOME/Library/Application Support/JobsIM/Toolchains}/Tools/nats-server/"* ]]; then
                        candidate=''
                    fi
                fi
                current="$(tool_version nats-server "$candidate")" || current=''
                current="${current:-0.0.0}" ;;
            postgres) candidate="$PG_BIN/pg_ctl"; current="$(jobsim_pg_tool_version "$PG_BIN")"; target="$(print -r -- "$row" | cut -f4)" ;;
        esac
        label="$tool"
        [[ "$tool" != postgres ]] || label=PostgreSQL
        [[ -n "$current" ]] || fail "无法核验当前 ${label} 版本。"
        if [[ "$tool" == postgres ]]; then
            log_message '0;34' "PostgreSQL 官方最新=$latest；本机=$current；本实例要求 ${major}.x。"
            [[ "${current%%.*}" == "$major" ]] || fail "请为 JobsIM 提供 PostgreSQL ${major}.x 配套工具。"
            if [[ "$major" == 18 ]]; then
                log_message '1;33' '继续使用 PostgreSQL 18 管理现有实例。升级前须单独迁移和验证业务库与独立日志库。'
                continue
            fi
            [[ "${latest%%.*}" == "$major" ]] || continue
        fi
        log_message '1;36' "工具核验：$label；实际=$current；官方目标=$target；时间=$(date -u +%Y-%m-%dT%H:%M:%SZ)；位置=$candidate"
        if tool_at_least "$current" "$target"; then
            if [[ "$tool" == node ]]; then export PATH="${candidate:h}:$PATH"; elif [[ "$tool" == nats-server ]]; then NATS_BIN="$candidate"; fi
            continue
        fi
        [[ "$tool" != postgres && "$kind" != unsupported ]] || fail "当前 ${label} 未达官方目标；缺可验证本平台原生包时须由操作者提供健康候选，不改既有数据库。"
        case "$tool" in node) [[ -z "${JOBS_IM_NODE:-}" ]] || fail '显式 Node 或配套 npm 不可用，或 Node 版本未达标。';; nats-server) [[ -z "${JOBS_IM_NATS_BIN:-}" ]] || fail '显式NATS过旧，保留原文件。';; esac
        install_cached_tool "$tool" "$row" || fail "无法准备 $label $target，请检查工具缓存权限、安装包和平台架构。"
        if [[ "$tool" == node ]]; then export PATH="${TOOL_RESULT:h}:$PATH"; else NATS_BIN="$TOOL_RESULT"; fi
    done
}
# 只有选择模式后才查询官方稳定目标；业务锁文件以只读副本检查。
prepare_im_tools() {
    prepare_go || return $?
    prepare_dependency_resolver
    prepare_latest_tools
    GO_TOOL="$GO_EXECUTABLE"
    jobs_go_source "$GO_TOOL" || return $?
    PREPARING_TOOLS=1
    JOBS_IM_GO="$GO_TOOL"
    find_tools || return $?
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
# 75 表示现有进程仍可继续等待，76 表示进程已退出，只能重建或回退。
report_im_tunnel_exit() {
    local phase="$1"
    if grep -Eq 'quick tunnel provisioning failed with status 429([[:space:]:]|$)' "$RUN_DIR/tunnel.log"; then
        log_message '1;33' 'Cloudflare Tunnel｜申请临时域名时收到 HTTP 429，进程已退出。可稍候重建穿透，或回退到局域网。'
    else
        log_message '1;33' "Cloudflare Tunnel｜$phase，进程已退出。"
    fi
    return 76
}
# 域名或节点晚就绪时可继续等待同一进程，已切换的本机网关无需再次重启。
continue_im_tunnel() {
    local deadline="$1" address=""
    if [[ -z "$PUBLIC_URL" ]]; then
        while (( SECONDS < deadline )); do
            process_live "$TUNNEL_PID" || { report_im_tunnel_exit '尚未分配临时域名'; return $?; }
            address="$(grep -Eo 'https://[a-zA-Z0-9-]+\.trycloudflare\.com' "$RUN_DIR/tunnel.log" | tail -1 || true)"
            [[ -z "$address" ]] || break
            sleep .5
        done
        if [[ -z "$address" ]]; then
            log_message '1;33' 'Cloudflare Tunnel｜等待分配临时域名超时。'
            return 75
        fi
        stop_backend || return $?
        rm -f -- "$RUN_DIR/phone-ca-ngrok-request" "$RUN_DIR/phone-ca-ngrok-url" || return $?
        launch_im_backend "$address" || return $?
        PUBLIC_URL="$address"
    fi
    until grep -Fq 'Registered tunnel connection' "$RUN_DIR/tunnel.log"; do
        process_live "$TUNNEL_PID" || { report_im_tunnel_exit '节点尚未注册'; return $?; }
        if (( SECONDS >= deadline )); then
            log_message '1;33' 'Cloudflare Tunnel｜等待节点注册超时。'
            return 75
        fi
        sleep .5
    done
    verify_public_origin "$PUBLIC_URL" quick
}
# 严格本机健康后建 Quick，通过进程登记和节点注册再开始公网探测。
start_im_tunnel() {
    [[ "$DEPLOY_MODE" == local && "$LOCAL_ACCESS" == quick ]] || return 0
    local timeout="${JOBS_IM_TUNNEL_START_TIMEOUT:-45}" deadline identity_attempt=0 started command
    [[ "$timeout" =~ '^[1-9][0-9]{0,2}$' ]] && (( timeout <= 600 )) || return 2
    print '{}' > "$RUN_DIR/quick-empty.yml" || return $?
    : > "$RUN_DIR/public-probe.log" || return $?
    run_im_quick_client > "$RUN_DIR/tunnel.log" 2>&1 &
    TUNNEL_PID=$!
    deadline=$(( SECONDS + timeout ))
    while [[ "$(ps -ww -p "$TUNNEL_PID" -o command= 2>/dev/null || true)" != *"$CLOUDFLARED_EXECUTABLE"* && $identity_attempt -lt 20 ]]; do
        process_live "$TUNNEL_PID" || break
        sleep .05
        (( identity_attempt+=1 ))
    done
    log_message '0;36' 'Cloudflare Tunnel｜等待分配域名并连接节点。'
    if ! process_live "$TUNNEL_PID" ||
       ! started="$(LC_ALL=C ps -p "$TUNNEL_PID" -o lstart= 2>/dev/null)" ||
       ! command="$(ps -ww -p "$TUNNEL_PID" -o command= 2>/dev/null)"; then
        report_im_tunnel_exit '尚未分配临时域名'
        return $?
    fi
    print -r -- "$started" > "$STATE/Processes/tunnel.start" &&
        print -r -- "$command" > "$STATE/Processes/tunnel.command" &&
        print -r -- "$TUNNEL_PID" > "$STATE/Processes/tunnel.pid" || return $?
    continue_im_tunnel "$deadline"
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
        lan_connection_file="$RUN_DIR/phone-connection.json"
        if [[ "$LOCAL_ACCESS" == lan && "${NGROK_CA_SHARE_REQUESTED:-0}" == 0 ]]; then
            ngrok_share=on-demand
            ngrok_token="${NGROK_SHARE_TOKEN:-}"
        fi
    fi
    local web="$WEB_RUNTIME/site"
    local deployment_mode=online
    if [[ "$DEPLOY_MODE" == local ]]; then deployment_mode=debug; fi
    local -a registration_flags=()
    if [[ "$DEPLOY_MODE" == local && "${LOCAL_ACCESS:-private}" != quick ]]; then
        registration_flags=(--local-test-registration)
    fi
    NGROK_AUTHTOKEN="$ngrok_token" JOBS_IM_NGROK_CA_SHARE="$ngrok_share" JOBS_IM_LAN_CONNECTION_FILE="$lan_connection_file" JOBS_IM_HOST_CHAT_CONFIG="$host_chat_config" JOBS_IM_JOURNAL_DATABASE_URL="$JOBS_IM_JOURNAL_DATABASE_URL" JOBS_IM_PUBLIC_URL="$url" "$STATE/Bin/JobsIMd" --service all --deployment-mode "$deployment_mode" --addr "$listen_ip:$HTTPS_PORT" --internal-base-port "$ROLE_PORT" --state-dir "$STATE/Application" --tls-cert "$certificate" --tls-key "$STATE/TLS/server.key" --web-dir "$web" "${registration_flags[@]}" "${host_chat_flags[@]}" > "$STATE/Logs/server.log" 2>&1 &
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
prepare_im_qr_binary() {
    [[ -x "${QR_BINARY:-}" ]] && return 0
    QR_BINARY="$RUN_DIR/address-qr"
    if ! GOTOOLCHAIN=local run_deploy_stage '编译二维码编码器' "$JOBSIM_ASSETS/地址二维码" "$GO_TOOL" build -buildvcs=false -mod=readonly -o "$QR_BINARY" .; then
        QR_BINARY=""
        return 1
    fi
}
# 绑定二维码只发往当前交互终端，不进入公开二维码或部署日志。
render_im_admin_qr() {
    [[ -t 1 ]] || return 0
    local size height width
    local -a display_options=()
    size="$(/bin/stty size < /dev/tty 2>/dev/null)" || return 1
    read -r height width <<< "$size"
    [[ "$height" == <-> && "$width" == <-> ]] || return 1
    prepare_im_qr_binary || return 1
    if jobsim_display_color; then display_options+=(--ansi); fi
    print -r -- "$1" | /usr/bin/env -u NO_COLOR "$QR_BINARY" --authenticator --terminal-width "$width" --terminal-height "$height" "${display_options[@]}"
}
# 在已验证的调试 HTTPS 网址下显示终端二维码，失败时说明原因。
render_im_entry_qr() {
    local origin="$1" route="$2" size height width output
    [[ "${DEPLOY_MODE:-}" == local && -n "$origin" && "$origin" == "${WEB_ENTRIES_ORIGIN:-}" &&
       -t 0 && -t 1 ]] || return 0
    if [[ -n "${PUBLIC_URL:-}" ]]; then
        [[ "$origin" == "$PUBLIC_URL" && "$origin" =~ '^https://[a-z0-9-]+\.trycloudflare\.com$' ]] || return 0
    else
        [[ "${LOCAL_ACCESS:-private}" == lan && "$origin" == "${JOBS_IM_PUBLIC_URL:-}" &&
           "$origin" == "https://$PUBLIC_HOST:$HTTPS_PORT" ]] || return 0
        is_im_private_ipv4 "$PUBLIC_HOST" || return 0
    fi
    if ! jobsim_display_color; then
        log_message '0' '终端已关闭彩色显示，请使用网页二维码。'
    elif [[ ! -x "${QR_BINARY:-}" ]]; then
        log_message '1;33' '终端二维码编码器不可用，可使用上方网址。'
    elif ! size="$(/bin/stty size 2>/dev/null)" ||
         ! IFS=$' \t' read -r height width <<< "$size" ||
         [[ "$height" != <1-> || "$width" != <1-> ]]; then
        log_message '1;33' '未读到当前终端的行列数，请使用网页二维码。'
    elif output="$(/usr/bin/env -u NO_COLOR "$QR_BINARY" --terminal-entry "$origin$route" --terminal-width "$width" --terminal-height "$height" --ansi 2>&1)" &&
         [[ -n "$output" ]]; then
        printf '%s\n' "$output"
    else
        log_message '1;33' "终端二维码未显示（${width} 列 × ${height} 行）：${output:-编码器没有输出}。可打开网页二维码。"
    fi
}
# 输出已验证的入口，保留独立浏览器扫码页供各模式使用。
prepare_im_qr() {
    local origin="${WEB_ENTRIES_ORIGIN:-}" index
    local -a entries=()
    local -a labels=('项目官网' '后端管理' '用户端')
    local -a routes=('/website/' '/admin/' '/')
    local qr_directory="$RUN_DIR/AccessQR"
    expire_im_qr
    [[ -n "$origin" && "$origin" == "${PUBLIC_URL:-${JOBS_IM_PUBLIC_URL:-}}" ]] || return 0
    if im_qr_available; then
        if [[ -e "$qr_directory" || -L "$qr_directory" ]]; then
            # 已打开的旧页需要保留自己的失效标记。
            qr_directory="$(mktemp -d "$RUN_DIR/AccessQR.XXXXXXXX")" || qr_directory=''
        fi
        for index in 1 2 3; do entries+=(--entry "${labels[index]}|$origin${routes[index]}"); done
        if [[ -n "$qr_directory" ]] && prepare_im_qr_binary; then
            QR_PAGE="$qr_directory/index.html"
            QR_ORIGIN="$origin"
            if ! "$QR_BINARY" --output-dir "$qr_directory" --title 'JobsIM访问入口' --matrix-only "${entries[@]}" \
                > /dev/null 2>"$RUN_DIR/qr-error.log" || ! im_qr_page_ready; then
                expire_im_qr
            fi
        fi
        if [[ -z "${QR_PAGE:-}" ]]; then
            log_message '1;33' '扫码页准备失败，以下 HTTPS 地址仍可使用。'
        fi
    fi
    for index in 1 2 3; do
        printf '\n'
        log_im_result_emphasis "${labels[index]}"
        log_message '1;32;4' "$origin${routes[index]}"
        render_im_entry_qr "$origin" "${routes[index]}"
        if (( index == 2 )); then show_im_debug_admin "$origin"; fi
    done
    printf '\n'
    log_message '0' "JobsIMKits 官网：$origin/website/JobsIMKits/"
    log_message '0' "JobsMobileDB 官网：$origin/website/JobsMobileDB/"
    if [[ -n "${QR_PAGE:-}" ]]; then
        printf '\n'
        log_message '0' "网页二维码：$QR_PAGE"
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
    rm -f -- "$RUN_DIR/phone-ca-ngrok-request" "$RUN_DIR/phone-ca-ngrok-url" || return $?
    launch_im_backend "$JOBS_IM_PUBLIC_URL" || return $?
    write_connection || return $?
    if [[ "${1:-}" != initial ]]; then
        show_im_web_entries || return $?
        [[ "${DEPLOYMENT_RESULT_DEFER:-0}" == 1 ]] || prepare_im_qr
    fi
    print '公开入口已撤销；已严格恢复局域网 HTTPS。'
}
# Preflight on the deployment host before a public tunnel can be created.
cloudflare_network_ready() {
    local edge reachable=0
    for edge in region1.v2.argotunnel.com region2.v2.argotunnel.com; do
        if "$NC" -vz -G 4 -w 4 "$edge" 7844; then reachable=1; break; fi
    done
    (( reachable == 1 )) || return 2
    public_origin_curl --noproxy '*' --silent --show-error --max-time 8 --output /dev/null https://api.trycloudflare.com/
}
# 更新失败时仅复用仍符合当前回源校验要求的本机工具。
prepare_im_quick_tool() {
    local candidate code
    if (
        CLEANING=1; RUN_ACTIVE=0; LOCK_HELD=0
        resolve_latest_tool cloudflared 1 || exit $?
        show_tool_version_table "$TOOL_VERSION_ROW"
        printf '%s\n' "$CLOUDFLARED_EXECUTABLE" > "$RUN_DIR/cloudflared-selected"
    ); then
        CLOUDFLARED_EXECUTABLE="$(cat "$RUN_DIR/cloudflared-selected")"
        return 0
    else
        code=$?
    fi
    (( code < 128 )) || return "$code"
    if [[ -n "${WB_CLOUDFLARED_BIN:-}" ]]; then
        candidate="$WB_CLOUDFLARED_BIN"
        [[ "$candidate" == /* ]] || candidate="$PROJECT_DIR/$candidate"
    else
        candidate="${CLOUDFLARED_EXECUTABLE:-$(command -v cloudflared 2>/dev/null || true)}"
    fi
    if ! tool_healthy cloudflared "$candidate"; then
        local CACHED_TOOL
        [[ -z "${WB_CLOUDFLARED_BIN:-}" ]] && read_cached_native_tool cloudflared || return 2
        candidate="$CACHED_TOOL"
    fi
    CLOUDFLARED_EXECUTABLE="$candidate"
    log_message '0' "cloudflared 官方稳定版更新未完成；复用通过回源能力检查的 $(tool_version cloudflared "$candidate")，详见本轮工具日志。"
}
# 仅仍在运行的 Tunnel 提供继续等待，退出后默认选中局域网。
select_im_tunnel_timeout() {
    [[ -t 0 && -t 2 && -x "$FZF_EXECUTABLE" ]] || return 1
    if [[ "$1" == 76 ]]; then
        pick_operation '临时穿透进程已退出' \
            '↑/↓ 选择，回车确认。重建将重新申请域名；Esc 回退到局域网。' 0 \
            $'lan\t回退到局域网' $'retry\t重新建立临时穿透'
        return $?
    fi
    local wait_label='继续等待分配临时域名'
    [[ -z "$PUBLIC_URL" ]] || wait_label='继续等待当前临时域名'
    pick_operation '临时公网 HTTPS 尚未就绪' \
        '↑/↓ 选择，回车确认。继续等待当前步骤；重建会分配新域名；Esc 回退到局域网。' 0 \
        "wait"$'\t'"$wait_label" $'retry\t重新建立临时穿透' $'lan\t回退到局域网'
}
# 先核对本机健康，独立确认后才准备穿透工具及网络。
attempt_public_access() {
    local answer=""
    [[ "${LOCAL_ACCESS:-private}" == lan ]] || return 0
    local_api_json /api/health 5 >/dev/null || { print -u2 '局域网严格 HTTPS 健康未通过；未启动穿透。'; return 0; }
    print '此操作将公开本轮 JobsIM 网页及 API，取得链接者可访问入口。关闭运行终端后地址失效。仅使用合成资料。'
    jobs_prompt_print '按回车同意公开；其它输入或输入结束取消：'
    IFS= read -r answer || return 0
    [[ -z "$answer" ]] || return 0
    local code=0
    prepare_im_quick_tool || code=$?
    (( code < 128 )) || return "$code"
    if (( code != 0 )); then
        print '穿透工具或官方来源准备未完成；局域网服务继续，详见本轮工具日志。'
        return 0
    fi
    if ! tool_healthy cloudflared "$CLOUDFLARED_EXECUTABLE" ||
       ! cloudflare_network_ready >> "$RUN_DIR/quick-preflight.log" 2>&1; then
        print "穿透工具能力或网络检查未通过；局域网服务继续。诊断：$RUN_DIR/quick-preflight.log"
        return 0
    fi
    LOCAL_ACCESS=quick
    code=0
    start_im_tunnel || code=$?
    while (( code == 75 || code == 76 )); do
        if (( code == 75 )) && [[ -n "$PUBLIC_URL" ]]; then
            log_message '1;33' "临时公网 HTTPS 尚未就绪。当前临时域名：$PUBLIC_URL"
        fi
        if ! select_im_tunnel_timeout "$code"; then
            log_message '1;33' '未选择继续公网穿透，回退到局域网。'
            break
        fi
        case "$SELECTED_OPERATION" in
            wait)
                (( code == 75 )) || break
                log_message '0;36' '继续等待当前穿透进程。'
                code=0
                continue_im_tunnel "$(( SECONDS + 60 ))" || code=$?
                ;;
            retry)
                log_message '0;36' '重新建立临时穿透，正在申请新的临时域名。'
                stop_tunnel || return $?
                TUNNEL_PID=''; PUBLIC_URL=''; code=0
                start_im_tunnel || code=$?
                ;;
            lan)
                log_message '1;33' '已选择回退到局域网。'
                break
                ;;
            *) break ;;
        esac
    done
    if (( code == 0 )) && show_im_web_entries && write_connection; then
        expire_im_qr; [[ "${DEPLOYMENT_RESULT_DEFER:-0}" == 1 ]] || prepare_im_qr
        log_message '1;32' '本轮临时公网 HTTPS 健康通过。'
    else
        log_message '0;33' "Cloudflare Tunnel 公网校验未通过，正在恢复局域网入口。诊断：$RUN_DIR/tunnel.log；$RUN_DIR/public-probe.log"
        recover_private_after_tunnel "$@" || return $?
        log_message '0;33' '公网尚不可用，可在运行菜单选择「开启临时穿透」重试。'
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
# 仅接受本轮目录中属于当前账号的扫码页。
im_qr_directory_owned() {
    local directory="$1"
    [[ -n "${RUN_DIR:-}" && -d "$RUN_DIR" && ! -L "$RUN_DIR" && -O "$RUN_DIR" ]] || return 1
    case "$directory" in
        "$RUN_DIR"/AccessQR|"$RUN_DIR"/AccessQR.*) ;;
        *) return 1 ;;
    esac
    [[ "${directory:h}" == "$RUN_DIR" && -d "$directory" && ! -L "$directory" && -O "$directory" ]]
}
im_qr_page_ready() {
    local page="${QR_PAGE:-}" origin="${PUBLIC_URL:-${JOBS_IM_PUBLIC_URL:-}}" file
    [[ -n "$origin" && "$origin" == "${WEB_ENTRIES_ORIGIN:-}" && "$origin" == "${QR_ORIGIN:-}" ]] || return 1
    [[ "${page:t}" == index.html ]] && im_qr_directory_owned "${page:h}" || return 1
    for file in "$page" "${page:h}"/0{1,2,3}.{png,svg}; do
        [[ -f "$file" && -s "$file" && ! -L "$file" && -O "$file" ]] || return 1
    done
}
# 已公开的旧页保留失效说明，但它的六个图片文件不再用于扫码。
expire_im_qr() {
    local page="${QR_PAGE:-}" directory file
    QR_PAGE=""; QR_ORIGIN=""
    directory="${page:h}"
    [[ -n "$page" && "${page:t}" == index.html ]] && im_qr_directory_owned "$directory" || return 0
    if [[ ! -x "${QR_BINARY:-}" ]] || ! "$QR_BINARY" --expire --output-dir "$directory" >/dev/null 2>&1; then
        if [[ -f "$page" && ! -L "$page" && -O "$page" ]]; then
            rm -f -- "$page" || print -u2 '无法清除旧扫码页，请勿继续使用。'
        fi
    fi
    for file in "$directory"/0{1,2,3}.{png,svg,terminal.txt}; do
        if [[ -f "$file" && ! -L "$file" && -O "$file" ]]; then
            rm -f -- "$file" || print -u2 '无法清除旧扫码图片，请勿继续使用。'
        fi
    done
    return 0
}
open_im_qr_page() {
    if [[ -t 0 && -t 1 ]] && im_qr_page_ready && open "$QR_PAGE" >/dev/null 2>&1; then
        return 0
    fi
    log_message '0' '无法打开网页二维码，请复制部署结果中的 HTTPS 地址或扫码页路径。'
    return 1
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
# 部署管理员只通过本机运维入口取得；诊断和链接文本不携带登录材料。
deployment_admin_receipt() {
    local origin="${1:-}" operation=--ensure-deployment-admin-file
    if [[ -n "$origin" ]]; then operation=--verify-deployment-admin-file; fi
    if [[ "$origin" == verify ]]; then origin=''; fi
    local -a arguments=("$operation" "$STATE/Secrets/admin-bootstrap.json" --deployment-mode debug
                        --state-dir "$STATE/Application" --internal-base-port "$ROLE_PORT")
    [[ -z "$origin" ]] || arguments+=(--admin-prefill-origin "$origin")
    "$STATE/Bin/JobsIMd" "${arguments[@]}" 2>> "$RUN_DIR/admin-bootstrap.log"
}
prepare_im_debug_admin() {
    setopt LOCAL_OPTIONS NO_XTRACE
    local receipt admin_status
    [[ "${DEPLOY_MODE:-}" == local ]] || return 0
    receipt="$(deployment_admin_receipt)" || return 1
    admin_status="$(print -r -- "$receipt" | /usr/bin/plutil -extract status raw -expect string -o - -)" || return 1
    case "$admin_status" in
        ready) ;;
        managed-elsewhere|credentials-changed)
            log_message '0' '本实例已有其他管理员凭据，请用当前账号和密码登录。'
            ;;
        *) return 1 ;;
    esac
}
# 调试账密只写部署机的交互终端。临时公网同样要求当前入口已验真。
show_im_debug_admin() {
    setopt LOCAL_OPTIONS NO_XTRACE
    local origin="$1" receipt admin_status username password
    [[ "${DEPLOY_MODE:-}" == local && -t 0 && -t 1 ]] || return 0
    if [[ -n "${PUBLIC_URL:-}" ]]; then
        [[ "$origin" == "$PUBLIC_URL" && "$origin" == "${WEB_ENTRIES_ORIGIN:-}" &&
           "$origin" =~ '^https://[a-z0-9-]+\.trycloudflare\.com$' ]] || return 0
    else
        [[ "$origin" == "https://$PUBLIC_HOST:$HTTPS_PORT" ]] || return 0
        case "${LOCAL_ACCESS:-}" in
            lan) ;;
            private) [[ "$PUBLIC_HOST" == 127.0.0.1 || "$PUBLIC_HOST" == localhost ]] || return 0 ;;
            *) return 0 ;;
        esac
    fi
    receipt="$(deployment_admin_receipt verify)" || {
        log_message '1;33' "调试管理员凭据尚未就绪。诊断：$RUN_DIR/admin-bootstrap.log"
        return 0
    }
    admin_status="$(print -r -- "$receipt" | /usr/bin/plutil -extract status raw -expect string -o - -)" || return 0
    [[ "$admin_status" == ready ]] || return 0
    username="$(print -r -- "$receipt" | /usr/bin/plutil -extract username raw -expect string -o - -)" &&
        password="$(print -r -- "$receipt" | /usr/bin/plutil -extract password raw -expect string -o - -)" &&
        [[ "$username" =~ '^[A-Za-z0-9_]{3,32}$' && "$password" =~ '^([A-Za-z0-9_-]{6}|[0-9a-f]{48})$' ]] || return 0
    if jobsim_display_color; then
        printf '\033[1;31m管理员账户：%s\033[0m\n\033[1;31m管理员密码：%s\033[0m\n' "$username" "$password"
    else
        printf '管理员账户：%s\n管理员密码：%s\n' "$username" "$password"
    fi
}
# Collect metadata for this host without making availability a deployment condition.
collect_im_deployment_host() {
    local interface
    interface="$(/sbin/route -n get default 2>/dev/null | /usr/bin/awk '/interface:/{print $2;exit}')" || interface=''
    lan="$(/usr/sbin/ipconfig getifaddr "$interface" 2>/dev/null)" || lan='未检测到'
    device="$(/usr/sbin/sysctl -n hw.model 2>/dev/null)" || device="$(/usr/bin/uname -m)"
    system="macOS $(/usr/bin/sw_vers -productVersion)"
    stamp="$(/bin/date '+%Y-%m-%d %H:%M:%S %Z (%z)')"
    if payload="$(/usr/bin/curl --disable --silent --fail --proto '=https' --connect-timeout 2 --max-time 4 --max-filesize 4096 'https://ipwho.is/?fields=success,ip,region,city&lang=zh-CN' 2>/dev/null)" &&
       [[ "$(print -r -- "$payload" | /usr/bin/plutil -extract success raw -expect bool -o - - 2>/dev/null)" == true ]]; then
        public_ip="$(print -r -- "$payload" | /usr/bin/plutil -extract ip raw -o - - 2>/dev/null)" || public_ip=''
        region="$(print -r -- "$payload" | /usr/bin/plutil -extract region raw -o - - 2>/dev/null)" || region=''
        city="$(print -r -- "$payload" | /usr/bin/plutil -extract city raw -o - - 2>/dev/null)" || city=''
        [[ "$public_ip" =~ '^[0-9A-Fa-f:.]+$' ]] || public_ip=''
        geography="$(printf '%s' "${region}${region:+${city:+·}}${city}" | LANG=C tr -d '[:cntrl:]')" || geography=''
    fi
}
# Keep the single report in terminal scrollback and the audit log.
print_im_deployment_summary() {
    local lan=未检测到 public_ip='' geography='' payload='' region='' city='' device system stamp mode tunnel label value
    local web_origin="${WEB_ENTRIES_ORIGIN:-}" gateway
    collect_im_deployment_host
    mode='调试模式'; [[ "$DEPLOY_MODE" != server ]] || mode='正式生产环境'
    tunnel='未选择'
    if (( ${QUICK_REQUESTED:-0} )); then
        tunnel='已选择，当前使用局域网'
        [[ -z "$PUBLIC_URL" ]] || tunnel="已启用 Cloudflare Tunnel $PUBLIC_URL"
    fi
    DEPLOYMENT_RESULT_DEFER=0
    log_im_result_emphasis '━━━━━━━━━━ 部署结果 ━━━━━━━━━━'
    log_message '1' "设备：$device $(/usr/bin/uname -m)"
    log_message '0' "系统：$system"
    log_message '0' "内网 IP：$lan"
    log_message '0' "公网出口 IP：${public_ip:-未检测到}"
    log_message '0' "公网 IP 归属地（估算）：${geography:-未查到}"
    log_message '0' "部署时间：$stamp"
    log_im_result_emphasis "部署模式：$mode"
    log_message '1;31' "内网穿透：$tunnel"
    for label in 'Web 构建归档' deploymentId 'CA SHA256' '公开连接描述' 'JobsIM HTTPS 网关' \
        '前端构建收据' '调试公开 CA' '公开 CA 证书下载' '局域网部署地址下载' '局域网部署地址文件' 'iOS Debug 同 Wi-Fi 证书联调码'; do
        value="${DEPLOYMENT_RESULT_VALUES[$label]:-}"
        [[ -n "$value" ]] || continue
        if [[ "$label" == 'JobsIM HTTPS 网关' ]]; then
            gateway="${value%/}"
            [[ "${gateway%:443}" != "${web_origin%:443}" ]] || continue
        fi
        case "$label" in
            'JobsIM HTTPS 网关'|'公开 CA 证书下载'|'局域网部署地址下载')
                log_message '1;32;4' "$label：$value" ;;
            *) log_message '1' "$label：$value" ;;
        esac
    done
    prepare_im_qr
    if [[ "$DEPLOY_MODE" == server && -t 0 && -t 1 ]]; then prepare_im_production_admin; fi
}
log_im_result_emphasis() {
    log_message '1;31' "$1"
}
load_im_production_admin() {
    local origin="${PUBLIC_URL:-$JOBS_IM_PUBLIC_URL}" receipt setup_state token
    if [[ -n "${PRODUCTION_ADMIN_RECEIPT:-}" ]] && (( SECONDS < ${PRODUCTION_ADMIN_EXPIRES:-0} )); then return 0; fi
    PRODUCTION_ADMIN_TOKEN=''
    PRODUCTION_ADMIN_RECEIPT=''
    receipt="$("$STATE/Bin/JobsIMd" --prepare-production-admin --production-admin-origin "$origin" \
        --state-dir "$STATE/Application" --internal-base-port "$ROLE_PORT" 2>> "$RUN_DIR/admin-bootstrap.log")" || {
        log_message '1;33' "正式管理员初始化资料暂不可用。诊断：$RUN_DIR/admin-bootstrap.log"
        return 1
    }
    setup_state="$(print -r -- "$receipt" | /usr/bin/plutil -extract status raw -o - - 2>/dev/null)" || return 1
    [[ "$setup_state" == setup-required ]] || return 1
    token="$(print -r -- "$receipt" | /usr/bin/plutil -extract setupToken raw -o - - 2>/dev/null)" || return 1
    [[ "$token" =~ '^[A-Za-z0-9_-]{40,128}$' ]] || return 1
    PRODUCTION_ADMIN_RECEIPT="$receipt"
    PRODUCTION_ADMIN_TOKEN="$token"
    PRODUCTION_ADMIN_EXPIRES=$(( SECONDS + 1800 ))
}
prepare_im_production_admin() {
    local secret email_delivery
    load_im_production_admin || return 0
    log_message '1;31' '正式管理员首次创建：先用验证器扫描下方二维码，再到后台填写资料。'
    render_im_admin_qr "$PRODUCTION_ADMIN_RECEIPT" || print '二维码显示空间不足，请放大终端后从运行菜单重新显示。'
    secret="$(print -r -- "$PRODUCTION_ADMIN_RECEIPT" | /usr/bin/plutil -extract totpSecret raw -o - - 2>/dev/null)" || secret=''
    if [[ "$secret" =~ '^[A-Z2-7]{32}$' ]]; then
        print -r -- "手动绑定：在 Google 身份验证器选「输入设置密钥」，名称填 JobsIM，类型选「基于时间」，密钥 $secret。"
        print '将验证器当前的 6 位数字填入首次创建页面。'
    fi
    email_delivery="$(print -r -- "$PRODUCTION_ADMIN_RECEIPT" | /usr/bin/plutil -extract emailDelivery raw -o - - 2>/dev/null)" || email_delivery=''
    if [[ "$email_delivery" == false ]]; then
        log_message '1;33' '首次创建需要邮箱验证。请配置 JOBS_IM_CONTACT_BINDING_DELIVERY_FILE 中的邮件投递后重启服务。'
    fi
}
# 独立终端只接收本轮终端标识、构建路径和公开连接参数，不继承部署控制器的清理钩子。
run_im_cli_window() {
    local owner="$1" parent_tty="$2" source="$3" go="$4" launcher="$5" LOG_FILE=/dev/null
    local client="${launcher:h:h}/jobsim-cli" staged="${launcher:h}/jobsim-cli"
    shift 5
    if [[ ! -t 0 || ! -t 1 || ! -t 2 || "$TTY" == "$parent_tty" ]]; then
        print -u2 '请在另一个终端窗口运行 JobsIM CLI。'
        return 1
    fi
    /bin/rm -- "$launcher" || return $?
    {
        if ! kill -0 "$owner" 2>/dev/null; then
            print -u2 '原部署窗口已退出，请从当前运行菜单重新打开 CLI。'
            return 1
        fi
        if [[ ! -x "$client" ]]; then
            # 连续开窗时每个构建独占临时文件，完成后再发布到本轮缓存。
            GOTOOLCHAIN=local GOWORK=off run_deploy_stage '编译 JobsIM CLI' "$source" \
                "$go" build -buildvcs=false -mod=readonly -o "$staged" ./cmd/jobsim || return $?
            /bin/mv -f -- "$staged" "$client" || return $?
        fi
    } always {
        /bin/rm -f -- "$staged"
        /bin/rmdir -- "${launcher:h}"
    }
    exec "$client" "$@" interactive
}
# 终端应用异步打开一次性入口，原窗口继续管理服务和显示部署结果。
open_im_cli() {
    local directory launcher source="$REPO/项目代码/大前端代码/CLI端代码"
    local -a args=(--server "${PUBLIC_URL:-$JOBS_IM_PUBLIC_URL}")
    if [[ "$DEPLOY_MODE" == local && -z "$PUBLIC_URL" ]]; then args+=(--ca "$STATE/TLS/ca.crt"); fi
    if [[ -n "${FZF_EXECUTABLE:-}" && -f "$FZF_EXECUTABLE" && -x "$FZF_EXECUTABLE" ]]; then
        args+=(--fzf "${FZF_EXECUTABLE:a}")
    fi
    directory="$(mktemp -d "$RUN_DIR/CLI.XXXXXX" 2>/dev/null)" || {
        print -u2 '无法创建 CLI 启动目录，请检查本轮目录的权限和可用空间。'
        return 1
    }
    launcher="$directory/JobsIM.command"
    if ! {
        print -rl -- '#!/bin/zsh -f' 'umask 077' &&
        functions jobsim_display_color jobsim_display_text log_message deploy_stage_timer_available \
            render_deploy_stage run_deploy_stage run_im_cli_window &&
        printf '%q ' run_im_cli_window "$$" "$TTY" "$source" "$GO_TOOL" "$launcher" "${args[@]}" &&
        print
    } 2>/dev/null > "$launcher" || ! /bin/chmod 700 "$launcher" 2>/dev/null; then
        /bin/rm -f -- "$launcher" 2>/dev/null || true
        /bin/rmdir -- "$directory" 2>/dev/null || true
        print -u2 '无法写入 CLI 启动文件，请检查本轮目录的权限和可用空间。'
        return 1
    fi
    if ! open -b com.apple.Terminal "$launcher" >/dev/null 2>&1; then
        printf '无法打开系统终端，请另开窗口执行 %q\n' "$launcher" >&2
        return 1
    fi
}
# 仅传递公开资料，三端代码都从本期工作树构建。设备离线不影响工程就绪。
mobile_files() {
    local output code=0
    output="$(node "$JOBSIM_ASSETS/移动端联调/mobile.mjs" "$1" "$REPO" "$STATE" "${2:-}" 2>&1)" || code=$?
    if [[ -n "$output" ]]; then
        if (( code == 0 )); then log_message '0' "$output"; else log_message '1;33' "$output"; fi
    fi
    return "$code"
}
prepare_mobile_builds() {
    local target
    MOBILE_BUILD_READY=0
    if [[ "$DEPLOY_MODE" == local && ( "${LOCAL_ACCESS:-}" == lan || "${LOCAL_ACCESS:-}" == quick ) ]]; then
        target="https://$PUBLIC_HOST:$HTTPS_PORT"
    elif [[ "$DEPLOY_MODE" == server ]]; then
        target=online
    else
        return 0
    fi
    if ! mobile_files prepare "$target"; then
        log_message '1;33' '移动端构建资料未就绪，请检查本期目录权限、部署收据和证书。'
        return 0
    fi
    log_message '1;32' '移动端构建资料已就绪，可手动运行 iOS、Android 或鸿蒙任一端。'
    if [[ "$DEPLOY_MODE" == local ]]; then
        MOBILE_BUILD_READY=1
        mobile_files send all || log_message '1;33' '设备直传未完成，仍可手动传输本轮公开文件。'
        handoff_lan_files_to_iphone || log_message '0' 'iPhone 自动交付未完成，请通过上方文件路径传输两份公开材料。'
    fi
}
run_im_other_menu() {
    local code=0 file
    local -a options=($'stop\t停止本轮服务并保留资料' $'diag\t查看穿透诊断'
        $'iphone\t重新发送移动端联调文件 · iPhone'
        $'android\t重新发送移动端联调文件 · Android'
        $'harmony\t重新发送移动端联调文件 · 鸿蒙')
    if [[ "$DEPLOY_MODE" == server ]]; then options+=($'authenticator\t显示首次绑定二维码'); fi
    if [[ "$DEPLOY_MODE" == local && -z "$PUBLIC_URL" ]]; then
        options+=($'trust-browser\t打开钥匙串访问' $'retry\t重新申请临时穿透' $'ngrok-ca\t临时分享公开 CA（ngrok）')
    fi
    pick_operation '其他' '↑/↓ 选择，回车执行，← 返回上一层。' 1 "${options[@]}" || code=$?
    if (( code == 10 )); then return 0; fi
    (( code == 0 )) || return "$code"
    case "$SELECTED_OPERATION" in
        stop) stop_backend || return $?; return 20 ;;
        diag)
            for file in quick-preflight.log tunnel.log public-probe.log; do
                [[ -s "$RUN_DIR/$file" ]] || continue
                print "穿透诊断：$RUN_DIR/$file"
                /usr/bin/tail -n 20 -- "$RUN_DIR/$file"
            done
            ;;
        iphone)
            if [[ "$DEPLOY_MODE" == local && ( "$LOCAL_ACCESS" == lan || "$LOCAL_ACCESS" == quick ) ]]; then
                stop_iphone_handoff_probe
                handoff_lan_files_to_iphone retry || true
            else
                print "请用 AirDrop 或「文件」把 $STATE/connection.json 传到 iPhone，再在 JobsIM 导入部署地址。"
            fi
            ;;
        android) mobile_files send android || true ;;
        harmony) mobile_files send harmony || true ;;
        authenticator) prepare_im_production_admin ;;
        trust-browser) open -a 'Keychain Access' || print '可使用 Spotlight 打开「钥匙串访问」。' ;;
        ngrok-ca) request_ngrok_ca_share ;;
        retry) attempt_public_access || return $? ;;
    esac
    return 0
}
open_im_web_entry() {
    local origin="${PUBLIC_URL:-$JOBS_IM_PUBLIC_URL}" url="${PUBLIC_URL:-$JOBS_IM_PUBLIC_URL}$1" receipt token
    [[ "$origin" == https://* ]] || return 2
    if ! browser_im_web_entry_ready "$url"; then
        show_im_browser_trust_help "$url" || true
        log_message '0' '继续打开浏览器，请按浏览器提示处理证书信任。'
        if [[ "$1" == /admin/ && "$DEPLOY_MODE" == local ]]; then
            log_message '0' '信任证书后，请在运行菜单重新选「后端管理页面」，以填充调试账号和密码。'
        fi
    elif [[ "$1" == /admin/ && "$DEPLOY_MODE" == server ]] && load_im_production_admin; then
        open "$url#jobsim-setup=$PRODUCTION_ADMIN_TOKEN" >/dev/null 2>&1 && return 0
    elif [[ "$1" == /admin/ && "$DEPLOY_MODE" == local ]]; then
        if receipt="$(deployment_admin_receipt "$origin")" &&
           token="$(print -r -- "$receipt" | /usr/bin/plutil -extract prefillToken raw -expect string -o - - 2>/dev/null)" &&
           [[ "$token" =~ '^[A-Za-z0-9_-]{43}$' ]] &&
           open "$url#jobsim-admin=$token" >/dev/null 2>&1; then
            return 0
        fi
        log_message '0' '未能为本次打开填充调试凭据。可从运行菜单重试，或使用当前管理员账号和密码。'
    fi
    if ! open "$url"; then
        log_message '0' "浏览器打开失败，请复制：$url"
        return 1
    fi
}
# 三站和客户端入口、关键脚本均可访问后才显示地址。
show_im_web_entries() {
    local origin="${PUBLIC_URL:-$JOBS_IM_PUBLIC_URL}" route http_status format expected
    WEB_ENTRIES_ORIGIN=''
    [[ "$origin" == https://* ]] || return 2
    for route in / /admin/ /website/ /website/earth.js /website/JobsIMKits/ /website/JobsMobileDB/ \
        /website/JobsIMKits/site.js /website/JobsMobileDB/Dist/main.js /website/JobsMobileDB/Dist/layers.js; do
        format='%{http_code}'
        expected='^200$'
        if [[ "$route" == *.js ]]; then
            format+=' %{content_type}'
            expected='^200 (text|application)/javascript([[:space:]]*;.*)?$'
        fi
        if [[ -n "$PUBLIC_URL" ]]; then
            http_status="$(public_origin_curl --fail --silent --show-error --max-time 5 --output /dev/null --write-out "$format" "$origin$route")" || return $?
        else
            http_status="$(local_api_json "$route" 5 --output /dev/null --write-out "$format")" || return $?
        fi
        if [[ ! "$http_status" =~ $expected ]]; then
            print -u2 "页面 HTTPS 校验失败（HTTP $http_status）：$route"
            return 2
        fi
    done
    WEB_ENTRIES_ORIGIN="$origin"
}
# 菜单独占备用屏，避免窗口缩放将旧边框卷入主缓冲；仍只登记本轮进程身份。
start_im_browser_menu() {
    local menu_file="$RUN_DIR/menu.tsv" header='↑/↓ 选择，回车执行；Esc 返回部署结果；Ctrl+C 停止本轮服务。'
    if [[ "$DEPLOY_MODE" == local && ( "${LOCAL_ACCESS:-private}" == lan || "${LOCAL_ACCESS:-private}" == quick ) ]]; then
        header+=' 同网真机导入资料见终端上方的 phone-connection.json。'
    elif [[ "$DEPLOY_MODE" == server || -n "$PUBLIC_URL" ]]; then
        header+=' 手机导入地址见终端上方的 connection.json。'
    fi
    {
        printf 'result\t返回部署结果\nwebsite\t项目官网\nadmin\t后端管理页面\nweb\t浏览器 Web 用户端\ncli\tCLI 命令行用户端\n'
        if im_qr_page_ready; then printf 'qr\t打开网页二维码\n'; fi
        printf 'other\t其他\n'
    } > "$menu_file"
    FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' "$FZF_EXECUTABLE" --no-sort --no-multi --delimiter=$'\t' --with-nth=2 --layout=reverse --no-height --border --bind='up:up,down:down,ctrl-c:print(__jobsim_interrupt)+accept' --prompt='JobsIM > ' --header="$header" < "$menu_file" > "$RUN_DIR/menu-result" &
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
    while kill -0 "$SERVER_PID" 2>/dev/null; do
        if [[ "$DEPLOY_MODE" == local && ( "${LOCAL_ACCESS:-private}" == lan || "${LOCAL_ACCESS:-private}" == quick ) ]] && (( ${MOBILE_BUILD_READY:-0} && SECONDS >= next_iphone_probe )); then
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
        if [[ -n "${BROWSER_MENU_PID:-}" ]]; then
            if ! kill -0 "$BROWSER_MENU_PID" 2>/dev/null; then
                code=0; wait "$BROWSER_MENU_PID" || code=$?
                BROWSER_MENU_PID=""
                result="$(cat "$RUN_DIR/menu-result")"
                # fzf 原始输入模式会消费 Ctrl+C；显式标记才退出会话，Esc 仍仅收起。
                [[ "${result%%$'\n'*}" != __jobsim_interrupt ]] || return 130
                if (( code != 0 )) || [[ -z "$result" ]]; then paused=1
                else
                    case "${result%%$'\t'*}" in
                        result) paused=1 ;;
                        web) open_im_web_entry / || paused=1 ;;
                        admin) open_im_web_entry /admin/ || paused=1 ;;
                        website) open_im_web_entry /website/ || paused=1 ;;
                        cli) open_im_cli || paused=1 ;;
                        qr) open_im_qr_page || paused=1 ;;
                        other)
                            code=0
                            run_im_other_menu || code=$?
                            if (( code == 20 )); then return 0; fi
                            if (( code == 130 )); then paused=1; fi
                            ;;
                        *) paused=1 ;;
                    esac
                fi
                if (( paused )); then
                    jobs_prompt_print '服务运行中。按回车重新打开运行菜单，Ctrl+C 停止本轮服务。'
                    print
                fi
            fi
        elif [[ -t 0 && $paused == 0 ]]; then start_im_browser_menu
        elif [[ -t 0 ]] && IFS= read -r -t 0.1 input && [[ -z "$input" ]]; then paused=0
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
        local recovery_fd
        TRAPEXIT() { return 0; }
        TRAPZERR() { return 0; }
        trap 'exit 0' TERM
        trap '' HUP INT
        while [[ "$(cat "$STATE/Lock/pid" 2>/dev/null || true)" == "$owner" ]]; do
            if [[ "$(LC_ALL=C ps -p "$owner" -o lstart= -o command= 2>/dev/null || true)" != "$identity" ]]; then
                transaction_owner_exited "$owner" || exit 0
                [[ "$(transaction_lock_identity)" == "$LOCK_IDENTITY" ]] || exit 0
                zmodload zsh/system && zsystem flock -t 1 -f recovery_fd "$STATE/Lock/pid" 2>/dev/null || exit 0
                [[ "$(transaction_lock_identity)" == "$LOCK_IDENTITY" &&
                   "$(cat "$STATE/Lock/pid" 2>/dev/null || true)" == "$owner" ]] || exit 0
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
    jobs_intro_text "JobsIM MacOS · $ACTION"
    jobs_intro_text "实例：$STATE"
    jobs_intro_text "HTTPS=${HTTPS_PORT}；业务 PostgreSQL=${MAIN_PORT}；独立 journal PostgreSQL=${JOURNAL_PORT}；内部角色=${ROLE_PORT}～$ROLE_LAST"
    jobs_intro_text '只操作此收据匹配实例；不改系统CA或全局工具。反部署清理还需独立选择和最终回车确认；stop/backup保留数据。'
    jobs_intro_text "自托管NATS=127.0.0.1:$NATS_PORT；磁盘上限=$NATS_MAX_FILE；内存上限=$NATS_MAX_MEMORY。"
    if (( YES == 0 )); then
        [[ -t 0 ]] || { print -u2 '非交互执行须显式传--yes；check/plan不需确认。'; return 2; }
        local answer
        while true; do
            jobs_prompt_print '按回车继续，Ctrl+C 取消。' >&2
            IFS= read -r answer || return 130
            [[ -z "$answer" ]] && break
        done
    fi
}
# 先持实例锁，再建立或迁移原点和私有状态。
prepare_state() {
    assert_owner || return $?
    [[ ! -L "$STATE" && ( ! -e "$STATE" || -d "$STATE" ) ]] || return 2
    if [[ -e "$STATE/.Deployment/deployment" || -e "$STATE/Application/instance.json" ]]; then
        check_instance_directories || return $?
        [[ -s "$STATE/Application/instance.json" && ! -L "$STATE/Application/instance.json" ]] || {
            print -u2 "原部署身份缺失，请找回原实例：$STATE/Application/instance.json"
            return 2
        }
    fi
    local existed=0
    [[ ! -e "$STATE" ]] || existed=1
    mkdir -p -- "$STATE" || return $?
    [[ -d "$STATE" && ! -L "$STATE" && -O "$STATE" ]] || return 2
    (( LOCK_HELD == 1 )) || acquire_lock || return $?
    origin_begin "$existed" || return $?
    local relative
    for relative in Processes Logs Secrets TLS Application Bin Sockets ToolEnvironment; do origin_directory "$relative" || return $?; done
    mkdir -p "$STATE/Sockets/Main" "$STATE/Sockets/Journal" || return $?
    if [[ ! -f "$STATE/owner" ]]; then
        printf '%s\n%s\n' "$REPO" "$(id -u)" > "$STATE/owner" || return $?
        origin_record created owner || return $?
    fi
    chmod 700 "$STATE" "$STATE/Secrets" "$STATE/TLS"
}
# 老版和新版共用私有的单文件锁收据；用目录、文件 inode 识别并发替换。
transaction_lock_identity() {
    local directory="$STATE/Lock" receipt="$STATE/Lock/pid"
    [[ -d "$directory" && ! -L "$directory" && -O "$directory" &&
       -f "$receipt" && ! -L "$receipt" && -O "$receipt" ]] || return 1
    local -a entries=("$directory"/*(DN))
    [[ ${#entries} == 1 && "$(stat -f %Lp "$directory")" == 700 &&
       "$(stat -f '%l:%Lp' "$receipt")" == 1:600 ]] || return 1
    stat -f '%d:%i' "$STATE" "$directory" "$receipt"
}
# ps 在 PID 不存在时无输出且返回 1；其它查询错误不能作为恢复依据。
transaction_owner_exited() {
    local owner="$1" process_state code=0
    [[ "$owner" =~ '^[1-9][0-9]{0,6}$' ]] || return 1
    process_state="$(LC_ALL=C /bin/ps -p "$owner" -o stat= 2>&1)" || code=$?
    [[ "$code" == 1 && -z "$process_state" ]] || [[ "$code" == 0 && "$process_state" == Z* ]]
}
# 仅在有原实例收据且旧 PID 已退出时清理已验证的孤立锁。
# zsystem 锁序列化恢复者与启动守护，等待时换过 inode 的收据不得接管。
recover_abandoned_lock() (
    local receipt="$STATE/Lock/pid" identity owner recovery_fd
    identity="$(transaction_lock_identity)" || return 1
    owner="$(cat -- "$receipt")" || return 1
    transaction_owner_exited "$owner" || return 1
    [[ -f "$STATE/owner" ]] && assert_owner && origin_load 1 || return 1
    zmodload zsh/system && zsystem flock -t 1 -f recovery_fd "$receipt" 2>/dev/null || return 1
    [[ "$(transaction_lock_identity)" == "$identity" && "$(cat -- "$receipt")" == "$owner" ]] &&
        transaction_owner_exited "$owner" || return 1
    /bin/rm -- "$receipt" && /bin/rmdir -- "$STATE/Lock" || return 1
    log_message '0' "已恢复原进程 $owner 退出后留下的 JobsIM 实例事务锁。"
)
# 以 mkdir 原子取得锁，既有活锁与未知对象保留原状。
acquire_lock() {
    if ! mkdir -- "$STATE/Lock" 2>/dev/null; then
        if ! recover_abandoned_lock || ! mkdir -- "$STATE/Lock" 2>/dev/null; then
            print -u2 'JobsIM 实例事务锁仍被占用或归属无法核验，请核对 Lock/pid。'
            return 2
        fi
    fi
    if ! printf '%s\n' "$$" > "$STATE/Lock/pid"; then
        /bin/rmdir -- "$STATE/Lock" 2>/dev/null || true
        return 2
    fi
    LOCK_IDENTITY="$(transaction_lock_identity)" || return 2
    LOCK_HELD=1
}
# 同名目录或相同 PID 都不能单独证明仍是本轮实例。
owns_transaction_lock() {
    (( LOCK_HELD == 1 )) || return 1
    [[ "$(transaction_lock_identity)" == "${LOCK_IDENTITY:-}" && -n "${LOCK_IDENTITY:-}" &&
       "$(cat -- "$STATE/Lock/pid" 2>/dev/null)" == "$$" ]]
}
# 仅释放本轮中登记过 inode 和 PID 的锁。
release_lock() {
    (( LOCK_HELD == 1 )) || return 0
    owns_transaction_lock || return 2
    /bin/rm -- "$STATE/Lock/pid" && /bin/rmdir -- "$STATE/Lock" || return $?
    LOCK_HELD=0
    LOCK_IDENTITY=''
}
# 按所在卷真实可用字节保留4GiB，不照抄未经压测的机器预算。
require_host_space() {
    local additional="${1:-0}" probe="${2:-$STATE}" available available_bytes reserve_bytes=$((4*1024*1024*1024)) summary
    [[ "$additional" == <-> ]] || return 2
    while [[ ! -d "$probe" && "$probe" != / ]]; do probe="${probe:h}"; done
    available="$(/bin/df -Pk "$probe" | awk 'END{print $4}')"
    [[ "$available" == <-> ]] || { print -u2 '无法读取实际磁盘余量，停止重型步骤。'; return 2; }
    available_bytes=$((available*1024))
    HOST_ALLOWANCE=$((available_bytes-reserve_bytes))
    summary="$(printf '%s\n' "$available_bytes $reserve_bytes $additional" | LC_ALL=C awk '{
        printf "磁盘门禁（1 GB = 10^9 字节）：实际可用=%.2f GB；保留=%.2f GB；本步预算=%.2f GB", $1/1e9, $2/1e9, $3/1e9
    }')" || return $?
    if (( HOST_ALLOWANCE < additional )); then
        log_message '1;31' "$summary"
        log_message '1;31' '磁盘可用容量不足以满足保留容量和本步预算，已停止此步骤。' >&2
        return 2
    fi
    log_message '0;32' "$summary"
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
    # 显式生成序列号，避免长路径下 OpenSSL 派生的 .srl 文件名超限。
    local serial
    serial="$("$OPENSSL" rand -hex 16)" || return $?
    "$OPENSSL" x509 -req -in "$tls_stage/server.csr" -CA "$tls_stage/ca.crt" -CAkey "$tls_stage/ca.key" -set_serial "0x$serial" -days 90 -out "$tls_stage/server.crt" -extfile "$tls_stage/server.ext" >> "$STATE/Logs/tls.log" 2>&1 || return $?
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
    local source="$REPO/项目代码/服务端代码/Go"
    require_host_space 0 "$STATE" || return $?
    [[ ! -d "$source/.jobsim-module-update" ]] || {
        print -u2 "源码锁事务尚未收尾，请核对 $source/.jobsim-module-update 中的备份。"
        return 2
    }
    GOTOOLCHAIN=local GOWORK=off GOFLAGS=-buildvcs=false run_deploy_stage '编译 Go 后端' "$source" "$GO_TOOL" build -mod=readonly -buildvcs=false -trimpath -o "$STATE/Bin/JobsIMd.new" ./cmd/jobsimd || return $?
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
    for asset in index.html website/{index.html,style.css,space.css,website.js,translations.js} \
        website/{diagram-viewport.js,page-jump.css,page-jump.js,Stars.svg,Layers.svg,Globe.svg,earth.js} \
        website/{deployment-flowcharts.json,architecture-flowcharts.json,mermaid.min.js} \
        website/JobsIMKits/{index.html,kit.svg,postcard.svg,site.css,site.js,languages.js,report-help.js} \
        website/JobsMobileDB/{index.html,site.css,report-help.js,Results/latest.json} \
        website/JobsMobileDB/Dist/{main.js,layers.js,THREE-LICENSE.txt,Example.cpp.txt,Support.hpp.txt,jmdb.h.txt}; do
        [[ -f "$candidate/$asset" && ! -L "$candidate/$asset" ]] || { print -u2 "Web运行资产不完整：$asset"; return 2; }
    done
    if [[ -n "$receipt" ]]; then
        [[ -f "$candidate/frontend-build.json" && ! -L "$candidate/frontend-build.json" ]] || return 2
        tar -czf "$RUN_DIR/.frontend-web.tar.gz" -C "$candidate" . &&
            mv -- "$RUN_DIR/.frontend-web.tar.gz" "$RUN_DIR/frontend-web.tar.gz" || return $?
        log_deployment_value 'Web 构建归档' "$RUN_DIR/frontend-web.tar.gz"
        mv -- "$candidate" "$WEB_RUNTIME/site"
        return $?
    fi
    local entry
    for entry in "$candidate"/*(D); do [[ "${entry:t}" == index.html ]] || mv -- "$entry" "$WEB_RUNTIME/" || return $?; done
    mv -- "$candidate/index.html" "$WEB_RUNTIME/index.html" && rmdir "$candidate"
}
# 对比本机身份和公网系统信任链；公网响应不能指向其他部署。
public_origin_curl() (
    unset CURL_CA_BUNDLE SSL_CERT_FILE SSL_CERT_DIR
    curl --disable --proto '=https' "$@"
)
# 临时域名与边缘路由可能晚于连接器注册，限时重试可恢复的公网错误。
wait_im_tunnel_api() {
    local url="$1" route="$2" response="$3" deadline="$4" remaining request_timeout http_status code=0
    local probe_log="$RUN_DIR/public-probe.log" reason='公网探测未完成'
    while (( (remaining = deadline - SECONDS) > 0 )); do
        process_live "$TUNNEL_PID" || { report_im_tunnel_exit '公网健康检查尚未通过'; return $?; }
        request_timeout=$(( remaining < 5 ? remaining : 5 ))
        code=0
        http_status="$(public_origin_curl --silent --show-error --max-time "$request_timeout" \
            --output "$response" --write-out '%{http_code}' "$url$route" 2>> "$probe_log")" || code=$?
        [[ "$code:$http_status" != 0:200 ]] || return 0
        case "$code:$http_status" in
            6:*) reason='临时域名 DNS 解析失败' ;;
            5:*|7:*|28:*|52:*|55:*|56:*) reason="公网连接未就绪（curl $code）" ;;
            0:502|0:503|0:504|0:530) reason="Cloudflare 边缘或回源未就绪（HTTP $http_status）" ;;
            0:*) print -u2 "临时公网 HTTPS $route 校验返回 HTTP $http_status。"; return 2 ;;
            *) print -u2 "临时公网 HTTPS $route 校验失败（curl $code）。"; return "$code" ;;
        esac
        print -r -- "$route：$reason" >> "$probe_log"
        remaining=$(( deadline - SECONDS ))
        (( remaining > 0 )) || break
        sleep "$(( remaining < 2 ? remaining : 2 ))"
    done
    log_message '1;33' "临时公网 HTTPS $route 校验超时。最后一次检查：$reason。"
    return 75
}
check_im_public_identity() {
    local remote_id
    remote_id="$(/usr/bin/plutil -extract deploymentId raw -expect string -o - "$RUN_DIR/public-bootstrap.json")" || return $?
    [[ "$1" == "$remote_id" ]] || { print -u2 '公开入口身份与本机实例不符。'; return 2; }
}
probe_im_tunnel_https() {
    local url="$1" local_id="$2" deadline="$3"
    wait_im_tunnel_api "$url" /api/health "$RUN_DIR/public-health.json" "$deadline" || return $?
    wait_im_tunnel_api "$url" /api/bootstrap "$RUN_DIR/public-bootstrap.json" "$deadline" || return $?
    check_im_public_identity "$local_id"
}
verify_public_origin() {
    setopt localoptions pipefail
    local url="$1" local_json local_id started deadline result=0 elapsed
    local_json="$(local_api_json /api/bootstrap)" || return $?
    local_id="$(print -r -- "$local_json" | /usr/bin/plutil -extract deploymentId raw -expect string -o - -)" || return $?
    if [[ "${2:-}" != quick ]]; then
        public_origin_curl --fail --silent --show-error --max-time 10 "$url/api/health" > "$RUN_DIR/public-health.json" || return $?
        public_origin_curl --fail --silent --show-error --max-time 10 "$url/api/bootstrap" > "$RUN_DIR/public-bootstrap.json" || return $?
        check_im_public_identity "$local_id"
        return $?
    fi
    log_message '0;36' 'Cloudflare Tunnel｜节点已连接，等待临时域名的公网 HTTPS 就绪（最多 60 秒）。'
    started=$SECONDS
    deadline=$(( started + 60 ))
    if deploy_stage_timer_available; then
        probe_im_tunnel_https "$url" "$local_id" "$deadline" 2>&1 | render_deploy_stage "$started" 60 || result="${pipestatus[1]}"
    else
        probe_im_tunnel_https "$url" "$local_id" "$deadline" || result=$?
    fi
    elapsed=$(( SECONDS - started ))
    if (( result == 0 )); then
        log_message '0;32' "Cloudflare Tunnel｜公网 HTTPS 已就绪，用时 $elapsed 秒。"
    else
        log_message '1;33' "Cloudflare Tunnel｜公网 HTTPS 未就绪，用时 $elapsed 秒。"
    fi
    return "$result"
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
    log_deployment_value 'JobsIM HTTPS 网关' "$exposed"
    log_deployment_value '前端构建收据' "$STATE/frontend-build.json"
    if [[ "$mode" == debug ]]; then log_deployment_value '调试公开 CA' "$STATE/TLS/ca.crt"; fi
}

# 存量实例缺失的目录不能由初始化步骤补成空目录。
check_instance_directories() {
    local entry
    for entry in "$STATE" "$STATE/Application" "$STATE/TLS" "$STATE/Secrets"; do
        [[ -d "$entry" && ! -L "$entry" && -O "$entry" ]] || {
            print -u2 "备份源目录缺失或归属变化：$entry"
            return 2
        }
    done
}
# 核对原目录、锁和关键文件，避免在同名替代目录上继续。
backup_source_identity() {
    local entry
    local -a sources=("$STATE/Application" "$STATE/TLS" "$STATE/Secrets")
    check_instance_directories || return $?
    owns_transaction_lock || { print -u2 "备份时原实例或事务锁已变化：$STATE/Lock"; return 2; }
    for entry in "$@"; do
        [[ -f "$STATE/$entry" && -s "$STATE/$entry" && ! -L "$STATE/$entry" && -O "$STATE/$entry" ]] || {
            print -u2 "备份必需文件缺失或归属变化：$STATE/$entry"
            return 2
        }
        sources+=("$STATE/$entry")
    done
    /usr/bin/stat -f '%d:%i' "${sources[@]}"
}
check_backup_source() {
    local original="$1" current
    shift
    current="$(backup_source_identity "$@")" || return $?
    [[ "$current" == "$original" ]] || { print -u2 '备份期间原实例目录或关键文件被替换。'; return 2; }
}
# 应用与broker停止后生成范围明确的加密归档。
backup_instance() {
    local original role entry
    local -a required=(owner Application/instance.json Secrets/operator.password TLS/ca.crt TLS/server.key)
    # 已绑定的托管实例必须有整套角色凭据。旧布局保留已配置的材料。
    local -a managed=(TLS/server.crt)
    for role in "${ROLES[@]}" journal; do managed+=("Secrets/$role.password"); done
    for entry in "${managed[@]}"; do
        if [[ -f "$STATE/.Deployment/deployment" || -e "$STATE/$entry" || -L "$STATE/$entry" ]]; then
            required+=("$entry")
        fi
    done
    [[ ! -e "$STATE/TLS/ca.key" && ! -L "$STATE/TLS/ca.key" ]] || required+=(TLS/ca.key)
    original="$(backup_source_identity "${required[@]}")" || return $?
    stop_backend || return $?
    stop_tunnel || return $?
    stop_nats || return $?
    check_backup_source "$original" "${required[@]}" || return $?
    prepare_clusters || return $?
    local bytes=0 directory value
    for directory in MainDatabase JournalDatabase Application Secrets TLS; do
        [[ ! -d "$STATE/$directory" ]] || { value="$(/usr/bin/du -sk "$STATE/$directory" | awk '{print $1}')"; [[ "$value" == <-> ]] || return 2; (( bytes+=value*1024 )); }
    done
    require_host_space "$((bytes*2))" "$BACKUPS" || return $?
    check_backup_source "$original" "${required[@]}" || return $?
    mkdir -p "$BACKUPS" "$RECOVERY" || return $?
    chmod 700 "$BACKUPS" "$RECOVERY" || return $?
    if [[ ! -f "$RECOVERY/key.pem" ]]; then
        [[ ! -e "$RECOVERY/cert.pem" ]] || { print -u2 '恢复密钥材料不完整。'; return 2; }
        "$OPENSSL" req -x509 -newkey rsa:3072 -nodes -days 3650 -keyout "$RECOVERY/key.pem" -out "$RECOVERY/cert.pem" -subj '/CN=JobsIM Backup Recovery' > "$STATE/Logs/backup-key.log" 2>&1 || return $?
    fi
    local stamp="$(date +%Y%m%d-%H%M%S)-$$" code
    local staging="$BACKUPS/.staging-$stamp" file="$BACKUPS/JobsIM-$stamp.cms"
    mkdir "$staging" || return $?
    write_verified_backup "$staging" "$file" "$original" "${required[@]}" || {
        code=$?
        print -u2 "备份未完成。请保留原实例、恢复密钥及私有暂存目录，内含的未加密导出可能不完整，请勿外发：$staging"
        [[ -f "$RECOVERY/key.pem" ]] || print -u2 "原恢复私钥不在预期位置，请查找离线副本：$RECOVERY/key.pem"
        return "$code"
    }
    for role in "${ROLES[@]}" journal; do rm -- "$staging/$role.dump" "$staging/$role.list" || return $?; done
    rm -- "$staging/broker-manifest.txt" || return $?
    rmdir "$staging" || return $?
    LAST_BACKUP_FILE="$file"
    LOG_FILE=/dev/null log_message '0;32' "已生成并解密验真：$file"
    LOG_FILE=/dev/null log_message '1;33' "恢复私钥独立保存于：$RECOVERY/key.pem；请另行离线保管。备份不包含这把解密私钥。"
    print '归档含全部域dump、已停JetStream及配置/token；不自动回滚独立journal，归档验真不等于数据库恢复演练。'
}
# 密文与暂存目录同卷，放在 tar 输入之外。正式文件名最后发布。
write_verified_backup() {
    setopt localoptions pipefail
    local staging="$1" file="$2" original="$3" partial="$2.partial" digest code=0 entry
    shift 3
    local role port operator_password
    for entry in "$partial" "$file" "$file.manifest" "$file.sha256"; do
        [[ ! -e "$entry" && ! -L "$entry" ]] || { print -u2 "备份路径已存在，保留原件：$entry"; return 2; }
    done
    write_nats_backup_manifest "$staging/broker-manifest.txt" || return $?
    operator_password="$(cat "$STATE/Secrets/operator.password")" || return $?
    for role in "${ROLES[@]}" journal; do
        check_backup_source "$original" "$@" || return $?
        port="$MAIN_PORT"; [[ "$role" != journal ]] || port="$JOURNAL_PORT"
        PGPASSWORD="$operator_password" "$PG_BIN/pg_dump" --no-password -h 127.0.0.1 -p "$port" -U jobsim_operator -d "jobsim_$role" --format=custom --file="$staging/$role.dump" || return $?
        "$PG_BIN/pg_restore" --list "$staging/$role.dump" > "$staging/$role.list" || return $?
    done
    check_backup_source "$original" "$@" || return $?
    tar -czf - -C "$STATE" owner Application TLS Secrets -C "$staging" . |
        "$OPENSSL" cms -encrypt -aes-256-gcm -binary -outform DER -out "$partial" "$RECOVERY/cert.pem" || code=$?
    if (( code != 0 )); then
        check_backup_source "$original" "$@" || true
        print -u2 "打包或加密失败，禁止使用未验真的归档：$partial"
        return "$code"
    fi
    "$OPENSSL" cms -decrypt -binary -inform DER -in "$partial" -inkey "$RECOVERY/key.pem" |
        tar -tzf - > "$staging/manifest" || return $?
    for entry in "$@" Application/ TLS/ Secrets/ ./broker-manifest.txt; do
        grep -Fxq "$entry" "$staging/manifest" || { print -u2 "解密归档缺少必备项：$entry"; return 2; }
    done
    for role in "${ROLES[@]}" journal; do
        grep -Fxq "./$role.dump" "$staging/manifest" || { print -u2 "解密归档缺少 $role.dump"; return 2; }
    done
    digest="$(hash_file "$partial")" || return $?
    [[ "$digest" =~ '^[0-9a-f]{64}$' ]] || return 2
    printf '%s  %s\n' "$digest" "$file" > "$staging/sha256" || return $?
    check_backup_source "$original" "$@" || return $?
    for entry in manifest sha256; do
        mv -n -- "$staging/$entry" "$file.$entry" && [[ ! -e "$staging/$entry" ]] || return 2
    done
    mv -n -- "$partial" "$file" && [[ ! -e "$partial" && -f "$file" ]] || return 2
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
# 开发配对通道把同一份已核验的地址和 CA 交给 App 私有目录。
send_iphone_debug_configuration() {
    local work="$1" device="$2" installation="$3" receipt="$4" ca="$5"
    local name=JobsIM-Debug-Deployment.json marker="$RUN_DIR/iphone-debug-delivered.tsv" key="$device"$'\t'"$installation"
    if [[ -f "$marker" && "$(cat "$marker")" == "$key" ]]; then return 0; fi
    local issued encoded connection count
    local listing="$work/debug-destination.json" endpoint="$work/$name"
    local -a domain=(--device "$device" --domain-type appDataContainer --domain-identifier com.jobs.im)
    issued="$(/bin/date +%s)" && encoded="$(/usr/bin/base64 -i "$ca" | tr -d '\r\n')" &&
        connection="$(cat "$receipt")" && [[ -n "$encoded" && -n "$connection" ]] &&
        printf '{"issuedAt":%s,"connection":%s,"certificate":"%s"}\n' "$issued" "$connection" "$encoded" > "$endpoint" || return 1
    jobs_im_coredevice devicectl device info files "${domain[@]}" --subdirectory Library --no-recurse --filter "name = '$name'" --timeout 6 --json-output "$listing" >> "$work/devicectl.log" 2>&1 || return 1
    count="$(/usr/bin/plutil -extract result.files raw -expect array -o - "$listing" 2>/dev/null)" || return 1
    if [[ "$count" != 0 ]]; then
        [[ "$count" == 1 &&
           "$(/usr/bin/plutil -extract result.files.0.name raw -expect string -o - "$listing" 2>/dev/null)" == "$name" &&
           "$(/usr/bin/plutil -extract result.files.0.resources.isDirectory raw -expect bool -o - "$listing" 2>/dev/null)" == false &&
           "$(/usr/bin/plutil -extract result.files.0.resources.isSymbolicLink raw -expect bool -o - "$listing" 2>/dev/null)" == false ]] || return 1
    fi
    if ! iphone_handoff_session_live || [[ "$(iphone_installation_id "$device" "$work/debug-app-before.json")" != "$installation" ]] ||
       ! jobs_im_coredevice devicectl device copy to "${domain[@]}" --source "$endpoint" --destination "Library/$name" --timeout 10 >> "$work/devicectl.log" 2>&1 ||
       ! jobs_im_coredevice devicectl device copy from "${domain[@]}" --source "Library/$name" --destination "$work/readback/$name" --timeout 8 >> "$work/devicectl.log" 2>&1 ||
       ! /usr/bin/cmp -s "$endpoint" "$work/readback/$name" ||
       [[ "$(iphone_installation_id "$device" "$work/debug-app-after.json")" != "$installation" ]]; then
        return 1
    fi
    iphone_handoff_session_live || return 1
    printf '%s\n' "$key" > "$work/iphone-debug-delivered.tsv" && mv -f -- "$work/iphone-debug-delivered.tsv" "$marker" || return 1
    log_message '0' '已交付 iPhone Debug 配置。手动打开或切回 JobsIM 后，由客户端验证地址和证书。'
}
# 同一实例的菜单、补送命令和自动探测共享收据锁，避免并发互清。
handoff_lan_files_to_iphone() {
    [[ "$DEPLOY_MODE" == local && ( "${LOCAL_ACCESS:-private}" == lan || "${LOCAL_ACCESS:-private}" == quick ) ]] || return 0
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
    [[ "$DEPLOY_MODE" == local && ( "${LOCAL_ACCESS:-private}" == lan || "${LOCAL_ACCESS:-private}" == quick ) ]] || return 0
    local mode="${1:-initial}" work launch_dir payload readback folder device bundle='com.jobs.im' count fingerprint receipt_id size
    local installation previous_device='' previous_install='' previous_folder=''
    local source_json="$STATE/connection.json" source_ca="$STATE/TLS/ca.crt"
    if [[ -n "$RUN_DIR" && ( -e "$RUN_DIR/phone-connection.json" || -L "$RUN_DIR/phone-connection.json" ) ]]; then
        source_json="$RUN_DIR/phone-connection.json"
    fi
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
    if [[ "$mode" == poll && -n "$previous_device" ]]; then
        [[ "$device" == "$previous_device" ]] || return 0
        if [[ "$installation" == "$previous_install" && -f "$RUN_DIR/iphone-debug-delivered.tsv" &&
              "$(cat "$RUN_DIR/iphone-debug-delivered.tsv")" == "$device"$'\t'"$installation" ]]; then return 0; fi
    fi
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
    if [[ "$mode" != initial && "$device" == "$previous_device" && "$installation" == "$previous_install" &&
          "$previous_folder" =~ '^JobsIM-LAN-[A-Za-z0-9]{8}$' ]] &&
       jobs_im_coredevice devicectl device copy from "${domain[@]}" --source "Documents/$previous_folder" --destination "$readback/previous" --timeout 8 >> "$work/devicectl.log" 2>&1 &&
       /usr/bin/cmp -s "$payload/$address_name" "$readback/previous/$address_name" &&
       /usr/bin/cmp -s "$payload/$certificate_name" "$readback/previous/$certificate_name" &&
       [[ "$(iphone_installation_id "$device" "$work/apps-after.json")" == "$installation" ]]; then
        send_iphone_debug_configuration "$work" "$device" "$installation" "$payload/$address_name" "$payload/$certificate_name" ||
            iphone_handoff_status "$mode" "iPhone Debug 配置未交付，可手动导入本轮文件。诊断：$work/devicectl.log"
        iphone_handoff_status "$mode" "iPhone 已有两份本轮联调文件。打开「文件 → 我的 iPhone → JobsIM → $previous_folder」。"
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
    send_iphone_debug_configuration "$work" "$device" "$installation" "$payload/$address_name" "$payload/$certificate_name" ||
        iphone_handoff_status "$mode" "iPhone Debug 配置未交付，可手动导入本轮文件。诊断：$work/devicectl.log"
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
        log_deployment_value 'iOS Debug 同 Wi-Fi 证书联调码' "$code" '1;31'
        log_message '0' '仅 iOS Debug 手动导入时可在指纹校验框输入六位码。'
    fi
}
# 连接步骤同时写入本轮日志，终端只给标题和实际 URL 加样式。
log_phone_setup() {
    local url="$1" fingerprint="$2" downloads_ready="${3:-0}" lan=0
    if [[ "$DEPLOY_MODE" == local && "$url" == "https://$PUBLIC_HOST:$HTTPS_PORT" &&
          ( "${LOCAL_ACCESS:-private}" == lan || "${LOCAL_ACCESS:-private}" == quick ) ]]; then
        lan=1
        log_message '1;31' '移动端设置（iOS、Android、鸿蒙与 Mac 接入同一 Wi-Fi）'
    elif [[ -n "$PUBLIC_URL" ]]; then
        log_message '1;31' '手机真机设置（本轮临时公网入口）'
    elif [[ "$DEPLOY_MODE" == server ]]; then
        log_message '1;31' '手机设置（服务器部署）'
    else
        [[ "$DEPLOY_MODE" != local ]] || log_message '1;31' '移动端真机联调请选择「本地部署 → 同一 Wi-Fi 真机调试（局域网）」。'
        return 0
    fi
    if (( lan )); then
        log_message '0' '三端工程共用本轮地址和公开 CA。已有安装包可按以下步骤手动导入。'
        if [[ "$downloads_ready" == 1 ]]; then
            log_message '0' '手机浏览器已信任本实例 HTTPS 时，可在同一 Wi-Fi 下载这两个文件：'
            log_deployment_value '局域网部署地址下载' "$url/api/deployment/connection.json"
            log_deployment_value '公开 CA 证书下载' "$url/api/deployment/ca.crt"
        else
            log_message '1;33' '本轮未启用手机文件下载，可使用下方本机文件。'
        fi
        log_message '0' '浏览器尚未信任本实例时，可使用设备直传文件，或手动传输这两个本机文件：'
        log_deployment_value '局域网部署地址文件' "$RUN_DIR/phone-connection.json"
        log_deployment_value '公开 CA 证书' "$STATE/TLS/ca.crt"
        log_message '0' '在 JobsIM 登录设置的「服务器连接」选择「导入部署地址」，打开直传的「部署地址.json」、下载的 connection.json 或手动传输的 phone-connection.json。也可手工填入用户端网址。使用公网穿透时，同网真机请填局域网 HTTPS 网关。'
    else
        log_message '0' '把公开连接描述传到手机的「文件」。'
        log_message '0' '在 JobsIM 登录设置的「服务器连接」选择「导入部署地址」，打开 connection.json。'
    fi
    if (( lan )); then
        log_message '0' 'iOS 在「实例专用证书信任」选择「信任证书.crt」或 ca.crt。Android 核对证书指纹后勾选信任。'
        log_message '0' '鸿蒙请核对实例 ID 和证书 PEM，填写完整 SHA256 指纹。已有安装包缺少预填内容时，可从两份文件复制。'
        log_lan_ca_debug_code "$fingerprint"
        log_message '0' '可在「其他 → 重新发送移动端联调文件」选择 iPhone、Android 或鸿蒙。配对 iPhone 重连或重装后也会尝试补送。'
        log_message '0' '手动打开 JobsIM 并验证连接。请允许访问本地网络，保持本部署终端开启。'
    else
        log_message '0' '选择「验证并连接」并核对实例身份。'
    fi
}
# 仅展示无秘密连接身份及CA指纹。
write_connection() {
    local lan_url="https://$PUBLIC_HOST:$HTTPS_PORT" url response deployment fingerprint downloads_ready=0
    url="${PUBLIC_URL:-${JOBS_IM_PUBLIC_URL:-$lan_url}}"
    response="$(local_api_json /api/bootstrap)" || return $?
    deployment="$(print -r -- "$response" | sed -n 's/.*"deploymentId":"\([^"]*\)".*/\1/p')"
    [[ -n "$deployment" ]] || { print -u2 '公开实例身份缺失。'; return 2; }
    fingerprint="$("$OPENSSL" x509 -in "$STATE/TLS/ca.crt" -noout -fingerprint -sha256 | cut -d= -f2)" || return $?
    origin_bind_deployment "$deployment" || return $?
    if [[ -n "$PUBLIC_URL" ]]; then
        printf '{"deploymentId":"%s","name":"JobsIM","url":"%s","protocolVersion":"1","tlsTrust":"system","originCaSha256":"%s"}\n' "$deployment" "$url" "$fingerprint" > "$STATE/connection.json" || return $?
    else
        printf '{"deploymentId":"%s","name":"JobsIM","url":"%s","protocolVersion":"1","caSha256":"%s"}\n' "$deployment" "$url" "$fingerprint" > "$STATE/connection.json" || return $?
    fi
    origin_record created connection.json || return $?
    if [[ "$DEPLOY_MODE" == local && ( "${LOCAL_ACCESS:-private}" == lan || "${LOCAL_ACCESS:-private}" == quick ) ]]; then
        write_lan_connection_file "$deployment" "$lan_url" "$fingerprint" || return $?
        if { local_api_json /api/deployment/connection.json 3 >/dev/null && local_api_json /api/deployment/ca.crt 3 >/dev/null; } 2>>"$LOG_FILE"; then
            downloads_ready=1
        fi
    fi
    write_instance_reference "$deployment" || return $?
    log_deployment_value 'deploymentId' "$deployment"
    log_deployment_value 'CA SHA256' "$fingerprint"
    log_deployment_value '公开连接描述' "$STATE/connection.json"
    if [[ "$DEPLOY_MODE" == local && -z "$PUBLIC_URL" && "${1:-}" != before-tunnel ]]; then
        log_message '0' "浏览器首次打开本地 HTTPS 前，请核对指纹并在登录钥匙串中手动信任本实例公开 CA：$STATE/TLS/ca.crt"
    fi
    if [[ "$ACTION" != host-run ]]; then
        if [[ "$DEPLOY_MODE" == local && ( "${LOCAL_ACCESS:-private}" == lan || "${LOCAL_ACCESS:-private}" == quick ) ]]; then
            local guide_key="$lan_url:$fingerprint:$downloads_ready"
            if [[ "${LAN_PHONE_GUIDE_KEY:-}" != "$guide_key" ]]; then
                log_phone_setup "$lan_url" "$fingerprint" "$downloads_ready"
                LAN_PHONE_GUIDE_KEY="$guide_key"
            fi
            if [[ -n "$PUBLIC_URL" ]]; then
                log_message '0' '同网真机继续使用已显示的局域网 HTTPS 网关及联调资料。'
                log_phone_setup "$url" "$fingerprint" "$downloads_ready"
            fi
        else
            log_phone_setup "$url" "$fingerprint" "$downloads_ready"
        fi
    fi
}
# 将本轮文件发布给已通过严格 TLS 检查的局域网进程。
write_lan_connection_file() {
    local staged
    [[ -n "$RUN_DIR" ]] || return 1
    staged="$(mktemp "$RUN_DIR/.phone-connection.XXXXXX")" || return $?
    printf '{"deploymentId":"%s","name":"JobsIM","url":"%s","protocolVersion":"1","caSha256":"%s"}\n' "$1" "$2" "$3" > "$staged" &&
        mv -f -- "$staged" "$RUN_DIR/phone-connection.json"
}
# 只打印网关进程验真的本轮证书下载地址；认证不出现在终端或日志。
request_ngrok_ca_share() {
    [[ "$DEPLOY_MODE" == local && "${LOCAL_ACCESS:-private}" == lan ]] || return 0
    local result="$RUN_DIR/phone-ca-ngrok-url" url count=0 answer='' wait_seconds=1
    if (( ${NGROK_CA_SHARE_REQUESTED:-0} == 0 )); then
        if [[ -z "${NGROK_SHARE_TOKEN:-}" ]] || ! command -v ngrok >/dev/null 2>&1; then
            log_message '0' '未找到 ngrok 或本轮未提供认证，可继续使用局域网或设备文件交付。'
            return 0
        fi
        log_message '0' 'ngrok 仅公开本轮 CA 证书，最长 10 分钟，须核对完整 SHA256。'
        jobs_prompt_print '按回车确认公开；其它输入或输入结束取消：'
        IFS= read -r answer || return 0
        [[ -z "$answer" ]] || return 0
        if ! (set -C; print -r -- 'share-ca-v1' > "$RUN_DIR/phone-ca-ngrok-request"); then
            log_message '0' '无法提交本轮 CA 分享请求；局域网交付继续可用。'
            return 0
        fi
        NGROK_CA_SHARE_REQUESTED=1
        wait_seconds=45
        log_message '0' '正在等待核验 ngrok 公开 CA 地址，局域网交付已可用。'
    fi
    while (( count < wait_seconds )); do
        if [[ -f "$result" && ! -L "$result" && -O "$result" ]]; then
            IFS= read -r url < "$result" || return 0
            if printf '%s\n' "$url" | LC_ALL=C grep -Eq '^https://[A-Za-z0-9][A-Za-z0-9.-]*/ca[.]crt$'; then
                log_message '1;31' "ngrok 公开 CA（最长 10 分钟）：$url"
                log_message '0' '导入前与本终端显示的完整 SHA256 核对。'
                return 0
            fi
            break
        fi
        (( wait_seconds == 1 )) && break
        sleep 1
        count=$((count+1))
    done
    log_message '0' "ngrok 公开 CA 尚未就绪，可继续使用局域网或设备文件交付。诊断：$STATE/Logs/server.log；如稍后验真，地址写入 $result"
}
# 先核对旧实例与备份，再启动本轮依赖和应用。
run_instance() {
    local RESET_COMPLETED=0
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
    if [[ "$ACTION" == host-run ]]; then
        configure_instance_paths || return $?
        assert_owner || return $?
    fi
    if [[ "$ACTION" == run ]]; then DEPLOYMENT_RESULT_DEFER=1; fi
    if [[ "$DEPLOY_MODE" == local ]]; then JOBS_IM_PUBLIC_URL="https://$PUBLIC_HOST:$HTTPS_PORT"; fi
    require_host_space 0 "$STATE" || return $?
    prepare_session_context || return $?
    terminal_notice
    if [[ "$ACTION" == host-run ]]; then
        find_tools || return $?
    else
        prepare_im_tools || return $?
    fi
    prepare_state || return $?
    apply_owner_relocation || return $?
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
    if [[ "$RESET_COMPLETED" != 1 && -f "$STATE/Application/instance.json" ]]; then
        backup_instance || return $?
        stop_clusters || return $?
    fi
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
    build_web "$STATE/frontend-build.json" "$public_ca" || return $?
    if (( QUICK_REQUESTED )); then write_connection before-tunnel || return $?; else write_connection || return $?; fi
    if [[ "$ACTION" == host-run ]]; then
        publish_host_chat_ready || return $?
        start_session_guardian
        release_lock
        stop_startup_guardian
        wait "$SERVER_PID"
        return $?
    fi
    if [[ "$DEPLOY_MODE" == local ]]; then
        prepare_im_debug_admin || log_message '1;33' "管理员初始化或核对未完成。诊断：$RUN_DIR/admin-bootstrap.log"
    fi
    if (( QUICK_REQUESTED )); then
        attempt_public_access initial || return $?
    fi
    if [[ -z "$PUBLIC_URL" ]]; then
        show_im_web_entries || return $?
    fi
    print_im_deployment_summary
    prepare_mobile_builds
    start_session_guardian
    release_lock
    stop_startup_guardian
    if [[ -t 0 && -t 1 ]]; then
        local answer
        while :; do
            jobs_prompt_print '按回车打开项目官网和后端管理，再进入运行菜单：'
            IFS= read -r answer || { wait "$SERVER_PID"; return $?; }
            [[ -n "$answer" ]] || break
        done
        if [[ -z "${SSH_CONNECTION:-}" && "$(/usr/bin/stat -f %u /dev/console)" == "$EUID" ]]; then
            open_im_web_entry /website/ || true
            open_im_web_entry /admin/ || true
        fi
    fi
    monitor_im_session
}
# 只有实际网关可按本轮 CA 返回当前组件时，才交付宿主连接材料。
publish_host_chat_ready() {
    local pending="$STATE/Application/host-chat-pending.json" target="$STATE/host-chat-ready.json" url ca
    local widget="$REPO/项目代码/项目依赖/JobsIMKits/项目代码/Web/JobsIMHostChat.js"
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
    local receipt="$STATE/connection.json" build_receipt="$STATE/frontend-build.json" url receipt_url owner_id server_command fingerprint
    assert_owner || return $?
    if [[ ! -f "$STATE/owner" || ! -f "$receipt" || -L "$receipt" ]] || ! process_matches; then
        print -u2 '没有已归属的运行中 JobsIM 实例，无法补送 iPhone 文件。'
        return 2
    fi
    PUBLIC_HOST="$(wifi_lan_ip)" || return $?
    url="https://$PUBLIC_HOST:$HTTPS_PORT"
    SERVER_PID="$(cat "$STATE/Processes/server.pid")"
    server_command="$(LC_ALL=C ps -ww -p "$SERVER_PID" -o command= 2>/dev/null)" || return $?
    receipt_url="$(/usr/bin/plutil -extract url raw -expect string -o - "$receipt" 2>/dev/null)" || return 2
    if [[ "$server_command" != *" --addr $PUBLIC_HOST:$HTTPS_PORT "* ]] ||
       [[ "$server_command" != *" --tls-cert "*"/lan-tls."*"/server.crt --tls-key "* &&
          "$server_command" != *" --tls-cert $STATE/TLS/server.crt --tls-key "* ]]; then
        print -u2 '当前会话并非本机 Wi-Fi 局域网部署，未向手机写入文件。'
        return 2
    fi
    DEPLOY_MODE=local; LOCAL_ACCESS=lan
    if [[ "$receipt_url" != "$url" ]]; then
        if [[ ! "$receipt_url" =~ '^https://[A-Za-z0-9-]+\.trycloudflare\.com$' ||
              "$(/usr/bin/plutil -extract tlsTrust raw -expect string -o - "$receipt" 2>/dev/null)" != system ||
              ! -f "$build_receipt" || -L "$build_receipt" || ! -O "$build_receipt" ||
              "$(/usr/bin/plutil -extract mode raw -expect string -o - "$build_receipt" 2>/dev/null)" != debug ||
              "$(/usr/bin/plutil -extract url raw -expect string -o - "$build_receipt" 2>/dev/null)" != "$url" ||
              "$(/usr/bin/plutil -extract deploymentId raw -expect string -o - "$build_receipt" 2>/dev/null)" !=
              "$(/usr/bin/plutil -extract deploymentId raw -expect string -o - "$receipt" 2>/dev/null)" ]]; then
            print -u2 '当前会话的 LAN 构建收据不可用，未向手机写入文件。'
            return 2
        fi
        LOCAL_ACCESS=quick
    fi
    OPENSSL="${JOBS_IM_OPENSSL:-$(whence -p openssl)}"
    [[ -x "$OPENSSL" ]] || { print -u2 '找不到 OpenSSL，无法核对 CA。'; return 2; }
    prepare_session_context || return $?
    local_api_json /api/health 4 >/dev/null || return $?
    local_api_json /api/bootstrap 4 > "$RUN_DIR/iphone-bootstrap.json" || return $?
    owner_id="$(/usr/bin/plutil -extract deploymentId raw -expect string -o - "$receipt" 2>/dev/null)" || return $?
    [[ "$owner_id" == "$(/usr/bin/plutil -extract deploymentId raw -expect string -o - "$RUN_DIR/iphone-bootstrap.json" 2>/dev/null)" ]] ||
        { print -u2 '健康实例身份与连接收据不符，未向手机写入文件。'; return 2; }
    log_deployment_value 'JobsIM HTTPS 网关' "$url"
    fingerprint="$("$OPENSSL" x509 -in "$STATE/TLS/ca.crt" -noout -fingerprint -sha256 | cut -d= -f2)" || return $?
    if [[ "$LOCAL_ACCESS" == quick ]]; then write_lan_connection_file "$owner_id" "$url" "$fingerprint" || return $?; fi
    log_lan_ca_debug_code "$fingerprint"
    log_message '0' "CA SHA256：$fingerprint"
    IPHONE_HANDOFF_MONITOR_PID="$$"
    handoff_lan_files_to_iphone retry || return $?
    [[ -f "$RUN_DIR/iphone-delivered.tsv" ]] || { print -u2 "本轮尚未补送成功；日志：$LOG_FILE"; return 2; }
}
# 只读发现工具、归属和状态，不初始化资源。
read_only() {
    print "动作=${ACTION}；不会创建state、启动/停止服务、生成密钥或安装环境。"
    assert_owner || return $?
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
    if (( LOCK_HELD == 1 )) && ! owns_transaction_lock; then
        print -u2 "原实例目录或事务锁已失联，已跳过该路径的服务收尾和解锁。请核对原目录，勿手动删锁：$STATE"
        RUN_ACTIVE=0
        LOCK_HELD=0
    fi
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
    release_lock || print -u2 '本轮事务锁收据已变化或清理失败，请核对实例 Lock 目录。'
    return "$result"
}
# 保留业务退出码并执行精确收尾。
TRAPEXIT() { cleanup; jobsim_clear_assets; }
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
jobs_intro_text() {
    if jobsim_display_color; then
        printf '\033[0;32m%s\033[0m\n' "$@"
    else
        printf '%s\n' "$@"
    fi
}
show_script_intro() {
    jobs_intro_text 'JobsIM部署/反部署：本地同 Wi-Fi 调试／正式上线；undeploy仅按原点清理，独立journal/密钥默认保留；stop/backup为运维子动作。'
    jobs_intro_text '调试穿透成功后，尺寸足够的交互终端在各网址下显示二维码，并提供网页扫码页。'
    if [[ -t 0 && -t 1 && -t 2 && -n "$JOBSIM_PLAIN_REASON" ]]; then
        print -r -- "终端使用纯文本（$JOBSIM_PLAIN_REASON）。配色说明见部署/MacOS/README.md。"
    fi
}
# 按已经解析的模式编排业务，未知归属始终保留。
dispatch_action() {
    case "$ACTION" in
        check|plan|status) read_only ;;
        upgrade-postgresql)
            jobsim_upgrade_postgresql
            ;;
        run|host-run) run_instance ;;
        sync-iphone) sync_running_iphone ;;
        undeploy) undeploy_instance ;;
        reset-database)
            find_database_reset_tools || return $?
            jobsim_reset_main
            ;;
        stop|backup)
            find_tools || return $?
            assert_owner || return $?
            [[ -f "$STATE/owner" ]] || { print '本实例尚未创建；没有停止或清理任何资源。'; return 0; }
            confirm_action || return $?
            prepare_state || return $?
            apply_owner_relocation || return $?
            RUN_ACTIVE=1
            if [[ "$ACTION" == backup || "$NO_BACKUP" == 0 ]]; then
                backup_instance || return $?
            else
                stop_backend || return $?
            fi
            stop_nats; stop_clusters; RUN_ACTIVE=0; release_lock
            log_message '0;32' '本实例已停止；数据库、对象、CA/私钥、独立journal与既有备份均保留。'
            ;;
        help) print '用法：【MacOS】部署.command check|plan|status|run|host-run|undeploy|backup|stop|upgrade-postgresql|reset-database|sync-iphone [--state 绝对目录] [--yes] [--no-backup]；host-run 仅用于已确认的隔离宿主调试实例。' ;;
        *) print -u2 '未知动作；使用--help。'; return 2 ;;
    esac
}
# 唯一入口按展示、配置、参数和业务依次收口。
# 本平台原生函数随入口交付。只有编译器、数据库和 Node 使用的文件在本轮临时目录展开。
# --- 依赖版本/postgres.sh ---
# 按实例的物理集群版本选工具，新实例从 PostgreSQL 19 开始。
jobsim_pg_required_major() {
    local directory file version existing=''
    if [[ -e "$STATE/.Deployment/postgresql-19.pending" || -L "$STATE/.Deployment/postgresql-19.pending" ]]; then
        printf '%s\n' 'PostgreSQL 双库切换尚未完成，请使用原实例的 upgrade-postgresql 接续。' >&2
        return 2
    fi
    for directory in MainDatabase JournalDatabase; do
        file="$STATE/$directory/PG_VERSION"
        if [[ -L "$STATE/$directory" || -L "$file" || ( -e "$file" && ! -f "$file" ) ]]; then
            printf '%s\n' "$directory 的 PostgreSQL 版本标记不安全。" >&2
            return 2
        fi
        [[ -f "$file" ]] || continue
        version="$(cat "$file")" || return $?
        if [[ "$version" != 18 && "$version" != 19 ]]; then
            printf '%s\n' "$directory 的 PostgreSQL 主版本不受支持，请先迁移现有集群。" >&2
            return 2
        fi
        if [[ -n "$existing" && "$version" != "$existing" ]]; then
            printf '%s\n' '业务库和独立日志库的 PostgreSQL 主版本不同，请完成两库迁移后重试。' >&2
            return 2
        fi
        existing="$version"
    done
    printf '%s\n' "${existing:-19}"
}

# 解析原生 pg_ctl 的稳定发行版本。
jobsim_pg_tool_version() {
    "$1/pg_ctl" --version 2>/dev/null |
        sed -nE 's/^pg_ctl \(PostgreSQL\) ([0-9]+\.[0-9]+)([[:space:]].*)?$/\1/p'
}

# 复用显式或已安装的同主版本工具，支持传统路径、Postgres.app 和发行版包目录。
jobsim_find_pg_tools() {
    local major
    major="$(jobsim_pg_required_major)" || return $?
    jobsim_find_pg_major_tools "$major" "${JOBS_IM_PG_BIN:-}" "$@"
}

jobsim_find_pg_major_tools() {
    local major="$1" explicit="$2" platform candidate leaf version command_path complete
    local -a candidates
    shift 2
    platform="$(uname -s)"
    command_path="$(command -v pg_ctl || true)"
    candidates=()
    if [[ -n "$explicit" ]]; then
        candidates=("$explicit")
    else
        if [[ -n "$command_path" ]]; then candidates+=("${command_path%/*}"); fi
        if [[ "$platform" == Darwin ]]; then
            candidates+=(
                "/opt/homebrew/opt/postgresql@$major/bin"
                "/usr/local/opt/postgresql@$major/bin"
                "/Applications/Postgres.app/Contents/Versions/$major/bin"
                "$HOME/Library/Developer/JobsServices/IMServer/Toolchains/PostgreSQL/$major/bin"
                "$HOME/Library/Application Support/JobsIM/Toolchains/PostgreSQL/$major/bin"
            )
            for candidate in "$HOME"/Library/Caches/JobsIM/Toolchains/PostgresApp-*/Postgres.app/Contents/Versions/"$major"/bin \
                "$HOME/Library/Application Support/JobsIM"/Toolchains/PostgresApp-*/Postgres.app/Contents/Versions/"$major"/bin; do
                [[ -d "$candidate" ]] && candidates+=("$candidate")
            done
        elif [[ "$platform" == Linux ]]; then
            candidates+=("/usr/lib/postgresql/$major/bin" "/usr/pgsql-$major/bin")
        fi
    fi
    for candidate in "${candidates[@]}"; do
        [[ "$candidate" == /* ]] || continue
        complete=1
        for leaf in "$@"; do
            if [[ ! -x "$candidate/$leaf" ]]; then complete=0; break; fi
        done
        (( complete == 1 )) || continue
        version="$(jobsim_pg_tool_version "$candidate")" || continue
        [[ "$version" == "$major".* ]] || continue
        PG_BIN="$candidate"
        return 0
    done
    printf '需要 PostgreSQL %s.x 配套工具。请使用 JOBS_IM_PG_BIN 指定已安装的同主版本 bin 目录。\n' "$major" >&2
    return 2
}

# --- 依赖版本/tool-table.sh ---
# 计算 UTF-8 显示宽度。
jobsim_tool_table_width() {
    printf '%s' "$1" | od -An -v -tu1 | awk '
        {
            for (i = 1; i <= NF; i++) {
                byte = $i
                if (byte < 128) { point = byte; pending = 0 }
                else if (byte < 192) { point = point * 64 + byte - 128; pending-- }
                else if (byte < 224) { point = byte - 192; pending = 1 }
                else if (byte < 240) { point = byte - 224; pending = 2 }
                else { point = byte - 240; pending = 3 }
                if (pending != 0) continue
                cells = 1
                if ((point >= 768 && point <= 879) || point == 8205 || point == 65039) cells = 0
                if ((point >= 4352 && point <= 4447) ||
                    (point >= 11904 && point <= 42191) ||
                    (point >= 44032 && point <= 55203) ||
                    (point >= 63744 && point <= 64255) ||
                    (point >= 65040 && point <= 65135) ||
                    (point >= 65281 && point <= 65376) ||
                    (point >= 127744 && point <= 129791) ||
                    (point >= 131072 && point <= 262141)) cells = 2
                width += cells
            }
        }
        END { print width + 0 }
    '
}

# 从左侧逐个省略完整路径段，最右侧文件名也保持完整。
jobsim_tool_table_path_preview() {
    local suffix="${1#/}" limit="$2" candidate width
    while :; do
        candidate="…/$suffix"
        width="$(jobsim_tool_table_width "$candidate")" || return $?
        if (( width <= limit )); then
            printf '%s\n' "$candidate"
            return 0
        fi
        [[ "$suffix" == */* ]] || break
        suffix="${suffix#*/}"
    done
    printf '%s\n' '…'
}

jobsim_tool_table_rule() {
    local first="$1" middle="$2" last="$3" width padding
    shift 3
    printf '%s' "$first"
    while (( $# > 0 )); do
        width="$1"
        shift
        printf -v padding '%*s' "$((width + 2))" ''
        printf '%s' "${padding// /─}"
        if (( $# > 0 )); then printf '%s' "$middle"; fi
    done
    printf '%s\n' "$last"
}

jobsim_render_tool_table() {
    local field1 field2 field3 field4 field5 value length row column index total=0
    local path_limit=32
    local -a widths cells lengths full_paths=()
    local data=$'工具\t当前版本\t官方稳定目标\t采用版本\t可执行文件'
    for row in "$@"; do
        [[ "${row%%$'\t'*}" != fzf ]] || continue
        data+=$'\n'"$row"
    done
    [[ "$data" == *$'\n'* ]] || return 0
    while IFS=$'\t' read -r field1 field2 field3 field4 field5; do
        # 路径列设固定上限，完整路径放在边框外，避免终端折行拆开表格。
        length="$(jobsim_tool_table_width "$field5")" || return $?
        if (( length > path_limit )); then
            full_paths+=("可执行文件｜${field1}｜$field5")
            field5="$(jobsim_tool_table_path_preview "$field5" "$path_limit")" || return $?
        fi
        column=1
        for value in "$field1" "$field2" "$field3" "$field4" "$field5"; do
            length="$(jobsim_tool_table_width "$value")"
            if (( length > ${widths[column]:-0} )); then widths[column]="$length"; fi
            total=$((total + 1))
            cells[total]="$value"
            lengths[total]="$length"
            column=$((column + 1))
        done
    done <<< "$data"
    jobsim_tool_table_rule '┌' '┬' '┐' "${widths[@]}"
    for (( index=1; index<=total; index++ )); do
        column=$(((index - 1) % 5 + 1))
        if (( column == 1 )); then printf '│'; fi
        printf ' %s%*s │' "${cells[index]}" "$((widths[column] - lengths[index]))" ''
        if (( column == 5 )); then printf '\n'; fi
        if (( index == 5 )); then jobsim_tool_table_rule '├' '┼' '┤' "${widths[@]}"; fi
    done
    jobsim_tool_table_rule '└' '┴' '┘' "${widths[@]}"
    if (( ${#full_paths[@]} > 0 )); then printf '%s\n' "${full_paths[@]}"; fi
}

# --- 数据库数据归零/reset.sh ---
# Shared Bash/zsh functions. The native deploy scripts own process and lock management.

# 移除终端拖入路径时附加的引号和转义。
jobsim_reset_candidate_path() {
    local input="$1" result='' quote='' character
    local position=0
    while (( position < ${#input} )); do
        character="${input:$position:1}"
        position=$((position + 1))
        case "$character" in
            "$quote") quote='' ;;
            "'"|'"')
                if [[ -z "$quote" ]]; then quote="$character"; else result="$result$character"; fi
                ;;
            '\')
                if [[ "$quote" == "'" ]]; then
                    result="$result$character"
                else
                    (( position < ${#input} )) || return 1
                    result="$result${input:$position:1}"
                    position=$((position + 1))
                fi
                ;;
            *)
                result="$result$character"
                ;;
        esac
    done
    [[ -z "$quote" ]] || return 1
    printf '%s\n' "$result"
}

# 只复用已安装的 fzf，Finder 启动也可找到 Homebrew 或部署工具缓存。
jobsim_reset_find_fzf() {
    local candidate="${JOBS_IM_FZF_BIN:-$(command -v fzf || true)}" architecture cache project_id
    if [[ -n "$candidate" ]]; then
        printf '%s\n' "$candidate"
        return
    fi
    case "$(uname -m)" in
        arm64|aarch64) architecture=arm64 ;;
        x86_64) architecture=amd64 ;;
        *) return 1 ;;
    esac
    case "$(uname -s)" in
        Darwin)
            project_id="$(printf '%s' "$REPO" | cksum | awk '{print $1}')"
            cache="$HOME/Library/Application Support/JobsIM/Toolchains/Projects/JobsIM/$project_id/Tools/Fzf"
            for candidate in /opt/homebrew/bin/fzf /usr/local/bin/fzf "$cache"/*/"MacOS-$architecture"/fzf; do
                if [[ -x "$candidate" ]]; then printf '%s\n' "$candidate"; return 0; fi
            done
            ;;
        Linux)
            cache="${JOBS_IM_TOOLS_ROOT:-${XDG_DATA_HOME:-$HOME/.local/share}/JobsTools/JobsIM}/fzf"
            for candidate in "$cache"/*-"$architecture"/Content/{,bin/}fzf; do
                if [[ -x "$candidate" ]]; then printf '%s\n' "$candidate"; return 0; fi
            done
            ;;
    esac
    return 1
}
# 屏蔽用户的 fzf 默认配置，保证菜单只能产生当前候选里的选择。
jobsim_reset_fzf() {
    FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' "$reset_fzf" "$@"
}
# 将左键返回、取消和启动失败分别传回归零流程。
jobsim_reset_select() {
    local header="$1" allow_back="$2" initial_position="$3" reply code=0 item
    shift 3
    local -a keys
    keys=(--bind='up:up,down:down,esc:abort,ctrl-c:abort')
    if (( initial_position > 1 )); then keys+=("--bind=load:pos($initial_position)"); fi
    if [[ "$allow_back" == 1 ]]; then keys+=(--expect=left,shift-left,alt-left,ctrl-left,ctrl-shift-left,alt-shift-left,ctrl-alt-left,ctrl-alt-shift-left); fi
    reply="$(printf '%s\n' "$@" | jobsim_reset_fzf --no-sort --no-multi --layout=reverse --no-height \
        --border --disabled --delimiter=$'\t' --with-nth=2 "${keys[@]}" --header="$header")" || code=$?
    if [[ "$allow_back" == 1 ]]; then
        case "$code:${reply%%$'\n'*}" in
            0:left|1:left|0:*-left|1:*-left)
                jobs_config_drain_input < /dev/tty || return $?
                printf '%s\n' back
                return 0
                ;;
        esac
    fi
    if (( code == 130 )) || [[ -z "$reply" && ( "$code" == 0 || "$code" == 1 ) ]]; then
        return 1
    fi
    if (( code == 0 )); then
        if [[ "$allow_back" == 1 && "$reply" == $'\n'* ]]; then reply="${reply#$'\n'}"; fi
        for item in "$@"; do
            if [[ "$reply" == "$item" ]]; then printf '%s\n' "${item%%$'\t'*}"; return 0; fi
        done
    fi
    printf '%s\n' 'fzf 菜单运行失败，未执行归零。' >&2
    return 2
}
# 校验备份目录位于实例、源码和恢复密钥范围之外。
jobsim_reset_backup_path() {
    local chosen="$1"
    if [[ ! -d "$chosen" ]]; then
        while [[ "$chosen" == *' ' ]]; do chosen="${chosen% }"; done
        if [[ ! -d "$chosen" ]]; then
            chosen="$(jobsim_reset_candidate_path "$chosen")" || return 1
        fi
    fi
    [[ "$chosen" == /* && "$chosen" != *$'\r'* && "$chosen" != *$'\n'* && -d "$chosen" && -w "$chosen" ]] || return 1
    chosen="$(cd -P -- "$chosen" && pwd -P)" || return 1
    [[ "$chosen" != / &&
       "$chosen" != "$STATE" && "$chosen" != "$STATE"/* &&
       "$chosen" != "$REPO" && "$chosen" != "$REPO"/* &&
       "$chosen" != "$RECOVERY" && "$chosen" != "$RECOVERY"/* ]] || return 1
    printf '%s\n' "$chosen"
}
# 先以菜单选取方式和目录，再取得无备份归零的独立确认。
jobsim_reset_prompt() {
    local choice answer chosen reset_fzf desktop page=operation
    local can_go_back="${1:-0}" key_hint="，← 返回" result=0
    if [[ "$can_go_back" == 1 ]]; then key_hint="，← 回到上一页配置"; fi
    [[ -t 0 ]] || { printf '%s\n' '数据库归零须在交互终端执行。' >&2; return 2; }
    if ! reset_fzf="$(jobsim_reset_find_fzf)" || ! jobsim_reset_fzf --version >/dev/null 2>&1; then
        printf '%s\n' '数据库归零需要可用的 fzf。请用 brew install fzf 或系统包管理器安装，或设置 JOBS_IM_FZF_BIN。' >&2
        return 2
    fi
    printf '%s\n' "实例：$STATE" '清除账号、会话、消息及其他业务表数据，调试服务将停止。' \
        '请先退出本实例的 CLI。归零将删除本机当前用户默认目录中本实例所有账号的 CLI SQLite，包括待核对登录和未发送消息。业务库备份不含这些本地数据。' \
        '保留数据库结构、部署标识、配置、恢复日志、应用文件、既有备份和恢复密钥。旧 JetStream 将隔离保存。'
    while true; do
        if [[ "$page" == operation ]]; then
            choice="$(jobsim_reset_select "归零方式 · ↑/↓ 选择，回车确认${key_hint}，Esc/Ctrl+C 取消" 1 2 \
                $'back\t返回' $'backup\t备份后归零（默认）' $'clear\t不备份直接归零')" || return $?
            case "$choice" in
                back)
                    if [[ "$can_go_back" == 1 ]]; then return 10; fi
                    return 1
                    ;;
                clear)
                    if command -v jobs_config_drain_input >/dev/null 2>&1; then
                        jobs_config_drain_input || return $?
                    fi
                    while true; do
                        result=0
                        jobsim_reset_print_confirmation
                        jobsim_reset_read '' 1 0 || result=$?
                        case "$result" in
                            10) break ;;
                            0) answer="$JOBS_CONFIG_ANSWER" ;;
                            *) return "$result" ;;
                        esac
                        if [[ "$answer" == YES ]]; then
                            RESET_BACKUP_ROOT=''
                            return 0
                        fi
                        jobsim_reset_notice '1;33' '确认未通过，数据库未清理。'
                    done
                    ;;
                backup)
                    desktop="$(jobsim_reset_desktop)" || return 2
                    page=directory
                    ;;
            esac
            continue
        fi

        printf '系统桌面：%s\n' "$desktop"
        choice="$(jobsim_reset_select '备份目录 · ↑/↓ 选择，回车确认，← 返回上一层，Esc/Ctrl+C 取消' 1 1 \
            $'desktop\t使用系统桌面（默认）' $'custom\t指定其他目录' $'cancel\t取消' $'back\t← 返回')" || return $?
        case "$choice" in
            cancel) return 1 ;;
            back) page=operation; continue ;;
            desktop) chosen="$desktop" ;;
            custom)
                result=0
                jobsim_reset_read '请输入或拖入绝对目录，空行返回备份目录菜单：' 1 || result=$?
                case "$result" in
                    10) continue ;;
                    0) chosen="$JOBS_CONFIG_ANSWER" ;;
                    *) return "$result" ;;
                esac
                [[ -n "$chosen" ]] || continue
                ;;
        esac
        if RESET_BACKUP_ROOT="$(jobsim_reset_backup_path "$chosen")"; then return 0; fi
        printf '%s\n' '请选择既有、可写且位于源码、实例和解密密钥之外的绝对目录。'
    done
}
# 分段着色只作用于终端，日志保留同一行纯文本。
jobsim_reset_print_confirmation() {
    local warning_icon='⚠️  ' pointer_icon='  👉  '
    local warning='高危操作' instruction='输入大写' confirmation='进行二次确认。← 回到上一页配置。'
    local message="${warning_icon}${warning}${pointer_icon}${instruction}YES${confirmation}"
    if jobsim_display_color; then
        if [[ -n "${LOG_FILE:-}" && "$LOG_FILE" != /dev/null ]]; then printf '%s\n' "$message" >> "$LOG_FILE"; fi
        printf '%s\033[33m%s\033[0m%s\033[37m%s\033[31mYES\033[37m%s\033[0m\n' \
            "$warning_icon" "$warning" "$pointer_icon" "$instruction" "$confirmation"
    else
        jobsim_reset_notice '0' "$message"
    fi
}

jobsim_reset_validate_instance() {
    assert_owner || return $?
    if [[ "${RELOCATE_OWNER:-0}" == 1 ]]; then
        printf '%s\n' '工作树已移动，请先保留数据完成部署，再按新调试收据归零。' >&2
        return 2
    fi
    [[ -f "$STATE/owner" && ! -L "$STATE/owner" && -O "$STATE/owner" &&
       -d "$STATE/Application" && ! -L "$STATE/Application" &&
       -f "$STATE/Application/instance.json" && ! -L "$STATE/Application/instance.json" &&
       ! -e "$STATE/.Deployment/undeploy" && ! -L "$STATE/.Deployment/undeploy" &&
       ! -e "$STATE/Application/restore.pending" && ! -L "$STATE/Application/restore.pending" ]] ||
        { printf '%s\n' '没有可归零的完整受管调试实例，或原实例正在恢复／反部署。' >&2; return 2; }
    jobsim_reset_read_identity || return $?
    local role receipt
    for role in Main Journal; do
        receipt="$STATE/Processes/$role.cluster"
        [[ -f "$receipt" && ! -L "$receipt" && -O "$receipt" ]] || return 2
        check_cluster "$role" "$STATE/${role}Database" || return $?
    done
    [[ -s "$STATE/Secrets/operator.password" && ! -L "$STATE/Secrets/operator.password" && -O "$STATE/Secrets/operator.password" ]]
}

jobsim_reset_execute_sql() {
    local role="$1" apply="$2"
    PGCONNECT_TIMEOUT=5 pg_operator "$MAIN_PORT" "jobsim_$role" --quiet --no-password \
        --set="reset_role=$role" --set="reset_deployment=$RESET_DEPLOYMENT" \
        --set="reset_data_dir=$STATE/MainDatabase" --set=reset_windows=0 \
        --set="reset_apply=$apply" --file="$JOBSIM_ASSETS/数据库数据归零/reset.sql"
}

jobsim_reset_retire_broker() {
    local stored="$STATE/Application/JetStream" retired first_entry
    if [[ -e "$stored" || -L "$stored" ]]; then
        [[ -d "$stored" && ! -L "$stored" && -O "$stored" ]] || return 2
        first_entry="$(find "$stored" -mindepth 1 -maxdepth 1 -print -quit)" || return $?
        if [[ -n "$first_entry" ]]; then
            retired="$(mktemp -d "$STATE/Application/RetiredJetStream-XXXXXX")" || return $?
            mv -- "$stored" "$retired/JetStream" || return $?
            printf '旧 JetStream 已隔离保留：%s\n' "$retired"
        fi
    fi
    if [[ -f "$NATS_CONFIG" ]]; then
        mkdir -m 700 -p -- "$stored" || return $?
    fi
}

jobsim_reset_step() {
    local label="$1" started="$SECONDS" result=0
    shift
    jobsim_reset_notice '1;31' "数据库归零｜${label}｜开始"
    "$@" || result=$?
    if (( result == 0 )); then
        jobsim_reset_notice '1;32' "数据库归零｜${label}｜完成，用时 $((SECONDS - started)) 秒"
    else
        jobsim_reset_notice '1;31' "数据库归零｜${label}｜失败，退出码 ${result}，用时 $((SECONDS - started)) 秒"
    fi
    return "$result"
}

jobsim_reset_sql_step() {
    local label="$1" role="$2" apply="$3"
    if command -v run_deploy_stage >/dev/null 2>&1; then
        run_deploy_stage "数据库归零 · $label" "$STATE" jobsim_reset_execute_sql "$role" "$apply"
    else
        jobsim_reset_step "$label" jobsim_reset_execute_sql "$role" "$apply"
    fi
}

# 归零早于部署工具准备阶段，只使用本机已有的编译器和模块缓存。
jobsim_reset_cli() {
    local phase="$1" config cache candidate version minimum
    local -a go_candidates
    case "$(uname -s)" in
        Darwin) config="$HOME/Library/Application Support" ;;
        Linux) config="${XDG_CONFIG_HOME:-$HOME/.config}" ;;
        *) return 2 ;;
    esac
    [[ "$config" == /* && ! -L "$config/JobsIM" && ! -L "$config/JobsIM/CLI" ]] ||
        { printf '%s\n' 'CLI 数据目录路径异常，已停止归零。' >&2; return 2; }
    if [[ ! -e "$config/JobsIM/CLI" ]]; then
        printf '%s\n' '本机未创建 CLI 默认数据目录，无需清理。'
        return 0
    fi
    [[ -d "$config/JobsIM/CLI" && -O "$config/JobsIM/CLI" ]] || return 2
    if [[ -z "${reset_cli_go:-}" ]]; then
        if [[ -n "${JOBS_IM_GO:-}" ]]; then
            reset_cli_go="$JOBS_IM_GO"
            [[ "$reset_cli_go" == /* ]] || reset_cli_go="$REPO/$reset_cli_go"
        else
            if command -v read_go_candidates >/dev/null 2>&1; then
                read_go_candidates || return $?
            else
                cache="${JOBS_IM_TOOLS_ROOT:-${XDG_DATA_HOME:-$HOME/.local/share}/JobsTools/JobsIM}"
                go_candidates=("$(command -v go || true)" "$cache"/go/*/Content/go/bin/go)
            fi
            minimum="$(awk -F '[ .]' '$1 == "go" {print $3; exit}' "$REPO/项目代码/大前端代码/CLI端代码/go.mod")" || return 2
            [[ "$minimum" =~ ^[0-9]+$ ]] || return 2
            for candidate in "${go_candidates[@]}"; do
                [[ -x "$candidate" && -f "$candidate" ]] || continue
                version="$(GOROOT= GOTOOLCHAIN=local "$candidate" env GOVERSION 2>/dev/null)" || continue
                version="${version#go1.}"
                version="${version%%.*}"
                if [[ "$version" =~ ^[0-9]+$ ]] && (( version >= minimum )); then
                    reset_cli_go="$candidate"
                    break
                fi
            done
        fi
    fi
    [[ -x "${reset_cli_go:-}" ]] ||
        { printf '%s\n' '核对本机 CLI 需要已有的 Go 工具，可用 JOBS_IM_GO 指定。' >&2; return 2; }
    (
        cd "$REPO/项目代码/大前端代码/CLI端代码" || exit 2
        GOROOT= GOOS= GOARCH= GOWORK=off GOFLAGS= GOTOOLCHAIN=local GOPROXY=off GONOPROXY=none \
            "$reset_cli_go" run -buildvcs=false -mod=readonly ./cmd/jobsim-reset \
                --phase "$phase" --state "$STATE" --deployment "$RESET_DEPLOYMENT"
    )
}

jobsim_reset_apply() {
    local pending="$STATE/Application/database-reset.pending" role index=0 total="${#ROLES[@]}"
    local reset_cli_go=''
    if [[ -e "$pending" || -L "$pending" ]]; then
        [[ -f "$pending" && ! -L "$pending" && -O "$pending" && "$(cat -- "$pending")" == "$RESET_DEPLOYMENT" ]] ||
            { printf '%s\n' '归零断点归属不明，请核对原实例。' >&2; return 2; }
        printf '%s\n' '继续上次尚未全部完成的数据库归零。'
    fi
    for role in "${ROLES[@]}"; do
        index=$((index + 1))
        if ! jobsim_reset_sql_step "预检 $index/$total · $role" "$role" 0; then
            printf '域 %s 未通过归零前检查，本轮未执行清空。\n' "$role" >&2
            return 2
        fi
    done
    jobsim_reset_step '预检本机 CLI SQLite' jobsim_reset_cli check ||
        { printf '%s\n' '本机 CLI 未通过预检，本轮未清空数据。请退出 CLI 并检查本机 Go 工具及离线缓存。' >&2; return 2; }
    if [[ -n "$RESET_BACKUP_ROOT" ]]; then
        BACKUPS="$(mktemp -d "$RESET_BACKUP_ROOT/JobsIM-数据库归零-XXXXXX")" || return $?
        jobsim_reset_step '备份并验证业务库' backup_instance ||
            { printf '%s\n' '备份失败，本轮未执行归零。' >&2; return 2; }
    fi
    if [[ ! -e "$pending" ]]; then
        # Noclobber avoids replacing an existing marker and persists before any database commits.
        (set -C; printf '%s\n' "$RESET_DEPLOYMENT" > "$pending") || return $?
    fi
    index=0
    for role in "${ROLES[@]}"; do
        index=$((index + 1))
        if ! jobsim_reset_sql_step "清理 $index/$total · $role" "$role" 1; then
            printf '域 %s 归零未完成。此前成功的域已提交，正常启动已暂停；可重新运行本入口。\n' "$role" >&2
            return 2
        fi
    done
    if ! jobsim_reset_step '隔离旧 JetStream' jobsim_reset_retire_broker; then
        printf '%s\n' '业务域已清理，但旧 JetStream 未隔离。正常启动已暂停，可重新运行本入口。' >&2
        return 2
    fi
    jobsim_reset_step '停止归零用数据库' stop_clusters || return $?
    jobsim_reset_step '清理本机 CLI SQLite' jobsim_reset_cli apply ||
        { printf '%s\n' '业务库已清理，本机 CLI 归零未完成。已保留断点，请退出 CLI 后重新执行归零。' >&2; return 2; }
    rm -- "$pending" || return $?
    RUN_ACTIVE=0
    if [[ "${RESET_KEEP_LOCK:-0}" == 1 ]]; then
        printf '%s\n' '业务数据库归零完成，继续当前流程。'
    else
        printf '%s\n' '业务数据库归零完成。重新使用本机部署入口启动调试服务。'
    fi
}

jobsim_reset_stop_services() {
    stop_backend || return $?
    stop_tunnel || return $?
    stop_nats
}

# 配套入口与主流程共用归零、锁和备份事务。
jobsim_reset_main() {
    if [[ "$YES" == 1 || "$NO_BACKUP" == 1 ]]; then
        printf '%s\n' '归零请在操作菜单内确认，不能使用 --yes 或 --no-backup。' >&2
        return 2
    fi
    jobsim_reset_validate_instance || return $?
    local reviewed_deployment="$RESET_DEPLOYMENT"
    RESET_BACKUP_ROOT=''
    local reply_status
    if jobsim_reset_prompt "${1:-0}"; then
        :
    else
        reply_status=$?
        if [[ "$reply_status" == 1 || ( "$reply_status" == 130 && "${RESET_KEEP_LOCK:-0}" != 1 ) ]]; then
            printf '%s\n' '已取消，未执行归零。'
            return 0
        fi
        return "$reply_status"
    fi
    acquire_lock || return $?
    jobsim_reset_validate_instance || return $?
    [[ "$RESET_DEPLOYMENT" == "$reviewed_deployment" ]] || return 2
    jobsim_reset_step '停止调试服务、穿透及消息代理' jobsim_reset_stop_services || return $?
    jobsim_reset_step '准备归零用数据库' prepare_clusters || return $?
    jobsim_reset_apply || return $?
    if [[ "${RESET_KEEP_LOCK:-0}" != 1 ]]; then release_lock || return $?; fi
    RESET_COMPLETED=1
}
# 保留独立入口与非交互调用的原生整行输入。
jobsim_reset_read() {
    if [[ "$2" == 1 ]] && command -v jobs_config_read >/dev/null 2>&1; then
        jobs_config_read "$1" "${3:-1}"
    else
        jobs_prompt_print "$1"
        IFS= read -r JOBS_CONFIG_ANSWER || return 130
    fi
}
jobsim_reset_notice() {
    if command -v log_message >/dev/null 2>&1; then
        log_message "$1" "$2"
    elif command -v deploy_notice >/dev/null 2>&1; then
        deploy_notice "$1" "$2"
    else
        printf '%s\n' "$2"
    fi
}
# 按部署方向解释完整输入行；脚本化调用跳过可选归零。
jobsim_reset_maybe() {
    local flow="$1" can_go_back="${2:-0}" prompt answer mode result action skipped_input
    local BACKUPS="$BACKUPS"
    RESET_COMPLETED=0
    [[ "${YES:-0}" != 1 && -t 0 && -f "$STATE/Application/instance.json" ]] || return 0
    if [[ "${DEPLOY_MODE:-local}" == server ]]; then return 0; fi
    if [[ "$(uname -s)" == Darwin ]]; then
        mode="$(/usr/bin/plutil -extract mode raw -expect string -o - "$STATE/frontend-build.json" 2>/dev/null || true)"
        [[ "$mode" != online ]] || return 0
    elif grep -Fxq 'mode=server' "$STATE/receipt.txt" 2>/dev/null; then
        return 0
    fi
    case "$flow" in
        deploy)
            action='部署'
            prompt='是否保留PostgreSQL里的生产数据？（回车 = 保留；任意字符 + 回车 = 归零）'
            skipped_input='空行'
            ;;
        undeploy)
            action='反部署'
            prompt='是否保留PostgreSQL里的生产数据？（回车 = 进入归零菜单；任意字符 + 回车 = 保留）'
            skipped_input='非空输入'
            ;;
        *) return 2 ;;
    esac
    while true; do
        # 完成退页后的每次选择都读取一条新输入。
        if [[ "$can_go_back" == 1 ]] && command -v jobs_config_drain_input >/dev/null 2>&1; then
            jobs_config_drain_input || return $?
        fi
        jobsim_reset_read "$prompt " "$can_go_back" 0 || return $?
        answer="$JOBS_CONFIG_ANSWER"
        if [[ ( "$flow" == deploy && -z "$answer" ) || ( "$flow" == undeploy && -n "$answer" ) ]]; then
            jobsim_reset_notice '0' "数据库归零选择：收到${skipped_input}，保留现有数据，继续${action}。"
            return 0
        fi
        jobsim_reset_notice '0' '数据库归零选择：进入归零菜单，等待确认归零方式。'
        find_database_reset_tools || return $?
        result=0
        jobsim_reset_main "$can_go_back" || result=$?
        [[ "$result" == 10 ]] || return "$result"
    done
}

# --- 数据库数据归零/macos.sh ---
# macOS 部署与反部署共用的归零实例和原生依赖校验。

# 校验调试收据、实例标识和当前使用的端口。
jobsim_reset_read_identity() {
    local receipt="$STATE/frontend-build.json" ports="$STATE/receipt.txt"
    [[ -f "$receipt" && ! -L "$receipt" && -O "$receipt" && -f "$ports" && ! -L "$ports" && -O "$ports" ]] || return 2
    RESET_DEPLOYMENT="$(/usr/bin/plutil -extract deploymentId raw -expect string -o - "$STATE/Application/instance.json")" || return $?
    if [[ "$(/usr/bin/plutil -extract mode raw -expect string -o - "$receipt")" != debug ||
          "$(/usr/bin/plutil -extract deploymentId raw -expect string -o - "$receipt")" != "$RESET_DEPLOYMENT" ||
          ! "$RESET_DEPLOYMENT" =~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' ]] ||
        ! grep -Fxq "project=$REPO" "$ports" || ! grep -Fxq "uid=$(id -u)" "$ports" ||
        ! grep -Fxq "pg_main=$MAIN_PORT" "$ports" || ! grep -Fxq "pg_journal=$JOURNAL_PORT" "$ports" ||
        ! grep -Fxq "https=$HTTPS_PORT" "$ports" || ! grep -Fxq "role_base=$ROLE_PORT" "$ports"; then
        print -u2 '部署模式、实例标识或端口与本地调试收据不符，未归零。'
        return 2
    fi
}
# 使用系统实际桌面目录。
jobsim_reset_desktop() {
    /usr/bin/osascript -e 'POSIX path of (path to desktop folder from user domain)' 2>/dev/null || printf '%s\n' "$HOME/Desktop"
}
# 只定位归零所需的已安装工具。
find_database_reset_tools() {
    [[ "$(uname -s)" == Darwin ]] || return 2
    jobsim_find_pg_tools pg_ctl pg_controldata psql pg_dump pg_restore || return $?
    OPENSSL="${JOBS_IM_OPENSSL:-$(command -v openssl || true)}"
    [[ -x "$OPENSSL" ]] && command -v lsof >/dev/null
}

# --- 依赖版本/go-cache-macos.sh ---
# MacOS 成对入口共用：只发布已验真的当前架构 Go 工具链。

jobsim_go_cache_receipt() {
    local candidate="$1" expected="${2:-}" cache="${1%/go/bin/go}" file artifact executable
    [[ "$candidate" == "$cache/go/bin/go" && "${candidate:A}" == "$candidate" && -f "$candidate" && -O "$candidate" && ! -L "$candidate" ]] || return 1
    for file in "$cache/artifact.sha256" "$cache/executable.sha256"; do
        [[ -f "$file" && ! -L "$file" && -O "$file" && "$(/usr/bin/stat -f '%l:%z' "$file")" == 1:65 ]] || return 1
    done
    artifact="$(cat "$cache/artifact.sha256")" && executable="$(cat "$cache/executable.sha256")" || return 1
    [[ "$artifact" =~ '^[a-f0-9]{64}$' && "$executable" =~ '^[a-f0-9]{64}$' &&
       ( -z "$expected" || "$artifact" == "${(L)expected}" ) && "$(hash_file "$candidate")" == "$executable" ]]
}

jobsim_private_go_cache_dir() {
    local directory="$1" permissions
    [[ -d "$directory" && ! -L "$directory" && -O "$directory" && "${directory:A}" == "$directory" ]] || return 1
    permissions="$(/usr/bin/stat -f %Lp "$directory")" || return $?
    [[ "$permissions" =~ '^[0-7]+$' ]] && (( (8#$permissions & 8#77) == 0 ))
}

# 同版本和架构只由一个入口安装。已有校验异常的对象保留在原处。
jobsim_install_go_cache() {
    local version="$1" filename="$2" expected="${(L)3}" source_url="$4" single_attempt="$5"
    local root="$ENV_ROOT/Go/go$version" platform="$PLATFORM_LABEL-$PLATFORM_ARCH" directory lock lock_fd result=0
    [[ "$version" =~ '^[0-9]+\.[0-9]+(\.[0-9]+)?$' && "$expected" =~ '^[a-f0-9]{64}$' &&
       "$filename" == "go$version.darwin-$PLATFORM_ARCH.tar.gz" && "$source_url" == "https://go.dev/dl/$filename" ]] || return 2
    for directory in "${ENV_ROOT:h}" "$ENV_ROOT" "$ENV_ROOT/Go" "$root"; do
        if [[ ! -e "$directory" && ! -L "$directory" ]]; then
            mkdir -m 700 -- "$directory" 2>/dev/null || [[ -d "$directory" ]] || return 2
        fi
        jobsim_private_go_cache_dir "$directory" || fail "Go 工具缓存目录归属或权限不符，保留：$directory"
    done
    lock="$root/.$platform.lock"
    if [[ ! -e "$lock" && ! -L "$lock" ]]; then
        (setopt NO_CLOBBER; umask 077; : > "$lock") 2>/dev/null || [[ -f "$lock" ]] || return 2
    fi
    [[ -f "$lock" && ! -L "$lock" && -O "$lock" && "$(/usr/bin/stat -f '%l:%Lp' "$lock")" == 1:600 ]] || return 2
    zmodload zsh/system && zsystem flock -t 120 -f lock_fd "$lock" || fail '同版本 Go 工具仍在由另一部署会话准备。'
    jobsim_publish_go_cache "$root" "$platform" "$version" "$filename" "$expected" "$source_url" "$single_attempt" || result=$?
    zsystem flock -u "$lock_fd" || return $?
    return "$result"
}

jobsim_publish_go_cache() {
    local root="$1" platform="$2" version="$3" filename="$4" expected="$5" source_url="$6" single_attempt="$7"
    local cache candidate downloads archive pending staging expanded_bytes version_info
    for cache in "$root/$platform" "$root/$platform".*(N); do
        candidate="$cache/go/bin/go"
        if jobsim_go_cache_receipt "$candidate" "$expected" && tool_healthy go "$candidate"; then
            TOOL_RESULT="$candidate"
            return 0
        fi
    done
    [[ ! -L "$PROJECT_ENV_DIR/Downloads" ]] || return 2
    mkdir -p -- "$PROJECT_ENV_DIR/Downloads" || return $?
    downloads="$(mktemp -d "$PROJECT_ENV_DIR/Downloads/go-$version-$platform.XXXXXXXX")" || return $?
    archive="$downloads/$filename"
    download_verified "$source_url" "$archive" "$expected" "$single_attempt" || return $?
    [[ -f "$archive" && ! -L "$archive" && "$(hash_file "$archive")" == "$expected" ]] || return 2
    expanded_bytes="$(/usr/bin/gzip -dc "$archive" | wc -c | tr -d ' ')" || return $?
    require_host_space "$expanded_bytes" "$root" || return $?
    pending="$(mktemp -d "$root/.install-$platform.XXXXXXXX")" || return $?
    staging="$pending/toolchain"
    mkdir -m 700 -- "$staging" && /usr/bin/tar -xzf "$archive" -C "$staging" >> "$LOG_FILE" 2>&1 || return $?
    candidate="$staging/go/bin/go"
    [[ -f "$candidate" && ! -L "$candidate" && -O "$candidate" && "${candidate:A}" == "$candidate" ]] || return 2
    version_info="$(GOROOT= GOTOOLCHAIN=local GOTELEMETRY=off "$candidate" version)" || return $?
    [[ "$version_info" == "go version go$version darwin/$PLATFORM_ARCH" ]] || return 2
    [[ "$(GOROOT= GOTOOLCHAIN=local GOTELEMETRY=off "$candidate" tool compile -V)" == "compile version go$version" ]] || return 2
    printf '%s\n' "$expected" > "$staging/artifact.sha256" && hash_file "$candidate" > "$staging/executable.sha256" || return $?
    cache="$root/$platform"
    if [[ -e "$cache" || -L "$cache" ]]; then cache="$root/$platform.${pending:t:e}"; fi
    [[ ! -e "$cache" && ! -L "$cache" ]] || return 2
    /bin/mv -n -- "$staging" "$cache" && [[ ! -e "$staging" ]] || return 2
    /bin/rmdir -- "$pending" || return $?
    TOOL_RESULT="$cache/go/bin/go"
    log_message '0;34' "已准备｜go $version｜来源 $source_url"
}

# --- 依赖版本/tool-cache-macos.sh ---
# MacOS 部署与反部署共用。工具按用户、版本和架构保存，运行参数仍只属于本轮会话。

# 只接受当前架构的原生程序，不能用转译后可执行代替架构匹配。
jobsim_native_arch_ok() {
    local info
    info="$(/usr/bin/file -bL -- "$1")" || return 1
    case "$PLATFORM_ARCH:$info" in
        arm64:*Mach-O*arm64*|amd64:*Mach-O*x86_64*) return 0 ;;
        *) return 1 ;;
    esac
}

# 保留各工具发行包的目录关系，尤其是 npm 与 node 的相对位置。
jobsim_payload_executable() {
    case "$1" in
        node) print -r -- "$2/payload/bin/node" ;;
        nats-server|fzf|cloudflared) print -r -- "$2/payload/$1" ;;
        *) return 1 ;;
    esac
}

# npm 通常是包内相对链接，校验它的实际入口和 node 本身。
jobsim_native_signature() {
    local tool="$1" cache="$2" candidate npm
    candidate="$(jobsim_payload_executable "$tool" "$cache")" || return 1
    [[ -f "$candidate" && -x "$candidate" && -O "$candidate" && "${candidate:A}" == "$candidate" ]] || return 1
    hash_file "$candidate" || return 1
    if [[ "$tool" == node ]]; then
        npm="$cache/payload/bin/npm"
        [[ -f "$npm" && -x "$npm" && -O "$npm" && "${npm:A}" == "$cache/payload/"* ]] || return 1
        hash_file "$npm" || return 1
    fi
}

# 执行缓存中的任何程序前，先核对安装收据和文件摘要。
jobsim_native_receipt() {
    local tool="$1" cache="$2" expected="$3" file artifact signature
    jobsim_private_go_cache_dir "$cache" || return 1
    for file in "$cache/artifact.sha256" "$cache/executable.sha256"; do
        [[ -f "$file" && ! -L "$file" && -O "$file" && "$(/usr/bin/stat -f %z "$file")" -le 130 ]] || return 1
    done
    artifact="$(<"$cache/artifact.sha256")"
    [[ "$artifact" =~ '^[a-f0-9]{64}$' && ( -z "$expected" || "$artifact" == "$expected" ) ]] || return 1
    signature="$(jobsim_native_signature "$tool" "$cache")" || return 1
    [[ -n "$signature" && "$signature" == "$(<"$cache/executable.sha256")" ]]
}

# 目录名不作为版本凭据，复核程序报告的实际版本与配套工具能力。
jobsim_native_probe() {
    local tool="$1" candidate="$2" version="$3" actual
    jobsim_native_arch_ok "$candidate" || return 1
    case "$tool" in
        node) actual="$(native_node_version "$candidate")" || return 1 ;;
        nats-server) actual="$(tool_version "$tool" "$candidate")" || return 1 ;;
        fzf|cloudflared)
            tool_healthy "$tool" "$candidate" || return 1
            actual="$(tool_version "$tool" "$candidate")" || return 1 ;;
        *) return 1 ;;
    esac
    [[ "$actual" == "$version" ]]
}

# 只读入口也可使用，不要求网络、当前会话目录或 Go 版本解析器。
jobsim_cached_native_tool() {
    local best="" tool="$1" target="${2:-0.0.0}" expected="${3:-}" root platform cache version digest candidate
    local PLATFORM_ARCH="${PLATFORM_ARCH:-$(uname -m)}"
    [[ "$PLATFORM_ARCH" != x86_64 ]] || PLATFORM_ARCH=amd64
    root="${ENV_ROOT:-$HOME/Library/Application Support/JobsIM/Toolchains}/Tools/$tool"
    platform="MacOS-$PLATFORM_ARCH"
    CACHED_TOOL=''
    for cache in "$root"/*/"$platform"(N/) "$root"/*/"$platform".*(N/); do
        version="${cache:h:t}"
        version_meets_numeric_floor "$version" "$target" || continue
        [[ -z "$best" ]] || version_meets_numeric_floor "$version" "$best" || continue
        digest=''
        if [[ "$version" == "$target" ]]; then digest="${(L)expected}"; fi
        jobsim_native_receipt "$tool" "$cache" "$digest" || continue
        candidate="$(jobsim_payload_executable "$tool" "$cache")" || continue
        jobsim_native_probe "$tool" "$candidate" "$version" || continue
        CACHED_TOOL="$candidate"
        best="$version"
    done
    [[ -n "$CACHED_TOOL" ]]
}

# 旧版只把校验过的包留在临时会话。只迁移本用户的归档，永不执行临时目录中的程序。
jobsim_native_archive() {
    local archives="$1" tool="$2" filename="$3" expected="$4" url="$5" single="$6"
    local candidate session downloads incoming selected=""
    local -a sources
    for candidate in "$archives/$expected" "$archives/$expected".*(N); do
        if [[ -f "$candidate" && -O "$candidate" && "${candidate:A}" == "$candidate" &&
              "$(hash_file "$candidate")" == "$expected" ]]; then
            NATIVE_ARCHIVE="$candidate"
            return 0
        fi
    done
    sources=("$ENV_ROOT/Downloads/$filename" "$ENV_ROOT"/NATS-v*/"$filename"(N))
    for session in "${RUN_DIR:h}"/JobsIM-deploy-session.*(N/om); do
        [[ -O "$session" && ! -L "$session" ]] || continue
        if [[ "$tool" == node || "$tool" == nats-server ]]; then
            [[ -f "$session/dependency-latest-$tool.tsv" && ! -L "$session/dependency-latest-$tool.tsv" ]] || continue
            grep -Fq -- "$expected" "$session/dependency-latest-$tool.tsv" || continue
            sources+=("$session"/native-tool.*/archive(N))
        else
            sources+=("$session/bootstrap-environment/Downloads"/"$tool"-*/"$filename"(N))
        fi
    done
    for candidate in "${sources[@]}"; do
        [[ -f "$candidate" && -O "$candidate" && "${candidate:A}" == "$candidate" ]] || continue
        if [[ "$(hash_file "$candidate")" == "$expected" ]]; then selected="$candidate"; break; fi
    done
    if [[ -z "$selected" ]]; then
        downloads="$(mktemp -d "$RUN_DIR/native-tool.XXXXXXXX")" || return $?
        candidate="$downloads/archive"
        download_verified "$url" "$candidate" "$expected" "$single" || return $?
    else
        candidate="$selected"
        log_message '0;32' "复用本机安装包｜$filename"
    fi
    [[ -f "$candidate" && ! -L "$candidate" ]] || return 2
    require_host_space "$(/usr/bin/stat -f %z "$candidate")" "$archives" || return $?
    incoming="$(mktemp "$archives/.incoming.XXXXXXXX")" || return $?
    /bin/cp -- "$candidate" "$incoming" && [[ "$(hash_file "$incoming")" == "$expected" ]] || {
        /bin/rm -f -- "$incoming"
        return 2
    }
    NATIVE_ARCHIVE="$archives/$expected"
    if [[ -e "$NATIVE_ARCHIVE" || -L "$NATIVE_ARCHIVE" ]]; then NATIVE_ARCHIVE+=".${incoming:t:e}"; fi
    /bin/mv -n -- "$incoming" "$NATIVE_ARCHIVE" && [[ ! -e "$incoming" ]]
}

# 在同一文件系统准备完整载荷与收据，最后一次改名发布，异常旧版本保留原位。
jobsim_publish_native_tool() {
    local root="$1" platform="$2" tool="$3" version="$4" filename="$5" expected="$6" url="$7" kind="$8" single="$9"
    local cache="$root/$platform" NATIVE_ARCHIVE expanded pending candidate
    if jobsim_cached_native_tool "$tool" "$version" "$expected"; then
        TOOL_RESULT="$CACHED_TOOL"
        return 0
    fi
    jobsim_native_archive "$root/Archives" "$tool" "$filename" "$expected" "$url" "$single" || return $?
    case "$kind" in
        tar.gz|tgz) expanded="$(/usr/bin/gzip -dc "$NATIVE_ARCHIVE" | wc -c | tr -d ' ')" || return $? ;;
        tar.xz) expanded="$(/usr/bin/tar -xOf "$NATIVE_ARCHIVE" | wc -c | tr -d ' ')" || return $? ;;
        binary) expanded="$(/usr/bin/stat -f %z "$NATIVE_ARCHIVE")" || return $? ;;
        *) return 2 ;;
    esac
    require_host_space "$expanded" "$root" || return $?
    pending="$(mktemp -d "$root/.install-$platform.XXXXXXXX")" || return $?
    mkdir -m 700 -- "$pending/payload" || return $?
    if [[ "$kind" == binary ]]; then
        /bin/cp -- "$NATIVE_ARCHIVE" "$pending/payload/$tool" || return $?
    elif [[ "$tool" == node || "$tool" == nats-server ]]; then
        /usr/bin/tar -xf "$NATIVE_ARCHIVE" --strip-components 1 -C "$pending/payload" || return $?
    else
        /usr/bin/tar -xf "$NATIVE_ARCHIVE" -C "$pending/payload" || return $?
    fi
    candidate="$(jobsim_payload_executable "$tool" "$pending")" || return $?
    [[ -f "$candidate" && -O "$candidate" && "${candidate:A}" == "$candidate" ]] || return 2
    chmod u+x "$candidate" || return $?
    printf '%s\n' "$expected" > "$pending/artifact.sha256" || return $?
    jobsim_native_signature "$tool" "$pending" > "$pending/executable.sha256" || return $?
    jobsim_native_probe "$tool" "$candidate" "$version" || return 2
    if [[ -e "$cache" || -L "$cache" ]]; then cache+=".${pending:t:e}"; fi
    /bin/mv -n -- "$pending" "$cache" && [[ ! -e "$pending" ]] || return 2
    TOOL_RESULT="$(jobsim_payload_executable "$tool" "$cache")" || return $?
    log_message '0;34' "已准备｜$tool $version｜$TOOL_RESULT"
}

# 同版本并发时只允许一个发布者。拿到锁后再查一次，避免等待者重复下载。
jobsim_install_native_tool() {
    local tool="$1" version="$2" filename="$3" expected="${(L)4}" url="$5" kind="$6" single="$7"
    local root="$ENV_ROOT/Tools/$tool/$version" platform="MacOS-$PLATFORM_ARCH" directory lock lock_fd result=0
    [[ "$tool" == (node|nats-server|fzf|cloudflared) && "$version" =~ '^[0-9]+\.[0-9]+\.[0-9]+$' &&
       "$expected" =~ '^[a-f0-9]{64}$' && "$filename" != */* && "$filename" != (.|..) &&
       "$url" == https://*/"$filename" && "$PLATFORM_ARCH" == (arm64|amd64) ]] || return 2
    for directory in "${ENV_ROOT:h}" "$ENV_ROOT" "$ENV_ROOT/Tools" "$ENV_ROOT/Tools/$tool" "$root" "$root/Archives"; do
        if [[ ! -e "$directory" && ! -L "$directory" ]]; then
            mkdir -m 700 -- "$directory" 2>/dev/null || [[ -d "$directory" ]] || return 2
        fi
        jobsim_private_go_cache_dir "$directory" || fail "工具缓存目录归属或权限不符，保留：$directory"
    done
    lock="$root/.$platform.lock"
    if [[ ! -e "$lock" && ! -L "$lock" ]]; then
        (setopt NO_CLOBBER; umask 077; : > "$lock") 2>/dev/null || [[ -f "$lock" ]] || return 2
    fi
    [[ -f "$lock" && ! -L "$lock" && -O "$lock" && "$(/usr/bin/stat -f '%l:%Lp' "$lock")" == 1:600 ]] || return 2
    zmodload zsh/system && zsystem flock -t 120 -f lock_fd "$lock" || fail "另一部署会话正在准备 $tool $version。"
    jobsim_publish_native_tool "$root" "$platform" "$tool" "$version" "$filename" "$expected" "$url" "$kind" "$single" || result=$?
    zsystem flock -u "$lock_fd" || return $?
    return "$result"
}

# --- 依赖版本/postgres-upgrade-macos.sh ---
# 为已停的 MacOS 实例编排 PostgreSQL 18 → 19 双库迁移。

# 组合卷内目录身份与物理集群身份，允许续接已经完成的单个移动。
jobsim_upgrade_cluster_receipt() {
    local data="$1" major="$2" tools="$3" control identity system
    [[ -d "$data" && ! -L "$data" && -O "$data" && -f "$data/PG_VERSION" && ! -L "$data/PG_VERSION" &&
       "$(cat "$data/PG_VERSION")" == "$major" && ! -e "$data/postmaster.pid" && ! -L "$data/postmaster.pid" ]] || return 2
    control="$(LC_ALL=C "$tools/pg_controldata" "$data")" || return $?
    grep -Eq '^Database cluster state:[[:space:]]+shut down$' <<< "$control" || return 2
    system="$(awk '/^Database system identifier:/ {print $NF}' <<< "$control")" || return $?
    [[ "$system" == <-> ]] || return 2
    identity="$(resource_identity "$data")" || return $?
    printf '%s %s\n' "${identity#*:}" "$system"
}

# 校验新集群的实际数据库和配置，仍在私有 socket 上且没有业务进程。
jobsim_upgrade_check_database() {
    local tools="$1" name="$2" socket="$3" role result handoff
    local -x PGCONNECT_TIMEOUT=4 PGOPTIONS='-c default_transaction_read_only=on -c statement_timeout=10000'
    local -a check_sql=("$tools/psql" -w -X -v ON_ERROR_STOP=1 -h "$socket" -p 6543 -U jobsim_operator -At)
    [[ "$("${check_sql[@]}" -d postgres -c 'SHOW server_version_num')" == 19[0-9][0-9][0-9][0-9] ]] || return 2
    local -a domains=("${ROLES[@]}")
    [[ "$name" == Main ]] || domains=(journal)
    for role in "${domains[@]}"; do
        result="$("${check_sql[@]}" -d "jobsim_$role" -c "SELECT pg_get_userbyid(datdba) FROM pg_database WHERE datname=current_database()")" || return $?
        [[ "$result" == "jobsim_$role" ]] || return 2
    done
    if [[ "$name" == Journal ]]; then
        handoff="$("${check_sql[@]}" -d jobsim_journal -c "SELECT coalesce(to_regclass('journal.deployment_handoff')::text,'')")" || return $?
        if [[ -n "$handoff" ]]; then
            result="$("${check_sql[@]}" -d jobsim_journal -c 'SELECT count(*) FROM journal.deployment_handoff')" || return $?
            [[ "$result" == 0 ]] || { print -u2 '独立日志已有恢复交接封印，物理标识参与授权。原双库已保留，请使用对应的恢复交接流程。'; return 2; }
        fi
    fi
}

# 先验证原库和新库兼容性，再复制，原库文件保持可独立重启。
jobsim_upgrade_prepare_cluster() (
    TRAPEXIT() { return 0; }
    TRAPZERR() { return 0; }
    local name="$1" work="$2" old_tools="$3" new_tools="$4" socket="$5"
    local original="$STATE/${name}Database" stage="$work/$name" upgraded="$work/$name/new"
    local log="$work/$name/migration.log" checksums setting config validation=0
    local -a checksum_option=() arguments
    mkdir -- "$stage" || return $?
    unset PGHOST PGHOSTADDR PGPORT PGDATABASE PGUSER PGSERVICE PGSERVICEFILE PGOPTIONS
    export LC_ALL=C
    cd -- "$stage" || return $?
    checksums="$("$old_tools/pg_controldata" "$original" | awk '/^Data page checksum version:/ {print $NF}')" || return $?
    case "$checksums" in 0) checksum_option=(--no-data-checksums) ;; 1) checksum_option=(--data-checksums) ;; *) return 2 ;; esac
    "$new_tools/initdb" -D "$upgraded" -U jobsim_operator --auth-local=trust --auth-host=scram-sha-256 --encoding=UTF8 --locale=C --pwfile="$STATE/Secrets/operator.password" "${checksum_option[@]}" > "$log" 2>&1 || return $?
    arguments=(--copy --old-bindir="$old_tools" --new-bindir="$new_tools" --old-datadir="$original" --new-datadir="$upgraded" --socketdir="$socket" --username=jobsim_operator)
    "$new_tools/pg_upgrade" "${arguments[@]}" --check >> "$log" 2>&1 || return $?
    "$new_tools/pg_upgrade" "${arguments[@]}" >> "$log" 2>&1 || return $?
    for config in postgresql.conf postgresql.auto.conf pg_hba.conf pg_ident.conf; do
        /bin/cp -p -- "$original/$config" "$upgraded/$config" || return $?
    done
    for setting in data_directory config_file hba_file ident_file; do
        case "$setting" in
            data_directory) config="$upgraded" ;;
            config_file) config="$upgraded/postgresql.conf" ;;
            hba_file) config="$upgraded/pg_hba.conf" ;;
            ident_file) config="$upgraded/pg_ident.conf" ;;
        esac
        [[ "$("$new_tools/postgres" -D "$upgraded" -C "$setting" 2>> "$log")" == "$config" ]] || return 2
    done
    "$new_tools/pg_ctl" -D "$upgraded" -l "$log" -w -t 30 -o "-h '' -k '$socket' -p 6543 -c unix_socket_permissions=0700" start >> "$log" 2>&1 || return $?
    jobsim_upgrade_check_database "$new_tools" "$name" "$socket" >> "$log" 2>&1 || validation=$?
    "$new_tools/pg_ctl" -D "$upgraded" -m fast -w -t 30 stop >> "$log" 2>&1 || return $?
    return "$validation"
)

# 衔接双库目录和实例收据，任何中断保留断点与完整 PostgreSQL 18 目录。
jobsim_upgrade_publish() {
    local work="$1" old_tools="$2" new_tools="$3" name active earlier staged old_inode old_system new_inode new_system extra recorded actual next
    local resources="$STATE/.Deployment/resources.tsv" pending="$STATE/.Deployment/postgresql-19.pending"
    for name in Main Journal; do
        active="$STATE/${name}Database"; earlier="$work/$name/old"; staged="$work/$name/new"
        IFS=' ' read -r old_inode old_system new_inode new_system extra < "$work/$name/receipt" || return $?
        [[ "$old_inode" == <-> && "$old_system" == <-> && "$new_inode" == <-> && "$new_system" == <-> &&
           "$old_inode" != "$new_inode" && "$old_system" != "$new_system" && -z "$extra" ]] || return 2
        local receipt="$STATE/Processes/$name.cluster"
        [[ -f "$receipt" && ! -L "$receipt" && -O "$receipt" ]] || return 2
        recorded="$(cat "$receipt")" || return $?
        [[ "$recorded" == "$old_system" || "$recorded" == "$new_system" ]] || return 2
        if [[ ! -e "$earlier" && ! -L "$earlier" ]]; then
            [[ "$(jobsim_upgrade_cluster_receipt "$active" 18 "$old_tools")" == "$old_inode $old_system" &&
               "$(jobsim_upgrade_cluster_receipt "$staged" 19 "$new_tools")" == "$new_inode $new_system" ]] || return 2
            /bin/mv -- "$active" "$earlier" || return $?
        fi
        [[ "$(jobsim_upgrade_cluster_receipt "$earlier" 18 "$old_tools")" == "$old_inode $old_system" ]] || return 2
        if [[ ! -e "$active" && ! -L "$active" ]]; then
            [[ "$(jobsim_upgrade_cluster_receipt "$staged" 19 "$new_tools")" == "$new_inode $new_system" ]] || return 2
            /bin/mv -- "$staged" "$active" || return $?
        fi
        [[ ! -e "$staged" && ! -L "$staged" && "$(jobsim_upgrade_cluster_receipt "$active" 19 "$new_tools")" == "$new_inode $new_system" ]] || return 2
        next="$(mktemp "$STATE/Processes/.$name.cluster.XXXXXX")" || return $?
        printf '%s\n' "$new_system" > "$next" && /bin/mv -- "$next" "$receipt" || return $?
    done
    local main_identity journal_identity
    main_identity="$(resource_identity "$STATE/MainDatabase")" || return $?
    journal_identity="$(resource_identity "$STATE/JournalDatabase")" || return $?
    next="$(mktemp "$STATE/.Deployment/.resources.XXXXXX")" || return $?
    awk -F '\t' -v main="$main_identity" -v journal="$journal_identity" 'BEGIN {OFS="\t"}
        $2=="MainDatabase" {$4=main; mainCount++}
        $2=="JournalDatabase" {$4=journal; journalCount++}
        {print}
        END {if (mainCount!=1 || journalCount!=1) exit 2}
    ' "$resources" > "$next" && /bin/mv -- "$next" "$resources" || return $?
    origin_verify_top_level || return $?
    /bin/mv -- "$pending" "$work/completed" || return $?
    log_message '0' "已切换业务库和独立日志库到 PostgreSQL 19；原 PostgreSQL 18 双库和迁移日志保留于 $work。"
}

jobsim_upgrade_postgresql() {
    [[ "$(uname -s)" == Darwin ]] || return 2
    local directory="$STATE/.Deployment" pending="$STATE/.Deployment/postgresql-19.pending" work name old_tools new_tools old new data size bytes=0 major socket
    assert_owner && [[ -f "$STATE/owner" ]] && origin_load 1 || return $?
    for data in "$directory/undeploy" "$STATE/Application/restore.pending" "$STATE/Application/database-reset.pending"; do
        [[ ! -e "$data" && ! -L "$data" ]] || { print -u2 '另有实例恢复、归零或反部署事务待完成。'; return 2; }
    done
    if [[ ! -e "$pending" && ! -L "$pending" ]]; then
        major="$(jobsim_pg_required_major)" || return $?
        if [[ "$major" == 19 && -f "$STATE/MainDatabase/PG_VERSION" && -f "$STATE/JournalDatabase/PG_VERSION" ]]; then
            print '业务库和独立日志库已经是 PostgreSQL 19。'
            return 0
        fi
    fi
    jobsim_find_pg_major_tools 18 "${JOBS_IM_PG_OLD_BIN:-}" postgres pg_ctl pg_controldata || return $?
    old_tools="$PG_BIN"
    jobsim_find_pg_major_tools 19 "${JOBS_IM_PG_NEW_BIN:-}" postgres initdb pg_upgrade pg_ctl pg_controldata psql pg_dump pg_dumpall pg_restore || return $?
    new_tools="$PG_BIN"
    print '本操作将已停机的业务库和独立日志库迁至 PostgreSQL 19。原 PostgreSQL 18 双库保留。'
    confirm_action && acquire_lock && origin_load 1 && check_ports || return $?
    if process_matches || nats_process_matches; then
        print -u2 '应用或 NATS 仍在运行，请先停止实例。'
        return 2
    fi
    if [[ -e "$pending" || -L "$pending" ]]; then
        [[ -f "$pending" && ! -L "$pending" && -O "$pending" ]] || return 2
        work="$(cat "$pending")" || return $?
        [[ "$work" =~ '^postgresql-19\.[A-Za-z0-9]{6}$' && -d "$directory/$work" && ! -L "$directory/$work" && -O "$directory/$work" ]] || return 2
        jobsim_upgrade_publish "$directory/$work" "$old_tools" "$new_tools"
        return $?
    fi
    origin_verify_tree 1 || return $?
    [[ -f "$STATE/Secrets/operator.password" && ! -L "$STATE/Secrets/operator.password" && -O "$STATE/Secrets/operator.password" ]] || return 2
    for name in Main Journal; do
        data="$STATE/${name}Database"
        old="$(jobsim_upgrade_cluster_receipt "$data" 18 "$old_tools")" || { print -u2 "$name PostgreSQL 18 集群未正常停止，或缺少安全的版本收据。"; return 2; }
        [[ "${old#* }" == "$(cat "$STATE/Processes/$name.cluster")" ]] || return 2
        size="$(/usr/bin/du -sk "$data" | awk '{print $1}')" || return $?
        [[ "$size" == <-> ]] || return 2
        (( bytes+=size*1024 ))
    done
    require_host_space "$(( bytes + 512*1024*1024 ))" "$STATE" || return $?
    work="$(mktemp -d "$directory/postgresql-19.XXXXXX")" || return $?
    socket="$(mktemp -d /private/tmp/JobsIM-Pg.XXXXXX)" || return $?
    for name in Main Journal; do
        old="$(jobsim_upgrade_cluster_receipt "$STATE/${name}Database" 18 "$old_tools")" || return $?
        log_message '0' "检查并复制 $name PostgreSQL 集群。"
        if ! jobsim_upgrade_prepare_cluster "$name" "$work" "$old_tools" "$new_tools" "$socket"; then
            /bin/rmdir -- "$socket" 2>/dev/null || true
            print -u2 "迁移前检验未通过，原实例仍保留。私有日志：$work/$name/migration.log"
            return 2
        fi
        new="$(jobsim_upgrade_cluster_receipt "$work/$name/new" 19 "$new_tools")" || return $?
        printf '%s %s\n' "$old" "$new" > "$work/$name/receipt" || return $?
    done
    /bin/rmdir -- "$socket" || return $?
    printf '%s\n' "${work:t}" > "$work/pending" && /bin/mv -- "$work/pending" "$pending" || return $?
    jobsim_upgrade_publish "$work" "$old_tools" "$new_tools"
}

JOBSIM_ASSETS=''
jobsim_clear_assets() {
    if [[ -n "$JOBSIM_ASSETS" && "$JOBSIM_ASSETS" == /*/JobsIM-assets.???????? && ! -L "$JOBSIM_ASSETS" ]]; then
        rm -r -- "$JOBSIM_ASSETS"
        JOBSIM_ASSETS=''
    fi
}
jobsim_prepare_assets() {
    local base
    base="$(cd -P -- "${TMPDIR:-/tmp}" && pwd -P)" || return 2
    JOBSIM_ASSETS="$(mktemp -d "$base/JobsIM-assets.XXXXXXXX")" || return 2
    mkdir "$JOBSIM_ASSETS"/{依赖版本,地址二维码,移动端联调,数据库数据归零} || return 2
    cat > "$JOBSIM_ASSETS/deploy-tools.lock.tsv" <<'JOBS_IM_FILE' || return 2
tool	os	arch	version	filename	sha256	url	kind
cloudflared	darwin	amd64	2026.10.7	cloudflared-darwin-amd64.tgz	02f3edfd87684dd5b705607688e4eb4b323f6e777b81e7b3a85af556aa356848	https://github.com/cloudflare/cloudflared/releases/download/2026.10.7/cloudflared-darwin-amd64.tgz	tar.gz
cloudflared	darwin	arm64	2026.10.7	cloudflared-darwin-arm64.tgz	3586ccf397e98e5f437e60e7c307ca6ac463e110580503af8bb8e6f9ebf831bd	https://github.com/cloudflare/cloudflared/releases/download/2026.10.7/cloudflared-darwin-arm64.tgz	tar.gz
cloudflared	linux	amd64	2026.10.7	cloudflared-linux-amd64	1f99fb518b83dec2ba8d870a7cc991d82a77e6196295a3d2754ba17ab9f91872	https://github.com/cloudflare/cloudflared/releases/download/2026.10.7/cloudflared-linux-amd64	binary
cloudflared	linux	arm64	2026.10.7	cloudflared-linux-arm64	3df43aedc9ff291d1735b5cb576cb97e0b157488796db2e32b28aecabb445775	https://github.com/cloudflare/cloudflared/releases/download/2026.10.7/cloudflared-linux-arm64	binary
cloudflared	windows	amd64	2026.10.7	cloudflared-windows-amd64.exe	2493dbc168923bb3e59e5e7716f71deced92992eea9acd6e9d74f84ac7751343	https://github.com/cloudflare/cloudflared/releases/download/2026.10.7/cloudflared-windows-amd64.exe	binary
fzf	darwin	amd64	0.74.5	fzf-0.74.5-darwin_amd64.tar.gz	aca6cab692e6c069e724a43070a448e18586c7c0fdd1139f6d487ec1680599ed	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-darwin_amd64.tar.gz	tar.gz
fzf	darwin	arm64	0.74.5	fzf-0.74.5-darwin_arm64.tar.gz	ada808c7401b9949ce8842274ac16a6b6193fd32dcada396884a6a9a89e5985a	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-darwin_arm64.tar.gz	tar.gz
fzf	freebsd	amd64	0.74.5	fzf-0.74.5-freebsd_amd64.tar.gz	a1740d86e8e061d99d13925ba85432948d23d9cf9d0a9d0f7ab547931a2d6fdb	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-freebsd_amd64.tar.gz	tar.gz
fzf	linux	amd64	0.74.5	fzf-0.74.5-linux_amd64.tar.gz	d47d7f882972c7d674dbbba998ffa4116e68379616ffac7695d0671e9a722c5f	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-linux_amd64.tar.gz	tar.gz
fzf	linux	arm64	0.74.5	fzf-0.74.5-linux_arm64.tar.gz	cf058001da21724a469b714a29cf4aab9cbe860d218a0d6c1b5b661efad7784c	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-linux_arm64.tar.gz	tar.gz
fzf	windows	amd64	0.74.5	fzf-0.74.5-windows_amd64.zip	01f854ec8b9b47c99a7d78023638f7d2056cfb0af56b72dabd112032eed3993e	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-windows_amd64.zip	zip
fzf	windows	arm64	0.74.5	fzf-0.74.5-windows_arm64.zip	45d8f69b7660ac0c59118c9ccaccdea305d56fdd74a3599aa357cbb374ebd61e	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-windows_arm64.zip	zip
go	darwin	amd64	1.27.3	go1.27.3.darwin-amd64.tar.gz	b6f8e931e4ab497fcde6da8ae4499a58f9d258e55c8a80824a516eae5950a750	https://go.dev/dl/go1.27.3.darwin-amd64.tar.gz	tar.gz
go	darwin	arm64	1.27.3	go1.27.3.darwin-arm64.tar.gz	dd3908cf20959d798c1e06ebe5b72213f0505ce01373b40ce3110975a6cd99c2	https://go.dev/dl/go1.27.3.darwin-arm64.tar.gz	tar.gz
go	freebsd	amd64	1.27.3	go1.27.3.freebsd-amd64.tar.gz	c15c88d07d6b2d2db5df7b65d9b9c73d631ac4e787da04e2bef2a5b6952c2cbb	https://go.dev/dl/go1.27.3.freebsd-amd64.tar.gz	tar.gz
go	freebsd	arm64	1.27.3	go1.27.3.freebsd-arm64.tar.gz	cca2dd0aa1cf6df18df55762ee9fe6ee31c77ebcfc51e8c635d333e14aa9e2c1	https://go.dev/dl/go1.27.3.freebsd-arm64.tar.gz	tar.gz
go	linux	amd64	1.27.3	go1.27.3.linux-amd64.tar.gz	65efbc80fdc1fa2cd2631cad5b481777a68e8725f34e89f50fc6ac714e379b40	https://go.dev/dl/go1.27.3.linux-amd64.tar.gz	tar.gz
go	linux	arm64	1.27.3	go1.27.3.linux-arm64.tar.gz	a06e99309dbcbdca1a8ccd2282c3ee146e55930886e26b4f1193269587165f49	https://go.dev/dl/go1.27.3.linux-arm64.tar.gz	tar.gz
go	windows	amd64	1.27.3	go1.27.3.windows-amd64.zip	f26081f438319757f8a1b46d7d0b2c5ec7583d4038e485e0aa725cfde7885fff	https://go.dev/dl/go1.27.3.windows-amd64.zip	zip
go	windows	arm64	1.27.3	go1.27.3.windows-arm64.zip	c507872ff21f8a7cd3c1c217b059c6f7271a4a9d8e692810ef9dd3e1f601197c	https://go.dev/dl/go1.27.3.windows-arm64.zip	zip
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/依赖版本/go.mod" <<'JOBS_IM_FILE' || return 2
module jobs.local/deployversions

go 1.24.0
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/依赖版本/jobsim_tools.go" <<'JOBS_IM_FILE' || return 2
// Jobs · JobsIM 的构建与存储工具元数据；不安装或升级数据库。
package main

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"strings"
)

const nodeMetadataURL = "https://nodejs.org/dist/index.json"
const postgresMetadataURL = "https://www.postgresql.org/versions.json"

type nodeRelease struct {
	Version string          `json:"version"`
	LTS     json.RawMessage `json:"lts"`
	Files   []string        `json:"files"`
}

func (v versionResolver) resolveNode(ctx context.Context, platform, arch string) (releaseRecord, error) {
	var releases []nodeRelease
	if err := v.readJSON(ctx, nodeMetadataURL, &releases); err != nil {
		return releaseRecord{}, err
	}
	var latest *nodeRelease
	var version string
	for i := range releases {
		r := &releases[i]
		candidate := strings.TrimPrefix(r.Version, "v")
		var lts string
		if !strings.HasPrefix(r.Version, "v") || json.Unmarshal(r.LTS, &lts) != nil || lts == "" {
			continue
		}
		if _, err := parseVersion(candidate); err != nil || strings.Count(candidate, ".") != 2 {
			continue
		}
		if latest == nil {
			latest, version = r, candidate
			continue
		}
		if order, _ := compareVersion(candidate, version); order > 0 {
			latest, version = r, candidate
		}
	}
	if latest == nil {
		return releaseRecord{}, errors.New("官方目录没有有效 Node.js LTS 正式发布")
	}
	targetArch := arch
	if arch == "amd64" {
		targetArch = "x64"
	}
	targetOS := platform
	kinds := []string{"tar.gz"}
	switch platform {
	case "darwin":
		kinds = []string{"tar.xz", "tar.gz"}
	case "windows":
		targetOS = "win"
		kinds = []string{"zip"}
	}
	fileType := targetOS + "-" + targetArch
	if platform == "darwin" {
		fileType = "osx-" + targetArch + "-tar"
	}
	if platform == "windows" {
		fileType += "-zip"
	}
	found := false
	for _, item := range latest.Files {
		if item == fileType {
			found = true
		}
	}
	if !found {
		return unsupported("node", platform, arch, version), nil
	}
	url := "https://nodejs.org/dist/v" + version + "/"
	sums, err := v.readMetadata(ctx, url+"SHASUMS256.txt")
	if err != nil {
		return releaseRecord{}, err
	}
	stem := "node-v" + version + "-" + targetOS + "-" + targetArch
	lines := strings.Split(string(sums), "\n")
	for _, kind := range kinds {
		filename := stem + "." + kind
		digest, err := nodeArchiveDigest(lines, filename, kind == "tar.xz")
		if err != nil {
			return releaseRecord{}, err
		}
		if digest != "" {
			return releaseRecord{"node", platform, arch, version, filename, digest, url + filename, kind}, nil
		}
	}
	return releaseRecord{}, errors.New("Node.js 官方摘要清单缺少目标归档")
}

// 仅官方清单完全没有首选归档时回退，坏记录须显式失败。
func nodeArchiveDigest(lines []string, filename string, rejectMalformed bool) (string, error) {
	digest := ""
	for _, line := range lines {
		fields := strings.Fields(line)
		if len(fields) == 2 && strings.TrimPrefix(fields[1], "*") == filename {
			if digest != "" || !shaPattern.MatchString(fields[0]) {
				return "", errors.New("Node.js 归档摘要无效或重复")
			}
			digest = strings.ToLower(fields[0])
			continue
		}
		if rejectMalformed {
			for _, field := range fields {
				if strings.Trim(field, "*()") == filename {
					return "", errors.New("Node.js 归档摘要格式无效")
				}
			}
		}
	}
	return digest, nil
}

type postgresRelease struct {
	Major       string `json:"major"`
	LatestMinor string `json:"latestMinor"`
	Supported   bool   `json:"supported"`
	Current     bool   `json:"current"`
}

func (v versionResolver) resolvePostgres(ctx context.Context, platform, arch string) (releaseRecord, error) {
	var releases []postgresRelease
	if err := v.readJSON(ctx, postgresMetadataURL, &releases); err != nil {
		return releaseRecord{}, err
	}
	version := ""
	for _, r := range releases {
		if !r.Supported || !r.Current {
			continue
		}
		candidate := r.Major + "." + r.LatestMinor
		if _, err := parseVersion(candidate); err != nil || strings.Count(candidate, ".") != 1 {
			return releaseRecord{}, fmt.Errorf("PostgreSQL 官方当前版本无效")
		}
		if version != "" {
			return releaseRecord{}, errors.New("PostgreSQL 官方目录含多个当前版本")
		}
		version = candidate
	}
	if version == "" {
		return releaseRecord{}, errors.New("PostgreSQL 官方目录没有当前受支持版本")
	}
	// 官方版本目录不提供通用二进制资产；原生入口检查包源与兼容主版本，禁止拿源码包冒充原生SDK。
	return unsupported("postgres", platform, arch, version), nil
}
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/依赖版本/main.go" <<'JOBS_IM_FILE' || return 2
// Jobs · 只读解析官方稳定版本与资产摘要；安装和生命周期留在各平台入口。
package main

import (
	"bytes"
	"context"
	"crypto/x509"
	"encoding/csv"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"net"
	"net/http"
	"os"
	"regexp"
	"strconv"
	"strings"
	"time"
)

const (
	goMetadataURL = "https://go.dev/dl/?mode=json"
	metadataLimit = 8 * 1024 * 1024
	queryTimeout  = 15 * time.Second
)

var (
	versionPattern    = regexp.MustCompile(`^(?:go|v)?(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(?:\.(0|[1-9][0-9]*))?$`)
	shaPattern        = regexp.MustCompile(`^[0-9a-fA-F]{64}$`)
	manifestHeader    = []string{"tool", "os", "arch", "version", "filename", "sha256", "url", "kind"}
	errSourceRedirect = errors.New("官方元数据接口重定向，拒绝切换来源")
)

type retryableMetadataError struct{ err error }

func (e retryableMetadataError) Error() string { return e.err.Error() }
func (e retryableMetadataError) Unwrap() error { return e.err }

type releaseRecord struct {
	Tool, OS, Arch, Version, Filename, SHA256, URL, Kind string
}

func (r releaseRecord) fields() []string {
	return []string{r.Tool, r.OS, r.Arch, r.Version, r.Filename, r.SHA256, r.URL, r.Kind}
}

func unsupported(tool, platform, arch, version string) releaseRecord {
	return releaseRecord{tool, platform, arch, version, "-", "-", "-", "unsupported"}
}

func parseVersion(value string) ([3]uint64, error) {
	var result [3]uint64
	match := versionPattern.FindStringSubmatch(value)
	if match == nil {
		return result, errors.New("版本须为正式数字版本，例如 1.27.4、v0.75.0；不接受预发布或附加文字")
	}
	for i := range result {
		if match[i+1] == "" {
			continue
		}
		n, err := strconv.ParseUint(match[i+1], 10, 32)
		if err != nil {
			return result, errors.New("版本数字超出范围")
		}
		result[i] = n
	}
	return result, nil
}

func compareVersion(left, right string) (int, error) {
	a, err := parseVersion(left)
	if err != nil {
		return 0, err
	}
	b, err := parseVersion(right)
	if err != nil {
		return 0, err
	}
	for i := range a {
		if a[i] < b[i] {
			return -1, nil
		}
		if a[i] > b[i] {
			return 1, nil
		}
	}
	return 0, nil
}

func officialClient() *http.Client {
	transport := http.DefaultTransport.(*http.Transport).Clone()
	transport.DialContext = (&net.Dialer{Timeout: 5 * time.Second, KeepAlive: 30 * time.Second}).DialContext
	transport.TLSHandshakeTimeout = 5 * time.Second
	transport.ResponseHeaderTimeout = 8 * time.Second
	return &http.Client{
		Timeout:   queryTimeout,
		Transport: transport,
		CheckRedirect: func(_ *http.Request, _ []*http.Request) error {
			return errSourceRedirect
		},
	}
}

type versionResolver struct{ client *http.Client }

func (v versionResolver) readJSON(ctx context.Context, endpoint string, target any) error {
	raw, err := v.readMetadata(ctx, endpoint)
	if err != nil {
		return err
	}
	return decodeMetadataJSON(raw, target)
}

func (v versionResolver) readMetadata(ctx context.Context, endpoint string) ([]byte, error) {
	request, err := http.NewRequestWithContext(ctx, http.MethodGet, endpoint, nil)
	if err != nil {
		return nil, err
	}
	request.Header.Set("User-Agent", "JobsDeployVersionResolver/1")
	request.Header.Set("Accept", "application/json")
	if strings.HasPrefix(endpoint, "https://api.github.com/") {
		request.Header.Set("Accept", "application/vnd.github+json")
		request.Header.Set("X-GitHub-Api-Version", "2022-11-28")
	}
	response, err := v.client.Do(request)
	if err != nil {
		var unknown x509.UnknownAuthorityError
		var invalid x509.CertificateInvalidError
		var hostname x509.HostnameError
		if errors.Is(err, errSourceRedirect) || errors.As(err, &unknown) || errors.As(err, &invalid) || errors.As(err, &hostname) {
			return nil, fmt.Errorf("官方元数据来源或证书校验失败: %w", err)
		}
		return nil, retryableMetadataError{fmt.Errorf("查询官方版本元数据暂时失败: %w", err)}
	}
	defer response.Body.Close()
	if response.StatusCode != http.StatusOK {
		err := fmt.Errorf("官方版本元数据返回 HTTP %d", response.StatusCode)
		if response.StatusCode == 429 || response.StatusCode >= 500 && response.StatusCode <= 599 || response.StatusCode == 403 && strings.HasPrefix(endpoint, "https://api.github.com/") && response.Header.Get("X-RateLimit-Remaining") == "0" {
			return nil, retryableMetadataError{err}
		}
		return nil, err
	}
	raw, err := io.ReadAll(io.LimitReader(response.Body, metadataLimit+1))
	if err != nil {
		return nil, retryableMetadataError{fmt.Errorf("读取官方元数据暂时失败: %w", err)}
	}
	if len(raw) > metadataLimit {
		return nil, errors.New("官方版本元数据超出大小限制")
	}
	return raw, nil
}

func decodeMetadataJSON(raw []byte, target any) error {
	decoder := json.NewDecoder(bytes.NewReader(raw))
	if err := decoder.Decode(target); err != nil {
		return errors.New("官方版本元数据不是有效 JSON")
	}
	var trailing any
	if err := decoder.Decode(&trailing); err != io.EOF {
		return errors.New("官方版本元数据含额外内容")
	}
	return nil
}

type goRelease struct {
	Version string `json:"version"`
	Stable  bool   `json:"stable"`
	Files   []struct {
		Filename string `json:"filename"`
		OS       string `json:"os"`
		Arch     string `json:"arch"`
		Version  string `json:"version"`
		SHA256   string `json:"sha256"`
		Kind     string `json:"kind"`
	} `json:"files"`
}

func (v versionResolver) resolveGo(ctx context.Context, platform, arch, minimum string) (releaseRecord, error) {
	var releases []goRelease
	if err := v.readJSON(ctx, goMetadataURL, &releases); err != nil {
		return releaseRecord{}, err
	}
	var latest *goRelease
	for i := range releases {
		candidate := &releases[i]
		if !candidate.Stable {
			continue
		}
		if !strings.HasPrefix(candidate.Version, "go") {
			return releaseRecord{}, errors.New("Go 正式版本缺少 go 前缀")
		}
		if _, err := parseVersion(candidate.Version); err != nil {
			return releaseRecord{}, fmt.Errorf("Go 正式版本标记无效: %w", err)
		}
		if latest == nil {
			latest = candidate
			continue
		}
		order, _ := compareVersion(candidate.Version, latest.Version)
		if order > 0 {
			latest = candidate
		} else if order == 0 {
			return releaseRecord{}, errors.New("Go 官方元数据含重复正式版本")
		}
	}
	if latest == nil {
		return releaseRecord{}, errors.New("Go 官方元数据没有正式稳定版")
	}
	version := strings.TrimPrefix(latest.Version, "go")
	if minimum != "" {
		order, err := compareVersion(version, minimum)
		if err != nil {
			return releaseRecord{}, err
		}
		if order < 0 {
			return releaseRecord{}, fmt.Errorf("最新 Go %s 低于项目要求 %s", version, minimum)
		}
	}
	result := unsupported("go", platform, arch, version)
	extension, kind := ".tar.gz", "tar.gz"
	if platform == "windows" {
		extension, kind = ".zip", "zip"
	}
	expected := "go" + version + "." + platform + "-" + arch + extension
	found := false
	for _, file := range latest.Files {
		if file.OS != platform || file.Arch != arch || file.Kind != "archive" {
			continue
		}
		if found || file.Filename != expected || file.Version != latest.Version || !shaPattern.MatchString(file.SHA256) {
			return releaseRecord{}, errors.New("Go 目标归档名称、版本或 SHA256 不符合官方合同")
		}
		found = true
		result = releaseRecord{"go", platform, arch, version, expected, strings.ToLower(file.SHA256), "https://go.dev/dl/" + expected, kind}
	}
	return result, nil
}

type githubRelease struct {
	Tag        string `json:"tag_name"`
	Draft      bool   `json:"draft"`
	Prerelease bool   `json:"prerelease"`
	Assets     []struct {
		Name   string `json:"name"`
		URL    string `json:"browser_download_url"`
		Digest string `json:"digest"`
	} `json:"assets"`
}

func githubTarget(tool, platform, arch, version string) (repo, tag, name, kind string) {
	if tool == "nats-server" {
		extension, kind := ".tar.gz", "tar.gz"
		if platform == "windows" {
			extension, kind = ".zip", "zip"
		}
		return "nats-io/nats-server", "v" + version, "nats-server-v" + version + "-" + platform + "-" + arch + extension, kind
	}
	if tool == "fzf" {
		extension := ".tar.gz"
		kind = "tar.gz"
		if platform == "windows" {
			extension, kind = ".zip", "zip"
		}
		return "junegunn/fzf", "v" + version, "fzf-" + version + "-" + platform + "_" + arch + extension, kind
	}
	name, kind = "cloudflared-"+platform+"-"+arch, "binary"
	if platform == "darwin" {
		name, kind = name+".tgz", "tar.gz"
	} else if platform == "windows" {
		name += ".exe"
	}
	return "cloudflare/cloudflared", version, name, kind
}

func (v versionResolver) resolveGitHub(ctx context.Context, tool, platform, arch, lockPath string) (releaseRecord, error) {
	repo, _, _, _ := githubTarget(tool, platform, arch, "0.0.0")
	var release githubRelease
	if err := v.readJSON(ctx, "https://api.github.com/repos/"+repo+"/releases/latest", &release); err != nil {
		return releaseRecord{}, err
	}
	if release.Draft || release.Prerelease {
		return releaseRecord{}, errors.New("GitHub latest 不是正式稳定发布")
	}
	version := release.Tag
	if tool == "fzf" || tool == "nats-server" {
		if !strings.HasPrefix(version, "v") {
			return releaseRecord{}, errors.New("fzf 正式版本标记须以 v 开头")
		}
		version = strings.TrimPrefix(version, "v")
	}
	if _, err := parseVersion(version); err != nil || strings.HasPrefix(version, "go") || strings.HasPrefix(version, "v") || strings.Count(version, ".") != 2 {
		return releaseRecord{}, errors.New("GitHub 正式版本标记不是三段数字版本")
	}
	_, tag, name, kind := githubTarget(tool, platform, arch, version)
	expectedURL := "https://github.com/" + repo + "/releases/download/" + tag + "/" + name
	result := unsupported(tool, platform, arch, version)
	found := false
	for _, asset := range release.Assets {
		if asset.Name != name {
			continue
		}
		if found || asset.URL != expectedURL {
			return releaseRecord{}, errors.New("GitHub 目标资产重复或下载地址不符合官方合同")
		}
		found = true
		result = releaseRecord{tool, platform, arch, version, name, "", expectedURL, kind}
		if asset.Digest == "" {
			digest, err := lockedDigest(lockPath, result)
			if err != nil {
				return releaseRecord{}, err
			}
			result.SHA256 = digest
		} else {
			if !strings.HasPrefix(asset.Digest, "sha256:") || !shaPattern.MatchString(strings.TrimPrefix(asset.Digest, "sha256:")) {
				return releaseRecord{}, errors.New("GitHub 目标资产没有有效 SHA256 digest")
			}
			result.SHA256 = strings.ToLower(strings.TrimPrefix(asset.Digest, "sha256:"))
		}
	}
	return result, nil
}

// 旧锁只能补同一最新发布、平台及资产的缺失摘要，不能回退版本。
func lockedDigest(path string, expected releaseRecord) (string, error) {
	if path == "" {
		return "", errors.New("最新官方资产缺少 digest，且未提供可精确匹配的受控锁清单")
	}
	file, err := os.Open(path)
	if err != nil {
		return "", fmt.Errorf("读取受控锁清单失败: %w", err)
	}
	defer file.Close()
	raw, err := io.ReadAll(io.LimitReader(file, 1024*1024+1))
	if err != nil || len(raw) > 1024*1024 {
		return "", errors.New("受控锁清单不可读或超出大小限制")
	}
	reader := csv.NewReader(bytes.NewReader(raw))
	reader.Comma = '\t'
	reader.FieldsPerRecord = 8
	header, err := reader.Read()
	if err != nil || strings.Join(header, "\t") != strings.Join(manifestHeader, "\t") {
		return "", errors.New("受控锁清单表头无效")
	}
	digest := ""
	for {
		fields, err := reader.Read()
		if err == io.EOF {
			break
		}
		if err != nil {
			return "", errors.New("受控锁清单 TSV 格式无效")
		}
		if fields[0] != expected.Tool || fields[1] != expected.OS || fields[2] != expected.Arch || fields[3] != expected.Version || fields[4] != expected.Filename || fields[6] != expected.URL || fields[7] != expected.Kind {
			continue
		}
		if digest != "" || !shaPattern.MatchString(fields[5]) {
			return "", errors.New("受控锁清单摘要无效或目标条目重复")
		}
		digest = strings.ToLower(fields[5])
	}
	if digest == "" {
		return "", errors.New("最新官方资产缺少 digest，受控锁清单没有同版本、平台、文件及URL的摘要")
	}
	return digest, nil
}

func run(args []string, out, errOut io.Writer, client *http.Client) int {
	flags := flag.NewFlagSet("deploy-versions", flag.ContinueOnError)
	flags.SetOutput(errOut)
	tool := flags.String("tool", "", "go、fzf、cloudflared、node、nats-server 或 postgres")
	platform := flags.String("os", "", "darwin、linux、windows 或 freebsd")
	arch := flags.String("arch", "", "amd64 或 arm64")
	minimum := flags.String("minimum-go", "", "项目最低 Go 正式版本")
	lockPath := flags.String("locked-manifest", "", "仅补同版本资产缺失摘要的受控 TSV")
	installed := flags.String("compare", "", "比较已安装正式版本")
	latest := flags.String("at-least", "", "比较要求的正式版本")
	moduleReport := flags.Bool("module-report", false, "只读检查临时模块副本的可用更新")
	upgradeReport := flags.Bool("upgrade-module-report", false, "按报告更新、回归并持久发布源码锁")
	publishUpdate := flags.Bool("publish-module-update", false, "发布已回归的候选模块锁")
	updateReport := flags.String("update-report", "", "本轮模块更新 TSV")
	candidateModfile := flags.String("candidate-modfile", "", "模块外已验证的候选 modfile")
	goBin := flags.String("go-bin", "", "调用方已验证的Go SDK绝对路径")
	moduleDir := flags.String("module-dir", "", "源码Go模块目录")
	modfile := flags.String("modfile", "", "模块外运行目录中的临时.mod副本")
	reportSeconds := flags.Int("timeout-seconds", 30, "只读模块检查时限，1—300秒")
	failure := func(err error) int {
		fmt.Fprintln(errOut, err)
		var retry retryableMetadataError
		if errors.As(err, &retry) {
			return 75
		}
		return 2
	}
	if err := flags.Parse(args); err != nil {
		return 2
	}
	if flags.NArg() != 0 {
		return failure(errors.New("不接受位置参数"))
	}
	if *upgradeReport || *publishUpdate {
		if *upgradeReport == *publishUpdate || *moduleReport || *tool != "" || *platform != "" || *arch != "" || *minimum != "" || *lockPath != "" || *installed != "" || *latest != "" ||
			*goBin == "" || *moduleDir == "" || *modfile == "" || (*updateReport != "") != *upgradeReport || (*candidateModfile != "") != *publishUpdate {
			return failure(errors.New("模块更新参数不完整或互相冲突"))
		}
		var err error
		if *upgradeReport {
			err = upgradeModuleReport(*goBin, *moduleDir, *modfile, *updateReport, out, errOut)
		} else {
			err = publishModuleUpdate(*goBin, *moduleDir, *modfile, *candidateModfile)
		}
		if err != nil {
			return failure(err)
		}
		fmt.Fprintln(out, "后端依赖已写入源码 go.mod 与 go.sum。")
		return 0
	}
	if *updateReport != "" || *candidateModfile != "" {
		return failure(errors.New("候选参数须与模块更新模式一起使用"))
	}
	if *moduleReport {
		if *goBin == "" || *moduleDir == "" || *modfile == "" || *tool != "" || *platform != "" || *arch != "" || *minimum != "" || *lockPath != "" || *installed != "" || *latest != "" {
			return failure(errors.New("module-report仅接受go-bin、module-dir、modfile及timeout-seconds"))
		}
		return runModuleReport(*goBin, *moduleDir, *modfile, *reportSeconds, out, errOut)
	}
	reportFlags := false
	flags.Visit(func(f *flag.Flag) {
		if f.Name == "go-bin" || f.Name == "module-dir" || f.Name == "modfile" || f.Name == "timeout-seconds" {
			reportFlags = true
		}
	})
	if reportFlags {
		return failure(errors.New("报告参数须与module-report模式一起使用"))
	}
	if *installed != "" || *latest != "" {
		if *installed == "" || *latest == "" || *tool != "" || *platform != "" || *arch != "" || *minimum != "" || *lockPath != "" {
			return failure(errors.New("比较模式仅接受 --compare 与 --at-least"))
		}
		order, err := compareVersion(*installed, *latest)
		if err != nil {
			return failure(err)
		}
		if order >= 0 {
			fmt.Fprintln(out, "1")
		} else {
			fmt.Fprintln(out, "0")
			return 1
		}
		return 0
	}
	if *tool != "go" && *tool != "fzf" && *tool != "cloudflared" && *tool != "node" && *tool != "nats-server" && *tool != "postgres" {
		return failure(errors.New("请选择受支持的 tool"))
	}
	if *platform != "darwin" && *platform != "linux" && *platform != "windows" && *platform != "freebsd" {
		return failure(errors.New("请选择受支持的 os"))
	}
	if *arch != "amd64" && *arch != "arm64" {
		return failure(errors.New("请选择受支持的 arch"))
	}
	if *minimum != "" {
		if *tool != "go" {
			return failure(errors.New("minimum-go 仅适用于 Go 查询"))
		}
		if _, err := parseVersion(*minimum); err != nil {
			return failure(err)
		}
	}
	if client == nil {
		client = officialClient()
	}
	ctx, cancel := context.WithTimeout(context.Background(), queryTimeout)
	defer cancel()
	resolver := versionResolver{client: client}
	var record releaseRecord
	var err error
	if *tool == "go" {
		record, err = resolver.resolveGo(ctx, *platform, *arch, *minimum)
	} else if *tool == "node" {
		record, err = resolver.resolveNode(ctx, *platform, *arch)
	} else if *tool == "postgres" {
		record, err = resolver.resolvePostgres(ctx, *platform, *arch)
	} else {
		record, err = resolver.resolveGitHub(ctx, *tool, *platform, *arch, *lockPath)
	}
	if err != nil {
		return failure(err)
	}
	fmt.Fprintln(out, strings.Join(record.fields(), "\t"))
	return 0
}

func main() { os.Exit(run(os.Args[1:], os.Stdout, os.Stderr, nil)) }
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/依赖版本/module_report.go" <<'JOBS_IM_FILE' || return 2
package main

import (
	"bytes"
	"context"
	"crypto/sha256"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"os"
	"os/exec"
	"os/signal"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
	"syscall"
	"time"
)

const (
	reportOutputLimit  = 4 * 1024 * 1024
	defaultModuleProxy = "https://proxy.golang.org,direct"
)

var reportField = regexp.MustCompile(`^[A-Za-z0-9][A-Za-z0-9._~+/-]*$`)
var errModuleReportTimeout = errors.New("依赖检查未完成：达到本次时限，已停止本次Go及其子进程")

type sourceSnapshot struct {
	path   string
	info   os.FileInfo
	hash   [32]byte
	exists bool
}

func snapshotFile(path string, required bool) (sourceSnapshot, error) {
	result := sourceSnapshot{path: path}
	info, err := os.Lstat(path)
	if os.IsNotExist(err) && !required {
		return result, nil
	}
	if err != nil || !info.Mode().IsRegular() {
		return result, errors.New("模块清单必须是可读普通文件，不能是符号链接")
	}
	raw, err := os.ReadFile(path)
	if err != nil {
		return result, errors.New("无法读取模块清单")
	}
	result.info, result.hash, result.exists = info, sha256.Sum256(raw), true
	return result, nil
}
func unchanged(before sourceSnapshot) bool {
	after, err := snapshotFile(before.path, before.exists)
	return err == nil && before.exists == after.exists && before.hash == after.hash && (!before.exists || os.SameFile(before.info, after.info))
}
func withinDirectory(root, path string) bool {
	relative, err := filepath.Rel(root, path)
	return err == nil && (relative == "." || relative != ".." && !strings.HasPrefix(relative, ".."+string(filepath.Separator)) && !filepath.IsAbs(relative))
}
func validateReportPaths(goBin, moduleDir, modfile string) (string, string, string, []sourceSnapshot, error) {
	if !filepath.IsAbs(goBin) {
		return "", "", "", nil, errors.New("go-bin须为已验证SDK的绝对可执行路径")
	}
	sdk, err := filepath.EvalSymlinks(goBin)
	if err != nil {
		return "", "", "", nil, errors.New("Go SDK路径不可用")
	}
	info, err := os.Stat(sdk)
	if err != nil || !info.Mode().IsRegular() {
		return "", "", "", nil, errors.New("Go SDK必须为普通可执行文件")
	}
	module, err := filepath.Abs(moduleDir)
	if err != nil {
		return "", "", "", nil, errors.New("模块路径无效")
	}
	module, err = filepath.EvalSymlinks(module)
	if err != nil {
		return "", "", "", nil, errors.New("模块目录不存在")
	}
	info, err = os.Stat(module)
	if err != nil || !info.IsDir() {
		return "", "", "", nil, errors.New("模块目录不存在")
	}
	sourceMod, err := snapshotFile(filepath.Join(module, "go.mod"), true)
	if err != nil {
		return "", "", "", nil, err
	}
	sourceSum, err := snapshotFile(filepath.Join(module, "go.sum"), false)
	if err != nil {
		return "", "", "", nil, err
	}
	temporary, err := filepath.Abs(modfile)
	if err != nil || filepath.Ext(temporary) != ".mod" || filepath.Base(temporary) == "go.mod" {
		return "", "", "", nil, errors.New("modfile须为模块外运行目录中的临时.mod副本")
	}
	tempMod, err := snapshotFile(temporary, true)
	if err != nil {
		return "", "", "", nil, err
	}
	canonical, err := filepath.EvalSymlinks(temporary)
	if err != nil || withinDirectory(module, canonical) {
		return "", "", "", nil, errors.New("临时modfile不能位于源码模块内")
	}
	sumPath := strings.TrimSuffix(temporary, ".mod") + ".sum"
	tempSum, err := snapshotFile(sumPath, sourceSum.exists)
	if err != nil {
		return "", "", "", nil, err
	}
	if tempSum.exists {
		sumCanonical, err := filepath.EvalSymlinks(sumPath)
		if err != nil || withinDirectory(module, sumCanonical) {
			return "", "", "", nil, errors.New("临时sum不能指向源码模块")
		}
	}
	if tempMod.hash != sourceMod.hash || sourceSum.exists != tempSum.exists || sourceSum.hash != tempSum.hash {
		return "", "", "", nil, errors.New("临时modfile及sum须为当前源码清单的完整副本")
	}
	for _, temp := range []sourceSnapshot{tempMod, tempSum} {
		for _, source := range []sourceSnapshot{sourceMod, sourceSum} {
			if temp.exists && source.exists && os.SameFile(temp.info, source.info) {
				return "", "", "", nil, errors.New("临时模块副本不能与源码清单共用文件或硬链接")
			}
		}
	}
	return sdk, module, temporary, []sourceSnapshot{sourceMod, sourceSum}, nil
}

type limitedReportBuffer struct {
	bytes.Buffer
	overflow bool
}

func (b *limitedReportBuffer) Write(value []byte) (int, error) {
	if b.Len()+len(value) > reportOutputLimit {
		b.overflow = true
		return 0, errors.New("module report output limit")
	}
	return b.Buffer.Write(value)
}
func reportEnvironment() []string {
	result := []string{}
	for _, entry := range os.Environ() {
		key, _, _ := strings.Cut(entry, "=")
		if !strings.EqualFold(key, "GOWORK") && !strings.EqualFold(key, "GOTOOLCHAIN") {
			result = append(result, entry)
		}
	}
	return append(result, "GOWORK=off", "GOTOOLCHAIN=local")
}
func captureModuleCommand(ctx context.Context, cmd *exec.Cmd) ([]byte, error) {
	if ctx.Err() != nil {
		return nil, ctx.Err()
	}
	cmd.WaitDelay = time.Second
	var output, stderr limitedReportBuffer
	cmd.Stdout = &output
	cmd.Stderr = &stderr
	scope, err := newProcessScope(cmd)
	if err != nil {
		return nil, err
	}
	defer scope.close()
	if err = cmd.Start(); err != nil {
		return nil, errors.New("依赖检查未完成：无法启动已验证Go SDK")
	}
	if err = scope.attach(cmd); err != nil {
		_ = scope.kill(cmd)
		_ = cmd.Process.Kill()
		_ = cmd.Wait()
		return nil, err
	}
	done := make(chan error, 1)
	go func() { done <- cmd.Wait() }()
	select {
	case err = <-done:
		if cleanupErr := scope.kill(cmd); cleanupErr != nil {
			return nil, cleanupErr
		}
		if err != nil || output.overflow || stderr.overflow {
			return nil, errors.New("依赖检查未完成：Go查询失败或输出超限；未修改已确认版本")
		}
	case <-ctx.Done():
		if err = scope.kill(cmd); err != nil {
			_ = cmd.Process.Kill()
			return nil, err
		}
		select {
		case <-done:
		case <-time.After(2 * time.Second):
			return nil, errors.New("依赖检查超时；子进程回收仍未完成")
		}
		if errors.Is(ctx.Err(), context.Canceled) {
			return nil, errors.New("依赖检查已中止：已停止本次Go及其子进程")
		}
		return nil, errModuleReportTimeout
	}
	return output.Bytes(), nil
}

func executeModuleReport(ctx context.Context, sdk, module, modfile string, stderr io.Writer) ([]byte, error) {
	env := reportEnvironment()
	query := func(queryContext context.Context, direct bool) ([]byte, error) {
		cmd := exec.Command(sdk, "list", "-m", "-u", "-json", "-mod=readonly", "-modfile="+modfile, "all")
		cmd.Dir, cmd.Env = module, env
		if direct {
			// Go uses the last value for duplicate environment keys.
			cmd.Env = append(cmd.Env, "GOPROXY=direct")
		}
		return captureModuleCommand(queryContext, cmd)
	}
	deadline, _ := ctx.Deadline()
	budget := time.Until(deadline)
	// Keep short checks and explicit module-source policies on their original route.
	if budget < 4*time.Second {
		return query(ctx, false)
	}
	probe := exec.Command(sdk, "env", "GOPROXY")
	probe.Dir, probe.Env = module, env
	probeContext, stopProbe := context.WithTimeout(ctx, time.Second)
	proxy, err := captureModuleCommand(probeContext, probe)
	stopProbe()
	if err != nil || strings.TrimSpace(string(proxy)) != defaultModuleProxy {
		return query(ctx, false)
	}

	proxyContext, stopProxy := context.WithTimeout(ctx, min(8*time.Second, budget/3))
	output, err := query(proxyContext, false)
	stopProxy()
	if !errors.Is(err, errModuleReportTimeout) || ctx.Err() != nil {
		return output, err
	}
	fmt.Fprintln(stderr, "默认 Go 模块代理响应超时，使用剩余时间直接查询上游。")
	return query(ctx, true)
}
func formatModuleReport(raw []byte) (string, error) {
	decoder := json.NewDecoder(bytes.NewReader(raw))
	rows := map[string]string{}
	count := 0
	for {
		var item struct {
			Path, Version string
			Main          bool
			Update        *struct{ Path, Version string }
			Error         *struct{ Err string }
		}
		err := decoder.Decode(&item)
		if err == io.EOF {
			break
		}
		if err != nil {
			return "", errors.New("依赖检查未完成：Go报告不是有效JSON")
		}
		count++
		if item.Error != nil {
			return "", errors.New("依赖检查未完成：部分模块查询失败")
		}
		if item.Main || item.Update == nil {
			continue
		}
		if !reportField.MatchString(item.Path) || !reportField.MatchString(item.Version) || !reportField.MatchString(item.Update.Version) || item.Update.Path != "" && item.Update.Path != item.Path {
			return "", errors.New("依赖检查未完成：模块报告字段无效")
		}
		if _, exists := rows[item.Path]; exists {
			return "", errors.New("依赖检查未完成：模块报告含重复记录")
		}
		rows[item.Path] = item.Path + "\t" + item.Version + "\t" + item.Update.Version + "\n"
	}
	if count == 0 {
		return "", errors.New("依赖检查未完成：Go未返回模块报告")
	}
	paths := make([]string, 0, len(rows))
	for path := range rows {
		paths = append(paths, path)
	}
	sort.Strings(paths)
	var result strings.Builder
	for _, path := range paths {
		result.WriteString(rows[path])
	}
	return result.String(), nil
}
func runModuleReport(goBin, moduleDir, modfile string, seconds int, out, stderr io.Writer) int {
	fail := func(message string, code int) int { fmt.Fprintln(stderr, message); return code }
	if seconds < 1 || seconds > 300 {
		return fail("报告时限须为1—300秒", 2)
	}
	sdk, module, temporary, snapshots, err := validateReportPaths(goBin, moduleDir, modfile)
	if err != nil {
		return fail(err.Error(), 2)
	}
	signalContext, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	ctx, cancel := context.WithTimeout(signalContext, time.Duration(seconds)*time.Second)
	defer cancel()
	raw, queryErr := executeModuleReport(ctx, sdk, module, temporary, stderr)
	for _, before := range snapshots {
		if !unchanged(before) {
			return fail("依赖检查未完成：源码mod/sum已变化，请核对；未自动恢复或提交", 2)
		}
	}
	if queryErr != nil {
		return fail(queryErr.Error(), 3)
	}
	report, err := formatModuleReport(raw)
	if err != nil {
		return fail(err.Error(), 3)
	}
	fmt.Fprint(out, report)
	return 0
}
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/依赖版本/module_update.go" <<'JOBS_IM_FILE' || return 2
package main

import (
	"errors"
	"fmt"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strings"
	"time"
)

var updateVersion = regexp.MustCompile(`^v[0-9][A-Za-z0-9.+-]*$`)

func moduleUpdateEnvironment() []string {
	var env []string
	for _, entry := range reportEnvironment() {
		name, _, _ := strings.Cut(entry, "=")
		if !strings.EqualFold(name, "GOFLAGS") && !strings.EqualFold(name, "GOROOT") && !strings.EqualFold(name, "GOTELEMETRY") {
			env = append(env, entry)
		}
	}
	return append(env, "GOFLAGS=-buildvcs=false", "GOTELEMETRY=off")
}

func moduleUpdateTargets(path string) ([]string, map[string]string, error) {
	raw, err := os.ReadFile(path)
	if err != nil || len(raw) == 0 || len(raw) > reportOutputLimit {
		return nil, nil, errors.New("无法读取非空的业务依赖更新报告")
	}
	var args []string
	wanted := make(map[string]string)
	for _, line := range strings.Split(strings.TrimSpace(string(raw)), "\n") {
		row := strings.Split(strings.TrimSuffix(line, "\r"), "\t")
		if len(row) != 3 || !reportField.MatchString(row[0]) || !updateVersion.MatchString(row[1]) || !updateVersion.MatchString(row[2]) || wanted[row[0]] != "" {
			return nil, nil, errors.New("业务依赖更新报告行无效")
		}
		wanted[row[0]] = row[2]
		args = append(args, row[0]+"@"+row[2])
	}
	return args, wanted, nil
}

func moduleZipProgress(cache string, wanted map[string]string) (int, int64) {
	var ready int
	var transferred int64
	for module, version := range wanted {
		escaped := strings.Builder{}
		for _, ch := range module + "/@v/" + version {
			if ch >= 'A' && ch <= 'Z' {
				escaped.WriteByte('!')
				ch += 'a' - 'A'
			}
			escaped.WriteRune(ch)
		}
		path := filepath.Join(cache, "cache", "download", filepath.FromSlash(escaped.String())+".zip")
		if _, err := os.Stat(path + "hash"); err == nil {
			if file, err := os.Stat(path); err == nil && file.Size() > 0 {
				ready++
				continue
			}
		}
		parts, _ := filepath.Glob(path + "*.tmp")
		for _, partial := range parts {
			if file, err := os.Stat(partial); err == nil && file.Mode().IsRegular() {
				transferred += file.Size()
			}
		}
	}
	return ready, transferred
}

func runModuleDownload(cmd *exec.Cmd, wanted map[string]string, progress io.Writer) error {
	probe := exec.Command(cmd.Path, "env", "GOMODCACHE")
	probe.Dir, probe.Env = cmd.Dir, cmd.Env
	cache, err := probe.Output()
	cacheDir := strings.TrimSpace(string(cache))
	if err != nil || !filepath.IsAbs(cacheDir) {
		return cmd.Run()
	}
	if err := cmd.Start(); err != nil {
		return err
	}
	done := make(chan error, 1)
	go func() { done <- cmd.Wait() }()
	start := time.Now()
	ticker := time.NewTicker(4 * time.Second)
	defer ticker.Stop()
	for {
		select {
		case err := <-done:
			return err
		case <-ticker.C:
			ready, bytes := moduleZipProgress(cacheDir, wanted)
			fmt.Fprintf(progress, "后端依赖｜归档已缓存 %d/%d，下载中 %d 字节，已用 %d 秒\n",
				ready, len(wanted), bytes, int(time.Since(start).Seconds()))
		}
	}
}

func upgradeModuleReport(goBin, moduleDir, baseline, report string, out, errOut io.Writer) error {
	sdk, source, baseline, _, err := validateReportPaths(goBin, moduleDir, baseline)
	if err != nil {
		return err
	}
	pins, wanted, err := moduleUpdateTargets(report)
	if err != nil {
		return err
	}
	dir, err := os.MkdirTemp(filepath.Dir(baseline), "module-update-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(dir)
	candidate := filepath.Join(dir, "candidate.mod")
	for _, ext := range []string{".mod", ".sum"} {
		from := strings.TrimSuffix(baseline, ".mod") + ext
		raw, err := os.ReadFile(from)
		if os.IsNotExist(err) && ext == ".sum" {
			continue
		}
		if err != nil {
			return err
		}
		if err := os.WriteFile(strings.TrimSuffix(candidate, ".mod")+ext, raw, 0600); err != nil {
			return err
		}
	}
	run := func(output io.Writer, args ...string) error {
		cmd := exec.Command(sdk, args...)
		cmd.Dir, cmd.Env, cmd.Stdout, cmd.Stderr = source, moduleUpdateEnvironment(), output, errOut
		return cmd.Run()
	}
	fmt.Fprintln(out, "按报告更新后端 Go 模块，显示归档下载和校验进度。")
	download := exec.Command(sdk, append([]string{"get", "-modfile=" + candidate}, pins...)...)
	download.Dir, download.Env = source, moduleUpdateEnvironment()
	download.Stdout, download.Stderr = errOut, errOut
	if err := runModuleDownload(download, wanted, out); err != nil {
		return err
	}
	var selected limitedReportBuffer
	if err := run(&selected, "list", "-m", "-mod=readonly", "-modfile="+candidate, "-f", "{{.Path}} {{.Version}}{{if .Replace}} replaced{{end}}", "all"); err != nil {
		return err
	}
	for _, line := range strings.Split(selected.String(), "\n") {
		row := strings.Fields(line)
		if len(row) == 2 && wanted[row[0]] == row[1] {
			delete(wanted, row[0])
		}
	}
	if len(wanted) != 0 {
		return errors.New("候选未解析到报告指定版本")
	}
	if err := run(out, "test", "-count=1", "-mod=readonly", "-modfile="+candidate, "./..."); err != nil {
		return err
	}
	return publishModuleUpdate(sdk, source, baseline, candidate)
}

// Commit the pair under a single writer guard. Each rename is atomic. If the
// process is interrupted mid-commit, the retained guard carries the originals.
func publishModuleUpdate(goBin, moduleDir, baseline, candidate string) error {
	_, module, baseline, source, err := validateReportPaths(goBin, moduleDir, baseline)
	if err != nil {
		return err
	}
	candidate, err = filepath.Abs(candidate)
	if err != nil || filepath.Ext(candidate) != ".mod" || candidate == baseline {
		return errors.New("候选模块清单路径无效")
	}
	guard := filepath.Join(module, ".jobsim-module-update")
	if err := os.Mkdir(guard, 0700); err != nil {
		return fmt.Errorf("无法取得源码锁更新的独占目录 %s: %w", guard, err)
	}
	keepGuard := false
	defer func() {
		if !keepGuard {
			_ = os.RemoveAll(guard)
		}
	}()
	compiled := []string{candidate, strings.TrimSuffix(candidate, ".mod") + ".sum"}
	updated := make([]sourceSnapshot, len(source))
	for i, file := range source {
		next, err := snapshotFile(compiled[i], file.exists)
		if err != nil {
			return err
		}
		if !next.exists {
			continue
		}
		canonical, err := filepath.EvalSymlinks(compiled[i])
		if err != nil || withinDirectory(module, canonical) || file.exists && os.SameFile(next.info, file.info) {
			return errors.New("候选必须是模块外的普通独立文件")
		}
		if !unchanged(file) || !unchanged(next) {
			return errors.New("准备期间模块锁发生变化")
		}
		mode := os.FileMode(0644)
		if file.exists {
			mode = file.info.Mode().Perm()
			data, err := os.ReadFile(file.path)
			if err != nil {
				return err
			}
			if err := os.WriteFile(filepath.Join(guard, filepath.Base(file.path)+".old"), data, mode); err != nil {
				return err
			}
		}
		data, err := os.ReadFile(compiled[i])
		if err != nil {
			return err
		}
		newPath := filepath.Join(guard, filepath.Base(file.path)+".new")
		if err := os.WriteFile(newPath, data, mode); err != nil {
			return err
		}
		newFile, err := snapshotFile(newPath, true)
		if err != nil || newFile.hash != next.hash {
			return errors.New("候选模块锁发生变化")
		}
		updated[i] = newFile
	}
	for _, file := range source {
		if !unchanged(file) {
			return errors.New("源码依赖锁已被其他操作修改，保留现有文件")
		}
	}
	var committed []int
	for i, file := range source {
		if !updated[i].exists {
			continue
		}
		err := errors.New("源码依赖锁在发布期间发生变化")
		if unchanged(file) {
			err = os.Rename(updated[i].path, file.path)
		}
		if err == nil {
			committed = append(committed, i)
			continue
		}
		for j := len(committed) - 1; j >= 0; j-- {
			prior := committed[j]
			previous := source[prior]
			replaced := updated[prior]
			replaced.path = previous.path
			if !unchanged(replaced) {
				keepGuard = true
				continue
			}
			var restoreErr error
			if previous.exists {
				restoreErr = os.Rename(filepath.Join(guard, filepath.Base(previous.path)+".old"), previous.path)
			} else {
				restoreErr = os.Remove(previous.path)
			}
			keepGuard = keepGuard || restoreErr != nil
		}
		if keepGuard {
			return fmt.Errorf("发布未完成，恢复材料保留于 %s: %w", guard, err)
		}
		return err
	}
	return nil
}
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/依赖版本/process_unix.go" <<'JOBS_IM_FILE' || return 2
//go:build !windows

package main

import (
	"os/exec"
	"syscall"
)

type processScope struct{}

func newProcessScope(cmd *exec.Cmd) (*processScope, error) {
	cmd.SysProcAttr = &syscall.SysProcAttr{Setpgid: true}
	return &processScope{}, nil
}
func (*processScope) attach(_ *exec.Cmd) error { return nil }
func (*processScope) kill(cmd *exec.Cmd) error {
	if cmd.Process == nil {
		return nil
	}
	err := syscall.Kill(-cmd.Process.Pid, syscall.SIGKILL)
	if err == syscall.ESRCH {
		return nil
	}
	return err
}
func (*processScope) close() {}
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/依赖版本/process_windows.go" <<'JOBS_IM_FILE' || return 2
//go:build windows

package main

import (
	"errors"
	"os/exec"
	"syscall"
	"unsafe"
)

var (
	kernel32       = syscall.NewLazyDLL("kernel32.dll")
	createJob      = kernel32.NewProc("CreateJobObjectW")
	setJobInfo     = kernel32.NewProc("SetInformationJobObject")
	assignJob      = kernel32.NewProc("AssignProcessToJobObject")
	terminateJob   = kernel32.NewProc("TerminateJobObject")
	threadSnapshot = kernel32.NewProc("CreateToolhelp32Snapshot")
	threadFirst    = kernel32.NewProc("Thread32First")
	threadNext     = kernel32.NewProc("Thread32Next")
	openThread     = kernel32.NewProc("OpenThread")
	resumeThread   = kernel32.NewProc("ResumeThread")
)

type processScope struct{ job syscall.Handle }
type jobBasicLimits struct {
	ProcessTime, JobTime                 int64
	Flags                                uint32
	MinimumWorkingSet, MaximumWorkingSet uintptr
	ActiveProcesses                      uint32
	Affinity                             uintptr
	Priority, Scheduling                 uint32
}
type jobLimits struct {
	Basic                                                      jobBasicLimits
	IO                                                         [6]uint64
	ProcessMemory, JobMemory, PeakProcessMemory, PeakJobMemory uintptr
}
type threadEntry struct {
	Size, Usage, ID, Owner      uint32
	BasePriority, DeltaPriority int32
	Flags                       uint32
}

// 先以挂起态创建，再绑定独占Job；SDK不能抢在归属登记前派生进程。
func newProcessScope(cmd *exec.Cmd) (*processScope, error) {
	job, _, _ := createJob.Call(0, 0)
	if job == 0 {
		return nil, errors.New("无法创建本次依赖检查的Windows Job")
	}
	scope := &processScope{job: syscall.Handle(job)}
	limits := jobLimits{}
	limits.Basic.Flags = 0x2000 // KILL_ON_JOB_CLOSE
	ok, _, _ := setJobInfo.Call(job, 9, uintptr(unsafe.Pointer(&limits)), unsafe.Sizeof(limits))
	if ok == 0 {
		scope.close()
		return nil, errors.New("无法设置本次Windows Job回收边界")
	}
	cmd.SysProcAttr = &syscall.SysProcAttr{CreationFlags: 0x4 | 0x200} // CREATE_SUSPENDED | CREATE_NEW_PROCESS_GROUP
	return scope, nil
}
func (s *processScope) attach(cmd *exec.Cmd) error {
	handle, err := syscall.OpenProcess(0x100|0x1|0x1000, false, uint32(cmd.Process.Pid))
	if err != nil {
		return errors.New("无法核对本次Go检查进程")
	}
	defer syscall.CloseHandle(handle)
	ok, _, _ := assignJob.Call(uintptr(s.job), uintptr(handle))
	if ok == 0 {
		return errors.New("无法把本次Go检查绑定Windows Job")
	}
	snapshot, _, _ := threadSnapshot.Call(0x4, 0) // TH32CS_SNAPTHREAD
	if snapshot == ^uintptr(0) {
		return errors.New("无法定位本次挂起的Go检查线程")
	}
	defer syscall.CloseHandle(syscall.Handle(snapshot))
	entry := threadEntry{Size: uint32(unsafe.Sizeof(threadEntry{}))}
	ok, _, _ = threadFirst.Call(snapshot, uintptr(unsafe.Pointer(&entry)))
	resumed := false
	for ok != 0 {
		if entry.Owner == uint32(cmd.Process.Pid) {
			thread, _, _ := openThread.Call(0x2, 0, uintptr(entry.ID)) // THREAD_SUSPEND_RESUME
			if thread == 0 {
				return errors.New("无法打开本次Go检查线程")
			}
			count, _, _ := resumeThread.Call(thread)
			syscall.CloseHandle(syscall.Handle(thread))
			if uint32(count) == 0xffffffff {
				return errors.New("无法恢复本次Go检查线程")
			}
			resumed = true
		}
		entry.Size = uint32(unsafe.Sizeof(entry))
		ok, _, _ = threadNext.Call(snapshot, uintptr(unsafe.Pointer(&entry)))
	}
	if !resumed {
		return errors.New("未找到本次Go检查线程")
	}
	return nil
}
func (s *processScope) kill(_ *exec.Cmd) error {
	ok, _, _ := terminateJob.Call(uintptr(s.job), 1)
	if ok == 0 {
		return errors.New("本次Windows依赖检查进程树回收失败")
	}
	return nil
}
func (s *processScope) close() {
	if s.job != 0 {
		syscall.CloseHandle(s.job)
		s.job = 0
	}
}
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/地址二维码/LICENSE-go-qrcode.txt" <<'JOBS_IM_FILE' || return 2
Copyright (c) 2014 Tom Harwood

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in
all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
THE SOFTWARE.
JOBS_IM_FILE
    base64 -D > "$JOBSIM_ASSETS/地址二维码/Logo.png" <<'JOBS_IM_FILE' || return 2
iVBORw0KGgoAAAANSUhEUgAAAIAAAACACAYAAADDPmHLAAAABmJLR0QA/wD/AP+gvaeTAAAaNElEQVR4nO2deZwdVZXHv/f1687anZCQjayGbJBRQRYlqGxRURaRPYZEZBTBDUZH0cE/2s+oI6gwAoIsgzijAxhi2IZAJCSAbCEknaVDlk5Ctk5itu6kk053v3fP/PGWrqp3a6/XCdrn8+l+Xafuuefc8ztLVb2qauimbuqmbuqmbuqmbuqmfzhSR9qActDZCyQ9sC+jKjKMzQqjlHCMQE+gGqGvhh5o+iG0ChwWoVkp2rKaFoEWpdlLio0qy8anp6qdR3o95aT3fQBctViOV8IULXwUmIAwVjSjgEoRQEAA699IfjvPt/5tGH9ICRu1YiPCGoS3O1K88eKn1OauXms56H0XANcslo9k4FwlnCnCxwSGOgG1gYgZ/KCB4DG+EXgL4Q2tePXji1hUW6t02R2QML0vAmBanUxWWa5AmCYwIWw2e4HuVSGKfwfTs1sJc7Vm1sB2Xph1pWovp0+SoqM2AK5ZJhPRfE00lwuMjJS5Jl7w0h8nuJq08JwS/mfhcuZxFFeGoysARNTMpZwnipu0cAGC8s3OBEA0BU5SerSwXmkerKzgofmXqj2J+ywmHRUBcO1G6Zlp5isI30KYEBn0qHJJgW7idf59COFRleKuVy9XyxN0Xyw6sgEgombUcTmK20T4QJkP2jwzPsnjCp/xooQnMllufWu6WpeQJyPTEQuAmctlqmhuF+FkiOhch1yX9/t4ejqA36Xgx69NU42xnBmDujwArl0qY7Ip7kM4v+wl2Q3ELtATolUcEuHO3h38ZOGX1eF43g1PXRoAM5bLFWjuB46J5FwTLyaIocb7yMW0a70ovrJ4hloY3cPhqUsC4Np6Gaoz3C/CxRDNWbGca+KVB8RYrQJBEB5s7c13669ULdG8HY7KHgAz6uRSpXhIJJ/1hADdwCsHiGFbhZdcQnat18LMuuvU66EdHpJSZZtZRM1cLregmOUGvpgX3+ksx6f1x3NfAD1Wvuv4gDaU8MLqKV3/8Qgvf/ghuSVpWJxUlgrwrXXSo/kQD4owA0JkiIkXMpsDlWS38V2lJ8haO8c+kOnHt+rLdGk58QDI9/snJfftXLIlOWEQywJ6Anqc44HXsh1cXv8NtSMoDkEp0QCYWSfDgYUC40I7F3dnJdRXvcdH0JOkXb56YJPKcu6Kr6sNfjiEocQCYNoKGZLWLEA4IQlnRSiV5S3JbnOWSY/L+C1acd67NyR3BTGRAJi2Qoaks7wEnBh40SZe2KyJ49yE9ES2K/r6dyhh6qpvqvpg6HhT7ACYsUwGAwsLmV925xItWBKzy2WOxPV4rB9hR0pzXv231SpfgHwoVgBcv1gqD1XwIvDJooFui7DwCmPL3VfDtopE9JRx/eR5eUZjNq1OX3uj2mZGJxjFug7QmuYeDOCLyVli4QfgWR3o5azAoPjpcdvnoie0XTHXj+1HQDiuokOeOuV+6R0Hw8gBMKNObhDhetdFWBbv5yzP8WGcJaV6nE4MDWLUAEpw/ZastwwGhFMOtckjiESu5JEEZy6RM7RigQg9SuwyRT/BFp1USQ6kx218CLmy2OWQs4Nv3e78FOTW1TdX/MwIlg+FDoDrVkt1eysrRRiFw3DTwgq2l925HnJdYlcEPQo4ZzSs3AU7DpSuxx98KejSovXUNd+tXEBICt0C2lv5uRX8UGXRtA8LzzJfcd1OPZbx4K4nkl0B9LjaFUJP30qYPhnmXg3fOwP+1mJfP7YfcWxTNKJgI5BSKvXwxNukOiye6TCDZy6RM7LCDV1akoOA0VV63MYH1HPCQLh8Elw4HnrmPX/P25DVneODlHwQw3jGpCqytwM3EoICt4DPrpMeAw6wVIQTEnOuideVwRVCLqpdaZUr85dNgo8Nt/tUC3zmj7Btf54RAHwpKnfuz+2UlHxuzXcqnycgBa4AA5r5kahO8MNmTaLO9ZBL0i6vjPfTc2xvuGgcTDsRBvcx+/SNrWHAt5V8E/gASmXV/R/6hZy4/HvqoFmrnQIFwLTFcqwobortXBOvzCCGbRVeeoKMP2kwfHEynDsaKnyOsJ5YhRuQFh5BwS98jmpD3wz81Ft7jgK1gC8ull8JfKecIIZtFV5yidvlo6dXGj47Fq46EcYfE8Sj0HQYzn4E2rNWJRg+jf2+c8O8r5lM+vjV/+b/IIpvBbhmsQzTcEPUUhk4O2OCaBxfZj0ja+CS8XDpROjXw8+Tdnp6jT/4Pv3eRU4A+qmKzC3A9/3s8K0AV78jd6P5ZllKstv4rtLjBrqJl/87BZw6FL54Inx8ZPQvU77wOKzZ5QZ+qJLvBL+wfTidSU9Y+SO1xcsOzwpwxRIZRJavBnauiecjl2i/N/CSsqumKpftl0+C4/p6ec2fVv4tafCN/J6ZVPYW4JtetngGQEozA6FH2fu9RS6snkTs8pCbNAAunQCfG9t57u5FW/M3c4/wCJIn6t2BLOn3NiPNMq4VAT1zcq38oL7W/RZz7yUJX4pzcFSuPlycs0x6KhV8chR8YQJ8dJinh2y0YCukU/CJ49zHHM7A3ML9PBbAYvR7VxmB6kxlx5XAw272uAbA1Yvlo5LlQ2UB0WWOqHpC2+UiN6AXXDAWrpoEg0N8ydrcBgt3Qi8F53iAD/BCAxxowwZiwUZKPgOA78K37P4qUQKADP9ckungDawPKEdrv580AK6eBJ8ek8vgMLRoJ7SmIS3w6VH+42fbyn9i/d6yqM41IqDgY+N/2n7Sulur6kz2GAPg+sVS2ZThqqOt34fS4zY+/1mVgvNGw/QTgp+7W6k1C/O2wshj4cBuuHC0v8yWZnhnG0UjrRW8HOAXGCmtvgzcZLLJGABNmjNEqLE5F7OTw4IYGXQTL4Jdw/vC58fBJeOgJuS5e4HWNcGGwzB6EGzdFQx8yB385WyLALCPjJhkOqPhMkRuRilryAEuAaAzTC2qjQuiyxwFua7o9wo4dUjuNO6ckZCKePIuwItboF8/GFID7/0NLhkTTDar4alVZer3/jLDT/hxx8nvwhKnXW7HAFOLc0QEMTboCejpk4apo+HqiTCmn8tKA9KuVnhjD4wamNveFAJ8gFfeE3YeJCT4/kFhKvmm8ZKS8wkSANPflJq2LKdFBtFFzpid5QguYHQ1XDoOLjo+d50+Lr26HVK9YNSA3PamXXDxmHBzzK7niIGf85GcBZTcNlbintYMZytFusv7vY+cX9VIAVOOgysnwGlDnauKRq0Z+Ms2GDWok/feLrh4VLhLwHsOwcsbnYAaAPbaZ+FLCR8P8IuTn3nK9VL5zgOqw2pbSQAoOKno5CAgmngRQYwSXMf0hM+NgcvGw5BYN0jbacUe2Jm1g79pN1wY4RjiyVVCJpvfCJjdrlkfQSa/3Wf/cR2TAdvpYEkAaMUkNCUOL8yX2EGbyxxecta/J/bPZfvUUeHP3b1IS+707thj4FjLvJt2wwUjoumaU28Fwju7S/l0gu8HvNc+gZRkT8YvAESYpLzAwB2UqNls1GMYX6ly5+5XTYDx/Z2Wx6ctLbC8GYYPtPM374Xzh0cDf0kjrN9L+cEPMp+SDzvtswVArUhq2atMLEu/jyonMKwPfH4sXDgW+lU5l5AMvdwIlX1guOOi0Ja98Klh0KMi2ryzV1gXiiFbvYNCSvhEAx9BiRrntM8WAHULGUWK3qaMT6z0BwQd4NTBcPFYOGt49HN3P9rfBgv+BqMHlu7btg/OGQK9IoJ/qANeWKd9s7s0OKKA7x8UojjeaaOzBYxJDHSHXNDS3ycN546EK8bBmBqnucnSst2wR8zgNzbBWYNy9/BHpedWCwfb8huBspSiM+L2e5Mu0Yxx2mgLAJ2iBu2YMwKIUcaPrIZLxsIFY5I5d/eijIbnt+Z6/QBDZdmxH6YMgL4x280TK0zAJAC+33wGmfxmz4nfl+o1t6sDhWF2V2uqi4PjgO4i55xDAWcMhcvGwSmDu+alhQ3N0NAKI4417995AE7rD/17xtOzYS8s2+4Exw18iVDy/eezihe3U22DAJcAgOqu6PfHVMH5o3MZn+S5ux/N3wZ9q2GoS2vZ3QInVcPAmOADzFqe7/1+QJap31uHWfkabbsobm8BQnXBaD8QvTLerWqM7wcXjcl9bx71qDoK7T4Mr+/uvJRroj0tMLlPMgHZkYVnVkkJIMFLvmUjQfAB0Mr2HagtAJSmuhC0SfZ7BUyfADMmQlUXAg/wxg7oqPIGv+kQTOydO91MghZuEPYchGjghyz5BhlX8AXSKWWrb/YKYB3vBbqJ51E1BPjv1TC7AT5+HJw9HE4fkuwVPCe1ZuEvW2HkIOjlMa65FcZUed/EGZaeWG51CEYQw5X8TjkvfkkwuQWMhewVAFqKQRCk9HuAbhrf0gFz34O5G6G6CqYMg8+Mzh0AJnmev7YJ3muzX8c30YE2OC6V7OnmzhZ4bYOj/4MNrHDgxyz5js+MiO2V9LYAyAoHiscAATM+bKsojGluywXCcxtyN2CePSJ3/v/BQdHPBgR4YQsM7A+DfZ6UP9gGg4l2O5gXzVmhyVrBdwDZpf3eNF+KwpUJwFkBhBYncLFADyi38yA8tjr3M6Q3nDUid3fuRI++7aSdrfD2XhhhuKjjpNYOqMnCRJdTwagkwJyVJgDcwA8GsJdMMPA7+RWZVJPVZlsAiHCgHKU/TIXY3pILhEffhbH9cl/+fHZs7kKRG72yHdK9YESAbG7LQM/2XKVJmhZtFjbvdYLqdhtYQPADZX0wGQTSfXvustrsPAbYq+OAjjuwXnJu49fvg4Z9cP/SXDBcMA4uPD737D1ASzvM3wGjA2ZyewYqWuHkIcHGh6XZywqXUfO/LGvB9ukGfrCgCFXysfEOO58Ssl8IyrCWlDsoUft9qArhMsf6Jvj123DX23DaMDj3AzBoYHDwM1ngUO7BznLQgTb4yxrrAkxZamF2Ffg2vtrktNt2IvbcBWqHCPuKAFg+3XheweKV8U6gJaAereHNbfDoKhgQ8Lw9o6GtBU4vE/gAz9ZrDmdwB9+2cOePhe+USQx8QHSD0+6SM3HJ/YdsVxCtfJuNzoDwChaxz+1WNbyCq7HZnlhuJAItzXBmiGf8otDs5Z3GRj7YcwkKqx+8wRcPXYKAfwBoYbURKCewEBvEIEHitq+1A/YdclpvJxHYtzd34amctHaXUL9dW6t/APDt2R2o5AepIq66AKHk8bCSAEjBSieIRtADAuWX8WFbhXWuxman9XZq3Jc7pSw3zarTRRvB+ukFvomf/2UCP2jJLwmKzoAR1DKn7SUBkBUWGMu1Zb6iziggRg0gg55G2xltKQ0fAC/tzF0WLhd1ZHP9n7xNgTK1MNb2aY3yiOB78JVwqEdN75L/MVASAJ98hzqEXSWgh810j2AJ2yrc9PhVAIBBNVB3AHa3+Y+NQvPW6FwrCpPdxkzF5r8SGeNcwcAXAS28Vl9b+o+nSgKgtlZphPmBstkyxhVEl2AJ2ypMerb5VIAC9aqCNYdgb2uw8WFo9jLrPX/BsjtQyXcEhu0nREUozom8bLLf+H2cFl6MXK7BFcSwrcJPT5AKkF8P97wkzPyTZscB//FBaVuz8OZGh6d9AAkEvl92m4LC2XZscwqSSj1nWoMxAFJpnhchG6nfewRL2FbhpqewyH0Hc3fe+tFji4S6zcL6vTD9cc3Gff4yQejPyzRaOxxvAeBI9Xurn/O2bW24o7fxBRHGAHjpIrVNNPMCVQEIBaLr+AABVFyURXC7TxtYtFF4tq7TQY37hWn/m83drxeDtMAc26Vfx6dnpnaOLUe/lyI/v6GYA6XvBgCP18UL/FfBXq8+HKRch20VbsFiWrRXG9i8F+5dkH8Th0VZcyt8+U+avxbKdwR6fYOmsdkEmHUhUAqkfe3GwAgUFGAC38jPpn7ntg7XAKgYyFMi7EgCxLCtwqTHbdGN+8wgHmyDO+Zp2toLBtjnaW2Hr8/RzF0dLQjsB39m27zAt/MNcqagsPGDgY+oRQ1391nqtg7XAFh4jsoI/CEpEOP2e/PizBVAC9wzX9jZVJiQEjkQOjLC957J8thS7eYGIzW1wvzVAe/69QXfNN5rPgvf4XtTwCj0g15r8bwrTwl3i9DmVpKDgphIv3fJhm2GCvDYW7mDPi/wC9tZDT+ep/nVwuBB8PSKLO0Zy3xemRoafKvDnPtL+VLkG+drUT3bHvdai2cA/PVKtVngwVDl2rQP7Bha7XUJriCZJQg7mnMgFmjRBuHZOl0KSlHW7PiH3szy7/OyFO6H8KI/L7U+PuUTZM6ANgWMj20mP3Qmm5d/eGTN7YM8T3x978tNd/Az0RwqKg0BYtL93gk+kgN/Z36Jm/fAvQu0YR4wOt7B/+M7mu8/nSXjUQxWNAqrd3pladFA2xI8s9vLNoOMe7+36WqFitvcV5Ij3wB4dYbaLsJvwoIYqd/bFuG2OMH5mrXGfZI/6MvmD/pKnOE5n9XGZ1dqvvpohoMlF01z9MTSbAzwTeO91+oMCGO/L5lLUHBXw929t5pX0UmB7syXLLeJsCcIiKaACNzvA2RqQad10Vv3wj3zdf6gz7nf3/HO4Htjo+baP3SUfN18OANzV2ZdbQsPvn9gOkp6iR4XvzVVpuV2AlCgAFj0JbVHJPcvY4wgFnQ7A8Fpr8t4Z/SanCWIIVByMk8v0dRtMmWEt+OL9pXYACu2Cdf8voPt+ws74Pn6LPtbneMteowB7WWDiW8xyupPA99tPiXcXn9nv70EoMDP5rw9Q/1R4BkjiM6AcOHF7fdui27tcPDt2WD/yctIyVylNqzfJUz/XYaNe3KM2UtMV/46bfPs96agMNpWCr6ffxzBtKFnr0N3EZBCPZwliq+JsK/EVkdQYPk76X7f+enFd5/PGpiuoFhkGps00x/u4P9WaBZvcl788QLfZJv3Wp022fq961w2XVq0um75L4cG+o9hEOEhnFMeli+J4hGvgzxrhtmCpGC8n7PyAuYsdZEJ6PgwlcfLNisveL/3ts3KF185k23qrnW/qTa+FNqNQj+e+c516vcCvw0KfjG5rNHtFLQuQkDEvd+H76lSDKbY4BdtsKyvxL4wtpXaYO/3oebbUCWttxKSIj2f296HmxD+Guqo32asu+MDl3yT48UsIyVzedkQzPGR+72HDRH6feEzk0oxs/7ewa7/GsaNIgVA/ZWqPSNcLsIWa/YfNf3e4njXSuJig5lvtyFWv3c6y5okvraZdSmRm9fcU/MaESjWQ9n/9Fs5VSkWCPR1gl7MOj9n5QXMWeoiE9Dxf5f93rFPIfeuvbffN4hIsV7RsPIGtVhrzkc4GLXf49XvIzrYmkiRwS8uhmKG2tcVH/xI/d7qH61fqdxV8y/EoNjv6Ki/Ub1GlkuFzm8Ni8aCp+OLF3dK9otjsdgXXhJgBZmwT+IGc7yx34eyrdSGGP2+wF/Tprikflbpnb5hKJGXtKz8hpqn4PMi+ZcPBHD8P3y/9/GPlx9EWCvpzNTN9/WPfXdjYm/pqb9RvYDmcWM2gG1x5izN/wrFp+hEc+UJkKluMiVzhgTfhV9ce5AqYvbDu5XZ9NkNdw/0/aInCCX7Tk7FSX6Z5VryPWS8HG8OpijzuQEfTMbPhgRKPsC76Wz6vHcf6LOdhCixVzONu0tqKpXsBSpMiyjTf8aMlY0mG0JnfQBdiYAvLJHK1PkNd1fb3vARlxJrAWnFGRjBj9LvsTvLUCJL+r1Txm0uDxsilfwS28TGi9vv8/M8elAf/ETS4EOCLSAleooUCooNfLwXF5hP0YmhT/E85ooFvg+/U73HWr3sFrKC3Nrw2/6+d/ZEpcQCQFBTnAso7aVELIOdcomc35uyPoRM8GCKZdsehVy97r7+L1JGSqYF/EkqEE4H8va7HOy5Hvla9jll8nW0MMS+P0ZZdc7naV+Xg/+sksoPry0z+JBQBZi8jQ/qFDXRSj6+ZbU0S/1lQoGfRMm3zRnNNiXsA/nB2vv6P0AXUSIBoFOc2d3vA6zVy27hWVWR/tqae/o00oWUSAAI+oyShRX/7kLw/fglc0a3LZmSD2hZolPcuv6+fs9zBCiZg0DNmUDwRfs43lxJopVVc9Z7yHUZ+LJGwc/WDq35A7Uq3LNpCVLsC0En3CnDBN0YNYNcsz6ETDjwo9tm5cXo9+8J/GTE4OrfL6xVhQfMjhjFrgCa7JlKrOf/XVDyvfaVC3wLv7NCGeYzy2hEXhJJPTBiSN85C2tVpuSFfUeIYgeAEjUF6Drwg+opmTO6bTFKfjPwuGTUrxvur1kFhjc1HmFKIADkzM6MMHz6ON4sm2TJN8gZZBIDH3YrxVydZRYV1fMa7lZlej9ZMhTrGGDEHdKrr2SbEHL/YS8kkGHAVyKrNPJUCrVQtDoZkfNRTMnpLkPJt/B8wM8irFRK5kpWnlw3qObtI3lQF5ZiVYAaMqdqUQbwEyn5GngLxZNKy5Ora3uutaieB9w2uVb6ZjJt56LUJxA5ReAjQL8y9/udwFsKeSuLeiPd8/Biv0ewj2aKVQFO+EX2FlHy8wTBbwMWKNScCt3+dH1t3x3hLBI16Ydt47XSH0HUWAWjRBgFejSihoH0Q/KXv802NCG0ibBfwVZRbETLeyJqY4XSG1NUbHj3P5P7Lv5ooFgVQESmdG7kf4Xv980K5mrNk1qq5jbUqv3RLVKy+j9YC6x1G3F2raT3HG6ubmur6q0qVFVVuq1pX1u/w1vvVGV4jeTRT9ErgIia9MvsToRB+e08H8ensd/vBuYq9KxMTY95Dd8+ug+U/p4pcgWY8Csm5sAPXPI3IDwrqFlrM+nX308HSn/PFDkAlM5OCQD+KkRmqZR6ZvUPq96JYWc3lYmiHwMIjv4PCFmQN0UzK5vOzG64xf8VJd10ZClyAKSQKfnSfgjhJaXUrB5tFU/X1aqA7/DupqOBIgXAiDukl7RnX1Gaf+3oWzG/+yCum7qpm7qpm7qpm7qpm7qpm7qpm7rpfUH/Dy/I2kl1CuOtAAAAAElFTkSuQmCC
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/地址二维码/entry_images.go" <<'JOBS_IM_FILE' || return 2
// Created by Jobs on 2026年12月11日，星期五.

package main

import (
	"bytes"
	_ "embed"
	"encoding/base64"
	"fmt"
	"image"
	"image/draw"
	"image/png"
	"strings"

	qrcode "github.com/skip2/go-qrcode"
)

// Logo.png is the 128 px raster of Web/Public/Logo.svg.
//
//go:embed Logo.png
var entryLogoPNG []byte

func brandedEntryImages(c card) (string, []byte, error) {
	// The terminal keeps its original medium-correction matrix and dimensions.
	bitmap := c.Bitmap
	var badgeSize int
	if qr, err := qrcode.New(c.URL, qrcode.Highest); err == nil {
		bitmap = qr.Bitmap()
		badgeSize = min((len(bitmap)-8)/6, 7)
	}

	const scale = 8
	size := len(bitmap)
	var whiteArea image.Rectangle
	if badgeSize > 0 {
		// Reserve a centered, module-aligned white rim around the badge.
		rimStart := (size-badgeSize)/2 - 1
		whiteArea = image.Rect(rimStart, rimStart, size-rimStart, size-rimStart)
	}
	pixels := image.NewRGBA(image.Rect(0, 0, size*scale, size*scale))
	draw.Draw(pixels, pixels.Bounds(), image.White, image.Point{}, draw.Src)
	var svg strings.Builder
	fmt.Fprintf(&svg, `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" width="%d" height="%d" role="img" aria-label="访问二维码"><rect width="100%%" height="100%%" fill="white"/><path fill="black" shape-rendering="crispEdges" d="`, size, size, size*scale, size*scale)
	for y, row := range bitmap {
		for x, dark := range row {
			if dark && !image.Pt(x, y).In(whiteArea) {
				fmt.Fprintf(&svg, "M%d %dh1v1h-1z", x, y)
				module := image.Rect(x*scale, y*scale, (x+1)*scale, (y+1)*scale)
				draw.Draw(pixels, module, image.Black, image.Point{}, draw.Src)
			}
		}
	}
	svg.WriteString(`"/>`)
	if badgeSize > 0 {
		badgeStart := float64(size-badgeSize) / 2
		fmt.Fprintf(&svg, `<image data-logo="JobsIM" x="%.1f" y="%.1f" width="%d" height="%d" href="data:image/png;base64,%s"/>`, badgeStart, badgeStart, badgeSize, badgeSize, base64.StdEncoding.EncodeToString(entryLogoPNG))
		if err := drawEntryLogo(pixels, badgeSize*scale); err != nil {
			return "", nil, err
		}
	}
	svg.WriteString(`</svg>`)
	var raster bytes.Buffer
	if err := png.Encode(&raster, pixels); err != nil {
		return "", nil, err
	}
	return svg.String(), raster.Bytes(), nil
}

func drawEntryLogo(pixels *image.RGBA, size int) error {
	logo, err := png.Decode(bytes.NewReader(entryLogoPNG))
	if err != nil {
		return err
	}
	badge := image.NewRGBA(image.Rect(0, 0, size, size))
	bounds := logo.Bounds()
	for y := 0; y < size; y++ {
		for x := 0; x < size; x++ {
			badge.Set(x, y, logo.At(bounds.Min.X+x*bounds.Dx()/size, bounds.Min.Y+y*bounds.Dy()/size))
		}
	}
	start := (pixels.Bounds().Dx() - size) / 2
	draw.Draw(pixels, badge.Bounds().Add(image.Pt(start, start)), badge, image.Point{}, draw.Over)
	return nil
}
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/地址二维码/go.mod" <<'JOBS_IM_FILE' || return 2
module jobs.local/deployqr

go 1.24.0

require github.com/skip2/go-qrcode v0.0.0-20200617195104-da1b6568686e
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/地址二维码/go.sum" <<'JOBS_IM_FILE' || return 2
github.com/skip2/go-qrcode v0.0.0-20200617195104-da1b6568686e h1:MRM5ITcdelLK2j1vwZ3Je0FKVCfqOLp5zO6trqMLYs0=
github.com/skip2/go-qrcode v0.0.0-20200617195104-da1b6568686e/go.mod h1:XV66xRDqSt+GTGFMVlhk3ULuV0y9ZmzeVGR4mloJI3M=
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/地址二维码/main.go" <<'JOBS_IM_FILE' || return 2
// Deployment URL cards are generated locally; addresses never leave this process.
package main

import (
	"bytes"
	"encoding/base32"
	"encoding/json"
	"flag"
	"fmt"
	"html/template"
	"io"
	"net/url"
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"time"

	qrcode "github.com/skip2/go-qrcode"
)

type entries []string

func (e *entries) String() string     { return strings.Join(*e, ",") }
func (e *entries) Set(s string) error { *e = append(*e, s); return nil }

type card struct {
	Label, URL, SVG string
	Image           template.HTML
	Bitmap          [][]bool
}
type page struct {
	Title, Generated string
	Cards            []card
	Expired          bool
}

const pageHTML = `<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; img-src 'self' data:;"><title>{{.Title}}</title><style>body{font:16px system-ui,sans-serif;background:#eef2f7;color:#172236;margin:0;padding:24px}main{max-width:940px;margin:auto}h1{font-size:26px}.cards{display:flex;flex-wrap:wrap;gap:24px}.card{background:white;border:1px solid #d5dce5;border-radius:16px;padding:24px;flex:1 1 300px;min-width:0}.qr{background:#fff;max-width:360px;margin:auto}.qr svg{width:100%;height:auto;display:block}a{color:#0759bd;overflow-wrap:anywhere}textarea{width:100%;box-sizing:border-box;min-height:72px;padding:12px;font:14px monospace;margin:16px 0}small{color:#48566b}.notice{border-left:4px solid #c56c00;padding:12px;background:#fff5de}</style><main><h1>{{.Title}}</h1>{{if .Expired}}<p class="notice">此页二维码已失效。请使用当前部署结果中的最新扫码页，或从仍在运行的菜单选择「打开网页二维码」。</p>{{else}}<p class="notice">扫码打开对应入口，再按页面要求登录。二维码只包含下面的访问地址。临时地址仅在本次服务与隧道运行期间有效；重新部署后请使用新码。</p><div class="cards">{{range .Cards}}<section class="card"><h2>{{.Label}}</h2><div class="qr">{{.Image}}</div><textarea readonly aria-label="{{.Label}}完整地址">{{.URL}}</textarea><a href="{{.URL}}" rel="noreferrer">打开{{.Label}}</a> · <a href="{{.SVG}}" download>保存二维码 SVG</a></section>{{end}}</div>{{end}}<p><small>生成时间：{{.Generated}}。地址与二维码生成成功不代表公网验收通过；请用手机实际验证登录、写入与刷新重读。</small></p></main></html>`

// Reject credential-bearing or wildcard addresses before displaying or encoding anything.
func parseCard(raw string) (card, error) {
	label, address, ok := strings.Cut(raw, "|")
	if !ok || strings.TrimSpace(label) == "" || strings.ContainsAny(raw, "\r\n\t\x1b") {
		return card{}, fmt.Errorf("入口必须为 标题|完整HTTP地址，不能含控制字符")
	}
	u, err := url.Parse(address)
	if err != nil || (u.Scheme != "http" && u.Scheme != "https") || u.Hostname() == "" || u.Opaque != "" {
		return card{}, fmt.Errorf("入口必须为完整HTTP或HTTPS地址")
	}
	if u.User != nil {
		return card{}, fmt.Errorf("入口不能含账户凭据")
	}
	query, err := url.ParseQuery(u.RawQuery)
	if err != nil {
		return card{}, fmt.Errorf("入口查询参数无效")
	}
	fragment, _ := url.ParseQuery(u.Fragment)
	for _, fields := range []url.Values{query, fragment} {
		for key := range fields {
			switch strings.ToLower(key) {
			case "token", "access_token", "refresh_token", "password", "passwd", "secret", "api_key", "apikey", "authorization", "credential", "session", "sessionid", "code", "signature", "sig":
				return card{}, fmt.Errorf("入口不能含认证或签名参数")
			}
		}
	}
	if u.Hostname() == "0.0.0.0" || u.Hostname() == "::" {
		return card{}, fmt.Errorf("监听通配地址不能作为访问入口")
	}
	qr, err := qrcode.New(address, qrcode.Medium)
	if err != nil {
		return card{}, fmt.Errorf("二维码内容过长或无法编码")
	}
	return card{Label: label, URL: address, Bitmap: qr.Bitmap()}, nil
}

// Only owned ordinary output files may be atomically replaced.
func writeOutput(dir, name string, data []byte) error {
	destination := filepath.Join(dir, name)
	if st, err := os.Lstat(destination); err == nil && !st.Mode().IsRegular() {
		return fmt.Errorf("拒绝替换非普通输出文件")
	} else if err != nil && !os.IsNotExist(err) {
		return err
	}
	tmp, err := os.CreateTemp(dir, ".qr-*")
	if err != nil {
		return err
	}
	defer os.Remove(tmp.Name())
	if _, err = tmp.Write(data); err != nil {
		tmp.Close()
		return err
	}
	if err = tmp.Close(); err != nil {
		return err
	}
	return os.Rename(tmp.Name(), destination)
}

func terminalCard(out io.Writer, c card, width, height int, ansi, matrixOnly bool) {
	// A deployment summary already lists all addresses when no terminal matrix can be shown.
	if matrixOnly && width == 0 {
		return
	}
	if ansi {
		fmt.Fprintf(out, "\n\x1b[1;31m%s\x1b[0m\n\x1b[32;4m%s\x1b[0m\n", c.Label, c.URL)
	} else {
		fmt.Fprintf(out, "\n%s\n%s\n", c.Label, c.URL)
	}
	if width == 0 {
		return
	}
	if err := terminalBitmap(out, c.Bitmap, width, height, ansi, terminalCardQR); err != nil {
		fmt.Fprintf(out, "%s。放大终端后可从运行菜单重新显示。\n", err)
	}
}

type terminalQRMode uint8

const (
	terminalAuthenticatorQR terminalQRMode = iota
	terminalCardQR
	terminalInlineQR
)

// Use background-filled square modules at full size or pack two module rows per character.
func terminalBitmap(out io.Writer, bitmap [][]bool, width, height int, ansi bool, mode terminalQRMode) error {
	size := len(bitmap)
	describe := mode == terminalCardQR
	inlineEntry := mode == terminalInlineQR
	compactPadding, fullPadding := 1, 1
	if mode != terminalAuthenticatorQR {
		compactPadding, fullPadding = 5, 6
	}
	if inlineEntry {
		compactPadding = 4
	}
	columns, rows := size+2, (size+1)/2+compactPadding
	fullWidth := width >= 2*size+2
	fullFits := fullWidth && (height == 0 || height >= size+fullPadding)
	compactFits := width >= columns && (height == 0 || height >= rows)
	if !compactFits && !(inlineEntry && fullWidth) {
		return fmt.Errorf("显示二维码至少需要 %d 列 × %d 行", columns, rows)
	}
	var rendered strings.Builder
	if ansi && (fullFits || (inlineEntry && !compactFits && fullWidth)) {
		if describe {
			fmt.Fprintln(&rendered, "终端二维码（黑白方格）：")
		}
		darkCell, lightCell := "\x1b[40m  ", "\x1b[47m  "
		if inlineEntry {
			// Full cells preserve finder geometry across fonts and survive scrollback whitespace trimming.
			darkCell, lightCell = "\x1b[30;40m██", "\x1b[37;47m██"
		}
		for _, row := range bitmap {
			for _, dark := range row {
				if dark {
					rendered.WriteString(darkCell)
				} else {
					rendered.WriteString(lightCell)
				}
			}
			rendered.WriteString("\x1b[0m\n")
		}
		_, err := io.WriteString(out, rendered.String())
		return err
	}
	cells := [4]string{" ", "▀", "▄", "█"}
	if ansi {
		// Use cell backgrounds for solid modules so font line spacing cannot split them.
		cells = [4]string{"\x1b[47m ", "\x1b[30;47m▀", "\x1b[30;47m▄", "\x1b[40m "}
		if inlineEntry {
			// Mix light/dark with the same lower-half glyph edge to avoid gaps on Apple Terminal.
			cells = [4]string{"\x1b[37;47m█", "\x1b[37;40m▄", "\x1b[30;47m▄", "\x1b[30;40m█"}
		}
		if describe {
			fmt.Fprintln(&rendered, "终端二维码（紧凑黑白方格）：")
		}
	} else if describe {
		fmt.Fprintln(&rendered, "终端二维码（字符显示；颜色由终端主题决定）：")
	}
	for y := 0; y < size; y += 2 {
		for x := range bitmap[y] {
			pattern := 0
			if bitmap[y][x] {
				pattern += 1
			}
			if y+1 < size && bitmap[y+1][x] {
				pattern += 2
			}
			rendered.WriteString(cells[pattern])
		}
		if ansi {
			rendered.WriteString("\x1b[0m")
		}
		rendered.WriteByte('\n')
	}
	_, err := io.WriteString(out, rendered.String())
	return err
}

var authenticatorUsername = regexp.MustCompile(`^[A-Za-z0-9_]{3,32}$`)

// Read the checked private deployment receipt from stdin. The URI stays in memory.
func renderAuthenticatorQR(input io.Reader, out io.Writer, width, height int, ansi bool) error {
	const maxReceiptBytes = 4096
	var enrollment struct {
		Username string `json:"username"`
		Secret   string `json:"totpSecret"`
	}
	raw, err := io.ReadAll(io.LimitReader(input, maxReceiptBytes+1))
	if err != nil || len(raw) > maxReceiptBytes || json.Unmarshal(raw, &enrollment) != nil || !authenticatorUsername.MatchString(enrollment.Username) {
		return fmt.Errorf("验证器绑定资料无效")
	}
	encoding := base32.StdEncoding.WithPadding(base32.NoPadding)
	seed, err := encoding.DecodeString(enrollment.Secret)
	if err != nil || len(seed) != 20 || encoding.EncodeToString(seed) != enrollment.Secret {
		return fmt.Errorf("验证器绑定密钥无效")
	}
	const issuer = "JobsIM"
	// TOTP defaults to SHA-1, six digits and 30 seconds. Omit default parameters
	// so the same enrollment fits a smaller matrix in shorter terminal windows.
	query := url.Values{
		"secret": {enrollment.Secret},
		"issuer": {issuer},
	}
	address := url.URL{Scheme: "otpauth", Host: "totp", Path: "/" + issuer + ":" + enrollment.Username, RawQuery: query.Encode()}
	qr, err := qrcode.New(address.String(), qrcode.Medium)
	if err != nil {
		return fmt.Errorf("验证器绑定二维码无法编码")
	}
	return terminalBitmap(out, qr.Bitmap(), width, height, ansi, terminalAuthenticatorQR)
}

func run(args []string, input io.Reader, out io.Writer) error {
	fs := flag.NewFlagSet("deployqr", flag.ContinueOnError)
	fs.SetOutput(io.Discard)
	var values entries
	dir := fs.String("output-dir", "", "本次运行独占的输出目录")
	title := fs.String("title", "部署访问入口", "页面标题")
	width := fs.Int("terminal-width", 0, "终端列数；0不绘制终端二维码")
	height := fs.Int("terminal-height", 0, "终端行数；0不限制高度")
	ansi := fs.Bool("ansi", false, "终端允许黑白ANSI二维码")
	expire := fs.Bool("expire", false, "将本次页面标记失效")
	authenticator := fs.Bool("authenticator", false, "从标准输入读取绑定资料，仅绘制终端二维码")
	terminalEntry := fs.String("terminal-entry", "", "仅绘制指定 HTTPS 入口的黑白方格二维码")
	matrixOnly := fs.Bool("matrix-only", false, "融入已有部署结果，在终端逐项显示用途、完整地址和二维码")
	terminalCardFiles := fs.Bool("terminal-card-files", false, "为部署入口分别保存终端二维码，不输出重复标题和地址")
	fs.Var(&values, "entry", "入口标题|完整URL，可重复")
	if err := fs.Parse(args); err != nil {
		return fmt.Errorf("二维码参数无效")
	}
	_, noColor := os.LookupEnv("NO_COLOR")
	showColor := *ansi && !noColor && os.Getenv("TERM") != "dumb"
	if *terminalEntry != "" {
		valid := fs.NArg() == 0 && showColor && *width > 0 && *height > 0 && strings.HasPrefix(*terminalEntry, "https://")
		fs.Visit(func(f *flag.Flag) {
			switch f.Name {
			case "terminal-entry", "terminal-width", "terminal-height", "ansi":
			default:
				valid = false
			}
		})
		if !valid {
			return fmt.Errorf("访问二维码需要完整 HTTPS 入口和支持颜色的终端尺寸")
		}
		entry, err := parseCard("访问入口|" + *terminalEntry)
		if err != nil {
			return err
		}
		return terminalBitmap(out, entry.Bitmap, *width, *height, showColor, terminalInlineQR)
	}
	if *authenticator {
		valid := fs.NArg() == 0 && *width > 0 && *height >= 0
		fs.Visit(func(f *flag.Flag) {
			switch f.Name {
			case "authenticator", "terminal-width", "terminal-height", "ansi":
			default:
				valid = false
			}
		})
		if !valid {
			return fmt.Errorf("验证器二维码只支持终端绘制参数")
		}
		return renderAuthenticatorQR(input, out, *width, *height, showColor)
	}
	if *dir == "" || fs.NArg() != 0 || *width < 0 || *height < 0 || (!*expire && len(values) == 0) {
		return fmt.Errorf("需要 --output-dir 和至少一个 --entry")
	}
	var cards []card
	for _, raw := range values {
		c, err := parseCard(raw)
		if err != nil {
			return err
		}
		cards = append(cards, c)
	}
	// Validate before writing; do not follow a symlink output directory.
	if st, err := os.Lstat(*dir); err == nil && (!st.IsDir() || st.Mode()&os.ModeSymlink != 0) {
		return fmt.Errorf("二维码目录不能为符号链接或文件")
	} else if err != nil && !os.IsNotExist(err) {
		return err
	}
	if err := os.MkdirAll(*dir, 0700); err != nil {
		return err
	}
	for i := range cards {
		cards[i].SVG = fmt.Sprintf("%02d.svg", i+1)
		svg, raster, err := brandedEntryImages(cards[i])
		if err != nil {
			return err
		}
		cards[i].Image = template.HTML(svg)
		if err := writeOutput(*dir, cards[i].SVG, []byte(svg)); err != nil {
			return err
		}
		if err := writeOutput(*dir, fmt.Sprintf("%02d.png", i+1), raster); err != nil {
			return err
		}
		if *terminalCardFiles {
			var matrix bytes.Buffer
			if *width > 0 {
				if err := terminalBitmap(&matrix, cards[i].Bitmap, *width, *height, showColor, terminalCardQR); err != nil {
					fmt.Fprintf(&matrix, "%s。放大终端后可从运行菜单重新显示。\n", err)
				}
			}
			if err := writeOutput(*dir, fmt.Sprintf("%02d-terminal.txt", i+1), matrix.Bytes()); err != nil {
				return err
			}
		}
	}
	t, err := template.New("page").Parse(pageHTML)
	if err != nil {
		return err
	}
	var b bytes.Buffer
	if err := t.Execute(&b, page{Title: *title, Generated: time.Now().Format(time.RFC3339), Cards: cards, Expired: *expire}); err != nil {
		return err
	}
	if err := writeOutput(*dir, "index.html", b.Bytes()); err != nil {
		return err
	}
	if !*expire {
		// Keep the primary (first) address visible above the prompt when multiple cards scroll.
		const heading = "━━━━━━━━━━ 部署结果 ━━━━━━━━━━"
		if !*matrixOnly && !*terminalCardFiles {
			if showColor {
				fmt.Fprintf(out, "\n\x1b[1;31m%s\x1b[0m\n", heading)
			} else {
				fmt.Fprintln(out, "\n"+heading)
			}
		}
		if !*terminalCardFiles {
			for i := len(cards) - 1; i >= 0; i-- {
				terminalCard(out, cards[i], *width, *height, showColor, *matrixOnly)
			}
		}
		abs, _ := filepath.Abs(filepath.Join(*dir, "index.html"))
		fmt.Fprintf(out, "\n本地二维码备份：\n%s\n", abs)
	}
	return nil
}
func main() {
	if err := run(os.Args[1:], os.Stdin, os.Stdout); err != nil {
		fmt.Fprintln(os.Stderr, "二维码未生成：", err)
		os.Exit(1)
	}
}
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/数据库数据归零/reset.sql" <<'JOBS_IM_FILE' || return 2
\set ON_ERROR_STOP on
BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';
SELECT
    set_config('jobsim_reset.role', :'reset_role', true),
    set_config('jobsim_reset.deployment', :'reset_deployment', true),
    set_config('jobsim_reset.data', :'reset_data_dir', true),
    set_config('jobsim_reset.windows', :'reset_windows', true),
    set_config('jobsim_reset.apply', :'reset_apply', true)
\gset

DO $reset$
DECLARE
    target_role text := current_setting('jobsim_reset.role');
    expected_deployment text := current_setting('jobsim_reset.deployment');
    expected_data text := current_setting('jobsim_reset.data');
    actual_data text := current_setting('data_directory');
    schemas text[];
    schema_name text;
    actual_deployment text;
    owner_schema text;
    reset_revision bigint;
    target_oids oid[];
    qualified_tables text;
BEGIN
    IF current_setting('jobsim_reset.windows') = '1' THEN
        expected_data := lower(replace(expected_data, chr(92), '/'));
        actual_data := lower(replace(actual_data, chr(92), '/'));
    END IF;
    IF actual_data <> expected_data OR
        target_role NOT IN ('identity', 'directory', 'conversation', 'message', 'media', 'control', 'sync') OR
        current_database() <> 'jobsim_' || target_role OR
        NOT EXISTS (
            SELECT 1 FROM pg_database
            WHERE datname = current_database() AND pg_get_userbyid(datdba) = current_database()
        )
    THEN
        RAISE EXCEPTION '数据库名称、物理目录或归属不符';
    END IF;

    schemas := CASE target_role WHEN 'identity' THEN ARRAY['auth', 'governance'] ELSE ARRAY[target_role] END;
    FOREACH schema_name IN ARRAY schemas LOOP
        EXECUTE format('SELECT deployment_id FROM %I.instance WHERE singleton', schema_name) INTO STRICT actual_deployment;
        IF actual_deployment <> expected_deployment THEN
            RAISE EXCEPTION '域 % 的部署身份不符', schema_name;
        END IF;
        IF schema_name IN ('auth', 'directory', 'conversation', 'message', 'sync') THEN
            owner_schema := schema_name;
            IF (SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
                WHERE n.nspname = owner_schema AND c.relkind = 'r'
                  AND c.relname IN ('sync_clock', 'sync_outbox', 'sync_publication')
                  AND pg_get_userbyid(c.relowner) = current_database()) <> 3 THEN
                RAISE EXCEPTION '域 % 的同步表缺失或归属不符', owner_schema;
            END IF;
            EXECUTE format('SELECT revision FROM %I.sync_clock WHERE singleton', owner_schema) INTO STRICT reset_revision;
        END IF;
    END LOOP;

    -- Preserve migration identity, configuration, and monotonic/recovery metadata.
    SELECT array_agg(c.oid), string_agg(format('ONLY %I.%I', n.nspname, c.relname), ', ' ORDER BY n.nspname, c.relname)
    INTO target_oids, qualified_tables
    FROM pg_class AS c JOIN pg_namespace AS n ON n.oid = c.relnamespace
    WHERE n.nspname = ANY(schemas)
      AND c.relkind IN ('r', 'p')
      AND c.relname NOT IN (
          'instance', 'capabilities', 'sync_clock', 'sync_publication', 'owner_import',
          'lifecycle_clock', 'retention_activation', 'identity_reservations',
          'account_erasure_floors', 'retention_floors', 'draft_floors'
      );
    IF target_oids IS NULL OR EXISTS (
        SELECT 1 FROM pg_class
        WHERE oid = ANY(target_oids) AND pg_get_userbyid(relowner) <> current_database()
    ) OR EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE contype = 'f' AND confrelid = ANY(target_oids) AND NOT (conrelid = ANY(target_oids))
    ) OR EXISTS (
        SELECT 1 FROM pg_inherits WHERE inhparent = ANY(target_oids) AND NOT (inhrelid = ANY(target_oids))
    ) THEN
        RAISE EXCEPTION '业务表缺失、归属不符或存在范围外依赖';
    END IF;

    IF current_setting('jobsim_reset.apply') = '1' THEN
        EXECUTE 'TRUNCATE TABLE ' || qualified_tables || ' RESTART IDENTITY RESTRICT';
        IF owner_schema IS NOT NULL THEN
            -- Reset can run before the new server has migrated a previous deployment.
            EXECUTE format('ALTER TABLE %I.sync_clock ADD COLUMN IF NOT EXISTS reset_revision bigint
                NOT NULL DEFAULT 0 CHECK (reset_revision BETWEEN 0 AND revision)', owner_schema);
            EXECUTE format('UPDATE %I.sync_clock SET reset_revision = revision WHERE singleton RETURNING revision',
                           owner_schema) INTO STRICT reset_revision;
            EXECUTE format('INSERT INTO %I.sync_publication(singleton, revision) VALUES (true, $1)
                ON CONFLICT (singleton) DO UPDATE SET revision = EXCLUDED.revision', owner_schema) USING reset_revision;
        END IF;
    END IF;
END;
$reset$;
COMMIT;
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/移动端联调/mobile.mjs" <<'JOBS_IM_FILE' || return 2
// Created by Jobs on 2026年12月25日，星期五.
// 三个手动构建入口共享一份公开资料。真机传输不参与构建就绪判定。
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { createHash, randomBytes, X509Certificate } from 'node:crypto';
import { execFileSync } from 'node:child_process';

const address = '部署地址.json';
const certificate = '信任证书.crt';
const marker = '.jobsim-mobile-v1';
const sha = bytes => createHash('sha256').update(bytes).digest('hex');
const stat = file => fs.lstatSync(file, { throwIfNoEntry: false });
const owned = info => !process.getuid || info.uid === process.getuid();

function check(condition, message) {
    if (!condition) throw new Error(message);
}

function directory(dir) {
    const info = stat(dir);
    check(info?.isDirectory() && owned(info), '请检查目录及归属 ' + dir);
}

function read(file) {
    const info = stat(file);
    check(info?.isFile() && owned(info) && info.size > 0 && info.size <= 65535, '文件无效 ' + file);
    return fs.readFileSync(file);
}

function receipt(state) {
    const { mode, deploymentId, url } = JSON.parse(read(path.join(state, 'frontend-build.json')));
    check(['online', 'debug'].includes(mode) && /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(deploymentId),
        '构建收据模式或实例身份无效。');
    check(typeof url === 'string' && /^https:\/\/[a-zA-Z0-9.-]+:[1-9]\d{0,4}$/.test(url) &&
        new URL(url).hostname, '构建收据缺少有效 HTTPS 地址或端口。');
    return { mode, deploymentId, url };
}

// 只重新生成白名单字段，穿透模式保留已验真的局域网 origin。
function publicFiles(state, build, target) {
    const connection = JSON.parse(read(path.join(state, 'connection.json')));
    check(connection.deploymentId === build.deploymentId, '连接描述和构建收据属于不同实例。');
    const files = new Map();
    const descriptor = { ...build, name: 'JobsIM', protocolVersion: '1' };
    if (build.mode === 'debug') {
        const host = new URL(build.url).hostname;
        check(target === build.url && target.startsWith('https://' + host + ':') &&
            /^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)/.test(host) &&
            /^\d+\.\d+\.\d+\.\d+$/.test(host), '本轮局域网地址与构建收据不符。');
        const tunnel = connection.tlsTrust === 'system' && connection.originCaSha256;
        check(tunnel ? !connection.originURL || connection.originURL === target : connection.url === target,
            '局域网地址与连接描述不符。');
        directory(path.join(state, 'TLS'));
        const pem = read(path.join(state, 'TLS', 'ca.crt'));
        const ca = new X509Certificate(pem);
        const fingerprint = tunnel || connection.caSha256;
        check(ca.ca && Date.parse(ca.validFrom) <= Date.now() && Date.now() <= Date.parse(ca.validTo) &&
            ca.toString().trim() === pem.toString().replaceAll('\r\n', '\n').trim() &&
            ca.fingerprint256 === fingerprint?.toUpperCase(), '须提供有效、指纹匹配的单张公开 CA。');
        descriptor.caSha256 = ca.fingerprint256;
        files.set(certificate, pem);
    } else {
        check(target === 'online' && new URL(connection.url).origin === new URL(build.url).origin,
            '正式地址与构建收据不符。');
        descriptor.tlsTrust = 'system';
    }
    files.set(address, Buffer.from(JSON.stringify(descriptor) + '\n'));
    return files;
}

function manifest(files) {
    return JSON.stringify(Object.fromEntries([...files].map(([name, bytes]) => [name, sha(bytes)]))) + '\n';
}

// 只有完整、未被改动的既有交付目录才允许轮换或撤回。
function inspect(dir) {
    directory(dir);
    const names = fs.readdirSync(dir);
    const files = new Map();
    for (const name of [certificate, address]) {
        if (names.includes(name)) files.set(name, read(path.join(dir, name)));
    }
    check(files.has(address) && names.length === files.size + 1 &&
        read(path.join(dir, marker)).toString() === manifest(files), '移动端资料被改动，已保留原目录 ' + dir);
    return files;
}

function withdraw(dir, expected) {
    check(manifest(inspect(dir)) === manifest(expected), '资料已变化，取消清理。');
    for (const name of [...expected.keys(), marker]) fs.unlinkSync(path.join(dir, name));
    fs.rmdirSync(dir);
}

function publish(dir, files) {
    const previous = stat(dir) && inspect(dir);
    if (previous && manifest(previous) === manifest(files)) return;
    const pending = fs.mkdtempSync(dir + '.new-');
    const backup = pending + '.previous';
    try {
        for (const [name, bytes] of [...files, [marker, manifest(files)]]) {
            fs.writeFileSync(path.join(pending, name), bytes, { flag: 'wx', mode: 0o600 });
        }
        check(manifest(inspect(pending)) === manifest(files), '移动端构建资料回读失败。');
        if (previous) fs.renameSync(dir, backup);
        fs.renameSync(pending, dir);
    } catch (error) {
        if (stat(backup) && !stat(dir)) fs.renameSync(backup, dir);
        if (stat(pending)) {
            for (const name of [...files.keys(), marker]) fs.rmSync(path.join(pending, name), { force: true });
            fs.rmdirSync(pending);
        }
        throw error;
    }
    if (previous) withdraw(backup, previous);
}

function transfer(platform, files) {
    const android = platform === 'android';
    const tool = android ? 'adb' : 'hdc';
    const label = android ? 'Android' : '鸿蒙';
    const run = (...args) => execFileSync(tool, args, {
        timeout: 8000, killSignal: 'SIGKILL', windowsHide: true, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe']
    }).trim();
    const listing = android ? run('devices') : run('list', 'targets');
    const targets = listing.split(/\r?\n/).map(line => line.trim().split(/\s+/))
        .filter(([id, status]) => android ? status === 'device' : !status && id !== 'Empty' && id !== '[Empty]')
        .map(([id]) => id);
    if (targets.length !== 1 || !/^[a-z0-9][a-z0-9._:-]*$/i.test(targets[0])) {
        console.log(label + ' 直传跳过，请仅连接一台已授权设备，或手动导入。');
        return;
    }
    const device = (...args) => run(android ? '-s' : '-t', targets[0], ...args);
    const parent = android ? '/sdcard/Download' : '/storage/media/100/local/files/Docs';
    const remote = parent + '/JobsIM-' + randomBytes(6).toString('hex');
    const work = fs.mkdtempSync(path.join(os.tmpdir(), 'JobsIM-mobile-'));
    try {
        device('shell', 'mkdir', remote);
        for (const [name, bytes] of files) {
            const source = path.join(work, name);
            const copy = path.join(work, 'verified-' + name);
            fs.writeFileSync(source, bytes, { flag: 'wx', mode: 0o600 });
            const target = remote + '/' + name;
            if (android) {
                device('push', source, target);
                device('pull', target, copy);
            } else {
                device('file', 'send', source, target);
                device('file', 'recv', target, copy);
            }
            check(read(copy).equals(bytes), '设备回读不符。');
        }
        console.log(label + ' 已交付并核验 ' + [...files.keys()].reverse().join(' 和 ') + '，目录 ' + remote);
    } finally {
        fs.rmSync(work, { recursive: true, force: true });
    }
}

function main([action, repo, state, target]) {
    check(['prepare', 'send', 'clear'].includes(action) && path.isAbsolute(repo) && path.isAbsolute(state),
        '移动端联调须由本期部署入口调用。');
    directory(repo);
    directory(state);
    const local = path.join(repo, '.jobsim-local');
    const dir = path.join(local, 'mobile');
    if (action === 'clear' && !stat(local)) return;
    const build = receipt(state);
    if (action === 'prepare') {
        const files = publicFiles(state, build, target);
        if (!stat(local)) fs.mkdirSync(local, { mode: 0o700 });
        directory(local);
        // MacOS 默认调试实例另有身份引用，避免显式实例覆盖后导致三端指向不同。
        const ref = path.join(local, 'instance.ref');
        if (build.mode === 'debug' && stat(ref)) {
            const [version, key, id, uid, ...extra] = read(ref).toString().trimEnd().split(/\r?\n/);
            check(version === 'JobsIM-instance-ref-v1' && /^[0-9a-f]{16}$/.test(key) &&
                id === build.deploymentId && (!process.getuid || uid === String(process.getuid())) && !extra.length,
                '本期默认调试实例与部署收据不符，保留原有移动端资料。');
        }
        publish(dir, files);
        check(manifest(inspect(dir)) === manifest(files), '未能核实本轮移动端资料。');
        for (const name of [...files.keys()].reverse()) console.log('移动端构建文件：' + path.join(dir, name));
        return;
    }
    directory(local);
    if (action === 'clear' && !stat(dir)) return;
    const files = inspect(dir);
    const saved = JSON.parse(files.get(address));
    check(saved.deploymentId === build.deploymentId && saved.url === build.url && saved.mode === build.mode,
        '移动端资料与本轮部署不匹配，保留原件。');
    if (action === 'clear') return withdraw(dir, files);
    check(['all', 'android', 'harmony'].includes(target), '未知设备类型。');
    const current = publicFiles(state, build, build.mode === 'debug' ? build.url : 'online');
    check(manifest(files) === manifest(current), '移动端构建资料已变化，取消传送。');
    for (const platform of target === 'all' ? ['android', 'harmony'] : [target]) {
        try {
            transfer(platform, files);
        } catch (error) {
            const label = platform === 'android' ? 'Android（ADB）' : '鸿蒙（HDC）';
            const reason = error.code === 'ENOENT' ? '工具或回读文件不可用' : '未能核验全部文件';
            console.log(label + ' 直传跳过，' + reason + '。可从本机路径手动导入。');
        }
    }
}

try {
    main(process.argv.slice(2));
} catch (error) {
    console.error('移动端资料处理失败，' + (error instanceof SyntaxError ? '部署文件格式有误。' : error.message));
    process.exitCode = 2;
}
JOBS_IM_FILE
}

main() {
    show_script_intro "$@" # 展示本入口能力与只读边界。
    initialize # 解析脚本位置、持久目录和当前源码角色。
    parse_arguments "$@" # 校验显式参数、端口和实例边界。
    case "$ACTION" in
        check|plan|status|help) ;;
        *) jobsim_prepare_assets || return $? ;;
    esac
    dispatch_action # 由选定动作执行只读检查或确认后的生命周期。
}
main "$@"
