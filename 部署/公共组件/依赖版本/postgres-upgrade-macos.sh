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
    source "$REPO/部署/公共组件/依赖版本/postgres.sh" || return $?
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
