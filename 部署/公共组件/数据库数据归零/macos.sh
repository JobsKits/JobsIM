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
    PG_BIN="${JOBS_IM_PG_BIN:-}"
    local candidate
    if [[ -z "$PG_BIN" ]]; then
        for candidate in "$HOME"/Library/Caches/JobsIM/Toolchains/PostgresApp-*/Postgres.app/Contents/Versions/18/bin(N) "$HOME/Library/Application Support/JobsIM"/Toolchains/PostgresApp-*/Postgres.app/Contents/Versions/18/bin(N); do
            PG_BIN="$candidate"
        done
        if [[ -z "$PG_BIN" ]]; then
            local pg="$(command -v pg_ctl || true)"
            [[ -z "$pg" ]] || PG_BIN="${pg:h}"
        fi
    fi
    OPENSSL="${JOBS_IM_OPENSSL:-$(command -v openssl || true)}"
    for candidate in pg_ctl pg_controldata psql pg_dump pg_restore; do
        [[ -x "$PG_BIN/$candidate" ]] || { print -u2 "缺原生PG工具：$candidate"; return 2; }
    done
    [[ -x "$OPENSSL" ]] && command -v lsof >/dev/null
}
