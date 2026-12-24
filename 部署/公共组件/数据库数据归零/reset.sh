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
    FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE='' FZF_DEFAULT_COMMAND='' "$reset_fzf" "$@"
}
# 将左键返回、取消和启动失败分别传回归零流程。
jobsim_reset_select() {
    local header="$1" allow_back="$2" initial_position="$3" reply code=0 item
    shift 3
    local -a keys
    keys=(--bind='up:up,down:down,esc:abort,ctrl-c:abort')
    if (( initial_position > 1 )); then keys+=("--bind=load:pos($initial_position)"); fi
    if [[ "$allow_back" == 1 ]]; then keys+=(--expect=left,shift-left,alt-left,ctrl-left,ctrl-shift-left,alt-shift-left,ctrl-alt-left,ctrl-alt-shift-left); fi
    reply="$(printf '%s\n' "$@" | jobsim_reset_fzf --no-sort --no-multi --layout=reverse --height=45% \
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
        --set="reset_apply=$apply" --file="$REPO/部署/公共组件/数据库数据归零/reset.sql"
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
            minimum="$(awk -F '[ .]' '$1 == "go" {print $3; exit}' "$REPO/代码/项目代码/项目代码/CLI/go.mod")" || return 2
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
        cd "$REPO/代码/项目代码/项目代码/CLI" || exit 2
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
