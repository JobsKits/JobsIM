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
    local header="$1" allow_back="$2" reply code=0 item
    shift 2
    local -a keys
    keys=(--bind='up:up,down:down,esc:abort,ctrl-c:abort')
    if [[ "$allow_back" == 1 ]]; then keys+=(--expect=left); fi
    reply="$(printf '%s\n' "$@" | jobsim_reset_fzf --no-sort --no-multi --layout=reverse --height=45% \
        --border --disabled --delimiter=$'\t' --with-nth=2 "${keys[@]}" --header="$header")" || code=$?
    if [[ "$allow_back" == 1 && ( "$reply" == left || "$reply" == left$'\n'* ) ]] && (( code == 0 || code == 1 )); then
        printf '%s\n' back
        return 0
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
    [[ -t 0 ]] || { printf '%s\n' '数据库归零须在交互终端执行。' >&2; return 2; }
    if ! reset_fzf="$(jobsim_reset_find_fzf)" || ! jobsim_reset_fzf --version >/dev/null 2>&1; then
        printf '%s\n' '数据库归零需要可用的 fzf。请用 brew install fzf 或系统包管理器安装，或设置 JOBS_IM_FZF_BIN。' >&2
        return 2
    fi
    printf '%s\n' "实例：$STATE" '清除账号、会话、消息及其他业务表数据，调试服务将停止。' \
        '保留数据库结构、部署标识、配置、恢复日志、应用文件、既有备份和恢复密钥。旧 JetStream 将隔离保存。'
    while true; do
        if [[ "$page" == operation ]]; then
            choice="$(jobsim_reset_select '归零方式 · ↑/↓ 选择，回车确认，Esc/Ctrl+C 取消' 0 \
                $'backup\t备份后归零（默认）' $'clear\t不备份直接归零' $'cancel\t取消')" || return $?
            case "$choice" in
                cancel) return 1 ;;
                clear)
                    while true; do
                        jobs_prompt_print '输入大写 YES 确认不备份直接归零：'
                        IFS= read -r answer || return 130
                        if [[ "$answer" == YES ]]; then
                            RESET_BACKUP_ROOT=''
                            return 0
                        fi
                        choice="$(jobsim_reset_select '确认未通过 · ↑/↓ 选择，回车确认，← 返回上一层，Esc/Ctrl+C 取消' 1 \
                            $'cancel\t取消（默认）' $'retry\t重新确认不备份归零')" || return $?
                        case "$choice" in
                            cancel) return 1 ;;
                            back) break ;;
                        esac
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
        choice="$(jobsim_reset_select '备份目录 · ↑/↓ 选择，回车确认，← 返回上一层，Esc/Ctrl+C 取消' 1 \
            $'desktop\t使用系统桌面（默认）' $'custom\t指定其他目录' $'cancel\t取消')" || return $?
        case "$choice" in
            cancel) return 1 ;;
            back) page=operation; continue ;;
            desktop) chosen="$desktop" ;;
            custom)
                jobs_prompt_print '请输入或拖入绝对目录，空行返回备份目录菜单：'
                IFS= read -r chosen || return 130
                [[ -n "$chosen" ]] || continue
                ;;
        esac
        if RESET_BACKUP_ROOT="$(jobsim_reset_backup_path "$chosen")"; then return 0; fi
        printf '%s\n' '请选择既有、可写且位于源码、实例和解密密钥之外的绝对目录。'
    done
}

jobsim_reset_validate_instance() {
    assert_owner || return $?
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

jobsim_reset_apply() {
    local pending="$STATE/Application/database-reset.pending" role
    if [[ -e "$pending" || -L "$pending" ]]; then
        [[ -f "$pending" && ! -L "$pending" && -O "$pending" && "$(cat -- "$pending")" == "$RESET_DEPLOYMENT" ]] ||
            { printf '%s\n' '归零断点归属不明，请核对原实例。' >&2; return 2; }
        printf '%s\n' '继续上次尚未全部完成的数据库归零。'
    fi
    for role in "${ROLES[@]}"; do
        if ! jobsim_reset_execute_sql "$role" 0; then
            printf '域 %s 未通过归零前检查，本轮未执行清空。\n' "$role" >&2
            return 2
        fi
    done
    if [[ -n "$RESET_BACKUP_ROOT" ]]; then
        BACKUPS="$(mktemp -d "$RESET_BACKUP_ROOT/JobsIM-数据库归零-XXXXXX")" || return $?
        backup_instance || { printf '%s\n' '备份失败，本轮未执行归零。' >&2; return 2; }
    fi
    if [[ ! -e "$pending" ]]; then
        # Noclobber avoids replacing an existing marker and persists before any database commits.
        (set -C; printf '%s\n' "$RESET_DEPLOYMENT" > "$pending") || return $?
    fi
    for role in "${ROLES[@]}"; do
        if ! jobsim_reset_execute_sql "$role" 1; then
            printf '域 %s 归零未完成。此前成功的域已提交，正常启动已暂停；可重新运行本入口。\n' "$role" >&2
            return 2
        fi
        printf '已归零：%s\n' "$role"
    done
    if ! jobsim_reset_retire_broker; then
        printf '%s\n' '业务域已清理，但旧 JetStream 未隔离。正常启动已暂停，可重新运行本入口。' >&2
        return 2
    fi
    stop_clusters || return $?
    rm -- "$pending" || return $?
    RUN_ACTIVE=0
    if [[ "${RESET_KEEP_LOCK:-0}" == 1 ]]; then
        printf '%s\n' '业务数据库归零完成，继续当前流程。'
    else
        printf '%s\n' '业务数据库归零完成。重新使用本机部署入口启动调试服务。'
    fi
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
    if jobsim_reset_prompt; then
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
    stop_backend || return $?
    stop_tunnel || return $?
    stop_nats || return $?
    prepare_clusters || return $?
    jobsim_reset_apply || return $?
    if [[ "${RESET_KEEP_LOCK:-0}" != 1 ]]; then release_lock || return $?; fi
    RESET_COMPLETED=1
}
# 按部署方向解释完整输入行；脚本化调用跳过可选归零。
jobsim_reset_maybe() {
    local flow="$1" answer mode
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
        deploy) jobs_prompt_print '部署前是否归零本机调试数据库？回车跳过，输入任意字符后回车进入归零：' ;;
        undeploy) jobs_prompt_print '反部署前是否归零本机调试数据库？回车进入归零，输入任意字符后回车跳过：' ;;
        *) return 2 ;;
    esac
    IFS= read -r answer || return 130
    if [[ ( "$flow" == deploy && -z "$answer" ) || ( "$flow" == undeploy && -n "$answer" ) ]]; then
        printf '%s\n' '已跳过数据库归零。'
        return 0
    fi
    find_database_reset_tools || return $?
    jobsim_reset_main
}
