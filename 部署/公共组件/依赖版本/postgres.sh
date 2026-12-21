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
