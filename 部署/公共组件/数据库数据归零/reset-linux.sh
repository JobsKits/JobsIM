# Linux 平台适配。由已经完成实例定位的部署／反部署入口载入。

jobsim_reset_desktop() {
    local desktop=''
    if command -v xdg-user-dir >/dev/null; then desktop="$(xdg-user-dir DESKTOP)" || desktop=''; fi
    if [[ "$desktop" == "$HOME" ]]; then desktop=''; fi
    printf '%s\n' "${desktop:-$HOME/Desktop}"
}

jobsim_reset_read_identity() {
    local receipt="$STATE/receipt.txt"
    [[ -f "$receipt" && ! -L "$receipt" && -O "$receipt" ]] || return 2
    if ! grep -Fxq 'mode=local' "$receipt" ||
        ! grep -Fxq "project=$REPO" "$receipt" || ! grep -Fxq "uid=$(id -u)" "$receipt" ||
        ! grep -Fxq "pg_main=$MAIN_PORT" "$receipt" || ! grep -Fxq "pg_journal=$JOURNAL_PORT" "$receipt" ||
        ! grep -Fxq "https=$HTTPS_PORT" "$receipt" || ! grep -Fxq "role_base=$ROLE_PORT" "$receipt"; then
        print -u2 '部署模式、实例归属或端口与本地调试收据不符，未归零。'
        return 2
    fi
    RESET_DEPLOYMENT="$(sed -n 's/.*"deploymentId":[[:space:]]*"\([^"]*\)".*/\1/p' "$STATE/Application/instance.json")" || return $?
    [[ "$RESET_DEPLOYMENT" =~ ^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$ ]]
}

find_database_reset_tools() {
    find_management_tools || return $?
    [[ -x "$PG_BIN/psql" ]] || { print -u2 '数据库归零需要当前 PostgreSQL 安装中的 psql。'; return 2; }
}

source "$REPO/部署/公共组件/数据库数据归零/reset.sh"
