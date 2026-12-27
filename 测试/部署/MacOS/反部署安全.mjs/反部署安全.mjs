#!/usr/bin/env node
// Created by Jobs on 2026年11月18日，星期三.
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { spawnSync } from 'node:child_process';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../../..');
const report = path.resolve(process.env.JOBSIM_UNDEPLOY_REPORT ?? path.join(root, '.项目相关报告/测试/部署/20261118-成对部署反部署/MacOS/安全夹具-' + Date.now()));
fs.mkdirSync(report, { recursive: true });
const base = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'JobsIM-反部署 空格.')));
const files = ['【MacOS】部署.command', '【MacOS】反部署.command']
  .map(name => path.join(root, '部署', 'MacOS', name, name));
const results = [];
const digest = p => crypto.createHash('sha256').update(fs.readFileSync(p)).digest('hex');
const before = files.map(p => ({ path: path.relative(root, p), sha256: digest(p) }));
const setup = String.raw`
setopt NO_NOMATCH PIPE_FAIL
set -eu
umask 077
source "$1"
REPO="$2/仓库副本"; STATE="$2/实例"; mkdir -p "$REPO"
RUN_ACTIVE=0; LOCK_HELD=0; CLEANING=1; RELOCATE_OWNER=0; REF_ID=''; REF_DEPLOYMENT=''; DEFAULT_INSTANCE_STATE=''; RUN_DIR=''; LOG_FILE=/dev/null; YES=1; ACTION=undeploy; DATA_CHOICE=clear
MAIN_PORT=17543; JOURNAL_PORT=17544; HTTPS_PORT=19443; ROLE_PORT=20101; ROLE_LAST=20109; NATS_PORT=20422; NATS_MAX_FILE=536870912; NATS_MAX_MEMORY=33554432
REF_DIR="$REPO/.jobsim-local"; REF_FILE="$REF_DIR/instance.ref"; REPO_ID=1111111111111111
prepare_state
release_lock
origin_directory MainDatabase; origin_directory JournalDatabase
print 'synthetic-business' > "$STATE/MainDatabase/record"
print 'synthetic-journal' > "$STATE/JournalDatabase/record"
print 'synthetic-owned' > "$STATE/Application/record"
print '{"deploymentId":"11111111-1111-4111-8111-111111111111","key":"synthetic-matching-key"}' > "$STATE/Application/instance.json"
print 'synthetic-key' > "$STATE/Secrets/record"
print 'synthetic-ca' > "$STATE/TLS/record"
origin_bind_deployment 11111111-1111-4111-8111-111111111111

# 将隔离实例的真实 inode 写成旧格式，仅模拟旧账本中的设备号。
write_legacy_origin_fixture() {
    local recorded_device="$1" original_existed disposition relative kind ignored
    local ledger="$STATE/.Deployment"
    original_existed="$(sed -n '5p' "$ledger/origin")"
    printf 'JobsIM-resources-v1\n%s\n%s\n%s:%s\n%s\n' "$(id -u)" "$STATE" "$recorded_device" "$(stat -f %i "$STATE")" "$original_existed" > "$ledger/origin"
    while IFS=$'\t' read -r disposition relative kind ignored; do
        printf '%s\t%s\t%s\t%s:%s\n' "$disposition" "$relative" "$kind" "$recorded_device" "$(stat -f %i "$STATE/$relative")"
    done < "$ledger/resources.tsv" > "$ledger/.legacy-fixture.tsv"
    mv -- "$ledger/.legacy-fixture.tsv" "$ledger/resources.tsv"
}

# 反部署断点与原点同时来自旧版，快照保留当时的设备号和真实 inode。
write_legacy_plan_fixture() {
    local recorded_device="$1" relative kind ignored mode size hash
    local work="$STATE/.Deployment/undeploy"
    while IFS=$'\t' read -r relative kind ignored mode size hash; do
        printf '%s\t%s\t%s:%s\t%s\t%s\t%s\n' "$relative" "$kind" "$recorded_device" "$(stat -f %i "$STATE/$relative")" "$mode" "$size" "$hash"
    done < "$work/plan.tsv" > "$work/.legacy-fixture.tsv"
    mv -- "$work/.legacy-fixture.tsv" "$work/plan.tsv"
}
`;
// 用离线发行包走真实选择、解压、收据与互斥流程，独立于部署机的工具目录。
const toolCacheFixture = String.raw`
    export HOME="$2/隔离用户" TMPDIR="$2/临时目录" COPYFILE_DISABLE=1
    unset JOBS_IM_NODE JOBS_IM_NATS_BIN
    ENV_ROOT="$HOME/Library/Application Support/JobsIM/Toolchains"
    PROJECT_DIR="$REPO"; PLATFORM_OS=darwin; PLATFORM_LABEL=MacOS; PLATFORM_ARCH=arm64
    fixture="$2/本机来源"; PG_BIN="$fixture"
    mkdir -p "$HOME/Library/Application Support" "$TMPDIR" "$fixture"
    source "$REPO/部署/公共组件/依赖版本/tool-cache-macos.sh"
    # 测试包是可执行脚本，仅替换原生架构识别及数据库、网络相关检查。
    jobsim_native_arch_ok() { return 0; }
    jobsim_pg_required_major() { print 19; }
    jobsim_pg_tool_version() { print 19.0; }
    tool_at_least() { version_meets_numeric_floor "$1" "$2"; }
    # 每轮使用不同的会话目录，PATH 中保留旧版，不能借用上一轮导出的路径。
    fresh_session() {
        RUN_DIR="$TMPDIR/$1"; PROJECT_ENV_DIR="$RUN_DIR/bootstrap-environment"
        mkdir -p "$RUN_DIR"
        PATH="$fixture/旧版:/usr/bin:/bin:/usr/sbin:/sbin"
        LOG_FILE="$RUN_DIR/部署日志"; TOOL_RESULT=''
    }
    # 两种工具按各自的发行包布局打包，第三个参数可伪造版本不符的资产。
    make_release() {
        local name="$1" version="$2" reported="$2" folder="$1-v$2-darwin-$PLATFORM_ARCH" url
        if (( $# == 3 )); then reported="$3"; fi
        mkdir -p "$fixture/$folder"
        if [[ "$name" == node ]]; then
            url="https://nodejs.org/dist/v$version"
            mkdir -p "$fixture/$folder/bin"
            printf '#!/bin/sh\necho v%s\n' "$reported" > "$fixture/$folder/bin/node"
            printf '#!/bin/sh\nnode --version\n' > "$fixture/$folder/bin/npm"
            chmod 700 "$fixture/$folder/bin/"{node,npm}
        else
            url="https://github.com/nats-io/nats-server/releases/download/v$version"
            printf '#!/bin/sh\necho "nats-server: v%s"\n' "$reported" > "$fixture/$folder/nats-server"
            chmod 700 "$fixture/$folder/nats-server"
        fi
        /usr/bin/tar -czf "$fixture/$folder.tar.gz" -C "$fixture" "$folder"
        printf '%s\tdarwin\t%s\t%s\t%s\t%s\t%s\ttar.gz\n' "$name" "$PLATFORM_ARCH" "$version" \
            "$folder.tar.gz" "$(hash_file "$fixture/$folder.tar.gz")" "$url/$folder.tar.gz" > "$fixture/$name.tsv"
    }
    # 保留正式的八列清单输入。
    resolve_latest_asset() {
        RESOLVED_ROW="$(cat "$fixture/$1.tsv")"
        IFS=$'\t' read -r RESOLVED_TOOL RESOLVED_OS RESOLVED_ARCH RESOLVED_VERSION \
            RESOLVED_FILENAME RESOLVED_SHA RESOLVED_URL RESOLVED_KIND <<< "$RESOLVED_ROW"
    }
    # 每次调用都记账，便于区分直接复用、使用本地归档修复及重新下载。
    download_verified() {
        print -r -- "$1" >> "$fixture/下载"
        cp "$fixture/$(basename "$1")" "$2"
    }
`;
// 让真实 tar 先写完流，再切换源目录。即使归档内容完整，也不能把已失联实例的备份发布为成功。
const backupCase = fault => 'export BACKUP_FAULT=' + fault + '\n' + String.raw`
    RUN_DIR="$2/诊断"
    BACKUPS="$2/备份"; RECOVERY="$2/恢复"; PG_BIN="$2/数据库替身"
    if [[ "$BACKUP_FAULT" == budget ]]; then
        # 模拟实例和恢复密钥共用上层目录，诊断文件和备份保存在外面。
        RUN_DIR="$2.诊断"; BACKUPS="$2.备份"
    fi
    LOG_FILE="$RUN_DIR/备份.log"
    mkdir "$BACKUPS" "$RECOVERY" "$PG_BIN" "$RUN_DIR"
    print old > "$BACKUPS/JobsIM-old.cms"
    ROLES=(identity)
    for entry in TLS/ca.crt TLS/server.key TLS/server.crt Secrets/operator.password Secrets/identity.password Secrets/journal.password; do
        print synthetic > "$STATE/$entry"
    done
    if [[ "$BACKUP_FAULT" == missing-tls ]]; then
        mv "$STATE/TLS" "$RUN_DIR/原证书"
        if prepare_state; then exit 47; fi
        [[ ! -e "$STATE/TLS" && -s "$RUN_DIR/原证书/server.key" && -s "$STATE/Application/instance.json" ]] || exit 48
        exit 0
    fi
    acquire_lock
    stop_backend(){ return 0; }; stop_tunnel(){ return 0; }; stop_nats(){ return 0; }
    prepare_clusters(){ return 0; }
    fixture_root="$2"
    require_host_space(){
        [[ "$BACKUP_FAULT" == budget ]] || return 0
        mv "$fixture_root" "$RUN_DIR/原目录"
    }
    write_nats_backup_manifest(){
        [[ "$BACKUP_FAULT" != broker ]] || return 42
        print fixture > "$1"
    }
    cat > "$PG_BIN/pg_dump" <<'DUMP'
#!/bin/zsh -f
target="$(printf '%s\n' "$@" | sed -n 's/^--file=//p')"
[[ -n "$target" ]] || exit 41
[[ "$BACKUP_FAULT" != dump || "$target" != */journal.dump ]] || exit 43
print synthetic-dump > "$target"
DUMP
    cat > "$PG_BIN/pg_restore" <<'RESTORE'
#!/bin/zsh -f
[[ "$1" == --list && -s "$2" ]] || exit 44
[[ "$BACKUP_FAULT" != restore || "$2" != */journal.dump ]] || exit 45
print synthetic-list
RESTORE
    chmod 700 "$PG_BIN/pg_dump" "$PG_BIN/pg_restore"
    OPENSSL="$(command -v openssl)"
    if (( $+JOBS_IM_OPENSSL )); then OPENSSL="$JOBS_IM_OPENSSL"; fi
    "$OPENSSL" req -x509 -newkey rsa:2048 -nodes -days 1 -subj '/CN=JobsIM Backup Fixture' \
        -keyout "$RECOVERY/key.pem" -out "$RECOVERY/cert.pem" >/dev/null 2>&1
    tar(){
        /usr/bin/tar "$@" || return $?
        [[ "$1" == -czf ]] || return 0
        : > "$RUN_DIR/已打包"
        case "$BACKUP_FAULT" in
            moved) mv "$STATE" "$RUN_DIR/原实例" ;;
            replaced)
                mv "$STATE" "$RUN_DIR/原实例" && cp -Rp "$RUN_DIR/原实例" "$STATE" &&
                    print replacement > "$STATE/保留" ;;
            lock) mv "$STATE/Lock" "$RUN_DIR/原锁" && cp -Rp "$RUN_DIR/原锁" "$STATE/Lock" ;;
            tls) mv "$STATE/TLS" "$RUN_DIR/原证书" ;;
            instance) mv "$STATE/Application/instance.json" "$RUN_DIR/原身份" ;;
            key) mv "$STATE/TLS/server.key" "$RUN_DIR/原私钥" ;;
            password)
                mv "$STATE/Secrets/identity.password" "$RUN_DIR/原凭据" &&
                    print replacement > "$STATE/Secrets/identity.password" ;;
            tar) return 46 ;;
        esac
    }
    code=0
    backup_instance > "$LOG_FILE" 2>&1 || code=$?
    cat "$LOG_FILE"
    [[ "$(cat "$BACKUPS/JobsIM-old.cms")" == old ]]
    stages=("$BACKUPS"/.staging-*(N))
    archives=("$BACKUPS"/*.cms(N))
    case "$BACKUP_FAULT" in
        budget|moved|replaced|lock)
            # 真实退出收尾只能处理本轮资源。停服务操作仅写标记，解锁仍走正式实现。
            stop_startup_guardian(){ : > "$RUN_DIR/已收尾"; }
            stop_iphone_handoff_probe(){ :; }; stop_browser_menu(){ :; }
            expire_im_qr(){ :; }; cleanup_dependency_commands(){ :; }
            stop_backend(){ print backend >> "$RUN_DIR/误停"; }
            stop_tunnel(){ print tunnel >> "$RUN_DIR/误停"; }
            stop_nats(){ print nats >> "$RUN_DIR/误停"; }
            stop_clusters(){ print postgres >> "$RUN_DIR/误停"; }
            RUN_ACTIVE=1; CLEANING=0
            cleanup
            set -e
            [[ -f "$RUN_DIR/已收尾" && ! -e "$RUN_DIR/误停" && "$RUN_ACTIVE" == 0 ]]
            ;;
    esac
    if [[ "$BACKUP_FAULT" == budget ]]; then
        [[ "$code" != 0 && ! -e "$fixture_root" && $#stages == 0 && $#archives == 1 &&
           -s "$RUN_DIR/原目录/实例/Lock/pid" && -s "$RUN_DIR/原目录/恢复/key.pem" ]] || exit 49
        exit 0
    fi
    [[ -s "$RECOVERY/key.pem" ]]
    if [[ "$BACKUP_FAULT" == success ]]; then
        [[ "$code" == 0 && $#stages == 0 && $#archives == 2 && -s "$LAST_BACKUP_FILE" ]]
        shasum -a 256 -c "$LAST_BACKUP_FILE.sha256"
        "$OPENSSL" cms -decrypt -binary -inform DER -in "$LAST_BACKUP_FILE" -inkey "$RECOVERY/key.pem" |
            /usr/bin/tar -tzf - > "$RUN_DIR/清单"
        cmp "$RUN_DIR/清单" "$LAST_BACKUP_FILE.manifest"
        for entry in ./identity.dump ./journal.dump ./broker-manifest.txt Application/instance.json \
                     TLS/ca.crt TLS/server.crt TLS/server.key Secrets/operator.password Secrets/identity.password Secrets/journal.password; do
            grep -Fxq "$entry" "$RUN_DIR/清单"
        done
        release_lock
    else
        [[ "$code" != 0 && $#stages == 1 && $#archives == 1 && "$(stat -f %Lp "$stages[1]")" == 700 ]]
        grep -Fq '未加密' "$LOG_FILE"
        grep -Fq "$stages[1]" "$LOG_FILE"
        if [[ "$BACKUP_FAULT" != broker ]]; then
            [[ "$(cat "$stages[1]/identity.dump")" == synthetic-dump &&
               "$(cat "$stages[1]/identity.list")" == synthetic-list ]]
        fi
        case "$BACKUP_FAULT" in
            broker) [[ "$code" == 42 ]] ;;
            dump) [[ "$code" == 43 ]] ;;
            restore) [[ "$code" == 45 ]] ;;
            *)
                [[ -f "$RUN_DIR/已打包" && -s "$stages[1]/journal.dump" && -s "$stages[1]/journal.list" ]]
                case "$BACKUP_FAULT" in
                    moved) [[ ! -e "$STATE" && -s "$RUN_DIR/原实例/Lock/pid" ]] ;;
                    replaced) [[ "$(cat "$STATE/保留")" == replacement && -s "$STATE/Lock/pid" && -s "$RUN_DIR/原实例/Lock/pid" ]] ;;
                    lock) [[ -s "$RUN_DIR/原锁/pid" && "$(cat "$STATE/Lock/pid")" == "$$" ]] ;;
                    tls) [[ ! -e "$STATE/TLS" && -s "$RUN_DIR/原证书/record" ]] ;;
                    instance) [[ ! -e "$STATE/Application/instance.json" && -s "$RUN_DIR/原身份" ]] ;;
                    key) [[ ! -e "$STATE/TLS/server.key" && -s "$RUN_DIR/原私钥" ]] ;;
                    password) [[ -s "$RUN_DIR/原凭据" && "$(cat "$STATE/Secrets/identity.password")" == replacement ]] ;;
                    tar) [[ "$code" == 46 ]] ;;
                esac
                ;;
        esac
    fi
`;
// 仅替换菜单选择。目录校验、锁、旧引用留档及重新读取都走真实脚本。
const freshReferenceFixture = String.raw`
    export HOME="$2/隔离 用户"
    unset JOBS_IM_DEPLOY_STATE JOBS_IM_BACKUP_DIR JOBS_IM_RECOVERY_DIR
    unset JOBS_IM_PG_PORT JOBS_IM_JOURNAL_PORT JOBS_IM_HTTPS_PORT JOBS_IM_INTERNAL_PORT JOBS_IM_NATS_PORT
    SERVER_INSTANCES="$HOME/Library/Application Support/JobsSoftwareProjects/IMServer/Instances"
    LEGACY_INSTANCES="$HOME/Library/Application Support/JobsIM/Instances"
    ACTION=run; DEPLOY_MODE=local; YES=0; EXPLICIT_STATE=0
    SERVICES=(identity journal); PUBLIC_HOST=127.0.0.1
    NATS_TOKEN_OVERRIDE=''; NATS_URL_OVERRIDE=''
    old_id="$REPO_ID"; old_state="$SERVER_INSTANCES/$old_id"
    old_backup="$HOME/Documents/JobsIMBackups/$old_id"
    old_ref="$2/原引用"
    mkdir -p "$REF_DIR" "$old_backup"
    print retained > "$old_backup/old.cms"
    printf 'JobsIM-instance-ref-v1\n%s\n%s\n%s\n' "$old_id" 11111111-1111-4111-8111-111111111111 "$(id -u)" > "$REF_FILE"
    cp "$REF_FILE" "$old_ref"
    read_instance_reference
    STATE="$old_state"; DEFAULT_INSTANCE_STATE="$STATE"
    configure_instance_paths
    choice=fresh; offers=0
    pick_operation(){
        [[ "$4" == $'cancel\t'* && "$5" == $'fresh\t'* ]] || return 70
        offers=$((offers + 1))
        SELECTED_OPERATION="$choice"
    }
    prepare_fresh_fixture(){
        offer_fresh_local_instance
        [[ "$offers" == 1 && "$REPO_ID" =~ '^[0-9a-f]{16}$' && "$REPO_ID" != "$old_id" &&
           "$STATE" == "$SERVER_INSTANCES/$REPO_ID" && "$STATE" == "$DEFAULT_INSTANCE_STATE" &&
           "$BACKUPS" == "$HOME/Documents/JobsIMBackups/$REPO_ID" &&
           "$RECOVERY" == "$SERVER_INSTANCES/RecoveryKeys/$REPO_ID" && ! -e "$STATE" ]]
        cmp "$REF_FILE" "$old_ref"
        prepare_state
        owns_transaction_lock
        deployment=22222222-2222-4222-8222-222222222222
        printf '{"deploymentId":"%s","key":"synthetic-test-key"}\n' "$deployment" > "$STATE/Application/instance.json"
        origin_bind_deployment "$deployment"
        cmp "$REF_FILE" "$old_ref"
        previous=("$REF_DIR"/previous-*.ref(N))
        [[ $#previous == 0 && ! -e "$old_state" && "$(cat "$old_backup/old.cms")" == retained ]]
    }
`;
const cases = [
  ['原点与新建资源', 'origin_verify_tree; [[ -f "$STATE/.Deployment/origin" ]]'],
  ['已退出持有者的旧事务锁可恢复，业务和 journal 不变', String.raw`
    /usr/bin/true &
    expired=$!
    wait "$expired"
    mkdir "$STATE/Lock"
    print -r -- "$expired" > "$STATE/Lock/pid"
    acquire_lock > "$2/recovery.log"
    grep -Fq "原进程 $expired 退出" "$2/recovery.log"
    [[ "$(cat "$STATE/Lock/pid")" == "$$" && "$LOCK_HELD" == 1 ]]
    release_lock
    [[ ! -e "$STATE/Lock" && "$(cat "$STATE/MainDatabase/record")" == synthetic-business &&
       "$(cat "$STATE/JournalDatabase/record")" == synthetic-journal ]]
  `],
  ['活动事务或带未知文件的锁保持原样', String.raw`
    mkdir "$STATE/Lock"
    print -r -- "$$" > "$STATE/Lock/pid"
    original="$(transaction_lock_identity)"
    if acquire_lock; then exit 31; fi
    [[ "$(transaction_lock_identity)" == "$original" && "$(cat "$STATE/Lock/pid")" == "$$" ]]
    /usr/bin/true &
    expired=$!
    wait "$expired"
    print -r -- "$expired" > "$STATE/Lock/pid"
    print 'unknown' > "$STATE/Lock/unknown"
    if acquire_lock; then exit 32; fi
    [[ "$(cat "$STATE/Lock/pid")" == "$expired" && "$(cat "$STATE/Lock/unknown")" == unknown ]]
  `],
  ['事务锁恢复并发时仅一轮取得锁', String.raw`
    /usr/bin/true &
    expired=$!
    wait "$expired"
    mkdir "$STATE/Lock"
    print -r -- "$expired" > "$STATE/Lock/pid"
    export STATE REPO DEFAULT_INSTANCE_STATE
    contender='source "$1"; umask 077; set -u; LOCK_HELD=0; CLEANING=1; acquire_lock || exit $?; print "$$" > "$2"; sleep 2; release_lock'
    /bin/zsh -c "$contender" contender "$1" "$2/winner1" &
    first=$!
    /bin/zsh -c "$contender" contender "$1" "$2/winner2" &
    second=$!
    first_status=0; second_status=0
    wait "$first" || first_status=$?
    wait "$second" || second_status=$?
    [[ "$first_status:$second_status" == 0:2 || "$first_status:$second_status" == 2:0 ]]
    [[ ! -e "$STATE/Lock" ]]
  `],
  ['部署启动进程被终止后守护回收本轮锁', String.raw`
    export STATE REPO DEFAULT_INSTANCE_STATE
    controller='source "$1"; umask 077; set -u; LOCK_HELD=0; CLEANING=1
      stop_backend(){ :; }; stop_tunnel(){ :; }; stop_nats(){ :; }; stop_clusters(){ print stopped > "$STATE/guard-result"; }
      acquire_lock && start_startup_guardian || exit $?
      print ready > "$STATE/guard-ready"
      /bin/sleep 3'
    /bin/zsh -c "$controller" controller "$1" &
    child=$!
    for (( attempt=0; attempt<30; attempt++ )); do
        [[ ! -f "$STATE/guard-ready" ]] || break
        sleep .1
    done
    [[ -f "$STATE/guard-ready" ]] || exit 30
    kill -KILL "$child"
    wait "$child" || true
    for (( attempt=0; attempt<30; attempt++ )); do
        [[ -e "$STATE/Lock" ]] || break
        sleep .1
    done
    [[ ! -e "$STATE/Lock" && "$(cat "$STATE/guard-result")" == stopped ]]
  `],
  ['已确认无备份归零接续旧锁并停止匹配的旧服务', String.raw`
    export HOME="$2/隔离用户"
    mkdir "$HOME"
    source "$REPO/部署/公共组件/数据库数据归零/macos.sh"
    source "$REPO/部署/公共组件/数据库数据归零/reset.sh"
    YES=0; NO_BACKUP=0; RESET_KEEP_LOCK=1; ROLES=(identity)
    NATS_CONFIG="$STATE/Secrets/absent-nats.conf"; NATS_STORE="$STATE/Application/JetStream"
    printf '{"mode":"debug","deploymentId":"11111111-1111-4111-8111-111111111111"}\n' > "$STATE/frontend-build.json"
    printf 'project=%s\nuid=%s\npg_main=%s\npg_journal=%s\nhttps=%s\nrole_base=%s\n' \
      "$REPO" "$(id -u)" "$MAIN_PORT" "$JOURNAL_PORT" "$HTTPS_PORT" "$ROLE_PORT" > "$STATE/receipt.txt"
    print main > "$STATE/Processes/Main.cluster"
    print journal > "$STATE/Processes/Journal.cluster"
    print fixture > "$STATE/Secrets/operator.password"
    /usr/bin/true &
    expired=$!
    wait "$expired"
    mkdir "$STATE/Lock"
    print -r -- "$expired" > "$STATE/Lock/pid"
    printf '%s\n' '#!/bin/zsh' 'trap "exit 0" TERM' 'while true; do /bin/sleep .1; done' > "$STATE/Bin/JobsIMd"
    chmod 700 "$STATE/Bin/JobsIMd"
    "$STATE/Bin/JobsIMd" "$STATE/Application" &
    fixture_server=$!
    trap 'kill -TERM "$fixture_server" 2>/dev/null || true' EXIT
    print -r -- "$fixture_server" > "$STATE/Processes/server.pid"
    LC_ALL=C ps -p "$fixture_server" -o lstart= > "$STATE/Processes/server.start"
    process_matches

    # 选择确认和 SQL 使用夹具，进程身份、锁和归零事务流程运行真实源码。
    jobsim_reset_prompt(){ RESET_BACKUP_ROOT=''; }
    check_cluster(){ [[ -d "$2" ]]; }
    lsof(){ return 1; }
    prepare_clusters(){ ! process_live "$fixture_server" && [[ "$(cat "$STATE/Lock/pid")" == "$$" ]]; }
    stop_clusters(){ :; }
    backup_instance(){ return 41; }
    jobsim_reset_execute_sql(){ if [[ "$2" == 1 ]]; then : > "$STATE/MainDatabase/record"; fi; }
    jobsim_reset_main 1
    [[ "$RESET_COMPLETED" == 1 && "$LOCK_HELD" == 1 && ! -s "$STATE/MainDatabase/record" &&
       "$(cat "$STATE/JournalDatabase/record")" == synthetic-journal && ! -e "$STATE/Application/database-reset.pending" ]]
    release_lock
    [[ ! -e "$STATE/Lock" ]]
  `],
  ['PostgreSQL 19 用于新实例，已有 18 双库继续匹配旧工具', String.raw`
    PG_BIN="$2"; NATS_BIN="$2/nats"
    printf '%s\n' '#!/bin/zsh' 'print -r -- "pg_ctl (PostgreSQL) $FIXTURE_PG_VERSION"' > "$PG_BIN/pg_ctl"
    printf '%s\n' '#!/bin/zsh' 'print "nats-server: v2.15.3"' > "$NATS_BIN"
    chmod u+x "$PG_BIN/pg_ctl" "$NATS_BIN"
    select_native_node() { NODE_NATIVE_PATH=/usr/bin/node; NODE_NATIVE_VERSION=26.14.0; }
    tool_at_least() { [[ "$1" == "$2" ]]; }
    resolve_latest_asset() {
        case "$1" in
            node) RESOLVED_VERSION=26.14.0 ;;
            nats-server) RESOLVED_VERSION=2.15.3 ;;
            postgres) RESOLVED_VERSION=19.0 ;;
        esac
        RESOLVED_ROW=$'fixture\tdarwin\tarm64\t'"$RESOLVED_VERSION"$'\t-\t-\t-\tunsupported'
        RESOLVED_KIND=unsupported
    }
    source ${JSON.stringify(path.join(root,'部署/公共组件/依赖版本/postgres.sh'))}
    export FIXTURE_PG_VERSION=19.0
    JOBS_IM_PG_BIN="$PG_BIN" jobsim_find_pg_tools pg_ctl
    verify_native_tool_targets > "$2/pg19.txt" || exit $?
    grep -Fq 'PostgreSQL 官方最新=19.0；本机=19.0；本实例要求 19.x' "$2/pg19.txt"
    export FIXTURE_PG_VERSION=18.7
    result=0
    (verify_native_tool_targets) > "$2/wrong-version.txt" || result=$?
    [[ "$result" == 2 ]]
    grep -Fq '请为 JobsIM 提供 PostgreSQL 19.x 配套工具' "$2/wrong-version.txt"
    if JOBS_IM_PG_BIN="$PG_BIN" jobsim_find_pg_tools pg_ctl; then exit 93; fi
    print 18 > "$STATE/MainDatabase/PG_VERSION"
    print 18 > "$STATE/JournalDatabase/PG_VERSION"
    JOBS_IM_PG_BIN="$PG_BIN" jobsim_find_pg_tools pg_ctl
    verify_native_tool_targets > "$2/pg18.txt" || exit $?
    grep -Fq 'PostgreSQL 官方最新=19.0；本机=18.7；本实例要求 18.x' "$2/pg18.txt"
    print 19 > "$STATE/JournalDatabase/PG_VERSION"
    if jobsim_pg_required_major; then exit 94; fi
  `],
  ['旧设备号变化时按卷UUID接续且重复核验不改账本', String.raw`
    ledger="$STATE/.Deployment"
    recorded_device=$(( $(stat -f %d "$STATE") + 1 ))
    write_legacy_origin_fixture "$recorded_device"
    cp "$ledger/resources.tsv" "$2/original-resources"
    prepare_state
    [[ "$LOCK_HELD" == 1 ]]
    [[ "$(sed -n '1p' "$ledger/origin")" == JobsIM-resources-v2 ]]
    disk="$(/bin/df -P "$STATE" | awk 'NR==2 {print $1}')"
    volume="$(/usr/sbin/diskutil info -plist "$disk" | /usr/bin/plutil -extract VolumeUUID raw -o - -)"
    [[ -n "$volume" && "$(sed -n '4p' "$ledger/origin")" == "$volume:$(stat -f %i "$STATE")" ]]
    [[ "$(sed -n '6p' "$ledger/origin")" == "$recorded_device" ]]
    cmp -s "$ledger/resources.tsv" "$2/original-resources"
    [[ "$(cat "$STATE/MainDatabase/record")" == synthetic-business ]]
    [[ "$(cat "$STATE/JournalDatabase/record")" == synthetic-journal ]]
    origin_verify_tree
    origin_directory NewArtifact
    [[ "$(awk -F '\t' '$2=="NewArtifact" {print $4}' "$ledger/resources.tsv")" == "$volume:$(stat -f %i "$STATE/NewArtifact")" ]]
    cp "$ledger/origin" "$2/migrated-origin"
    cp "$ledger/resources.tsv" "$2/migrated-resources"
    release_lock
    remounted_device=$(( recorded_device + 1 ))
    resource_stat_identity() {
        local inode
        inode="$(/usr/bin/stat -f %i "$1")" || return $?
        printf '%s:%s\n' "$remounted_device" "$inode"
    }
    acquire_lock
    origin_upgrade
    origin_verify_tree
    cmp -s "$ledger/origin" "$2/migrated-origin"
    cmp -s "$ledger/resources.tsv" "$2/migrated-resources"
    undeploy_snapshot
    [[ "$(awk -F '\t' '$1=="MainDatabase/record" {print $3}' "$ledger/undeploy/plan.tsv")" == "$volume:$(stat -f %i "$STATE/MainDatabase/record")" ]]
    undeploy_verify_plan
    release_lock
  `],
  ['卷UUID不同而inode相同仍拒绝', String.raw`
    ledger="$STATE/.Deployment"
    [[ "$(sed -n '1p' "$ledger/origin")" == JobsIM-resources-v2 ]]
    other_volume=11111111-2222-3333-4444-555555555555
    [[ "$(sed -n '4p' "$ledger/origin")" != "$other_volume:$(stat -f %i "$STATE")" ]]
    awk -v identity="$other_volume:$(stat -f %i "$STATE")" 'NR==4 {$0=identity} {print}' "$ledger/origin" > "$2/foreign-origin"
    cp "$2/foreign-origin" "$ledger/origin"
    if origin_load; then exit 48; fi
    cmp -s "$ledger/origin" "$2/foreign-origin"
    [[ -f "$STATE/MainDatabase/record" ]]
  `],
  ['旧账本单项inode改变时拒绝迁移', String.raw`
    (( $+functions[origin_upgrade] ))
    ledger="$STATE/.Deployment"
    recorded_device=$(( $(stat -f %d "$STATE") + 1 ))
    write_legacy_origin_fixture "$recorded_device"
    cp "$ledger/origin" "$2/original-origin"
    cp "$ledger/resources.tsv" "$2/original-resources"
    mv "$STATE/Bin" "$2/original-bin"
    mkdir "$STATE/Bin"
    acquire_lock
    if origin_upgrade; then exit 45; fi
    release_lock
    cmp -s "$ledger/origin" "$2/original-origin"
    cmp -s "$ledger/resources.tsv" "$2/original-resources"
    [[ -d "$2/original-bin" && -d "$STATE/Bin" && "$(cat "$STATE/MainDatabase/record")" == synthetic-business ]]
  `],
  ['旧设备号变化且实例部署身份不匹配时保留原点', String.raw`
    (( $+functions[origin_upgrade] ))
    ledger="$STATE/.Deployment"
    recorded_device=$(( $(stat -f %d "$STATE") + 1 ))
    write_legacy_origin_fixture "$recorded_device"
    print 22222222-2222-4222-8222-222222222222 > "$ledger/deployment"
    cp "$ledger/origin" "$2/original-origin"
    cp "$ledger/resources.tsv" "$2/original-resources"
    acquire_lock
    if origin_upgrade; then exit 49; fi
    release_lock
    cmp -s "$ledger/origin" "$2/original-origin"
    cmp -s "$ledger/resources.tsv" "$2/original-resources"
    [[ "$(cat "$ledger/deployment")" == 22222222-2222-4222-8222-222222222222 ]]
    [[ "$(cat "$STATE/MainDatabase/record")" == synthetic-business ]]
  `],
  ['旧反部署断点的设备号匹配时继续核验且保留原快照', String.raw`
    ledger="$STATE/.Deployment"
    origin_verify_tree
    undeploy_snapshot
    recorded_device="$(stat -f %d "$STATE")"
    write_legacy_origin_fixture "$recorded_device"
    write_legacy_plan_fixture "$recorded_device"
    cp "$ledger/origin" "$2/original-origin"
    cp "$ledger/undeploy/plan.tsv" "$2/original-plan"
    acquire_lock
    origin_upgrade
    undeploy_verify_plan
    release_lock
    cmp -s "$ledger/origin" "$2/original-origin"
    cmp -s "$ledger/undeploy/plan.tsv" "$2/original-plan"
    [[ -f "$STATE/MainDatabase/record" ]]
  `],
  ['旧反部署断点设备号漂移时保留原快照和资源', String.raw`
    (( $+functions[origin_upgrade] ))
    ledger="$STATE/.Deployment"
    origin_verify_tree
    undeploy_snapshot
    recorded_device=$(( $(stat -f %d "$STATE") + 1 ))
    write_legacy_origin_fixture "$recorded_device"
    write_legacy_plan_fixture "$recorded_device"
    cp "$ledger/origin" "$2/original-origin"
    cp "$ledger/resources.tsv" "$2/original-resources"
    cp "$ledger/undeploy/plan.tsv" "$2/original-plan"
    acquire_lock
    if origin_upgrade; then exit 46; fi
    if undeploy_verify_plan; then exit 47; fi
    release_lock
    cmp -s "$ledger/origin" "$2/original-origin"
    cmp -s "$ledger/resources.tsv" "$2/original-resources"
    cmp -s "$ledger/undeploy/plan.tsv" "$2/original-plan"
    [[ "$(cat "$ledger/undeploy/phase")" == prepared && -f "$STATE/MainDatabase/record" ]]
  `],
  ['旧清理策略保护独立journal和密钥', 'origin_verify_tree; undeploy_snapshot; undeploy_delete_plan; [[ ! -e "$STATE/MainDatabase" && ! -e "$STATE/Application/record" && -f "$STATE/Application/instance.json" && -f "$STATE/JournalDatabase/record" && -f "$STATE/Secrets/record" && -f "$STATE/TLS/record" ]]'],
  ['未知顶层拒绝', 'print keep > "$STATE/unknown"; if origin_verify_tree; then exit 22; fi; [[ -f "$STATE/unknown" && -f "$STATE/Application/record" ]]'],
  ['嵌套链接拒绝且目标保留', 'print keep > "$2/external"; ln -s "$2/external" "$STATE/Application/link"; if origin_verify_tree; then exit 23; fi; [[ "$(cat "$2/external")" == keep ]]'],
  ['目录对象替换拒绝', 'origin_verify_tree; undeploy_snapshot; mv "$STATE/Bin" "$2/old-bin"; mkdir "$STATE/Bin"; if undeploy_verify_plan; then exit 24; fi; [[ -d "$STATE/Bin" ]]'],
  ['确认后正文变化拒绝', 'origin_verify_tree; undeploy_snapshot; print changed >> "$STATE/Application/record"; if undeploy_verify_plan; then exit 25; fi; [[ -f "$STATE/MainDatabase/record" ]]'],
  ['确认后新增子项拒绝', 'origin_verify_tree; undeploy_snapshot; print keep > "$STATE/Application/new-file"; if undeploy_verify_plan; then exit 26; fi; [[ -f "$STATE/Application/new-file" ]]'],
  ['中断断点续删不重初始化', 'origin_verify_tree; undeploy_snapshot; first="$(head -1 "$STATE/.Deployment/undeploy/plan.tsv" | cut -f1)"; print deleting > "$STATE/.Deployment/undeploy/phase"; if [[ -d "$STATE/$first" ]]; then rmdir "$STATE/$first"; else rm "$STATE/$first"; fi; undeploy_delete_plan; [[ -f "$STATE/JournalDatabase/record" && ! -e "$STATE/MainDatabase" ]]'],
  ['仅移除匹配本机reference', 'DEFAULT_INSTANCE_STATE="$STATE"; mkdir -p "$REF_DIR"; printf "JobsIM-instance-ref-v1\\n%s\\n%s\\n%s\\n" "$REPO_ID" "11111111-1111-4111-8111-111111111111" "$(id -u)" > "$REF_FILE"; origin_verify_tree; undeploy_snapshot; undeploy_delete_plan; [[ ! -e "$REF_FILE" ]]'],
  ['错误reference保留', 'DEFAULT_INSTANCE_STATE="$STATE"; mkdir -p "$REF_DIR"; printf "JobsIM-instance-ref-v1\\n%s\\nwrong\\n%s\\n" "$REPO_ID" "$(id -u)" > "$REF_FILE"; if remove_instance_reference; then exit 27; fi; [[ -f "$REF_FILE" ]]'],
  ['显式隔离state不处理默认reference', 'mkdir -p "$REF_DIR"; print unrelated > "$REF_FILE"; remove_instance_reference; [[ "$(cat "$REF_FILE")" == unrelated ]]'],
  ['新旧根目录同时存在同 ID 实例时拒绝接管', freshReferenceFixture + String.raw`
    mkdir -p "$old_state" "$LEGACY_INSTANCES/$old_id"
    if configure_instance_paths; then exit 71; fi
    [[ -d "$old_state" && -d "$LEGACY_INSTANCES/$old_id" ]]
    cmp "$REF_FILE" "$old_ref"
  `],
  ['旧实例缺失时默认取消，保留原引用和备份', freshReferenceFixture + String.raw`
    choice=cancel
    if offer_fresh_local_instance; then exit 72; fi
    [[ "$offers" == 1 && "$REPO_ID" == "$old_id" && "$STATE" == "$old_state" &&
       ! -e "$STATE" && "$(cat "$old_backup/old.cms")" == retained ]]
    cmp "$REF_FILE" "$old_ref"
  `],
  ['自动确认、显式路径及已有旧实例均不允许另建', freshReferenceFixture + String.raw`
    YES=1; offer_fresh_local_instance
    YES=0; EXPLICIT_STATE=1; offer_fresh_local_instance
    EXPLICIT_STATE=0; mkdir -p "$LEGACY_INSTANCES/$old_id"
    offer_fresh_local_instance
    [[ "$offers" == 0 && "$REPO_ID" == "$old_id" && ! -e "$STATE" ]]
    cmp "$REF_FILE" "$old_ref"
  `],
  ['从零部署到独立目录，切换引用时逐字节留档', freshReferenceFixture + String.raw`
    prepare_fresh_fixture
    new_id="$REPO_ID"
    write_instance_reference "$deployment"
    previous=("$REF_DIR"/previous-*.ref(N))
    [[ $#previous == 1 && ! -L "$previous[1]" && ! "$previous[1]" -ef "$REF_FILE" ]]
    cmp "$previous[1]" "$old_ref"
    read_instance_reference
    [[ "$REF_ID" == "$new_id" && "$REF_DEPLOYMENT" == "$deployment" &&
       ! -e "$old_state" && "$(cat "$old_backup/old.cms")" == retained ]]
    assert_owner
    release_lock
  `],
  ['原引用被并发切换时拒绝覆盖', freshReferenceFixture + String.raw`
    prepare_fresh_fixture
    printf 'JobsIM-instance-ref-v1\n%s\n%s\n%s\n' "$old_id" 33333333-3333-4333-8333-333333333333 "$(id -u)" > "$2/其他引用"
    cp "$2/其他引用" "$REF_FILE"
    if write_instance_reference "$deployment"; then exit 73; fi
    cmp "$REF_FILE" "$2/其他引用"
    release_lock
  `],
  ['yes不能旁路EOF清理确认', 'if confirm_cleanup < /dev/null; then exit 28; fi; [[ -f "$STATE/MainDatabase/record" ]]'],
  ['非空输入取消', 'if confirm_cleanup <<< cancel; then exit 29; fi; [[ -f "$STATE/MainDatabase/record" ]]'],
  ['空行确认保留实际选择', 'confirm_cleanup <<< ""; [[ "$DATA_CHOICE" == clear ]]'],
  ['旧缺原点不得追认清理', 'mv "$STATE/.Deployment" "$2/old-ledger"; if origin_load; then exit 30; fi; [[ -f "$STATE/MainDatabase/record" ]]'],
  ['归零备份失败不开始清除', String.raw`
    export HOME="$2/隔离用户"
    mkdir -p "$HOME/Library/Application Support/JobsIM/CLI"
    source "$REPO/部署/公共组件/数据库数据归零/reset.sh"
    reset_target="$2/backup_target"; mkdir "$reset_target"
    ROLES=(identity); RESET_BACKUP_ROOT="$reset_target"
    jobsim_reset_execute_sql(){ [[ "$2" == 0 ]]; }
    # 记录预检和备份顺序，备份失败后不能调用清理阶段。
    jobsim_reset_cli(){ print -r -- "$1" >> "$STATE/steps"; }
    backup_instance(){ print backup >> "$STATE/steps"; return 31; }
    if jobsim_reset_apply; then exit 32; fi
    [[ "$(cat "$STATE/steps")" == $'check\nbackup' ]]
    [[ "$(cat "$STATE/MainDatabase/record")" == synthetic-business && ! -e "$STATE/Application/database-reset.pending" ]]
  `],
  ['新反部署选择跳过时保留业务数据并继续撤回', String.raw`
    BACKUPS="$2/backups"
    prepare_selector(){ return 0; }; find_tools(){ return 0; }; confirm_action(){ return 0; }
    pick_operation(){ SELECTED_OPERATION=cleanup; }
    stop_backend(){ return 0; }; stop_tunnel(){ return 0; }; stop_nats(){ return 0; }; stop_clusters(){ return 0; }
    undeploy_instance <<< ""
    [[ "$(cat "$STATE/.Deployment/undeploy/data-choice")" == preserve &&
       "$(cat "$STATE/MainDatabase/record")" == synthetic-business &&
       "$(cat "$STATE/Application/record")" == synthetic-owned &&
       ! -e "$STATE/Bin" && "$LOCK_HELD" == 0 ]]
  `],
  ['条件调用也必须传播broker清单失败', backupCase('broker')],
  ['dump失败保留此前导出，不生成完整备份', backupCase('dump')],
  ['pg_restore清单失败保留此前导出', backupCase('restore')],
  ['旧实例缺失TLS时禁止创建空目录', backupCase('missing-tls')],
  ['磁盘检查后实例和恢复密钥被移走，不重建上层目录', backupCase('budget')],
  ['打包时实例连锁移走，不重建原路径', backupCase('moved')],
  ['打包时同名实例被替换，不动新实例', backupCase('replaced')],
  ['打包时同PID换锁，不动新锁', backupCase('lock')],
  ['打包时TLS缺失，保留原导出', backupCase('tls')],
  ['打包时仅移走原实例身份，保留原导出', backupCase('instance')],
  ['打包时仅移走服务端私钥，保留原导出', backupCase('key')],
  ['打包时单独替换身份库凭据，不发布归档', backupCase('password')],
  ['tar输出完整流后失败仍禁止发布', backupCase('tar')],
  ['正式备份可解密并核对清单和摘要，成功清理暂存', backupCase('success')],
  ['条件调用不能吞集群身份失败', String.raw`print synthetic > "$STATE/Secrets/operator.password"; print 18 > "$STATE/MainDatabase/PG_VERSION"; PG_BIN=/nonexistent-tools; check_cluster(){ return 42; }; code=0; prepare_clusters || code=$?; [[ "$code" == 42 && -f "$STATE/MainDatabase/record" ]]`],
  ['实际磁盘4GiB门禁及超大预算拒绝', 'available="$(/bin/df -Pk "$STATE" | awk \'END{print $4}\')"; result=0; require_host_space 0 "$STATE" || result=$?; if (( available < 4194304 )); then [[ "$result" == 2 ]]; else [[ "$result" == 0 ]]; fi; if require_host_space 9223372036854775807 "$STATE"; then exit 35; fi; [[ -f "$STATE/MainDatabase/record" ]]'],
  ['本地访问默认局域网且仅设两个选项，选择前不准备穿透', String.raw`
    CLOUDFLARED_EXECUTABLE=''; PUBLIC_HOST=127.0.0.1; prepare_selector(){ return 0; }
    LOG_FILE="$2/部署提示.log"; BACKUPS="$2/备份"; configure_instance_paths(){ return 0; }
    wifi_lan_ip(){ print '192.168.50.77'; }
    pick_operation(){
        if [[ "$1" == 部署模式 ]]; then
            SELECTED_OPERATION=local
        elif [[ "$1" == 本地调试访问方式 && $# == 5 && "$3" == 1 &&
                "$4" == $'lan\t局域网 IP（同网真机，默认）' && "$5" == $'quick\t局域网 IP ＋ 临时 HTTPS 域名（Cloudflare Tunnel）' ]]; then
            [[ "$2" == *'按回车确认当前项'* ]] &&
                grep -Fq '本地调试访问方式｜请在菜单中用方向键选择，再按回车确认。' "$LOG_FILE" || return 44
            SELECTED_OPERATION=quick
        else
            return 43
        fi
    }
    select_im_mode
    grep -Fq '已选本地调试访问方式：局域网和 Cloudflare Tunnel。' "$LOG_FILE"
    [[ "$DEPLOY_MODE" == local && "$LOCAL_ACCESS" == lan && "$QUICK_REQUESTED" == 1 && "$JOBS_IM_PUBLIC_URL" == "https://192.168.50.77:$HTTPS_PORT" && -z "$CLOUDFLARED_EXECUTABLE" ]]
  `],
  ['前端收据匹配本机部署身份并可安全重复发布', String.raw`
    RUN_DIR="$2/诊断"; mkdir "$RUN_DIR"; LOG_FILE="$RUN_DIR/run.log"
    DEPLOY_MODE=local; LOCAL_ACCESS=lan; PUBLIC_HOST=192.168.50.77
    receipt_id=5a0fe267-2362-413e-b85b-6b73b3ebd9fd
    printf '{"deploymentId":"%s"}\n' "$receipt_id" > "$STATE/Application/instance.json"
    local_api_json(){ [[ "$1" == /api/bootstrap ]] && printf '{"deploymentId":"%s"}\n' "$fixture_id"; }
    fixture_id=1a0fe267-2362-413e-b85b-6b73b3ebd9fd
    if write_frontend_build_receipt 'https://192.168.50.77:9443'; then exit 55; fi
    [[ ! -e "$STATE/frontend-build.json" && ! -s "$LOG_FILE" ]]
    fixture_id="$receipt_id"; acquire_lock
    write_frontend_build_receipt 'https://192.168.50.77:9443'
    [[ "$(plutil -extract mode raw -o - "$STATE/frontend-build.json")" == debug ]]
    [[ "$(plutil -extract url raw -o - "$STATE/frontend-build.json")" == 'https://192.168.50.77:9443' ]]
    DEPLOY_MODE=server; verify_public_origin(){ return 57; }
    if write_frontend_build_receipt 'https://example.invalid'; then exit 58; fi
    verify_public_origin(){ [[ "$1" == https://example.invalid ]]; }
    write_frontend_build_receipt 'https://example.invalid'
    [[ "$(plutil -extract url raw -o - "$STATE/frontend-build.json")" == 'https://example.invalid:443' ]]
    [[ "$(plutil -extract mode raw -o - "$STATE/frontend-build.json")" == online ]]
    grep -Fx '部署方式：正式上线' "$LOG_FILE"
    ! grep -Fq $'\033' "$LOG_FILE"
    release_lock
  `],
  ['只读正式计划与正式部署定位一致，显式目录优先', String.raw`
    DEFAULT_INSTANCE_STATE="$STATE"; PUBLIC_HOST=127.0.0.1; SERVICES=(gateway)
    JOBS_IM_BACKUP_DIR="$2/备份"; JOBS_IM_RECOVERY_DIR="$2/恢复"
    parse_arguments plan --mode server
    [[ "$STATE" == "$DEFAULT_INSTANCE_STATE-server" && ! -e "$STATE" && "$NATS_STORE" == "$STATE/Application/JetStream" ]]
    parse_arguments status --mode server --state "$2/指定"
    [[ "$STATE" == "$2/指定" && ! -e "$STATE" ]]
    if parse_arguments plan --mode invalid 2>"$2/invalid"; then exit 63; else [[ "$?" == 2 ]]; fi
    grep -Fxq -- '--mode 须为 local 或 server。' "$2/invalid"
    if parse_arguments stop --mode server 2>"$2/unsupported"; then exit 64; else [[ "$?" == 2 ]]; fi
    grep -Fq -- '--mode仅供只读计划' "$2/unsupported"
  `],
  ['正式上线从独立实例重新计算 broker 和备份路径', String.raw`
    MAIN_PORT=16543; JOURNAL_PORT=16544; HTTPS_PORT=9443; ROLE_PORT=18101; NATS_PORT=4222
    NATS_MAX_FILE=536870912; NATS_MAX_MEMORY=33554432; SERVICES=(gateway)
    DEFAULT_INSTANCE_STATE="$STATE"; ACTION=run; DEPLOY_MODE=''; PUBLIC_HOST=127.0.0.1
    JOBS_IM_BACKUP_DIR="$2/备份"; JOBS_IM_RECOVERY_DIR="$2/恢复"
    configure_instance_paths
    [[ "$NATS_CONFIG" == "$STATE/Secrets/nats.conf" && "$JOBS_IM_NATS_TOKEN_FILE" == "$STATE/Secrets/nats.token" ]]
    prepare_selector(){ return 0; }; pick_operation(){ SELECTED_OPERATION=server; }
    JOBS_IM_PUBLIC_URL=https://example.invalid
    select_im_mode
    configure_instance_paths
    [[ "$DEPLOY_MODE" == server && "$STATE" == "$DEFAULT_INSTANCE_STATE-server" &&
       "$NATS_STORE" == "$STATE/Application/JetStream" && "$JOBS_IM_NATS_TOKEN_FILE" == "$STATE/Secrets/nats.token" ]]
  `],
  ['显式选择同一 Wi-Fi 真机调试启用局域网和 iPhone 重发菜单', String.raw`
    RUN_DIR="$2/诊断"; mkdir "$RUN_DIR"
    PUBLIC_URL=''; PUBLIC_HOST=127.0.0.1; QR_PAGE=''; CLOUDFLARED_EXECUTABLE=''
    BACKUPS="$2/备份"
    FZF_EXECUTABLE=/usr/bin/true
    confirm_action(){ return 0; }
    require_web_source(){ return 0; }
    local_api_json(){ if [[ "$1" == *.js ]]; then printf '200 application/javascript'; else printf 200; fi; }
    configure_instance_paths(){ return 0; }
    prepare_selector(){ return 0; }
    pick_operation(){
        case "$1" in
            部署模式) SELECTED_OPERATION=local ;;
            本地调试访问方式)
                [[ $# == 5 && "$4" == $'lan\t局域网 IP（同网真机，默认）' ]] || return 44
                SELECTED_OPERATION=lan ;;
            其他) printf '%s\n' "$@" > "$RUN_DIR/other-menu"; return 10 ;;
            *) return 44 ;;
        esac
    }
    wifi_lan_ip(){ print '192.168.50.77'; }
    require_host_space(){ return 0; }
    prepare_im_tools(){ return 0; }
    apply_owner_relocation(){ return 0; }
    backup_instance(){ return 0; }
    stop_backend(){ return 0; }
    stop_nats(){ return 0; }
    stop_clusters(){ return 0; }
    check_ports(){ return 0; }
    prepare_clusters(){ return 0; }
    prepare_databases(){ return 0; }
    prepare_tls(){ return 0; }
    prepare_lan_tls(){ return 0; }
    build_backend(){ print backend >> "$RUN_DIR/order"; }
    prepare_web_runtime(){ return 0; }
    start_nats(){ return 0; }
    launch_im_backend(){ [[ "$1" == "https://192.168.50.77:$HTTPS_PORT" ]] && print health >> "$RUN_DIR/order"; }
    write_frontend_build_receipt(){ print receipt >> "$RUN_DIR/order"; }
    build_web(){ [[ "$1" == "$STATE/frontend-build.json" && "$2" == "$STATE/TLS/ca.crt" ]] && print web >> "$RUN_DIR/order"; }
    attempt_public_access(){ return 45; }
    write_connection(){ return 0; }
    mobile_files(){ print -r -- "$*" >> "$RUN_DIR/order"; }
    handoff_lan_files_to_iphone(){ [[ $# == 0 || "$1" == initial ]] && print iphone >> "$RUN_DIR/order"; }
    prepare_im_qr(){ return 0; }
    start_startup_guardian(){ return 0; }; stop_startup_guardian(){ return 0; }
    start_session_guardian(){ return 0; }
    monitor_im_session(){
        start_im_browser_menu
        wait "$BROWSER_MENU_PID"
    }
    run_instance < /dev/null || exit $?
    [[ "$DEPLOY_MODE" == local && "$LOCAL_ACCESS" == lan && "$PUBLIC_HOST" == 192.168.50.77 ]]
    [[ -z "$CLOUDFLARED_EXECUTABLE" && -z "$PUBLIC_URL" ]]
    [[ "$(cut -f1 "$RUN_DIR/menu.tsv")" == $'result\nwebsite\nadmin\nweb\ncli\nother' ]]
    run_im_other_menu
    grep -Fxq $'iphone\t重新发送移动端联调文件 · iPhone' "$RUN_DIR/other-menu"
    grep -Fxq $'android\t重新发送移动端联调文件 · Android' "$RUN_DIR/other-menu"
    grep -Fxq $'harmony\t重新发送移动端联调文件 · 鸿蒙' "$RUN_DIR/other-menu"
    grep -Fq '← 返回上一层' "$RUN_DIR/other-menu"
    [[ "$(cat "$RUN_DIR/order")" == $'backend\nhealth\nreceipt\nweb\nprepare https://192.168.50.77:19443\nsend all\niphone' ]]
  `],
  ['三端资料失败时不向配对 iPhone 单独发送，也不允许后续自动探测', String.raw`
    DEPLOY_MODE=local; LOCAL_ACCESS=lan; PUBLIC_HOST=192.168.50.77; MOBILE_BUILD_READY=1
    mobile_files(){ [[ "$1" == prepare ]] || touch "$STATE/other-attempt"; return 2; }
    handoff_lan_files_to_iphone(){ touch "$STATE/iphone-attempt"; }
    prepare_mobile_builds > "$STATE/terminal"
    [[ "$MOBILE_BUILD_READY" == 0 && ! -e "$STATE/iphone-attempt" && ! -e "$STATE/other-attempt" ]]
    grep -Fq '未就绪' "$STATE/terminal"
    if grep -Fq '可手动运行' "$STATE/terminal"; then exit 83; fi
  `],
  ['iPhone 重发菜单调用实际会话分支且保持后端运行', String.raw`
    RUN_DIR="$2/诊断"; mkdir "$RUN_DIR"
    DEPLOY_MODE=local; LOCAL_ACCESS=lan; PUBLIC_URL=''; TUNNEL_PID=''; QR_PAGE=''; QR_TERMINAL_SHOWN=0
    FZF_EXECUTABLE=fixture_iphone_menu
    fixture_iphone_menu(){ grep -Fx $'other\t其他'; }
    pick_operation(){ [[ "$1" == 其他 ]] || return 94; SELECTED_OPERATION=iphone; }
    handoff_lan_files_to_iphone(){
        if [[ "$1" == poll ]]; then
            print started > "$RUN_DIR/poll-started"
            /bin/sleep 3
            print finished > "$RUN_DIR/poll-finished"
            return 0
        fi
        [[ "$1" == retry && -z "$IPHONE_HANDOFF_PID" ]] || return 93
        if kill -0 "$poll_pid" 2>/dev/null; then return 93; fi
        kill -0 "$SERVER_PID" || return 93
        print -r -- "$1" > "$RUN_DIR/explicit-retry"
    }
    stop_backend(){ print unexpected-stop > "$RUN_DIR/unexpected-stop"; return 91; }
    (
        for attempt in {1..100}; do
            if [[ -f "$RUN_DIR/explicit-retry" ]]; then
                print running > "$RUN_DIR/backend-observed"
                exit 0
            fi
            /bin/sleep .05
        done
        exit 92
    ) &
    SERVER_PID=$!
    start_iphone_handoff_probe
    poll_pid="$IPHONE_HANDOFF_PID"
    for attempt in {1..20}; do
        [[ ! -f "$RUN_DIR/poll-started" ]] || break
        /bin/sleep .05
    done
    [[ -f "$RUN_DIR/poll-started" ]]
    start_im_browser_menu
    monitor_im_session < /dev/null
    grep -Fxq retry "$RUN_DIR/explicit-retry"
    grep -Fxq running "$RUN_DIR/backend-observed"
    [[ ! -e "$RUN_DIR/unexpected-stop" && ! -e "$RUN_DIR/poll-finished" ]]
    FZF_EXECUTABLE=/usr/bin/true
    for access in private quick server; do
        if [[ "$access" == server ]]; then DEPLOY_MODE=server; else DEPLOY_MODE=local; fi
        LOCAL_ACCESS="$access"
        start_im_browser_menu
        wait "$BROWSER_MENU_PID"
        [[ "$(cut -f1 "$RUN_DIR/menu.tsv")" == $'result\nwebsite\nadmin\nweb\ncli\nother' ]]
    done
  `],
  ['sync-iphone 核对现有后端归属、Wi-Fi 监听、严格 TLS 和身份才补送', String.raw`
    RUN_DIR="$2/诊断"; mkdir "$RUN_DIR"; LOG_FILE="$RUN_DIR/deploy.log"
    JOBS_IM_OPENSSL="$(command -v openssl)"
    deployment_id=11111111-1111-4111-8111-111111111111
    wifi_ip=192.168.50.77
    wifi_lan_ip(){ print -r -- "$wifi_ip"; }
    "$JOBS_IM_OPENSSL" req -x509 -newkey rsa:2048 -nodes -days 1 -subj '/CN=JobsIM Sync Fixture CA' \
        -keyout "$STATE/TLS/ca.key" -out "$STATE/TLS/ca.crt" >/dev/null 2>&1
    cat > "$STATE/Bin/JobsIMd" <<'SCRIPT'
#!/bin/sh
for attempt in $(seq 1 100); do
    [ ! -f "$2/fixture-release" ] || exit 0
    /bin/sleep .05
done
exit 94
SCRIPT
    chmod 700 "$STATE/Bin/JobsIMd"
    "$STATE/Bin/JobsIMd" --state "$STATE/Application" --addr "$wifi_ip:$HTTPS_PORT" \
        --tls-cert "$RUN_DIR/lan-tls.fixture/server.crt" --tls-key "$STATE/TLS/server.key" &
    fixture_backend_pid=$!
    print -r -- "$fixture_backend_pid" > "$STATE/Processes/server.pid"
    LC_ALL=C ps -p "$fixture_backend_pid" -o lstart= > "$STATE/Processes/server.start"
    for attempt in {1..20}; do
        if process_matches; then break; fi
        /bin/sleep .05
    done
    process_matches
    cp "$STATE/owner" "$2/original-owner"
    cp "$STATE/Processes/server.start" "$2/original-start"
    curl(){
        [[ $# == 12 && "$1" == --noproxy && "$2" == '*' && "$3" == --fail && "$4" == --silent && "$5" == --show-error &&
           "$6" == --cacert && "$7" == "$STATE/TLS/ca.crt" && "$8" == --resolve && "$9" == "$wifi_ip:$HTTPS_PORT:$wifi_ip" &&
           "$10" == --max-time && "$11" == 4 ]] || return 95
        local request="$12"
        print -r -- "$request" >> "$RUN_DIR/strict-tls.calls"
        case "$request" in
            "https://$wifi_ip:$HTTPS_PORT/api/health")
                if [[ "$scenario" == untrusted ]]; then return 60; fi
                if [[ "$scenario" == unhealthy ]]; then return 22; fi
                print '{"status":"ok"}' ;;
            "https://$wifi_ip:$HTTPS_PORT/api/bootstrap")
                local bootstrap_id="$deployment_id"
                if [[ "$scenario" == wrong-bootstrap ]]; then bootstrap_id=00000000-0000-4000-8000-000000000009; fi
                printf '{"deploymentId":"%s"}\n' "$bootstrap_id" ;;
            *) return 95 ;;
        esac
    }
    handoff_lan_files_to_iphone(){
        [[ "$1" == retry && "$SERVER_PID" == "$fixture_backend_pid" ]] && iphone_handoff_session_live || return 96
        print delivered > "$RUN_DIR/iphone-delivered.tsv"
    }
    for scenario in wrong-owner stale-process wrong-origin wrong-bind untrusted unhealthy wrong-bootstrap healthy quick; do
        cp "$2/original-owner" "$STATE/owner"
        cp "$2/original-start" "$STATE/Processes/server.start"
        origin_ip=192.168.50.77; wifi_ip=192.168.50.77
        case "$scenario" in
            wrong-owner) printf '/fixture/foreign-repo\n%s\n' "$(id -u)" > "$STATE/owner" ;;
            stale-process) print 'not this process' > "$STATE/Processes/server.start" ;;
            wrong-origin) origin_ip=127.0.0.1 ;;
            wrong-bind) wifi_ip=192.168.50.78; origin_ip="$wifi_ip" ;;
        esac
        if [[ "$scenario" == quick ]]; then
            printf '{"deploymentId":"%s","url":"https://fixture.trycloudflare.com","tlsTrust":"system"}\n' "$deployment_id" > "$STATE/connection.json"
            printf '{"mode":"debug","deploymentId":"%s","url":"https://%s:%s"}\n' "$deployment_id" "$origin_ip" "$HTTPS_PORT" > "$STATE/frontend-build.json"
        else
            printf '{"deploymentId":"%s","url":"https://%s:%s"}\n' "$deployment_id" "$origin_ip" "$HTTPS_PORT" > "$STATE/connection.json"
        fi
        : > "$RUN_DIR/strict-tls.calls"
        code=0
        sync_running_iphone > "$RUN_DIR/$scenario.log" 2>&1 || code=$?
        case "$scenario" in
            wrong-owner|stale-process|wrong-origin|wrong-bind) [[ "$code" == 2 && ! -s "$RUN_DIR/strict-tls.calls" ]] ;;
            untrusted) [[ "$code" == 60 && "$(wc -l < "$RUN_DIR/strict-tls.calls")" -eq 1 ]] ;;
            unhealthy) [[ "$code" == 22 && "$(wc -l < "$RUN_DIR/strict-tls.calls")" -eq 1 ]] ;;
            wrong-bootstrap) [[ "$code" == 2 && "$(wc -l < "$RUN_DIR/strict-tls.calls")" -eq 2 ]] ;;
            healthy|quick)
                [[ "$code" == 0 && "$(wc -l < "$RUN_DIR/strict-tls.calls")" -eq 2 ]]
                grep -Fxq delivered "$RUN_DIR/iphone-delivered.tsv"
                grep -Eq 'iOS Debug 同 Wi-Fi 证书联调码：[0-9]{6}$' "$RUN_DIR/healthy.log" ;;
        esac
        if [[ "$scenario" == quick ]]; then
            [[ "$(plutil -extract url raw -o - "$RUN_DIR/phone-connection.json")" == "https://$wifi_ip:$HTTPS_PORT" ]]
        elif [[ "$scenario" != healthy ]]; then
            [[ ! -e "$RUN_DIR/iphone-delivered.tsv" ]]
        fi
    done
    process_matches
    print done > "$STATE/Application/fixture-release"
    wait "$fixture_backend_pid"
  `],
  ['同一 Wi-Fi 真机接入说明写入纯文本日志', String.raw`
    DEPLOY_MODE=local; LOCAL_ACCESS=lan; PUBLIC_URL=''; PUBLIC_HOST=192.168.50.77
    RUN_DIR="$2"; LOG_FILE="$2/部署.log"; TERM=xterm-256color; fixture_ca_ready=1
    url="https://192.168.50.77:$HTTPS_PORT"; JOBS_IM_PUBLIC_URL="$url"; fixture_lan_url="$url"
    OPENSSL=fixture_openssl
    fixture_fingerprint='00:00:00:07'
    for byte in {1..28}; do fixture_fingerprint+=:00; done
    fixture_openssl(){ print -r -- "sha256 Fingerprint=$fixture_fingerprint"; }
    local_api_json(){
        case "$1" in
            /api/bootstrap) print '{"deploymentId":"fixture-id"}' ;;
            /api/deployment/connection.json) grep -Fq "\"url\":\"$fixture_lan_url\"" "$RUN_DIR/phone-connection.json" ;;
            /api/deployment/ca.crt) [[ "$fixture_ca_ready" == 1 ]] ;;
            *) return 45 ;;
        esac
    }
    origin_bind_deployment(){ :; }; write_instance_reference(){ :; }; origin_record(){ :; }
    write_connection > "$2/terminal.txt"
    grep -Fq "\"url\":\"$url\"" "$STATE/connection.json"
    for output in "$LOG_FILE" "$2/terminal.txt"; do
        grep -Fq '移动端设置（iOS、Android、鸿蒙' "$output"
        grep -Fq '「导入部署地址」' "$output"
        grep -Fq '「部署地址.json」' "$output"
        grep -Fq '「信任证书.crt」' "$output"
        grep -Fq "$RUN_DIR/phone-connection.json" "$output"
        if grep -Fxq "$url" "$output"; then exit 46; fi
        grep -Fxq "局域网部署地址下载：$url/api/deployment/connection.json" "$output"
        grep -Fxq "公开 CA 证书下载：$url/api/deployment/ca.crt" "$output"
        grep -Fq '也可手工填入用户端网址' "$output"
        grep -Fq '使用公网穿透时，同网真机请填局域网 HTTPS 网关' "$output"
        grep -Fq '实例专用证书信任' "$output"
        grep -Fq "$STATE/TLS/ca.crt" "$output"
        grep -Fq "$fixture_fingerprint" "$output"
        grep -Fq 'iOS Debug 同 Wi-Fi 证书联调码：000007' "$output"
        grep -Fq '指纹校验框输入六位码' "$output"
        grep -Fq '重新发送移动端联调文件' "$output"
        if grep -q $'\033' "$output"; then exit 46; fi
    done
    fixture_ca_ready=0
    write_connection > "$2/offline.txt"
    grep -Fq '未启用手机文件下载' "$2/offline.txt"
    grep -Fq "$STATE/TLS/ca.crt" "$2/offline.txt"
    if grep -Fq '/api/deployment/' "$2/offline.txt"; then exit 46; fi
    LOCAL_ACCESS=quick; fixture_ca_ready=1
    write_connection before-tunnel > "$2/before-tunnel.txt"
    PUBLIC_URL='https://fixture.trycloudflare.com'
    write_connection > "$2/quick.txt"
    grep -Fq '「导入部署地址」' "$2/quick.txt"
    grep -Fq '"url":"https://fixture.trycloudflare.com"' "$STATE/connection.json"
    grep -Fq "\"url\":\"$url\"" "$RUN_DIR/phone-connection.json"
    grep -Fq "局域网部署地址下载：$url/api/deployment/connection.json" "$2/before-tunnel.txt"
    grep -Fq 'iOS Debug 同 Wi-Fi 证书联调码：000007' "$2/before-tunnel.txt"
    grep -Fq '同网真机继续使用已显示的局域网 HTTPS 网关' "$2/quick.txt"
    if grep -Eq '/api/deployment/|证书联调码' "$2/quick.txt"; then exit 46; fi
    if grep -Fq 'https://fixture.trycloudflare.com/api/deployment/' "$2/quick.txt"; then exit 46; fi
    LOCAL_ACCESS=private; PUBLIC_URL=''; JOBS_IM_PUBLIC_URL="https://127.0.0.1:$HTTPS_PORT"
    write_connection > "$2/local.txt"
    if grep -Eq '「导入部署地址」|证书联调码' "$2/local.txt"; then exit 46; fi
  `],
  ['ngrok 仅从 LAN 运行辅助入口明确确认一次', String.raw`
    RUN_DIR="$2/诊断"; mkdir "$RUN_DIR"; LOG_FILE="$RUN_DIR/run.log"
    DEPLOY_MODE=local; LOCAL_ACCESS=lan; NGROK_SHARE_TOKEN=fixture; NGROK_CA_SHARE_REQUESTED=0
    ngrok(){ return 92; }
    request_ngrok_ca_share <<< cancel
    [[ ! -e "$RUN_DIR/phone-ca-ngrok-request" && "$NGROK_CA_SHARE_REQUESTED" == 0 ]]
    print 'https://fixture.invalid/ca.crt' > "$RUN_DIR/phone-ca-ngrok-url"
    request_ngrok_ca_share <<< ''
    [[ "$(cat "$RUN_DIR/phone-ca-ngrok-request")" == share-ca-v1 && "$NGROK_CA_SHARE_REQUESTED" == 1 ]]
    grep -Fq 'https://fixture.invalid/ca.crt' "$LOG_FILE"
    rm "$RUN_DIR/phone-ca-ngrok-request"
    request_ngrok_ca_share < /dev/null
    [[ ! -e "$RUN_DIR/phone-ca-ngrok-request" ]]
    LOCAL_ACCESS=quick; NGROK_CA_SHARE_REQUESTED=0
    request_ngrok_ca_share <<< ''
    [[ ! -e "$RUN_DIR/phone-ca-ngrok-request" ]]
  `],
  ['六位联调校验码包含前导零并支持完整 SHA-256 指纹', String.raw`
    suffix=''
    for byte in {1..28}; do suffix+=:00; done
    [[ "$(lan_ca_debug_code "00:00:00:07$suffix")" == 000007 ]]
    [[ "$(lan_ca_debug_code "FF:FF:FF:FF$suffix")" == 967295 ]]
    [[ "$(lan_ca_debug_code "ab:cd:ef:01$suffix")" == 400001 ]]
    compact="00:00:00:07$suffix"
    [[ "$(lan_ca_debug_code "$(printf '%s' "$compact" | tr -d :)")" == 000007 ]]
    if lan_ca_debug_code '00:00:00:07'; then exit 96; fi
    if lan_ca_debug_code "FF:FF:FF:FG$suffix"; then exit 97; fi
  `],
  ['iPhone 自动交付只传本轮两份公开材料并在重装后补发', String.raw`
    OPENSSL="$(command -v openssl)"; if (( $+JOBS_IM_OPENSSL )); then OPENSSL="$JOBS_IM_OPENSSL"; fi
    DEPLOY_MODE=local; LOCAL_ACCESS=lan; PUBLIC_HOST=192.168.50.77
    "$OPENSSL" req -x509 -newkey rsa:2048 -nodes -days 1 -subj '/CN=JobsIM Fake Phone CA' -keyout "$STATE/TLS/ca.key" -out "$STATE/TLS/ca.crt" >/dev/null 2>&1
    fingerprint="$("$OPENSSL" x509 -in "$STATE/TLS/ca.crt" -noout -fingerprint -sha256 | cut -d= -f2)"
    descriptor='11111111-1111-4111-8111-111111111111'
    printf '{"deploymentId":"%s","url":"https://%s:%s","caSha256":"%s"}\n' "$descriptor" "$PUBLIC_HOST" "$HTTPS_PORT" "$fingerprint" > "$STATE/connection.json"
    cp "$STATE/connection.json" "$2/original-connection.json"
    cp "$STATE/TLS/ca.crt" "$2/original-ca.crt"
    phone="$2/只在夹具中的 iPhone"; mkdir -p "$phone/Documents"
    print fixture-retained > "$phone/Documents/connection.json"
    container_id=00000000-0000-4000-8000-000000000001
    send_iphone_debug_configuration() {
        printf '%s\t%s\n' "$2" "$3" > "$RUN_DIR/iphone-debug-delivered.tsv"
    }
    clean_previous_iphone_handoffs() {
        if [[ "$scenario" == success && "$2" == 11111111-1111-4111-8111-222222222222 && "$3" == 00008110-012345678901800E &&
              "$4" == JobsIM-LAN-* && "$5" == "$descriptor" && "$6" == "$fingerprint" &&
              -f "$1/$4/部署地址.json" && -f "$1/$4/信任证书.crt" &&
              -f "$1/readback/$4/部署地址.json" && -f "$1/readback/$4/信任证书.crt" ]]; then
            print cleanup >> "$calls"
        else
            print cleanup-invalid >> "$calls"
            return 86
        fi
    }
    jobs_im_coredevice() {
        if [[ "$1" == --find && "$2" == devicectl ]]; then
            print 'lookup' >> "$calls"
            [[ "$scenario" != missing-tool ]]
            return $?
        fi
        [[ "$1" == devicectl ]] || return 81
        shift
        local kind="$1:$2" action='' file_json='' phone_source='' phone_dest='' bundle='' domain='' device='' filter='' subdir='' container_paths=0
        if [[ "$kind" == device:info || "$kind" == device:copy ]]; then action=":$3"; shift 3; else shift 2; fi
        print -r -- "$kind$action" >> "$calls"
        while (( $# )); do
            case "$1" in
                --json-output) file_json="$2"; shift 2 ;;
                --source) phone_source="$2"; shift 2 ;;
                --destination) phone_dest="$2"; shift 2 ;;
                --domain-identifier|--bundle-id) bundle="$2"; shift 2 ;;
                --domain-type) domain="$2"; shift 2 ;;
                --filter) filter="$2"; shift 2 ;;
                --device) device="$2"; shift 2 ;;
                --subdirectory) subdir="$2"; shift 2 ;;
                --include-container-paths) container_paths=1; shift ;;
                --timeout) (( $2 >= 1 && $2 <= 10 )) || return 81; shift 2 ;;
                --remove-existing-content) return 81 ;;
                *) shift ;;
            esac
        done
        if [[ "$kind$action" != list:devices ]]; then
            [[ "$bundle" == com.jobs.im && "$device" == 11111111-1111-4111-8111-222222222222 ]] || return 81
        fi
        case "$kind$action" in
            list:devices)
                [[ "$filter" == *"reality = 'physical'"* && "$filter" == *"deviceType = 'iPhone'"* && "$filter" == *"tunnelState = 'connected'"* ]] || return 81
                local entries='{"identifier":"11111111-1111-4111-8111-222222222222","hardwareProperties":{"udid":"00008110-012345678901800E"}}'
                if [[ "$scenario" == none ]]; then entries=''; fi
                if [[ "$scenario" == multiple ]]; then entries="$entries,$entries"; fi
                printf '{"info":{"outcome":"success"},"result":{"devices":[%s]}}\n' "$entries" > "$file_json" ;;
            device:info:apps)
                [[ "$container_paths" == 1 ]] || return 81
                local installed app_query current_container="$container_id"
                app_query="$(grep -c '^device:info:apps$' "$calls")"
                case "$scenario:$app_query" in
                    invalid-container:*) current_container='not-a-valid-container' ;;
                    replaced-before-copy:2|replaced-after-copy:3) current_container=00000000-0000-4000-8000-000000000009 ;;
                esac
                installed="$(printf '{"bundleIdentifier":"com.jobs.im","dataContainerPath":"/private/var/mobile/Containers/Data/Application/%s"}' "$current_container")"
                if [[ "$scenario" == missing-app ]]; then installed=''; fi
                printf '{"info":{"outcome":"success"},"result":{"apps":[%s]}}\n' "$installed" > "$file_json" ;;
            device:info:files)
                [[ "$domain" == appDataContainer && "$subdir" == Documents && "$filter" == "name = 'JobsIM-LAN-"* ]] || return 81
                local destination_file='' remote_directory
                remote_directory="$(printf '%s\n' "$filter" | cut -d "'" -f 2)"
                if [[ -d "$phone/Documents/$remote_directory" || "$scenario" == collision ]]; then
                    destination_file="$(printf '{"name":"%s","resources":{"isDirectory":true,"isSymbolicLink":false}}' "$remote_directory")"
                fi
                printf '{"info":{"outcome":"success"},"result":{"files":[%s]}}\n' "$destination_file" > "$file_json" ;;
            device:copy:to)
                [[ "$domain" == appDataContainer && "$phone_dest" == Documents/JobsIM-LAN-* ]] || return 81
                [[ ! -e "$phone/$phone_dest" && "$phone_dest" == "Documents/$(basename "$phone_source")" ]] || return 81
                local -a payload_files
                payload_files=("$phone_source"/*(.N))
                (( $#payload_files == 2 )) && [[ -f "$phone_source/部署地址.json" && -f "$phone_source/信任证书.crt" ]] || return 81
                cmp -s "$phone_source/部署地址.json" "$STATE/connection.json" && cmp -s "$phone_source/信任证书.crt" "$STATE/TLS/ca.crt" || return 81
                [[ "$scenario" != transfer-failed ]] || return 5
                cp -R "$phone_source" "$phone/$phone_dest" ;;
            device:copy:from)
                [[ "$domain" == appDataContainer && "$phone_source" == Documents/JobsIM-LAN-* ]] || return 81
                cp -R "$phone/$phone_source" "$phone_dest"
                if [[ "$scenario" == corrupt-readback ]]; then printf 'altered' >> "$phone_dest/信任证书.crt"; fi ;;
            *) return 81 ;;
        esac
        return 0
    }
    for scenario in private missing-source leaked-ca wrong-url missing-tool none multiple missing-app invalid-container collision replaced-before-copy transfer-failed corrupt-readback replaced-after-copy success; do
        calls="$2/$scenario.calls"; : > "$calls"
        RUN_DIR="$2/$scenario.work"; mkdir "$RUN_DIR"
        LOG_FILE="$RUN_DIR/交付.log"
        cp "$2/original-connection.json" "$STATE/connection.json"
        cp "$2/original-ca.crt" "$STATE/TLS/ca.crt"
        LOCAL_ACCESS=lan
        case "$scenario" in
            private) LOCAL_ACCESS=private ;;
            missing-source) rm "$STATE/TLS/ca.crt" ;;
            leaked-ca) cat "$STATE/TLS/ca.key" >> "$STATE/TLS/ca.crt" ;;
            wrong-url) /usr/bin/plutil -replace url -string https://192.168.50.80:9443 -o "$STATE/connection.json" "$STATE/connection.json" ;;
        esac
        handoff_lan_files_to_iphone > "$RUN_DIR/terminal.log"
        case "$scenario" in
            private|missing-source) [[ ! -s "$calls" ]] ;;
            leaked-ca|wrong-url|missing-tool|none|multiple|missing-app|invalid-container|collision|replaced-before-copy) ! grep -q 'device:copy:' "$calls" ;;
            transfer-failed) grep -Fxq 'device:copy:to' "$calls"; ! grep -Fxq 'device:copy:from' "$calls" ;;
            corrupt-readback|replaced-after-copy|success) grep -Fxq 'device:copy:from' "$calls" ;;
        esac
        if [[ "$scenario" == success ]]; then
            grep -Fq '已向 iPhone 交付并核验 部署地址.json 和 信任证书.crt' "$LOG_FILE"
            grep -Eq '文件 → 我的 iPhone → JobsIM → JobsIM-LAN-' "$RUN_DIR/terminal.log"
            [[ "$(tail -n 3 "$calls")" == $'device:copy:from\ndevice:info:apps\ncleanup' ]]
        else
            ! grep -q '已向 iPhone 交付并核验' "$RUN_DIR/terminal.log"
            ! grep -q '^cleanup' "$calls"
            [[ ! -e "$RUN_DIR/iphone-delivered.tsv" ]]
        fi
        grep -Fxq fixture-retained "$phone/Documents/connection.json"
    done

    original_phone="$phone"
    delivered="$RUN_DIR/iphone-delivered.tsv"
    IFS=$'\t' read -r delivered_device delivered_container original_folder < "$delivered"
    [[ "$delivered_device" == 11111111-1111-4111-8111-222222222222 && "$delivered_container" == "$container_id" ]]
    cmp -s "$original_phone/Documents/$original_folder/部署地址.json" "$STATE/connection.json"
    cmp -s "$original_phone/Documents/$original_folder/信任证书.crt" "$STATE/TLS/ca.crt"

    : > "$calls"
    handoff_lan_files_to_iphone poll > "$RUN_DIR/same-install.log"
    [[ ! -s "$RUN_DIR/same-install.log" ]]
    ! grep -Eq '^device:copy:' "$calls"

    : > "$calls"
    scenario=missing-app
    handoff_lan_files_to_iphone poll > "$RUN_DIR/uninstalled.log"
    [[ ! -s "$RUN_DIR/uninstalled.log" ]]
    ! grep -Eq '^device:copy:' "$calls"
    grep -Fq "$original_folder" "$delivered"

    : > "$calls"
    scenario=success
    container_id=00000000-0000-4000-8000-000000000002
    phone="$2/重装后的夹具容器"; mkdir -p "$phone/Documents"
    handoff_lan_files_to_iphone poll > "$RUN_DIR/reinstalled.log"
    grep -Fq '已向 iPhone 交付并核验' "$RUN_DIR/reinstalled.log"
    [[ "$(grep -c '^device:copy:to$' "$calls")" == 1 ]]
    IFS=$'\t' read -r delivered_device delivered_container replacement_folder < "$delivered"
    [[ "$delivered_container" == "$container_id" && "$replacement_folder" != "$original_folder" ]]
    cmp -s "$phone/Documents/$replacement_folder/部署地址.json" "$STATE/connection.json"
    cmp -s "$phone/Documents/$replacement_folder/信任证书.crt" "$STATE/TLS/ca.crt"
    cmp -s "$original_phone/Documents/$original_folder/部署地址.json" "$STATE/connection.json"

    : > "$calls"
    handoff_lan_files_to_iphone retry > "$RUN_DIR/reused.log"
    grep -Fxq 'device:copy:from' "$calls"
    ! grep -Fxq 'device:copy:to' "$calls"
    grep -Fq "$replacement_folder" "$RUN_DIR/reused.log"

    : > "$calls"
    rm -- "$phone/Documents/$replacement_folder/信任证书.crt"
    handoff_lan_files_to_iphone retry > "$RUN_DIR/retry-after-delete.log"
    [[ "$(grep -c '^device:copy:to$' "$calls")" == 1 ]]
    IFS=$'\t' read -r delivered_device delivered_container retry_folder < "$delivered"
    [[ "$delivered_container" == "$container_id" && "$retry_folder" != "$replacement_folder" ]]
    cmp -s "$phone/Documents/$retry_folder/部署地址.json" "$STATE/connection.json"
    cmp -s "$phone/Documents/$retry_folder/信任证书.crt" "$STATE/TLS/ca.crt"

    RUN_DIR="$2/等候首次安装"; mkdir "$RUN_DIR"; LOG_FILE="$RUN_DIR/交付.log"
    calls="$RUN_DIR/calls"; : > "$calls"
    phone="$2/首次安装的夹具容器"; mkdir -p "$phone/Documents"
    scenario=missing-app
    handoff_lan_files_to_iphone initial > "$RUN_DIR/initial.log"
    [[ ! -e "$RUN_DIR/iphone-delivered.tsv" ]]
    ! grep -Eq '^device:copy:' "$calls"
    scenario=success
    handoff_lan_files_to_iphone poll > "$RUN_DIR/installed.log"
    [[ "$(grep -c '^device:copy:to$' "$calls")" == 1 && -s "$RUN_DIR/iphone-delivered.tsv" ]]
    grep -Fq '已向 iPhone 交付并核验' "$RUN_DIR/installed.log"
    cmp -s "$2/original-connection.json" "$STATE/connection.json"
    cmp -s "$2/original-ca.crt" "$STATE/TLS/ca.crt"
  `],
  ['iPhone Debug 私有配置可覆盖最新地址和 CA，逐字节回读，不激活 App 或等待应用回执', String.raw`
    device=11111111-1111-4111-8111-222222222222
    install=22222222-2222-4222-8222-222222222222
    descriptor=33333333-3333-4333-8333-333333333333
    name=JobsIM-Debug-Deployment.json
    phone="$2/模拟容器"; mkdir -p "$phone/Library"
    printf 'fixture retained\n' > "$phone/Library/retained"
    iphone_installation_id(){ print -r -- "$install"; }
    sleep(){ return 0; }
    jobs_im_coredevice(){
        local operation="$2:$3:$4" from='' to='' json='' subdirectory='' filter='' activate=0 bundle=''
        shift 4
        while (( $# )); do
            case "$1" in
                --source) from="$2"; shift 2 ;;
                --destination) to="$2"; shift 2 ;;
                --json-output) json="$2"; shift 2 ;;
                --subdirectory) subdirectory="$2"; shift 2 ;;
                --filter) filter="$2"; shift 2 ;;
                --domain-type) [[ "$2" == appDataContainer ]] || return 81; shift 2 ;;
                --device) [[ "$2" == "$device" ]] || return 81; shift 2 ;;
                --domain-identifier) [[ "$2" == com.jobs.im ]] || return 81; shift 2 ;;
                --timeout) (( $2 >= 5 )) || return 81; shift 2 ;;
                --no-recurse) shift ;;
                --activate) activate=1; shift ;;
                com.jobs.im) bundle="$1"; shift ;;
                *) return 81 ;;
            esac
        done
        case "$operation" in
            device:info:files)
                [[ "$subdirectory" == Library && "$filter" == "name = '$name'" ]] || return 81
                local remote=''
                if [[ -e "$phone/Library/$name" ]]; then
                    local linked=false
                    [[ "$scenario" != symlink ]] || linked=true
                    remote="$(printf '{"name":"%s","resources":{"isDirectory":false,"isSymbolicLink":%s}}' "$name" "$linked")"
                fi
                printf '{"result":{"files":[%s]}}\n' "$remote" > "$json" ;;
            device:copy:to)
                [[ "$to" == "Library/$name" ]] || return 81
                cp "$from" "$phone/$to"
                if [[ "$scenario" == applied ]]; then
                    local issued origin
                    issued="$(/usr/bin/plutil -extract issuedAt raw -o - "$from")"
                    origin="$(/usr/bin/plutil -extract connection.url raw -o - "$from")"
                    printf '{"issuedAt":%s,"url":"%s","deploymentId":"%s","caSha256":"%s"}\n' "$issued" "$origin" "$descriptor" "$fingerprint" > "$phone/Library/JobsIM-Debug-Deployment-Applied.json"
                fi ;;
            device:copy:from)
                [[ "$from" == "Library/$name" ]] || { touch "$RUN_DIR/waited"; return 81; }
                [[ -f "$phone/$from" ]] || return 1
                cp "$phone/$from" "$to"
                [[ "$scenario" != corrupt || "$from" != "Library/$name" ]] || print corrupt >> "$to" ;;
            device:process:launch)
                [[ "$activate" == 1 && "$bundle" == com.jobs.im ]] || return 81
                touch "$RUN_DIR/activated" ;;
            *) return 81 ;;
        esac
    }
    for scenario in pending applied symlink corrupt; do
        RUN_DIR="$2/$scenario"; mkdir -p "$RUN_DIR/readback"; LOG_FILE="$RUN_DIR/测试.log"
        case "$scenario" in
            pending) origin=https://192.168.50.12:9443; fingerprint=abc123 ;;
            *) origin=https://192.168.50.13:9443; fingerprint=def456 ;;
        esac
        printf '{"deploymentId":"%s","url":"%s","protocolVersion":"1","caSha256":"%s"}\n' "$descriptor" "$origin" "$fingerprint" > "$RUN_DIR/receipt.json"
        print -r -- "synthetic public PEM $scenario" > "$RUN_DIR/ca.crt"
        if [[ "$scenario" == symlink || "$scenario" == corrupt ]]; then
            if send_iphone_debug_configuration "$RUN_DIR" "$device" "$install" "$RUN_DIR/receipt.json" "$RUN_DIR/ca.crt" "$fingerprint"; then exit 82; fi
            [[ ! -e "$RUN_DIR/iphone-debug-delivered.tsv" ]]
            if [[ "$scenario" == symlink ]]; then cmp -s "$phone/Library/$name" "$2/applied/$name"; fi
            continue
        fi
        send_iphone_debug_configuration "$RUN_DIR" "$device" "$install" "$RUN_DIR/receipt.json" "$RUN_DIR/ca.crt" "$fingerprint"
        [[ ! -e "$RUN_DIR/activated" && ! -e "$RUN_DIR/waited" ]]
        [[ "$(/usr/bin/plutil -extract connection.url raw -o - "$phone/Library/$name")" == "$origin" ]]
        /usr/bin/plutil -extract certificate raw -o - "$phone/Library/$name" | /usr/bin/base64 -D | cmp -s - "$RUN_DIR/ca.crt"
        grep -Fxq -- "$device"$'\t'"$install" "$RUN_DIR/iphone-debug-delivered.tsv"
        grep -Fq '已交付 iPhone Debug 配置。手动打开或切回 JobsIM' "$LOG_FILE"
        if grep -Fq '已验证并切换' "$LOG_FILE"; then exit 83; fi
    done
    grep -Fxq 'fixture retained' "$phone/Library/retained"
  `],
  ['iPhone 旧交付只精确清理可证明材料及可选工具降级', String.raw`
    OPENSSL="$(command -v openssl)"; if (( $+JOBS_IM_OPENSSL )); then OPENSSL="$JOBS_IM_OPENSSL"; fi
    "$OPENSSL" req -x509 -newkey rsa:2048 -nodes -days 1 -subj '/CN=JobsIM Cleanup Fixture CA' \
        -keyout "$STATE/TLS/ca.key" -out "$STATE/TLS/ca.crt" >/dev/null 2>&1
    receipt_id=11111111-1111-4111-8111-111111111111
    device_id=11111111-1111-4111-8111-222222222222
    device_udid=00008110-012345678901800E
    current_folder=JobsIM-LAN-Current1
    fingerprint="$("$OPENSSL" x509 -in "$STATE/TLS/ca.crt" -noout -fingerprint -sha256 | cut -d= -f2)"
    printf '{"deploymentId":"%s","name":"JobsIM","url":"https://192.168.50.77:9443","protocolVersion":"1","caSha256":"%s"}\n' "$receipt_id" "$fingerprint" > "$STATE/connection.json"
    printf '{"deploymentId":"%s","name":"JobsIM","url":"https://192.168.50.23:9443","protocolVersion":"1","caSha256":"%s"}\n' "$receipt_id" "$fingerprint" > "$2/旧地址.json"

    find_iphone_file_remover() {
        [[ "$scenario" != no-remover ]] || return 1
        print fixture_ios_deploy
    }
    fixture_ios_deploy() {
        local target='' udid='' bundle='' timeout=''
        while (( $# )); do
            case "$1" in
                --rm) target="$2" ;;
                --id) udid="$2" ;;
                --bundle_id) bundle="$2" ;;
                --timeout) timeout="$2" ;;
                *) print invalid-option >> "$removals"; return 81 ;;
            esac
            shift 2
        done
        [[ "$udid" == "$device_udid" && "$bundle" == com.jobs.im && "$timeout" == 5 ]] || return 81
        target="$(print -r -- "$target" | sed 's#^/##')"
        print -r -- "$target" >> "$removals"
        if [[ "$scenario" == remover-fails && "$target" == Documents/JobsIM-LAN-Old00001/connection.json ]]; then return 60; fi
        case "$target" in
            Documents/JobsIM-LAN-Old00001|Documents/JobsIM-LAN-Old00002)
                [[ -d "$phone/$target" && ! -L "$phone/$target" ]] || return 81
                /bin/rmdir -- "$phone/$target"
                return $? ;;
            Documents/connection.json|Documents/JobsIM-LAN-Old00001/connection.json|Documents/JobsIM-LAN-Old00001/ca.crt|Documents/JobsIM-LAN-Old00002/部署地址.json|Documents/JobsIM-LAN-Old00002/信任证书.crt) ;;
            *) return 81 ;;
        esac
        [[ -f "$phone/$target" && ! -L "$phone/$target" ]] || return 81
        /bin/rm -- "$phone/$target"
    }
    jobs_im_coredevice() {
        local command="$1:$2:$3:$4" subdirectory='' source='' destination='' output='' domain='' bundle='' id='' filter=''
        shift 4
        while (( $# )); do
            case "$1" in
                --subdirectory) subdirectory="$2"; shift 2 ;;
                --source) source="$2"; shift 2 ;;
                --destination) destination="$2"; shift 2 ;;
                --json-output) output="$2"; shift 2 ;;
                --domain-type) domain="$2"; shift 2 ;;
                --domain-identifier) bundle="$2"; shift 2 ;;
                --device) id="$2"; shift 2 ;;
                --filter) filter="$2"; shift 2 ;;
                --timeout) shift 2 ;;
                --no-recurse|--quiet) shift ;;
                *) return 81 ;;
            esac
        done
        [[ "$domain" == appDataContainer && "$bundle" == com.jobs.im && "$id" == "$device_id" ]] || return 81
        case "$command" in
            devicectl:device:info:files)
                print -r -- "list $subdirectory" >> "$reads"
                [[ "$subdirectory" != Documents/JobsIM-LAN-Aunread1 ]] || return 5
                [[ -d "$phone/$subdirectory" && ! -L "$phone/$subdirectory" && -n "$output" ]] || return 81
                local item name comma='' symbolic_link directory
                {
                    printf '{"info":{"outcome":"success"},"result":{"files":['
                    for item in "$phone/$subdirectory"/*(DN); do
                        name="$(basename "$item")"
                        [[ -z "$filter" || "$filter" == "name = '$name'" ]] || continue
                        symbolic_link=false; directory=false
                        if [[ -L "$item" ]]; then symbolic_link=true; fi
                        if [[ -d "$item" ]]; then directory=true; fi
                        printf '%s{"name":"%s","resources":{"isSymbolicLink":%s,"isDirectory":%s}}' "$comma" "$name" "$symbolic_link" "$directory"
                        comma=','
                    done
                    printf ']}}\n'
                } > "$output" ;;
            devicectl:device:copy:from)
                print -r -- "read $source" >> "$reads"
                [[ "$source" == Documents/* && "$destination" == "$work/"* && ! -L "$phone/$source" ]] || return 81
                if [[ -d "$phone/$source" ]]; then cp -R -- "$phone/$source" "$destination"
                elif [[ -f "$phone/$source" ]]; then cp -- "$phone/$source" "$destination"
                else return 81; fi
                if [[ -n "$output" ]]; then print '{"info":{"outcome":"success"}}' > "$output"; fi ;;
            *) return 81 ;;
        esac
    }

    for scenario in verified root-mismatch root-directory no-remover remover-fails; do
        work="$2/清理 $scenario"; phone="$work/模拟手机容器"
        RUN_DIR="$work"; LOG_FILE="$work/交付.log"
        removals="$work/删除明细"; reads="$work/读取明细"
        mkdir -p "$work/$current_folder" "$phone/Documents/$current_folder"
        : > "$removals"; : > "$reads"
        cp "$STATE/connection.json" "$work/$current_folder/部署地址.json"
        cp "$STATE/TLS/ca.crt" "$work/$current_folder/信任证书.crt"
        cp "$work/$current_folder/"* "$phone/Documents/$current_folder/"
        cp "$STATE/TLS/ca.crt" "$phone/Documents/ca.crt"
        cp "$STATE/connection.json" "$phone/Documents/connection.json"
        if [[ "$scenario" == root-mismatch ]]; then cp "$2/旧地址.json" "$phone/Documents/connection.json"; fi
        if [[ "$scenario" == root-directory ]]; then
            /bin/rm -- "$phone/Documents/connection.json"
            mkdir "$phone/Documents/connection.json"
            cp "$STATE/connection.json" "$phone/Documents/connection.json/connection.json"
            cp "$STATE/TLS/ca.crt" "$phone/Documents/connection.json/ca.crt"
        fi
        for old in Old00001 Old00002 Aunread1 Other001 Mixed001 Mixed002 WrongCA1 Symlink1 Partial1; do
            dir="$phone/Documents/JobsIM-LAN-$old"; mkdir "$dir"
            if [[ "$old" == Old00002 ]]; then
                cp "$2/旧地址.json" "$dir/部署地址.json"
                cp "$STATE/TLS/ca.crt" "$dir/信任证书.crt"
            else
                cp "$2/旧地址.json" "$dir/connection.json"
                cp "$STATE/TLS/ca.crt" "$dir/ca.crt"
            fi
            case "$old" in
                Mixed001) print 'preserve' > "$dir/自有附件.txt" ;;
                Mixed002) mv -- "$dir/ca.crt" "$dir/信任证书.crt" ;;
                Other001) /usr/bin/plutil -replace deploymentId -string 22222222-2222-4222-8222-222222222222 -o "$dir/connection.json" "$dir/connection.json" ;;
                WrongCA1) print 'different' > "$dir/ca.crt" ;;
                Symlink1) /bin/rm -- "$dir/ca.crt"; ln -s "$STATE/TLS/ca.crt" "$dir/ca.crt" ;;
                Partial1) /bin/rm -- "$dir/ca.crt" ;;
            esac
        done
        mkdir "$phone/Documents/JobsIM-LAN-owned-by-user"
        cp "$STATE/connection.json" "$phone/Documents/JobsIM-LAN-owned-by-user/connection.json"
        cp "$STATE/TLS/ca.crt" "$phone/Documents/JobsIM-LAN-owned-by-user/ca.crt"
        print unrelated > "$phone/Documents/同名保护.json"
        clean_previous_iphone_handoffs "$work" "$device_id" "$device_udid" "$current_folder" "$receipt_id" "$fingerprint" > "$work/terminal.log"
        [[ -f "$phone/Documents/$current_folder/部署地址.json" && -f "$phone/Documents/$current_folder/信任证书.crt" ]]
        [[ -f "$phone/Documents/JobsIM-LAN-Aunread1/connection.json" && -f "$phone/Documents/JobsIM-LAN-Aunread1/ca.crt" ]]
        [[ -f "$phone/Documents/JobsIM-LAN-Other001/connection.json" && -f "$phone/Documents/JobsIM-LAN-Other001/ca.crt" ]]
        [[ -f "$phone/Documents/JobsIM-LAN-WrongCA1/connection.json" && -f "$phone/Documents/JobsIM-LAN-WrongCA1/ca.crt" ]]
        [[ -f "$phone/Documents/JobsIM-LAN-Mixed001/自有附件.txt" && -f "$phone/Documents/JobsIM-LAN-Mixed001/ca.crt" && -f "$phone/Documents/JobsIM-LAN-Mixed001/connection.json" ]]
        [[ -f "$phone/Documents/JobsIM-LAN-Mixed002/信任证书.crt" && -f "$phone/Documents/JobsIM-LAN-Mixed002/connection.json" ]]
        [[ -L "$phone/Documents/JobsIM-LAN-Symlink1/ca.crt" && -f "$phone/Documents/JobsIM-LAN-Symlink1/connection.json" ]]
        [[ -f "$phone/Documents/JobsIM-LAN-Partial1/connection.json" && -f "$phone/Documents/JobsIM-LAN-owned-by-user/connection.json" ]]
        [[ -f "$phone/Documents/ca.crt" && -f "$phone/Documents/同名保护.json" ]]
        ! grep -Eq 'read Documents/JobsIM-LAN-(Aunread1|Mixed001|Mixed002|Symlink1|Partial1|owned-by-user|Current1)(/|$)' "$reads"
        case "$scenario" in
            verified|root-mismatch|root-directory)
                sort "$removals" > "$work/sorted-removals"
                {
                    print -l -- 'Documents/JobsIM-LAN-Old00001' 'Documents/JobsIM-LAN-Old00001/ca.crt' 'Documents/JobsIM-LAN-Old00001/connection.json' \
                        'Documents/JobsIM-LAN-Old00002' 'Documents/JobsIM-LAN-Old00002/信任证书.crt' 'Documents/JobsIM-LAN-Old00002/部署地址.json'
                    if [[ "$scenario" == verified ]]; then print 'Documents/connection.json'; fi
                } | sort > "$work/expected-removals"
                cmp -s "$work/sorted-removals" "$work/expected-removals"
                [[ ! -e "$phone/Documents/JobsIM-LAN-Old00001" && ! -e "$phone/Documents/JobsIM-LAN-Old00002" ]]
                case "$scenario" in
                    verified) [[ ! -e "$phone/Documents/connection.json" ]] ;;
                    root-mismatch) cmp -s "$phone/Documents/connection.json" "$2/旧地址.json" ;;
                    root-directory)
                        [[ -f "$phone/Documents/connection.json/connection.json" && -f "$phone/Documents/connection.json/ca.crt" ]]
                        ! grep -E '^(list|read) Documents/connection\.json(/|$)' "$reads" ;;
                esac ;;
            no-remover)
                [[ ! -s "$removals" && -f "$phone/Documents/connection.json" && -f "$phone/Documents/JobsIM-LAN-Old00001/connection.json" ]]
                grep -Fq '逐文件清理工具' "$work/terminal.log" ;;
            remover-fails)
                grep -Fxq 'Documents/JobsIM-LAN-Old00001/connection.json' "$removals"
                ! grep -Eq '^Documents/JobsIM-LAN-Old00001(/ca\.crt)?$' "$removals"
                [[ ! -e "$phone/Documents/connection.json" && ! -e "$phone/Documents/JobsIM-LAN-Old00002" ]]
                [[ -f "$phone/Documents/JobsIM-LAN-Old00001/connection.json" && -f "$phone/Documents/JobsIM-LAN-Old00001/ca.crt" ]]
                grep -Fq '未能核验或清理的旧项目已保留' "$work/terminal.log" ;;
        esac
    done
  `],
  ['原实例 CA 为选定 Wi-Fi IPv4 签发本轮证书并保留原 TLS 文件', String.raw`
    OPENSSL="$(command -v openssl)"
    if (( $+JOBS_IM_OPENSSL )); then OPENSSL="$JOBS_IM_OPENSSL"; fi
    RUN_DIR="$2/诊断"; mkdir "$RUN_DIR"; LOG_FILE="$RUN_DIR/deploy.log"
    DEPLOY_MODE=local; LOCAL_ACCESS=private; PUBLIC_HOST=127.0.0.1
    rm -- "$STATE/TLS/record"
    acquire_lock
    prepare_tls
    release_lock
    cp -R "$STATE/TLS" "$2/baseline-tls"
    LOCAL_ACCESS=lan; PUBLIC_HOST=192.168.50.77
    if "$OPENSSL" verify -x509_strict -purpose sslserver -verify_ip "$PUBLIC_HOST" -CAfile "$STATE/TLS/ca.crt" "$STATE/TLS/server.crt"; then exit 46; fi
    prepare_lan_tls
    [[ "$LAN_CERT" == "$RUN_DIR/lan-tls."*/server.crt && -f "$LAN_CERT" ]]
    "$OPENSSL" verify -x509_strict -purpose sslserver -verify_ip "$PUBLIC_HOST" -CAfile "$STATE/TLS/ca.crt" "$LAN_CERT"
    [[ "$("$OPENSSL" x509 -in "$LAN_CERT" -pubkey -noout)" == "$("$OPENSSL" pkey -in "$STATE/TLS/server.key" -pubout)" ]]
    diff -rq "$2/baseline-tls" "$STATE/TLS"
  `],
  ['公开确认EOF不触发穿透', String.raw`
    DEPLOY_MODE=local; LOCAL_ACCESS=lan; CLOUDFLARED_EXECUTABLE=''
    local_api_json(){ return 0; }; resolve_latest_tool(){ return 73; }
    attempt_public_access < /dev/null
    [[ "$LOCAL_ACCESS" == lan && -z "$CLOUDFLARED_EXECUTABLE" && -f "$STATE/MainDatabase/record" ]]
  `],
  ['仅本机跳过二维码编译和菜单且穿透退出复位扫码状态', String.raw`
    RUN_DIR="$2/诊断"; mkdir "$RUN_DIR"
    DEPLOY_MODE=local; LOCAL_ACCESS=private; PUBLIC_URL=''
    QR_PAGE="$RUN_DIR/stale.html"; QR_BINARY=''
    GO_TOOL=/nonexistent-go; FZF_EXECUTABLE=/usr/bin/true
    prepare_im_qr > "$RUN_DIR/output"
    start_im_browser_menu
    wait "$BROWSER_MENU_PID"
    [[ ! -s "$RUN_DIR/output" && ! -e "$RUN_DIR/AccessQR" && -z "$QR_PAGE" ]]
    [[ "$(cut -f1 "$RUN_DIR/menu.tsv")" == $'result\nwebsite\nadmin\nweb\ncli\nother' ]]
    LOCAL_ACCESS=lan; im_qr_available
    LOCAL_ACCESS=quick; PUBLIC_URL=https://synthetic.trycloudflare.com; im_qr_available
    PUBLIC_URL=''; if im_qr_available; then exit 48; fi
  `],
  ['重定向保留真实输出和退出码，日志只记阶段起止', String.raw`
    LOG_FILE="$2/timer.log"; code=0
    fast_start=$SECONDS
    run_deploy_stage '快速构建' "$2" /usr/bin/true
    (( SECONDS-fast_start < 5 ))
    run_deploy_stage '隔离构建' "$2" /bin/sh -c 'printf "stdout\n"; sleep 1.2; printf "stderr\n" >&2; exit 17' > "$2/out" 2> "$2/err" || code=$?
    [[ "$code" == 17 ]]
    grep -Fxq 'stdout' "$2/out"
    grep -Fxq 'stderr' "$2/err"
    grep -Fq '开始' "$LOG_FILE"
    grep -Fq '退出码 17' "$LOG_FILE"
    ! grep -Eq $'进行中，已用|\033|\r' "$2/out" "$2/err" "$LOG_FILE"
  `],
  ['工具缓存跨会话复用，旧 PATH 不触发重复下载，升级仅获取落后的工具', toolCacheFixture + String.raw`
    make_release nats-server 90.1.0
    make_release node 90.1.0
    printf 'postgres\tdarwin\tarm64\t19.0\t-\t-\t-\tunsupported\n' > "$fixture/postgres.tsv"
    mkdir "$fixture/旧版"
    printf '#!/bin/sh\necho "nats-server: v90.0.0"\n' > "$fixture/旧版/nats-server"
    printf '#!/bin/sh\necho v90.0.0\n' > "$fixture/旧版/node"
    printf '#!/bin/sh\nnode --version\n' > "$fixture/旧版/npm"
    chmod 700 "$fixture/旧版/"*
    # 每轮重新发现工具，核对最终选择的文件身份和实际执行结果。
    probe_session() (
        fresh_session "$1"
        PREPARING_TOOLS=1
        find_nats
        verify_native_tool_targets
        [[ "$NATS_BIN" == "$ENV_ROOT"/* && "$(command -v node)" == "$ENV_ROOT"/* ]]
        [[ "$("$NATS_BIN" --version)" == "nats-server: v$2" && "$(node --version)" == v90.1.0 ]]
        stat -f '%i %N' "$NATS_BIN" "$(command -v node)" > "$RUN_DIR/工具"
    )
    probe_session 初次 90.1.0
    probe_session 重开 90.1.0
    cmp "$TMPDIR/初次/工具" "$TMPDIR/重开/工具"
    [[ "$(wc -l < "$fixture/下载")" -eq 2 ]]
    make_release nats-server 90.2.0
    probe_session 升级 90.2.0
    probe_session 再开 90.2.0
    cmp "$TMPDIR/升级/工具" "$TMPDIR/再开/工具"
    [[ "$(wc -l < "$fixture/下载")" -eq 3 && "$(tail -1 "$fixture/下载")" == */nats-server-v90.2.0-* ]]
    [[ "$("$fixture/旧版/nats-server" --version)" == "nats-server: v90.0.0" ]]
  `],
  ['工具缓存的安装损坏时用原包恢复，拒绝执行被替换的二进制', toolCacheFixture + String.raw`
    for name in nats-server node; do
        make_release "$name" 90.1.0
        row="$(cat "$fixture/$name.tsv")"
        fresh_session "$name-安装"
        install_cached_tool "$name" "$row"
        original="$TOOL_RESULT"
        printf '#!/bin/sh\ntouch "%s"\nexit 91\n' "$fixture/误执行" > "$original"
        fresh_session "$name-恢复"
        install_cached_tool "$name" "$row"
        [[ "$TOOL_RESULT" != "$original" && -x "$original" && ! -e "$fixture/误执行" ]]
        [[ "$("$TOOL_RESULT" --version)" == *v90.1.0 ]]
    done
    [[ "$(wc -l < "$fixture/下载")" -eq 2 ]]
  `],
  ['从旧部署会话接续已核验的安装包，不执行旧临时程序', toolCacheFixture + String.raw`
    make_release nats-server 90.1.0
    resolve_latest_asset nats-server
    previous="$TMPDIR/JobsIM-deploy-session.fixture"
    mkdir -p "$previous/native-tool.fixture"
    cp "$fixture/nats-server.tsv" "$previous/dependency-latest-nats-server.tsv"
    cp "$fixture/$RESOLVED_FILENAME" "$previous/native-tool.fixture/archive"
    old="$previous/bootstrap-environment/Tools/nats-server/90.1.0/darwin-arm64/nats-server-v90.1.0-darwin-arm64"
    mkdir -p "$old"
    printf '#!/bin/sh\ntouch "%s"\nexit 91\n' "$fixture/误执行" > "$old/nats-server"
    chmod 700 "$old/nats-server"
    fresh_session 新一轮
    install_cached_tool nats-server "$RESOLVED_ROW"
    [[ "$TOOL_RESULT" == "$ENV_ROOT"/* && "$("$TOOL_RESULT" --version)" == 'nats-server: v90.1.0' ]]
    [[ ! -e "$fixture/下载" && ! -e "$fixture/误执行" && -x "$old/nats-server" ]]
  `],
  ['工具缓存拒绝摘要或版本不匹配的安装包，失败后可重试', toolCacheFixture + String.raw`
    make_release nats-server 90.1.0
    resolve_latest_asset nats-server
    # 保持归档本身可解压，不能把解包错误误算为摘要校验通过。
    folder="nats-server-v90.1.0-darwin-arm64"
    printf '\n' >> "$fixture/$folder/nats-server"
    /usr/bin/tar -czf "$fixture/$RESOLVED_FILENAME" -C "$fixture" "$folder"
    fresh_session 坏包
    if (install_cached_tool nats-server "$RESOLVED_ROW"); then exit 91; fi
    make_release nats-server 90.1.0 90.0.0
    fresh_session 错版
    if (install_cached_tool nats-server "$(cat "$fixture/nats-server.tsv")"); then exit 92; fi
    make_release nats-server 90.1.0
    fresh_session 重试
    install_cached_tool nats-server "$(cat "$fixture/nats-server.tsv")"
    [[ "$("$TOOL_RESULT" --version)" == 'nats-server: v90.1.0' ]]
  `],
  ['两个会话同时请求同一工具只下载一次', toolCacheFixture + String.raw`
    make_release nats-server 90.1.0
    # 两个进程都已就绪后再争用同一版本的安装锁。
    concurrent_install() (
        fresh_session "$1"
        touch "$fixture/$1.ready"
        for attempt in {1..100}; do
            [[ ! -e "$fixture/$2.ready" ]] || break
            sleep .02
        done
        [[ -f "$fixture/$2.ready" ]] || exit 93
        install_cached_tool nats-server "$(cat "$fixture/nats-server.tsv")"
        [[ "$("$TOOL_RESULT" --version)" == 'nats-server: v90.1.0' ]]
        print -r -- "$TOOL_RESULT" > "$RUN_DIR/结果"
    )
    concurrent_install A B & first=$!
    concurrent_install B A & second=$!
    wait "$first"
    wait "$second"
    cmp "$TMPDIR/A/结果" "$TMPDIR/B/结果"
    [[ "$(wc -l < "$fixture/下载")" -eq 1 ]]
  `],
  ['菜单引导和选定模式后的版本核验共用已安装的 fzf', toolCacheFixture + String.raw`
    WB_FZF_BIN=''
    cat > "$fixture/fzf" <<'FZF'
#!/bin/sh
case "$1" in
    --version) echo '90.1.0' ;;
    --help) echo '--expect' ;;
    --no-height) grep -Fx jobsim-selector-probe ;;
    *) exit 91 ;;
esac
FZF
    chmod 700 "$fixture/fzf"
    archive=fzf-90.1.0-darwin_arm64.tar.gz
    /usr/bin/tar -czf "$fixture/$archive" -C "$fixture" fzf
    printf 'fzf\tdarwin\tarm64\t90.1.0\t%s\t%s\thttps://github.com/junegunn/fzf/releases/download/v90.1.0/%s\ttar.gz\n' \
        "$archive" "$(hash_file "$fixture/$archive")" "$archive" > "$fixture/fzf.tsv"
    cp "$fixture/fzf.tsv" "$REPO/部署/deploy-tools.lock.tsv"
    for session in 首轮 再次; do
        fresh_session "$session"
        FZF_EXECUTABLE=''
        prepare_fzf
        starter="$FZF_EXECUTABLE"
        resolve_latest_tool fzf
        [[ "$starter" == "$ENV_ROOT"/* && "$starter" == "$FZF_EXECUTABLE" ]]
        stat -f '%i %N' "$starter" > "$RUN_DIR/菜单"
    done
    cmp "$TMPDIR/首轮/菜单" "$TMPDIR/再次/菜单"
    [[ "$(wc -l < "$fixture/下载")" -eq 1 ]]
  `],
  ['Node 按实际版本复用并尊重显式路径', String.raw`
    ENV_ROOT="$2/工具区"; PATH="$2/搜索路径:$PATH"
    old="$2/搜索路径"; managed="$ENV_ROOT/node-fixture/bin"
    mkdir -p "$old" "$managed"
    printf '#!/bin/sh\nprintf "v24.22.1\\n"\n' > "$old/node"
    printf '#!/bin/sh\nprintf "v26.13.1\\n"\n' > "$managed/node"
    printf '#!/bin/sh\nnode --version\n' > "$managed/npm"
    cp "$managed/npm" "$old/npm"; chmod +x "$old"/{node,npm} "$managed"/{node,npm}
    tool_at_least(){ [[ "$1" == "$2" ]]; }
    select_native_node 26.13.1
    [[ "$NODE_NATIVE_PATH" == "$managed/node" && "$NODE_NATIVE_VERSION" == 26.13.1 ]]
    JOBS_IM_NODE="$old/node"; select_native_node 26.13.1
    [[ "$NODE_NATIVE_PATH" == "$old/node" && "$NODE_NATIVE_VERSION" == 24.22.1 ]]
    JOBS_IM_NODE="$2/不存在"; select_native_node 26.13.1
    [[ -z "$NODE_NATIVE_PATH" && "$NODE_NATIVE_VERSION" == 0.0.0 ]]
  `],
  ['Web 路径迁移同时覆盖 Node、构建和宿主收据', String.raw`
    current="$REPO/代码/项目代码/项目代码/Web"
    legacy="$REPO/代码/项目代码/前端/Web"
    website="$REPO/官网"
    mkdir -p "$current/Public" "$legacy/Public" "$2/工具" "$REPO/代码/项目依赖/JobsIMKits/代码/项目代码/Web"
    mkdir -p "$website" "$REPO/代码/项目代码/后端/Go/cmd/jobsimd"
    mkdir -p "$REPO/代码/项目依赖/JobsIMKits/官网" "$REPO/代码/项目依赖/JobsMobileDB/"{官网/public/Results,官网/Src,代码/项目代码/Tests,代码/项目代码/Include}
    for source_file in "$current/package-lock.json" "$current/vite.config.ts" "$legacy/package-lock.json" "$legacy/vite.config.ts" \
        "$website/component-sites.mjs" "$REPO/代码/项目依赖/JobsIMKits/官网/"{index.html,kit.svg,postcard.svg,site.css,site.js,languages.js,report-help.js} \
        "$REPO/代码/项目依赖/JobsMobileDB/官网/Src/page.html.in" \
        "$REPO/代码/项目依赖/JobsMobileDB/官网/public/"{site.css,report-help.js,Results/latest.json} \
        "$REPO/代码/项目依赖/JobsMobileDB/官网/Src/"{main,layers,languages,measurement}.mjs \
        "$REPO/代码/项目依赖/JobsMobileDB/代码/项目代码/"{Tests/Example.cpp,Tests/Support.hpp,Include/jmdb.h} \
        "$REPO/代码/项目代码/后端/Go/go.mod" "$REPO/代码/项目代码/后端/Go/cmd/jobsimd/main.go" \
        "$website/"{index.html,style.css,space.css,website.js,translations.js,diagram-viewport.js,page-jump.css,page-jump.js,Stars.svg,Layers.svg,Globe.svg,earth.js}; do
        print 'isolated source' > "$source_file"
    done
    print '{"engines":{"node":">=22.12.0"}}' > "$current/package.json"
    print '{"engines":{"node":">=99.0.0"}}' > "$legacy/package.json"
    print 'current widget' > "$REPO/代码/项目依赖/JobsIMKits/代码/项目代码/Web/JobsIMHostChat.js"
    print 'legacy widget' > "$legacy/Public/JobsIMHostChat.js"
    printf '#!/bin/sh\nprintf "v24.22.1\\n"\n' > "$2/工具/node"
    printf '#!/bin/sh\nnode --version\n' > "$2/工具/npm"
    chmod +x "$2/工具/node" "$2/工具/npm"
    JOBS_IM_NODE="$2/工具/node"

    resolve_web_source
    [[ "$WEB_SOURCE" == "$current" ]]
    for platform in MacOS Windows Ubuntu RockyLinux AlibabaCloudLinux; do
        mkdir -p "$REPO/部署/$platform"
        print 'isolated chart source' > "$REPO/部署/$platform/README.md"
    done
    if require_web_source 2>"$2/缺少部署说明"; then exit 45; fi
    grep -Fq '/Debian/README.md' "$2/缺少部署说明"
    mkdir -p "$REPO/部署/Debian"
    print 'isolated chart source' > "$REPO/部署/Debian/README.md"
    if require_web_source 2>"$2/缺少构建依赖"; then exit 46; fi
    grep -Fq '按 package-lock.json 刷新依赖' "$2/缺少构建依赖"
    mkdir -p "$2/依赖缓存/mermaid/dist"
    print 'isolated browser bundle' > "$2/依赖缓存/mermaid/dist/mermaid.min.js"
    ln -s "$2/依赖缓存" "$current/node_modules"
    ln -s "$2/依赖缓存" "$legacy/node_modules"
    mv "$REPO/代码/项目依赖/JobsIMKits/官网/index.html" "$2/kit-index"
    if require_web_source 2>"$2/缺少组件官网"; then exit 47; fi
    grep -Fq 'JobsIMKits/官网/index.html' "$2/缺少组件官网"
    mv "$2/kit-index" "$REPO/代码/项目依赖/JobsIMKits/官网/index.html"
    if require_web_source 2>"$2/缺少三维依赖"; then exit 49; fi
    grep -Fq 'Three.js' "$2/缺少三维依赖"
    mkdir -p "$REPO/代码/项目依赖/JobsMobileDB/官网/node_modules/three"
    for file in package.json LICENSE; do
        print 'isolated dependency' > "$REPO/代码/项目依赖/JobsMobileDB/官网/node_modules/three/$file"
    done
    db="$REPO/代码/项目依赖/JobsMobileDB/代码/项目代码/Packages/Web"
    mkdir -p "$db" "$2/另一工作树" "$2/依赖缓存"/{@jobs,typescript/bin,vite/bin}
    ln -s "$2/另一工作树" "$2/依赖缓存/@jobs/mobile-db"
    if require_web_source 2>"$2/跨期误用"; then exit 50; fi
    grep -Fq 'JobsMobileDB 未指向本工程' "$2/跨期误用"
    unlink "$2/依赖缓存/@jobs/mobile-db"
    ln -s "$db" "$2/依赖缓存/@jobs/mobile-db"
    for file in "$2/依赖缓存"/{typescript/bin/tsc,vite/bin/vite.js} "$db"/{package.json,index.mjs,index.d.ts,vite.cjs,vite.d.ts}; do
        if require_web_source 2>"$2/缺少本地依赖"; then exit 51; fi
        grep -Fq "$file:t" "$2/缺少本地依赖"
        print 'isolated package' > "$file"
    done
    require_web_source
    mv "$REPO/代码/项目依赖/JobsMobileDB/官网/node_modules/three" "$2/依赖缓存/three"
    require_web_source
    select_native_node ''
    [[ "$NODE_NATIVE_PATH" == "$JOBS_IM_NODE" ]]
    WEB_RUNTIME="$2/网页产物"; mkdir "$WEB_RUNTIME"
    run_deploy_stage() {
        [[ "$2" == "$current" && "$3" == node && "$4" == "$current/node_modules/"* ]] || return 41
        if [[ "$1" == '编译 Web 客户端' ]]; then
            local output="$7"
            mkdir -p "$output/website/"{JobsIMKits,JobsMobileDB/Dist,JobsMobileDB/Results}
            touch "$output/website/JobsIMKits/"{index.html,kit.svg,postcard.svg,site.css,site.js,languages.js,report-help.js}
            touch "$output/website/JobsMobileDB/"{index.html,site.css,report-help.js,Results/latest.json}
            touch "$output/website/JobsMobileDB/Dist/"{main.js,layers.js,THREE-LICENSE.txt,Example.cpp.txt,Support.hpp.txt,jmdb.h.txt}
            if [[ "$missing_db" == yes ]]; then unlink "$output/website/JobsMobileDB/Dist/layers.js"; fi
            touch "$output/index.html" "$output/website/"{index.html,style.css,space.css,website.js,translations.js,diagram-viewport.js,page-jump.css,page-jump.js,Stars.svg,Layers.svg,Globe.svg,earth.js,deployment-flowcharts.json,architecture-flowcharts.json,mermaid.min.js}
        fi
    }
    missing_db=yes
    if build_web 2>"$2/子站缺件"; then exit 48; fi
    grep -Fq 'JobsMobileDB/Dist/layers.js' "$2/子站缺件"
    [[ ! -e "$WEB_RUNTIME/index.html" ]]
    missing_db=no
    build_web
    [[ -f "$WEB_RUNTIME/website/JobsIMKits/index.html" && -f "$WEB_RUNTIME/website/JobsMobileDB/index.html" ]]
    [[ -f "$WEB_RUNTIME/index.html" && -f "$WEB_RUNTIME/website/style.css" && -f "$WEB_RUNTIME/website/earth.js" ]]

    if typeset -f publish_host_chat_ready >/dev/null; then
        RUN_DIR="$2/宿主回执"; mkdir "$RUN_DIR"
        printf '{"url":"https://127.0.0.1:%s","caFile":"%s"}\n' "$HTTPS_PORT" "$STATE/TLS/ca.crt" > "$STATE/Application/host-chat-pending.json"
        local_api_json() { [[ "$1" == /JobsIMHostChat.js && "$2" == 5 ]] && cat "$REPO/代码/项目依赖/JobsIMKits/代码/项目代码/Web/JobsIMHostChat.js"; }
        publish_host_chat_ready
        [[ -s "$STATE/host-chat-ready.json" ]]
    fi

    mv "$current" "$2/原新版网页"
    resolve_web_source
    [[ "$WEB_SOURCE" == "$legacy" ]]
    require_web_source
    select_native_node ''
    [[ -z "$NODE_NATIVE_PATH" ]]
    ln -s "$legacy" "$current"
    resolve_web_source
    [[ "$WEB_SOURCE" == "$current" ]]
    if require_web_source; then exit 42; fi
    mode_called="$2/mode-called"
    confirm_action(){ return 0; }
    select_im_mode(){ touch "$mode_called"; return 42; }
    code=0
    run_instance || code=$?
    [[ "$code" == 2 && ! -e "$mode_called" ]]
  `],
  ['三站及其脚本的 HTTPS 校验失败时不发布地址', String.raw`
    PUBLIC_URL=''; JOBS_IM_PUBLIC_URL='https://fixture.invalid:443'; code=0; response=302; missing_route=''
    DEPLOY_MODE=local; LOCAL_ACCESS=private; RUN_DIR="$2"; WEB_ENTRIES_ORIGIN='https://stale.invalid'
    local_api_json() {
        [[ "$2" == 5 && "$3" == --output && "$4" == /dev/null && "$5" == --write-out ]] || return 41
        if [[ "$1" == "$missing_route" ]]; then printf 404; return; fi
        if [[ "$1" == *.js ]]; then
            [[ "$6" == '%{http_code} %{content_type}' ]] || return 42
            printf '%s' "$response"
        else
            printf 200
        fi
    }
    show_im_web_entries > "$2/entries" 2> "$2/entry-errors" || code=$?
    [[ "$code" == 2 && ! -s "$2/entries" && -z "$WEB_ENTRIES_ORIGIN" ]]
    grep -Fq 'HTTP 302' "$2/entry-errors"
    response='200 text/html; charset=utf-8'
    if show_im_web_entries > "$2/entries" 2> "$2/entry-errors"; then exit 43; fi
    [[ ! -s "$2/entries" && -z "$WEB_ENTRIES_ORIGIN" ]]
    response='200 text/javascript; charset=utf-8'
    for missing_route in /website/JobsIMKits/ /website/JobsMobileDB/ /website/JobsIMKits/site.js \
        /website/JobsMobileDB/Dist/main.js /website/JobsMobileDB/Dist/layers.js; do
        if show_im_web_entries > "$2/entries" 2> "$2/entry-errors"; then exit 44; fi
        [[ ! -s "$2/entries" && -z "$WEB_ENTRIES_ORIGIN" ]]
        grep -Fq "$missing_route" "$2/entry-errors"
    done
    missing_route=''
    show_im_web_entries > "$2/entries"
    [[ ! -s "$2/entries" && "$WEB_ENTRIES_ORIGIN" == "$JOBS_IM_PUBLIC_URL" ]]
    prepare_im_qr > "$2/entries"
    grep -Fxq 'https://fixture.invalid:443/' "$2/entries"
    grep -Fxq 'https://fixture.invalid:443/admin/' "$2/entries"
    grep -Fxq 'https://fixture.invalid:443/website/' "$2/entries"
    grep -Fxq 'JobsIMKits 官网：https://fixture.invalid:443/website/JobsIMKits/' "$2/entries"
    grep -Fxq 'JobsMobileDB 官网：https://fixture.invalid:443/website/JobsMobileDB/' "$2/entries"
  `],
  ['系统信任未通过仍打开官网与后台，后台网址不携带预填令牌', String.raw`
    PUBLIC_URL=''; JOBS_IM_PUBLIC_URL='https://fixture.invalid:443'
    DEPLOY_MODE=server; trusted=0
    open() { printf '%s\n' "$1" >> "$opened"; }
    opened="$2/opened"
    prefill_called="$2/prefill-called"
    browser_im_web_entry_ready() { [[ "$trusted" == 1 ]]; }
    deployment_admin_receipt() { touch "$prefill_called"; return 41; }
    open_im_web_entry /website/ > "$2/trust-hint"
    open_im_web_entry /admin/ >> "$2/trust-hint"
    [[ "$(< "$opened")" == "$JOBS_IM_PUBLIC_URL/website/"$'\n'"$JOBS_IM_PUBLIC_URL/admin/" ]]
    [[ ! -e "$prefill_called" ]]
    grep -Fq '浏览器信任检查未通过' "$2/trust-hint"
    grep -Fq "$JOBS_IM_PUBLIC_URL/admin/" "$2/trust-hint"
    trusted=1
    open_im_web_entry /website/
    [[ "$(tail -n 1 "$opened")" == "$JOBS_IM_PUBLIC_URL/website/" ]]
    JOBS_IM_PUBLIC_URL='http://fixture.invalid:443'
    if open_im_web_entry /website/; then exit 42; fi
    [[ "$(wc -l < "$opened")" -eq 3 ]]
  `],
  ['下载遇到本地写错误或磁盘门禁不做网络重试', String.raw`
    RUN_DIR="$2/下载"; mkdir "$RUN_DIR"; LOG_FILE="$RUN_DIR/deploy.log"; bad_disk=0
    require_host_space(){ HOST_ALLOWANCE=500000000; (( bad_disk == 0 )) || return 2; }
    dependency_retry_wait(){ touch "$RUN_DIR/retried"; return 47; }
    run_dependency_command(){
        print 200 > "$1"; shift
        while (( $# > 1 )); do
            if [[ "$1" == --stderr && "$bad_disk" == 0 ]]; then
                print 'curl: (56) Failure writing output to destination' > "$2"
            fi
            shift
        done
        return 56
    }
    code=0
    ( download_verified https://synthetic.invalid/node "$RUN_DIR/archive" synthetic ) || code=$?
    [[ "$code" == 2 && ! -e "$RUN_DIR/retried" ]]
    grep -Fq '无法写入下载目标' "$LOG_FILE"
    run_dependency_command(){ bad_disk=1; return 56; }
    code=0
    download_verified https://synthetic.invalid/node "$RUN_DIR/space" synthetic || code=$?
    [[ "$code" == 2 && ! -e "$RUN_DIR/retried" ]]
  `],
  ['Cloudflare TCP 后备区域可用才能继续 HTTPS 检查', String.raw`
    NC=fixture_nc
    fixture_nc(){ [[ "$*" == *'region2.v2.argotunnel.com 7844' ]]; }
    curl(){ [[ "$*" == *'https://api.trycloudflare.com/' ]]; }
    cloudflare_network_ready
    fixture_nc(){ return 66; }
    if cloudflare_network_ready; then exit 67; fi
  `],
  ['调试管理员初始化及非交互输出不透出凭据，预填仅用于已信任调试后台', String.raw`
    DEPLOY_MODE=local; RUN_DIR="$2"; LOG_FILE="$2/deploy.log"; : > "$LOG_FILE"
    local_seal=abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQ
    admin_fixture_mode=ready
    deployment_admin_receipt() {
        local requested=report
        if (( $# > 0 )); then requested="$1"; fi
        printf '%s\n' "$requested" >> "$admin_calls"
        case "$admin_fixture_mode" in
            ready)
                if [[ "$requested" != report ]]; then
                    [[ "$1" == https://fixture.invalid:9443 ]] || return 89
                    printf '{"status":"ready","prefillToken":"%s"}\n' "$local_seal"
                else
                    print '{"status":"ready","username":"fixture-admin","password":"fixture-admin-password"}'
                fi ;;
            changed) print '{"status":"credentials-changed"}' ;;
        esac
    }
    mark="$2/admin-calls"; admin_calls="$mark"
    bootstrap_file="$STATE/Secrets/admin-bootstrap.json"
    print '{"deploymentId":"fixture-deployment","username":"fixture-admin","password":"fixture-admin-password","totpSecret":"FIXTURESETUPKEY","operationId":"fixture-operation"}' > "$bootstrap_file"
    chmod 600 "$bootstrap_file"
    prepare_im_debug_admin > "$2/operator.txt"
    show_im_debug_admin 'https://fixture.invalid:9443' >> "$2/operator.txt"
    [[ "$(wc -l < "$mark")" -eq 1 && ! -s "$LOG_FILE" ]]
    if grep -Eq 'totpSecret|FIXTURESETUPKEY|验证器|首次绑定' "$LOG_FILE" "$2/operator.txt"; then exit 86; fi
    if grep -Fq 'fixture-admin-password' "$2/operator.txt"; then exit 81; fi
    DEPLOY_MODE=server; LOG_FILE="$2/production.log"; : > "$LOG_FILE"; chmod 600 "$LOG_FILE"
    prepare_im_debug_admin
    [[ ! -s "$LOG_FILE" ]]
    DEPLOY_MODE=local
    PUBLIC_URL=https://fixture.invalid:9443
    browser_im_web_entry_ready(){ [[ "$1" == "$PUBLIC_URL/admin/" ]]; }
    open(){ printf '%s\n' "$1" >> "$admin_calls.opened"; }
    open_im_web_entry /admin/ > "$2/browser.txt"
    grep -Fxq "$PUBLIC_URL/admin/#jobsim-admin=$local_seal" "$mark.opened"
    local_seal=abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPU
    open_im_web_entry /admin/ >> "$2/browser.txt"
    grep -Fxq "$PUBLIC_URL/admin/#jobsim-admin=$local_seal" "$mark.opened"
    if grep -Fq 'jobsim-admin=' "$LOG_FILE" "$2/browser.txt"; then exit 82; fi
    admin_fixture_mode=changed
    open_im_web_entry /admin/
    [[ "$(tail -n 1 "$mark.opened")" == "$PUBLIC_URL/admin/" ]]
  `],
  ['临时域名分配后先切换网关，等节点注册才探测公网', String.raw`
    DEPLOY_MODE=local; LOCAL_ACCESS=quick; PUBLIC_URL=''; CLOUDFLARED_EXECUTABLE=''
    RUN_DIR="$2/诊断"; mkdir "$RUN_DIR"
    run_im_quick_client(){
        local tick=0
        print 'https://fixture.trycloudflare.com'
        until [[ -f "$RUN_DIR/gateway-switched" ]] || (( tick == 100 )); do
            /bin/sleep .05
            (( tick+=1 ))
        done
        [[ -f "$RUN_DIR/gateway-switched" ]] || return 83
        print 'Registered tunnel connection'
        while [[ ! -f "$RUN_DIR/probed" ]] && (( tick < 160 )); do
            /bin/sleep .05
            (( tick+=1 ))
        done
    }
    stop_backend(){ return 0; }
    launch_im_backend(){
        [[ "$1" == https://fixture.trycloudflare.com ]] || return 81
        ! grep -Fq 'Registered tunnel connection' "$RUN_DIR/tunnel.log" || return 82
        touch "$RUN_DIR/gateway-switched"
    }
    verify_public_origin(){
        [[ "$1" == https://fixture.trycloudflare.com && "$2" == quick ]] &&
            grep -Fq 'Registered tunnel connection' "$RUN_DIR/tunnel.log" &&
            touch "$RUN_DIR/probed"
    }
    start_im_tunnel
    [[ -f "$RUN_DIR/probed" ]]
    wait "$TUNNEL_PID"
  `],
  ['公网 DNS 和边缘晚就绪可重试，之后仍核对实例 ID', String.raw`
    RUN_DIR="$2/诊断"; mkdir "$RUN_DIR"; TUNNEL_PID=$$
    local_api_json(){ print '{"deploymentId":"current-instance"}'; }
    sleep(){ SECONDS=$(( SECONDS + $1 )); }
    public_origin_curl(){
        local attempt output='' endpoint='' wrong=''
        printf '1\n' >> "$RUN_DIR/requests"
        attempt="$(wc -l < "$RUN_DIR/requests")"
        while (( $# )); do
            case "$1" in
                --output) output="$2"; shift ;;
                https://fixture.trycloudflare.com/api/*) endpoint="$1" ;;
            esac
            shift
        done
        case "$attempt:$endpoint" in
            *1:*/api/health) print 000; return 6 ;;
            *2:*/api/health) print 530; return 0 ;;
            *3:*/api/health|*5:*/api/health) print 200; return 0 ;;
            *4:*/api/bootstrap) print '{"deploymentId":"current-instance"}' > "$output" ;;
            *6:*/api/bootstrap) print '{"deploymentId":"wrong-instance"}' > "$output" ;;
            *) return 81 ;;
        esac
        print 200
    }
    verify_public_origin https://fixture.trycloudflare.com quick
    grep -Fq '临时域名 DNS 解析失败' "$RUN_DIR/public-probe.log"
    grep -Fq 'HTTP 530' "$RUN_DIR/public-probe.log"
    if verify_public_origin https://fixture.trycloudflare.com quick; then exit 82; fi
    [[ "$(awk 'END {print NR}' "$RUN_DIR/requests")" == 6 ]]
  `],
  ['公网探测有截止时间且证书失败不会重试', String.raw`
    RUN_DIR="$2/诊断"; mkdir "$RUN_DIR"; TUNNEL_PID=$$
    sleep(){ SECONDS=$(( SECONDS + 30 )); }
    public_origin_curl(){ print 1 >> "$RUN_DIR/requests"; print 000; return 6; }
    code=0
    wait_im_tunnel_api https://fixture.trycloudflare.com /api/health "$RUN_DIR/health" "$(( SECONDS + 60 ))" || code=$?
    [[ "$code" == 75 && "$(awk 'END {print NR}' "$RUN_DIR/requests")" == 2 ]]
    : > "$RUN_DIR/requests"
    public_origin_curl(){ print 1 >> "$RUN_DIR/requests"; print 000; return 60; }
    code=0
    wait_im_tunnel_api https://fixture.trycloudflare.com /api/health "$RUN_DIR/health" "$(( SECONDS + 60 ))" || code=$?
    [[ "$code" == 60 && "$(awk 'END {print NR}' "$RUN_DIR/requests")" == 1 ]]
  `],
  ['穿透准备失败保持局域网', String.raw`
    DEPLOY_MODE=local; LOCAL_ACCESS=lan; CLOUDFLARED_EXECUTABLE=''; PUBLIC_URL=''
    RUN_DIR="$2/诊断"; mkdir "$RUN_DIR"
    local_api_json(){ return 0; }
    resolve_latest_tool(){ return 75; }
    attempt_public_access <<< ""
    [[ "$LOCAL_ACCESS" == lan && -z "$PUBLIC_URL" && -f "$STATE/MainDatabase/record" ]]
    CLOUDFLARED_EXECUTABLE=/usr/bin/true
    tool_healthy(){ return 0; }
    cloudflare_network_ready(){ print 'fixture network failed'; return 51; }
    start_im_tunnel(){ : > "$RUN_DIR/unexpected-start"; return 52; }
    attempt_public_access <<< ""
    grep -Fxq 'fixture network failed' "$RUN_DIR/quick-preflight.log"
    [[ ! -e "$RUN_DIR/unexpected-start" && "$LOCAL_ACCESS" == lan ]]
  `],
  ['穿透启动失败恢复严格局域网 Origin', String.raw`
    DEPLOY_MODE=local; LOCAL_ACCESS=lan; PUBLIC_HOST=192.168.50.77; JOBS_IM_PUBLIC_URL="https://$PUBLIC_HOST:$HTTPS_PORT"
    RUN_DIR="$2/诊断"; mkdir "$RUN_DIR"
    CLOUDFLARED_EXECUTABLE=/usr/bin/false; PUBLIC_URL=''; TUNNEL_PID=''
    local_api_json(){ if [[ "$1" == *.js ]]; then printf '200 application/javascript'; else printf 200; fi; }; tool_healthy(){ return 0; }; cloudflare_network_ready(){ return 0; }
    stop_browser_menu(){ return 0; }; expire_im_qr(){ return 0; }; stop_tunnel(){ return 0; }; stop_backend(){ return 0; }
    start_im_tunnel(){ PUBLIC_URL=https://synthetic.trycloudflare.com; TUNNEL_PID=999999999; return 7; }
    launch_im_backend(){ ACTUAL_ORIGIN="$1"; return 0; }; write_connection(){ [[ -z "$PUBLIC_URL" ]]; }; prepare_im_qr(){ return 0; }
    attempt_public_access <<< ""
    [[ -z "$PUBLIC_URL" && -z "$TUNNEL_PID" && "$ACTUAL_ORIGIN" == "$JOBS_IM_PUBLIC_URL" && "$LOCAL_ACCESS" == lan && -f "$STATE/MainDatabase/record" && -f "$STATE/Application/instance.json" ]]
  `],
  ['公网网页核验失败不发布 Tunnel 连接文件', String.raw`
    DEPLOY_MODE=local; LOCAL_ACCESS=lan; PUBLIC_HOST=192.168.50.77; JOBS_IM_PUBLIC_URL="https://$PUBLIC_HOST:$HTTPS_PORT"
    RUN_DIR="$2/证据"; mkdir "$RUN_DIR"
    local_api_json(){ return 0; }; tool_healthy(){ return 0; }; cloudflare_network_ready(){ return 0; }
    prepare_im_quick_tool(){ CLOUDFLARED_EXECUTABLE=/usr/bin/true; }
    start_im_tunnel(){ PUBLIC_URL=https://fixture.trycloudflare.com; }
    show_im_web_entries(){ return 69; }
    write_connection(){ print unexpected > "$RUN_DIR/connection-written"; }
    recover_private_after_tunnel(){ PUBLIC_URL=''; LOCAL_ACCESS=lan; }
    attempt_public_access <<< ""
    [[ ! -e "$RUN_DIR/connection-written" && -z "$PUBLIC_URL" && "$LOCAL_ACCESS" == lan ]]
  `],
  ['公网超时可保留同域名等待、重建新域名或明确回退', String.raw`
    DEPLOY_MODE=local; LOCAL_ACCESS=lan; PUBLIC_URL=''; RUN_DIR="$2/诊断"
    mkdir "$RUN_DIR"
    local_api_json(){ return 0; }; tool_healthy(){ return 0; }; cloudflare_network_ready(){ return 0; }
    prepare_im_quick_tool(){ CLOUDFLARED_EXECUTABLE=/usr/bin/true; }
    expire_im_qr(){ return 0; }; prepare_im_qr(){ return 0; }
    attempt=0; prompt_count=0; expected_result=success
    start_im_tunnel(){
        (( attempt+=1 )); PUBLIC_URL="https://fixture-$attempt.trycloudflare.com"; TUNNEL_PID=$attempt
        print 'Registered tunnel connection' > "$RUN_DIR/tunnel.log"
        if (( attempt == 2 )); then return 0; fi
        return 75
    }
    verify_public_origin(){ [[ "$1" == https://fixture-1.trycloudflare.com && "$TUNNEL_PID" == 1 ]] || return 91; return 75; }
    select_im_tunnel_timeout(){
        (( prompt_count+=1 ))
        case "$prompt_count" in 1) SELECTED_OPERATION=wait;; 2) SELECTED_OPERATION=retry;; 3) SELECTED_OPERATION=lan;; *) exit 92;; esac
    }
    stop_tunnel(){ [[ "$PUBLIC_URL" == https://fixture-1.trycloudflare.com && "$TUNNEL_PID" == 1 ]] && touch "$RUN_DIR/old-stopped"; }
    show_im_web_entries(){ [[ "$PUBLIC_URL" == https://fixture-2.trycloudflare.com && -f "$RUN_DIR/old-stopped" ]]; }
    write_connection(){ [[ "$PUBLIC_URL" == https://fixture-2.trycloudflare.com ]] && touch "$RUN_DIR/connection-written"; }
    recover_private_after_tunnel(){ [[ "$expected_result" == lan ]] || exit 93; PUBLIC_URL=''; LOCAL_ACCESS=lan; }
    attempt_public_access <<< ""
    [[ "$attempt:$prompt_count" == 2:2 && -f "$RUN_DIR/connection-written" ]]
    LOCAL_ACCESS=lan; PUBLIC_URL=''; expected_result=lan
    attempt_public_access <<< ""
    [[ "$attempt:$prompt_count" == 3:3 && "$LOCAL_ACCESS" == lan && -z "$PUBLIC_URL" ]]
  `],
  ['申请域名收到 HTTP 429 后交给选择器，选择重建或回退才行动', String.raw`
    DEPLOY_MODE=local; LOCAL_ACCESS=lan; PUBLIC_URL=''; TUNNEL_PID=''; RUN_DIR="$2/Tunnel"
    mkdir "$RUN_DIR"
    LOG_FILE="$RUN_DIR/activity.log"
    : > "$LOG_FILE"
    local_api_json(){ return 0; }; tool_healthy(){ return 0; }; cloudflare_network_ready(){ return 0; }
    prepare_im_quick_tool(){ CLOUDFLARED_EXECUTABLE=''; }
    expire_im_qr(){ return 0; }; prepare_im_qr(){ return 0; }
    run_im_quick_client(){
        print 'quick tunnel provisioning failed with status 429: [10000] Tunnelstore request failed'
        print attempt >> "$RUN_DIR/attempts"
        return 1
    }
    select_im_tunnel_timeout(){
        [[ "$1" == 76 && -z "$PUBLIC_URL" && ! -s "$RUN_DIR/public-probe.log" ]] || exit 81
        grep -Fq '申请临时域名时收到 HTTP 429' "$LOG_FILE" || exit 82
        if [[ "$(awk 'END {print NR}' "$RUN_DIR/attempts")" == 1 ]]; then
            SELECTED_OPERATION=retry
        else
            SELECTED_OPERATION=lan
        fi
    }
    stop_tunnel(){ ! process_live "$TUNNEL_PID"; }
    stop_backend(){ exit 83; }
    show_im_web_entries(){ exit 84; }
    recover_private_after_tunnel(){ LOCAL_ACCESS=lan; PUBLIC_URL=''; touch "$RUN_DIR/fallback"; }
    attempt_public_access <<< ""
    [[ "$LOCAL_ACCESS" == lan && -f "$RUN_DIR/fallback" && "$(awk 'END {print NR}' "$RUN_DIR/attempts")" == 2 ]]
    grep -Fq '已选择回退到局域网' "$LOG_FILE"
  `, true],
  ['临时域名分配超时可等待原进程，只切换一次网关', String.raw`
    DEPLOY_MODE=local; LOCAL_ACCESS=quick; PUBLIC_URL=''; TUNNEL_PID=$$; RUN_DIR="$2/Tunnel"
    mkdir "$RUN_DIR"
    : > "$RUN_DIR/tunnel.log"
    verify_public_origin(){ [[ "$1" == https://fixture.trycloudflare.com && "$2" == quick ]]; }
    stop_backend(){ print stop >> "$RUN_DIR/switches"; }
    launch_im_backend(){ [[ "$1" == https://fixture.trycloudflare.com ]]; }
    code=0
    continue_im_tunnel "$SECONDS" || code=$?
    [[ "$code" == 75 && -z "$PUBLIC_URL" && ! -e "$RUN_DIR/switches" ]]
    print 'https://fixture.trycloudflare.com' > "$RUN_DIR/tunnel.log"
    code=0
    sleep(){ SECONDS=$(( SECONDS + 10 )); }
    continue_im_tunnel "$(( SECONDS + 2 ))" || code=$?
    [[ "$code" == 75 && "$PUBLIC_URL" == https://fixture.trycloudflare.com ]]
    print 'Registered tunnel connection' >> "$RUN_DIR/tunnel.log"
    continue_im_tunnel "$(( SECONDS + 2 ))"
    [[ "$(cat "$RUN_DIR/switches")" == stop ]]
  `, true],
  ['穿透晚退进入恢复路径', String.raw`SERVER_PID=$$; DEPLOY_MODE=local; LOCAL_ACCESS=quick; TUNNEL_PID=999999999; PUBLIC_URL=https://synthetic.trycloudflare.com; BROWSER_MENU_PID=''; CALLED=0; recover_private_after_tunnel(){ CALLED=1; PUBLIC_URL=''; TUNNEL_PID=''; SERVER_PID=999999999; }; code=0; monitor_im_session || code=$?; [[ "$CALLED" == 1 && -z "$PUBLIC_URL" && "$code" == 127 && -f "$STATE/Application/instance.json" ]]`],
];

const terminalStage = String.raw`
  LOG_FILE="$2/timer.log"
  terminal_notice
  run_deploy_stage '静默检查' "$2" /bin/sleep 1.4
  code=0
  run_deploy_stage '隔离编译' "$2" /bin/sh -c '
    printf "BUILD-STDOUT\n"
    sleep 2.3
    printf "BUILD-PART"
    sleep 1.3
    printf -- "-TAIL\n"
    printf "BUILD-STDERR" >&2
    exit 17
  ' || code=$?
  exit "$code"
`;

const terminalTunnelTimer = String.raw`
  if [[ -t 1 ]]; then /bin/stty rows 24 cols 100 </dev/tty; fi
  RUN_DIR="$2"; LOG_FILE="$2/tunnel-timer.log"; TUNNEL_PID=$$
  local_api_json() { print '{"deploymentId":"tunnel-timer-fixture"}'; }
  public_origin_curl() {
    local route="$argv[-1]" output
    while (( $# > 1 )); do
      case "$1" in --output) output="$2"; shift ;; esac
      shift
    done
    print -r -- "$route" >> "$RUN_DIR/routes"
    /bin/sleep "$probe_delay"
    case "$route" in
      */api/health)
        if [[ "$probe_result" == cert-failure ]]; then print 000; return 60; fi
        print '{}' > "$output" ;;
      */api/bootstrap) print '{"deploymentId":"tunnel-timer-fixture"}' > "$output" ;;
      *) return 81 ;;
    esac
    print 200
  }
  probe_result="$3"; probe_delay="$4"; code=0
  verify_public_origin https://timer-fixture.trycloudflare.com quick || code=$?
  print 'NEXT-TUNNEL-LINE'
  exit "$code"
`;

const terminalDownload = String.raw`
  RUN_DIR="$2"; LOG_FILE="$2/download.log"; HOST_ALLOWANCE=100000
  printf 'HTTP/1.1 302 Found\r\nContent-Length: 7\r\n\r\nHTTP/2 206\r\nContent-Length: 80\r\nContent-Range: bytes 20-99/100\r\n\r\n' > "$2/headers"
  printf '%020d' 0 > "$2/partial"
  run_dependency_command "$2/result" --download "$2/partial" "$2/headers" /bin/sh -c '
    sleep 1.4
    printf "%030d" 0 >> "$1"
    sleep 1.4
    printf "%050d" 0 >> "$1"
  ' fixture "$2/partial"
`;

const terminalModuleDownload = String.raw`
  if [[ -t 1 ]]; then /bin/stty rows 24 cols 110 </dev/tty; fi
  LOG_FILE="$2/module-progress.log"
  pending="$2/cache/$(go_module_cache_key example.test/Widget)/@v/v1.1.0.zip"
  cached="$2/cache/example.test/delta/@v/v1.1.0.zip"
  [[ "$pending" == *'/example.test/!widget/@v/v1.1.0.zip' ]]
  mkdir -p "$(dirname "$pending")" "$(dirname "$cached")"
  print -r -- fixture > "$cached"
  print -r -- checksum > "$cached"hash
  printf '%0999d' 0 > "$pending"12.tmp
  touch -t 200001010000 "$pending"12.tmp
  code=0
  run_deploy_stage '隔离后端依赖更新' "$2" --module-progress "$pending" "$cached" -- /bin/sh -c '
    printf "%0123d" 0 > "$1"34.tmp
    sleep "$2"
    printf "%0198d" 0 >> "$1"34.tmp
    sleep "$2"
    mv "$1"34.tmp "$1"
    printf checksum > "$1"hash
    sleep "$2"
    exit 17
  ' fixture "$pending" "$3" || code=$?
  printf 'NEXT-MODULE-LINE\n'
  exit "$code"
`;

const terminalDeployment = String.raw`
  if [[ -t 1 ]]; then stty rows "$4" cols "$3" </dev/tty; fi
  RUN_DIR="$2"; LOG_FILE="$2/deployment.log"; : > "$LOG_FILE"; chmod 600 "$LOG_FILE"
  DEPLOY_MODE=local; LOCAL_ACCESS=lan; PUBLIC_HOST=192.168.50.77; QUICK_REQUESTED=1
  DEPLOYMENT_RESULT_DEFER=1
  collect_im_deployment_host() {
      lan=192.168.50.77; public_ip=203.0.113.5; geography=云南·昆明
      device=Fixture-Machine; system=macOS-fixture; stamp='2026-12-07 09:15:20 CST (+0800)'
  }
  url="https://$PUBLIC_HOST:$HTTPS_PORT"
  fingerprint="00000007$(printf '%056d' 0)"
  PUBLIC_URL=''
  local_api_json() { print '{"deploymentId":"11111111-1111-4111-8111-111111111111"}'; }
  acquire_lock
  write_frontend_build_receipt "$url"
  release_lock
  log_phone_setup "$url" "$fingerprint" 1
  JOBS_IM_PUBLIC_URL="$url"
  if [[ "$6" == tunnel || "$5" == server ]]; then PUBLIC_URL=https://fixture-domain.trycloudflare.com; fi
  public_origin_curl() { if [[ "$argv[-1]" == *.js ]]; then printf '200 application/javascript'; else printf 200; fi; }
  local_api_json() { if [[ "$1" == *.js ]]; then printf '200 application/javascript'; else printf 200; fi; }
  show_im_web_entries
  deployment_admin_receipt() {
    if [[ "$#" == 1 && "$1" == verify ]]; then print verified >> "$RUN_DIR/verified"; fi
    print '{"status":"ready","username":"admin","password":"A7bK8L"}'
  }
  mkdir -p "$STATE/Bin"
  cat > "$STATE/Bin/JobsIMd" <<'SERVER'
#!/bin/zsh
[[ "$1" == --prepare-production-admin ]] || exit 2
print called >> "$FIXTURE_DEPLOYMENT/prepared"
print '{"status":"setup-required","username":"production_admin","setupToken":"fixture_production_initialization_token_123456789","totpSecret":"ABCDEFGHIJKLMNOPQRSTUVWXYZ234567","emailDelivery":true}'
SERVER
  export FIXTURE_DEPLOYMENT="$RUN_DIR" FIXTURE_QR_MODE="$6"
  chmod 700 "$STATE/Bin/JobsIMd"
  QR_BINARY="$RUN_DIR/fixture-qr"
  cat > "$QR_BINARY" <<'QR'
#!/bin/zsh
[[ "$1" == --authenticator && "$2" == --terminal-width && "$4" == --terminal-height ]] || exit 2
receipt="$(cat)"
[[ "$(print -r -- "$receipt" | /usr/bin/plutil -extract username raw -o - -)" == production_admin ]] || exit 3
print -r -- 'SYNTHETIC-BINDING-MATRIX'
QR
  chmod 700 "$QR_BINARY"
  mv "$QR_BINARY" "$RUN_DIR/fixture-bind"
  cat > "$QR_BINARY" <<'QR'
#!/bin/zsh
if [[ "$1" == --authenticator ]]; then exec "$FIXTURE_DEPLOYMENT/fixture-bind" "$@"; fi
if [[ "$1" == --terminal-entry ]]; then
  case "$2" in
    https://fixture-domain.trycloudflare.com/*) print -r -- "SYNTHETIC-PUBLIC-MATRIX" ;;
    https://192.168.50.77:19443/*) print -r -- "SYNTHETIC-LAN-MATRIX" ;;
    *) exit 2 ;;
  esac
  exit 0
fi
[[ "$1" == --output-dir && "$5" == --matrix-only && "$FIXTURE_QR_MODE" != qr-failed ]] || exit 2
[[ "$7" == 项目官网*'/website/' && "$9" == 后端管理*'/admin/' ]] || exit 3
[[ "$*" != *A7bK8L* ]] || exit 4
directory="$2"
shift 10
[[ "$1" == 用户端*'/' ]] || exit 5
mkdir -p -- "$directory"
for index in 1 2 3; do
  print fixture > "$directory/0$index.png"
  print fixture > "$directory/0$index.svg"
done
print fixture > "$directory/index.html"
print -r -- "encoder-only：$directory/index.html"
QR
  chmod 700 "$QR_BINARY"
  print '{"deploymentId":"fixture","username":"admin","password":"A7bK8L"}' > "$STATE/Secrets/admin-bootstrap.json"
  chmod 600 "$STATE/Secrets/admin-bootstrap.json"
  DEPLOY_MODE="$5"
  prepare_im_debug_admin
  print BEFORE-RESULTS
  print_im_deployment_summary
  if [[ "$DEPLOY_MODE" == server && -t 1 ]]; then
    browser_im_web_entry_ready() { return 0; }
    open(){ print -r -- "$1" >> "$RUN_DIR/opened"; }
    open_im_web_entry /admin/
    grep -Fxq "$PUBLIC_URL/admin/#jobsim-setup=fixture_production_initialization_token_123456789" "$RUN_DIR/opened"
    [[ "$(wc -l < "$RUN_DIR/prepared")" -eq 1 ]]
  fi
  print NEXT-NORMAL-LINE
`;

const stripTerminalSgr = text => text.replace(/\u001b\[[0-9;]*m/g, '');

const backendUpdateFixture = String.raw`
  RUN_DIR="$2/runtime"
  mkdir "$RUN_DIR"
  LOG_FILE="$RUN_DIR/deploy.log"
  YES="$3"
  mkdir "$2/source"
  printf 'fixture.invalid/backend\tv1.0.0\tv1.1.0\n' > "$2/updates"
  expected_source="$2/source"
  expected_report="$2/updates"
  stage_status="$4"
  stage_module_updates() {
    [[ "$1" == "$expected_source" && "$2" == "$expected_report" ]] || return 41
    print STAGED >> "$RUN_DIR/decisions"
    return "$stage_status"
  }
  offer_backend_dependency_update "$expected_source" "$expected_report"
  if [[ ! -t 0 ]]; then
    IFS= read -r remaining
    [[ -z "$remaining" ]]
    IFS= read -r remaining
    [[ "$remaining" == PRESERVED ]]
  fi
  print PROCEEDED
  if [[ -f "$RUN_DIR/decisions" ]]; then
    cat "$RUN_DIR/decisions"
  fi
`;

// 快捷入口与原生入口均使用临时源码树，只到确认页；终端样式单独调用展示函数。
function verifyTerminalColors(scriptIndex, script, library, env) {
  const directory = path.join(base, scriptIndex + '-配色 终端');
  const repo = path.join(directory, '仓库');
  const target = path.join(repo, path.relative(root, script));
  const shortcut = path.join(repo, '部署/MacOS', scriptIndex ?
    '【MacOS】双击反部署（快捷入口）.command' : '【MacOS】双击部署（快捷入口）.command');
  const roles = path.join(repo, '代码/项目代码/后端/Go/cmd/jobsimd/main.go');
  fs.mkdirSync(path.dirname(target), { recursive: true });
  fs.mkdirSync(path.dirname(roles), { recursive: true });
  fs.copyFileSync(script, target);
  fs.copyFileSync(path.join(root, path.relative(repo, shortcut)), shortcut);
  fs.writeFileSync(roles, 'roles := []string{"sync","journal"}\n');
  const action = scriptIndex ? 'undeploy' : 'run';
  const state = path.join(directory, '隔离实例');
  const config = { cwd: '/', encoding: 'utf8', timeout: 8000, stdio: ['ignore', 'pipe', 'pipe'],
    env: { ...env, TERM_PROGRAM: 'Apple_Terminal', JOBS_IM_DEPLOY_STATE: state, HOME: directory } };
  // 反部署仅在已有原点收据时才询问用户。此处只建空目录和收据，无服务进程。
  if (scriptIndex) {
    const prepare = spawnSync('/bin/zsh', ['-c', String.raw`
      set -eu
      umask 077
      source "$1"
      trap - EXIT
      STATE="$2"; REPO="$3"; LOCK_HELD=0
      prepare_state
      release_lock
    `, 'probe', library, state, repo], config);
    if (prepare.status !== 0) throw new Error('无法创建反部署隔离收据：' + prepare.stderr);
  }
  const receipt = path.join(state, 'owner');
  const receiptDigest = scriptIndex ? digest(receipt) : null;
  const runner = path.join(directory, 'cancel.exp');
  fs.writeFileSync(runner, String.raw`
    set timeout 4
    spawn -noecho {*}$argv
    expect {
      -exact "Ctrl+C" { after 100; send -- "\003" }
      timeout { exit 90 }
      eof { exit 91 }
    }
    expect {
      timeout { exit 92 }
      eof {}
    }
    exit [lindex [wait] 3]
  `);
  function record(label, passed, run) {
    const name = '终端配色 ' + label;
    results.push({ script: path.relative(root, script), name, exitCode: passed ? 0 : 1, error: run.error?.code ?? null });
    fs.writeFileSync(path.join(report, scriptIndex + '-color-' + label + '.log'), (run.stdout ?? '') + (run.stderr ?? ''));
    process.stdout.write(`${passed ? 'PASS' : 'FAIL'} ${scriptIndex} ${name}\n`);
  }
  for (const [label, entry, vars, color, args = []] of [
    ['快捷确认取消', shortcut, {}, true],
    ['原生确认取消', target, {}, true],
    ['双击继承空禁色', shortcut, { NO_COLOR: '' }, true],
    ['双击继承非空禁色', shortcut, { NO_COLOR: '1' }, true],
    ['双击显式纯文本', shortcut, { JOBS_IM_DEPLOY_COLOR: 'never' }, false],
    ['双击显式自动', shortcut, { JOBS_IM_DEPLOY_COLOR: 'auto', NO_COLOR: '' }, false],
    ['带参快捷保留禁色', shortcut, { NO_COLOR: '1' }, false, [action]],
    ['原生保留禁色', target, { NO_COLOR: '1' }, false]
  ]) {
    const run = spawnSync('/usr/bin/expect', [runner, entry, ...args],
      { ...config, env: { ...config.env, ...vars } });
    const output = run.stdout ?? '';
    const unchanged = scriptIndex ? fs.existsSync(receipt) && digest(receipt) === receiptDigest &&
      !fs.existsSync(path.join(state, 'Lock')) : !fs.existsSync(state);
    record(label, run.status === 130 && output.includes('JobsIM MacOS · ' + action) &&
      (color ? output.includes('\x1b[0;32mJobsIM部署') && output.includes('\x1b[1;31m按回车继续，Ctrl+C 取消。\x1b[0m')
        : !output.includes('\x1b')) && !output.includes('本轮工具检查') && unchanged, run);
  }
  // 仅替换临时副本的业务入口。保留真实快捷脚本、展示函数与子进程参数，二维码编码器不联网。
  fs.writeFileSync(path.join(directory, 'qr'), `#!/bin/zsh
(( ! $+NO_COLOR )) || exit 2
[[ "$1" == --terminal-entry && "$2" == https://192.168.50.77:19443/admin/ &&
   "$3" == --terminal-width && "$4" == 180 && "$5" == --terminal-height && "$6" == 40 && "$7" == --ansi ]] || exit 2
print SYNTHETIC-TERMINAL-QR
`, { mode: 0o700 });
  const display = String.raw`
    set -eu
    source "$COLOR_LIBRARY"
    trap - EXIT
    LOG_FILE="$COLOR_LOG"
    show_script_intro
    jobs_prompt_print '确认'
    print
    if [[ -t 0 ]]; then /bin/stty rows 40 cols 180; fi
    QR_BINARY="$HOME/qr"
    DEPLOY_MODE=local; LOCAL_ACCESS=lan; PUBLIC_URL=''
    PUBLIC_HOST=192.168.50.77; HTTPS_PORT=19443
    JOBS_IM_PUBLIC_URL="https://$PUBLIC_HOST:$HTTPS_PORT"; WEB_ENTRIES_ORIGIN="$JOBS_IM_PUBLIC_URL"
    show_endpoint "$JOBS_IM_PUBLIC_URL/admin/"
    render_im_entry_qr "$JOBS_IM_PUBLIC_URL" /admin/
    jobs_download_route_notice CN https://mirror.example.org
    log_message '1;33' '警告 https://example.org/a(b)，https://example.org/c?d=2。'
    log_message '0;34' '退出码 0'
    require_host_space 0 "$HOME"
    run_deploy_stage '检查' "$HOME" true
    require_host_space 99999999999999999 "$HOME" || exit $?
  `;
  fs.writeFileSync(target, '#!/bin/zsh\n' + display);
  for (const [label, vars, color, entry = target, tty = true] of [
    ['自动', { COLOR_FIXTURE: 'a\nSOURCETREE_FAKE=1' }, true],
    ['禁色空值', { NO_COLOR: '' }, false], ['禁色', { NO_COLOR: '1' }, false],
    ['本轮彩色', { NO_COLOR: '1', JOBS_IM_DEPLOY_COLOR: 'always' }, true],
    ['本轮纯文本', { JOBS_IM_DEPLOY_COLOR: 'never' }, false],
    ['纯文本', { PLAIN_OUTPUT: '1' }, false], ['宿主', { SOURCE_TREE_FIXTURE: '1' }, false],
    ['无终端能力', { TERM: 'dumb', JOBS_IM_DEPLOY_COLOR: 'always' }, false],
    ['重定向', { JOBS_IM_DEPLOY_COLOR: 'always' }, false, target, false],
    ['双击空禁色与二维码', { NO_COLOR: '' }, true, shortcut],
    ['双击非空禁色与二维码', { NO_COLOR: '1', JOBS_IM_DEPLOY_COLOR: '' }, true, shortcut],
    ['双击主动禁色', { JOBS_IM_DEPLOY_COLOR: 'never' }, false, shortcut],
    ['双击纯文本', { PLAIN_OUTPUT: '1' }, false, shortcut],
    ['双击宿主', { SOURCE_TREE_FIXTURE: '1' }, false, shortcut],
    ['双击无终端能力', { TERM: 'dumb' }, false, shortcut],
    ['双击重定向', { NO_COLOR: '1' }, false, shortcut, false]
  ]) {
    const file = path.join(directory, label + '.log');
    const run = spawnSync(tty ? '/usr/bin/script' : entry, tty ? ['-q', '/dev/null', entry] : [],
      { ...config, env: { ...config.env, ...vars, COLOR_LIBRARY: library, COLOR_LOG: file } });
    const output = (run.stdout ?? '') + (run.stderr ?? '');
    const log = fs.existsSync(file) ? fs.readFileSync(file, 'utf8') : '';
    const styles = ['0;32mJobsIM部署', '1;31m确认', '32;4mhttps://192.168.50.77:19443/admin/',
      '34;4mhttps://mirror.example.org', '32;4mhttps://example.org/a(b)',
      '1;33m，', '32;4mhttps://example.org/c?d=2', '1;32m0', '0;32m磁盘门禁', '1;31m部署阶段｜检查｜开始',
      '0;32m部署阶段｜检查｜完成', '1;31m磁盘可用容量不足'];
    record(label, run.status === 2 && log.includes('退出码 0') && log.includes('磁盘可用容量不足') &&
      log.includes('https://192.168.50.77:19443/admin/') && !log.includes('SYNTHETIC-TERMINAL-QR') &&
      output.includes('SYNTHETIC-TERMINAL-QR') === color &&
      !/[\x1b\r]/.test(log) && (color ? styles.every(text => output.includes('\x1b[' + text)) : !output.includes('\x1b')) &&
      (!tty || !('NO_COLOR' in vars) || color || output.includes('已设置 NO_COLOR')), run);
  }
}

function verifyBackendUpdatePrompt(scriptIndex, script, library, env) {
  const runner = path.join(base, scriptIndex + '-backend-update.exp');
  fs.writeFileSync(runner, String.raw`
    set timeout 3
    set answer [lindex $argv 0]
    set command [lrange $argv 1 end]
    spawn -noecho {*}$command
    if {$answer ne "none"} {
      expect {
        -re {回车[^\r\n]*跳过} { send -- [binary format H* $answer] }
        timeout { exit 90 }
        eof { exit 91 }
      }
    }
    expect {
      timeout { exit 92 }
      eof {}
    }
    exit [lindex [wait] 3]
  `);
  const scenarios = [
    { key: 'empty-enter', keys: '0d', stage: true },
    { key: 'failed-candidate', keys: '0d', stage: true, stageStatus: '17' },
    { key: 'nonempty-enter', keys: '780d', stage: false },
    { key: 'space-enter', keys: '200d', stage: false },
    { key: 'backslash-enter', keys: '5c0d', stage: false },
    { key: 'eof', keys: '04', stage: false },
    { key: 'assume-yes', keys: 'none', stage: false, assumeYes: true },
    { key: 'non-tty', stage: false }
  ];
  for (const scenario of scenarios) {
    const fixtureName = scriptIndex + '-backend-update-' + scenario.key;
    const directory = path.join(base, fixtureName);
    fs.mkdirSync(directory);
    const program = '/bin/zsh';
    const args = ['-c', setup + '\n' + backendUpdateFixture, 'probe', library, directory,
      scenario.assumeYes ? '1' : '0', scenario.stageStatus ?? '0'];
    const options = { cwd: '/', encoding: 'utf8', timeout: 9000, env };
    const run = scenario.keys
      ? spawnSync('/usr/bin/expect', [runner, scenario.keys, program, ...args], options)
      : spawnSync(program, args, { ...options, input: '\nPRESERVED\n' });
    const output = (run.stdout ?? '') + (run.stderr ?? '');
    const plain = stripTerminalSgr(output);
    const expectedPrompt = Boolean(scenario.keys) && !scenario.assumeYes;
    const staged = (plain.match(/^STAGED\r?$/gm) ?? []).length;
    const expectedFallback = Boolean(scenario.stageStatus);
    const passed = run.status === 0 && /^PROCEEDED\r?$/m.test(plain) &&
      staged === (scenario.stage ? 1 : 0) &&
      /回车[^\r\n]*跳过/.test(plain) === expectedPrompt &&
      /退出码 17.*按现有源码锁构建/.test(plain) === expectedFallback;
    const name = '业务依赖升级确认 ' + scenario.key;
    results.push({ script: path.relative(root, script), name, exitCode: passed ? 0 : 1, error: run.error?.code ?? null });
    fs.writeFileSync(path.join(report, fixtureName + '.log'), output);
    process.stdout.write(`${passed ? 'PASS' : 'FAIL'} ${scriptIndex} ${name}\n`);
  }
}

// 校验旋转顺序和实际秒数，允许同一秒内重绘。
function animatedSeconds(frames) {
  return frames.length >= 4 && Number(frames.at(-1)[1]) > Number(frames[0][1]) &&
    frames.every((sample, index) => sample[2] === '|/-\\'[index % 4] &&
      (!index || Number(sample[1]) >= Number(frames[index - 1][1])));
}

function verifyTunnelTimer(scriptIndex, script, library, env) {
  const scenarios = [
    { key: 'terminal', tty: true, animate: true, delay: '1.35', status: 0 },
    { key: 'no-color', tty: true, animate: false, delay: '0', status: 60 },
    { key: 'redirected', tty: false, animate: false, delay: '0', status: 0 },
  ];
  for (const scenario of scenarios) {
    const fixtureName = scriptIndex + '-tunnel-timer-' + scenario.key;
    const directory = path.join(base, fixtureName);
    fs.mkdirSync(directory);
    const args = ['-c', setup + '\n' + terminalTunnelTimer, 'probe', library, directory,
      scenario.status === 0 ? 'ready' : 'cert-failure', scenario.delay];
    const options = {
      cwd: '/', encoding: 'utf8', timeout: 12000, stdio: ['ignore', 'pipe', 'pipe'],
      env: scenario.key === 'no-color' ? { ...env, NO_COLOR: '' } : env,
    };
    const run = scenario.tty
      ? spawnSync('/usr/bin/script', ['-q', '/dev/null', '/bin/zsh', ...args], options)
      : spawnSync('/bin/zsh', args, options);
    const output = (run.stdout ?? '') + (run.stderr ?? '');
    const cleanOutput = stripTerminalSgr(output);
    const readFixture = name => {
      const file = path.join(directory, name);
      return fs.existsSync(file) ? fs.readFileSync(file, 'utf8') : '';
    };
    const log = readFixture('tunnel-timer.log');
    const routes = readFixture('routes').replaceAll('https://timer-fixture.trycloudflare.com/api/', '');
    const elapsed = [...output.matchAll(/\r\u001b\[K已等待 (\d+) 秒 \/ 60 秒 ([|/\\-])/g)];
    const result = scenario.status === 0 ? '已就绪' : '未就绪';
    const status = new RegExp(`Cloudflare Tunnel｜公网 HTTPS ${result}，用时 (\\d+) 秒。`);
    const animationPassed = scenario.animate
      ? animatedSeconds(elapsed) &&
        new RegExp(`已等待 \\d+ 秒 / 60 秒 .\\r\\u001b\\[K${status.source}`).test(cleanOutput) &&
        Number(status.exec(cleanOutput)?.[1]) >= Number(elapsed.at(-1)[1])
      : !/[\u001b]|已等待 \d+/.test(output);
    const passed = run.status === scenario.status && animationPassed &&
      routes === (scenario.status === 0 ? 'health\nbootstrap\n' : 'health\n') &&
      /节点已连接，等待临时域名的公网 HTTPS 就绪（最多 60 秒）/.test(cleanOutput) &&
      status.test(cleanOutput) && /\r?\nNEXT-TUNNEL-LINE\r?\n/.test(cleanOutput) &&
      status.test(log) && !/[\u001b\r]|已等待 \d+/.test(log) &&
      (scenario.status === 0 || /校验失败（curl 60）/.test(cleanOutput));
    const name = '临时公网 HTTPS 计时 ' + scenario.key;
    results.push({ script: path.relative(root, script), name, exitCode: passed ? 0 : 1, error: run.error?.code ?? null });
    fs.writeFileSync(path.join(report, fixtureName + '.log'), output);
    process.stdout.write(`${passed ? 'PASS' : 'FAIL'} ${scriptIndex} ${name}\n`);
  }
}

for (const [scriptIndex, script] of files.entries()) {
  const library = path.join(base, 'functions-' + scriptIndex + '.zsh');
  fs.writeFileSync(library, fs.readFileSync(script, 'utf8').replace(/\nmain "\$@"\s*$/, '\n'));
  for (const [index, [name, body]] of cases.entries()) {
    const directory = path.join(base, `${scriptIndex}-${index}`);
    fs.mkdirSync(directory);
    const component = body.startsWith(toolCacheFixture) ? '部署/公共组件/依赖版本' : '部署/公共组件/数据库数据归零';
    fs.cpSync(path.join(root, component), path.join(directory, '仓库副本', component), { recursive: true });
    const run = spawnSync('/bin/zsh', ['-c', setup + '\n' + body, 'probe', library, directory], { cwd: '/', encoding: 'utf8', timeout: 15000 });
    const result = { script: path.relative(root, script), name, exitCode: run.status, error: run.error?.code ?? null };
    results.push(result);
    fs.writeFileSync(path.join(report, `${scriptIndex}-${index}.log`), (run.stdout ?? '') + (run.stderr ?? ''));
    process.stdout.write(`${run.status === 0 ? 'PASS' : 'FAIL'} ${scriptIndex} ${name}\n`);
  }
  const terminalDirectory = path.join(base, scriptIndex + '-terminal-timer');
  fs.mkdirSync(terminalDirectory);
  const env = { ...process.env, TERM: 'xterm-256color', PLAIN_OUTPUT: '0', IS_SOURCETREE_RUNTIME: '0' };
  delete env.NO_COLOR;
  delete env.JOBS_IM_DEPLOY_COLOR;
  verifyTerminalColors(scriptIndex, script, library, env);
  const tableName = '工具表按完整目录省略长路径，fzf 只用于菜单';
  const goPath = '/private/var/folders/r6/JobsIM-deploy-session.fixture/bootstrap-environment/工具目录/Go/go1.27.5/MacOS-arm64/go/bin/go';
  const cloudflaredPath = '/opt/homebrew/bin/cloudflared';
  const tableRun = spawnSync('/usr/bin/script', ['-q', '/dev/null', '/bin/zsh', '-c', String.raw`
    set -eu
    source "$1"
    trap - EXIT
    REPO="$2"; LOG_FILE="$3"
    go_path="$4"
    cloudflared_path="$5"
    /bin/stty rows 24 cols 183
    resolve_latest_tool() {
        case "$1" in
            go) TOOL_VERSION_ROW="$(tool_version_table_row go 1.27.4 1.27.5 1.27.5 "$go_path")" ;;
            fzf)
                FZF_EXECUTABLE=/opt/homebrew/bin/fzf
                TOOL_VERSION_ROW="$(tool_version_table_row fzf 0.75.0 0.75.0 0.75.0 "$FZF_EXECUTABLE")"
                ;;
        esac
    }
    prepare_latest_tools
    [[ "$FZF_EXECUTABLE" == /opt/homebrew/bin/fzf ]]
    show_tool_version_table "$(tool_version_table_row cloudflared 2026.12.0 2026.12.0 2026.12.0 "$cloudflared_path")"
  `, 'probe', library, root, path.join(terminalDirectory, 'version-table.log'), goPath, cloudflaredPath],
    { cwd: '/', encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'], timeout: 12000, env });
  const tableOutput = (tableRun.stdout ?? '').replace(/\x1b\[[0-9;]*m/g, '').replace(/^\^D\x08\x08/, '').replace(/\r/g, '');
  const tableLines = tableOutput.split('\n').filter(line => /^[┌│├└]/u.test(line));
  const width = line => Array.from(line).reduce((sum, char) => sum + (/[\u3400-\u9fff]/u.test(char) ? 2 : 1), 0);
  const tableLogPath = path.join(terminalDirectory, 'version-table.log');
  const tableLog = fs.existsSync(tableLogPath) ? fs.readFileSync(tableLogPath, 'utf8') : '';
  const tablePassed = tableRun.status === 0 && tableLines.length === 10 && tableLines.every((line, index) =>
    /[┐│┤┘]$/u.test(line) && width(line) === width(tableLines[index < 5 ? 0 : 5]) && width(line) <= 90) &&
    tableLines[3].includes('…/go1.27.5/MacOS-arm64/go/bin/go') &&
    tableLines[8].includes(cloudflaredPath) && !/fzf/.test(tableOutput) &&
    tableOutput.includes('┘\n可执行文件｜go｜' + goPath) &&
    tableLog === tableOutput;
  results.push({ script: path.relative(root, script), name: tableName, exitCode: tablePassed ? 0 : 1, error: tableRun.error?.code ?? null });
  fs.writeFileSync(path.join(report, scriptIndex + '-version-table.log'), tableOutput + (tableRun.stderr ?? ''));
  process.stdout.write(`${tablePassed ? 'PASS' : 'FAIL'} ${scriptIndex} ${tableName}\n`);
  verifyBackendUpdatePrompt(scriptIndex, script, library, env);
  verifyTunnelTimer(scriptIndex, script, library, env);
  const terminal = spawnSync('/usr/bin/script',
    ['-q', '/dev/null', '/bin/zsh', '-c', setup + '\n' + terminalStage, 'probe', library, terminalDirectory],
    { cwd: '/', encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'], timeout: 12000, env });
  const output = terminal.stdout ?? '';
  const timerLog = path.join(terminalDirectory, 'timer.log');
  const log = fs.existsSync(timerLog) ? fs.readFileSync(timerLog, 'utf8') : '';
  const buildOutputStart = output.indexOf('BUILD-STDOUT\r\n');
  const frames = [...output.slice(buildOutputStart).matchAll(/\r\u001b\[K进行中，已用 (\d+) 秒 ([|/\\-])/g)];
  const passed = terminal.status === 17 &&
    animatedSeconds(frames) &&
    (output.match(/关闭此运行终端，服务将结束/g) ?? []).length === 1 &&
    (log.match(/关闭此运行终端，服务将结束/g) ?? []).length === 1 &&
    (fs.readFileSync(script, 'utf8').match(/^ +terminal_notice$/gm) ?? []).length === 1 &&
    buildOutputStart >= 0 &&
    /进行中，已用 \d+ 秒 [|/\\-]\r\u001b\[K\u001b\[0;32m部署阶段｜静默检查｜完成/.test(output) &&
    output.includes('\r\u001b[KBUILD-PART-TAIL\r\nBUILD-STDERR\r\n') &&
    stripTerminalSgr(output).includes('退出码 17') && !output.includes('parameter not set') &&
    log.includes('开始') && log.includes('退出码 17') && !/[\r\u001b]|进行中/.test(log);
  const name = '交互终端原地刷新并保留正常及分段构建输出';
  results.push({ script: path.relative(root, script), name, exitCode: passed ? 0 : 1, error: terminal.error?.code ?? null });
  fs.writeFileSync(path.join(report, scriptIndex + '-terminal-timer.log'), output + (terminal.stderr ?? ''));
  process.stdout.write((passed ? 'PASS ' : 'FAIL ') + scriptIndex + ' ' + name + '\n');

  const downloadDirectory = path.join(base, scriptIndex + '-terminal-download');
  fs.mkdirSync(downloadDirectory);
  const downloadTerminal = spawnSync('/usr/bin/script',
    ['-q', '/dev/null', '/bin/zsh', '-c', setup + '\n' + terminalDownload, 'probe', library, downloadDirectory],
    { cwd: '/', encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'], timeout: 12000, env });
  const downloadOutput = downloadTerminal.stdout ?? '';
  const progressLog = path.join(downloadDirectory, 'download.log');
  const downloadLog = fs.existsSync(progressLog) ? fs.readFileSync(progressLog, 'utf8') : '';
  const downloadFrames = [...downloadOutput.matchAll(/\r\u001b\[K下载 (\d+)\.00% ([|/\\-])/g)];
  const inlineProgress = downloadFrames.slice(0, 4).map(frame => frame[2]).join('') === '|/-\\' &&
    downloadFrames[0][1] === '20' && downloadFrames.some(frame => frame[1] === '50') &&
    downloadOutput.endsWith('\r\u001b[K下载 100.00%\r\n') && downloadOutput.split('\n').length === 2;
  const plainDirectory = path.join(base, scriptIndex + '-plain-download');
  fs.mkdirSync(plainDirectory);
  const plainDownload = spawnSync('/bin/zsh', ['-c', setup + '\n' + terminalDownload, 'probe', library, plainDirectory],
    { cwd: '/', encoding: 'utf8', timeout: 12000, env });
  const downloadPassed = downloadTerminal.status === 0 && inlineProgress && plainDownload.status === 0 &&
    !/命令仍在运行|正在传输/.test(downloadOutput) && !/下载 \d/.test((plainDownload.stdout ?? '') + (plainDownload.stderr ?? '')) &&
    downloadLog.includes('传输结束') && !/[\r\u001b]/.test(downloadLog);
  const downloadName = '续传按完整长度实时单行更新，重定向不输出动态帧';
  results.push({ script: path.relative(root, script), name: downloadName, exitCode: downloadPassed ? 0 : 1, error: downloadTerminal.error?.code ?? plainDownload.error?.code ?? null });
  fs.writeFileSync(path.join(report, scriptIndex + '-terminal-download.log'), downloadOutput + (downloadTerminal.stderr ?? ''));
  process.stdout.write((downloadPassed ? 'PASS ' : 'FAIL ') + scriptIndex + ' ' + downloadName + '\n');

  const moduleModes = [
    { key: 'terminal', tty: true, delay: '1.35' },
    { key: 'redirected', tty: false, delay: '0' },
  ];
  for (const mode of moduleModes) {
    const fixtureName = scriptIndex + '-module-progress-' + mode.key;
    const directory = path.join(base, fixtureName);
    fs.mkdirSync(directory);
    const args = ['/bin/zsh', '-c', setup + '\n' + terminalModuleDownload, 'probe', library, directory, mode.delay];
    const run = spawnSync(mode.tty ? '/usr/bin/script' : args.shift(),
      mode.tty ? ['-q', '/dev/null', ...args] : args,
      { cwd: '/', encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'], timeout: 12000, env });
    const output = (run.stdout ?? '') + (run.stderr ?? '');
    const logPath = path.join(directory, 'module-progress.log');
    const log = fs.existsSync(logPath) ? fs.readFileSync(logPath, 'utf8') : '';
    const visible = mode.tty
      ? /\r\u001b\[KGo 依赖下载｜ZIP 缓存 1\/2｜正在写入 123 字节/.test(output) &&
        /\r\u001b\[KGo 依赖下载｜ZIP 缓存 1\/2｜正在写入 321 字节/.test(output) &&
        /ZIP 缓存 2\/2[^\r\n]*\r\u001b\[K部署阶段｜隔离后端依赖更新｜退出码 17/.test(stripTerminalSgr(output))
      : !/[\u001b]|ZIP 缓存|正在写入/.test(output);
    const passed = run.status === 17 && visible &&
      /\r?\nNEXT-MODULE-LINE\r?\n/.test(output) &&
      log.includes('退出码 17') && !/[\r\u001b]|ZIP 缓存|正在写入/.test(log);
    const name = 'Go 依赖更新实时 ZIP 字节与缓存进度 ' + mode.key;
    results.push({ script: path.relative(root, script), name, exitCode: passed ? 0 : 1, error: run.error?.code ?? null });
    fs.writeFileSync(path.join(report, fixtureName + '.log'), output);
    process.stdout.write(`${passed ? 'PASS' : 'FAIL'} ${scriptIndex} ${name}\n`);
  }

  const deploymentEnv = { ...env, TERM_PROGRAM: 'Apple_Terminal' };
  delete deploymentEnv.TMUX;
  delete deploymentEnv.STY;
  const deploymentModes = [
    { key: 'wide', columns: '180', rows: '40', tty: true, env: deploymentEnv },
    { key: 'wrapped', columns: '50', rows: '46', tty: true, env: deploymentEnv },
    { key: 'narrow', columns: '39', rows: '40', tty: true, env: deploymentEnv },
    { key: 'short', columns: '180', rows: '4', tty: true, env: deploymentEnv },
    { key: 'no-color', columns: '180', rows: '40', tty: true, env: { ...deploymentEnv, NO_COLOR: '' } },
    { key: 'redirected', columns: '180', rows: '40', tty: false, env: deploymentEnv },
    { key: 'production', columns: '180', rows: '40', tty: true, env: deploymentEnv, production: true },
    { key: 'tunnel', columns: '180', rows: '40', tty: true, env: deploymentEnv },
    { key: 'qr-failed', columns: '180', rows: '40', tty: true, env: deploymentEnv }
  ];
  const deploymentRuns = deploymentModes.map(mode => {
    const directory = path.join(base, scriptIndex + '-deployment-' + mode.key);
    fs.mkdirSync(directory);
    const args = ['/bin/zsh', '-c', setup + '\n' + terminalDeployment, 'probe', library, directory, mode.columns, mode.rows, mode.production ? 'server' : 'local', mode.key];
    const run = spawnSync(mode.tty ? '/usr/bin/script' : args.shift(),
      mode.tty ? ['-q', '/dev/null', ...args] : args,
      { cwd: '/', encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'], timeout: 30000, env: mode.env });
    const output = run.stdout ?? '';
    const logFile = path.join(directory, 'deployment.log');
    fs.writeFileSync(path.join(report, scriptIndex + '-deployment-' + mode.key + '.log'), output + (run.stderr ?? ''));
    const log = fs.existsSync(logFile) ? fs.readFileSync(logFile, 'utf8')
      .replaceAll(directory, 'FIXTURE').replaceAll(directory.replaceAll(' ', '\\ '), 'FIXTURE') : '';
    return { mode, output, log, run, verified: fs.existsSync(path.join(directory, 'verified')) };
  });

  const [wide, wrapped, narrow, short, noColor, redirected, production, tunnel, failedQR] = deploymentRuns;
  const gateway = 'https://192.168.50.77:19443';
  const publicURL = 'https://fixture-domain.trycloudflare.com';
  const values = new Map([
    ['局域网部署地址下载', gateway + '/api/deployment/connection.json'],
    ['公开 CA 证书下载', gateway + '/api/deployment/ca.crt'],
    ['iOS Debug 同 Wi-Fi 证书联调码', '000007']
  ]);
  const summaryHeading = '━━━━━━━━━━ 部署结果 ━━━━━━━━━━';
  const checkLine = (log, line) => log.split('\n').filter(entry => entry === line).length === 1;
  const checks = {
    ran: deploymentRuns.every(({ run }) => run.status === 0),
    singleResultInLogs: deploymentRuns.every(item => {
      const origin = item.mode.key === 'tunnel' || item.mode.production ? publicURL : gateway;
      return checkLine(item.log, summaryHeading) && !/[\r\u001b]/.test(item.log) &&
        [...values].every(([label, value]) => checkLine(item.log, label + '：' + value)) &&
        ['/website/', '/admin/', '/'].every(route => checkLine(item.log, origin + route));
    }),
    noAlternateResult: deploymentRuns.every(item =>
      !item.output.includes('\u001b[?1049h') && item.output.includes('NEXT-NORMAL-LINE')),
    networkMetadata: ['设备：Fixture-Machine', '系统：macOS-fixture', '公网出口 IP：203.0.113.5',
      '公网 IP 归属地（估算）：云南·昆明', '部署时间：2026-12-07 09:15:20 CST (+0800)']
      .every(line => wide.log.includes(line)),
    emphasizedSingleLine: ['━━━━━━━━━━ 部署结果 ━━━━━━━━━━', '项目官网', '后端管理', '用户端'].every(label =>
      wide.output.includes('\u001b[1;31m' + label) && deploymentRuns.every(item => checkLine(item.log, label))),
    noDoubleHeightOrGraphics: deploymentRuns.every(item =>
      !/\u001b#[345]/.test(item.output) && !item.output.includes('encoder-only') &&
      !/[▀▄█]/.test(item.output)),
    singleOfflinePage: deploymentRuns.filter(item => item.mode.key !== 'qr-failed').every(item =>
      checkLine(item.log, '网页二维码：FIXTURE/AccessQR/index.html') &&
      (item.output.match(/AccessQR\/index\.html/g) ?? []).length === 1),
    debugPassword: wide.verified && stripTerminalSgr(wide.output).replaceAll('\r', '').includes(
      gateway + '/admin/\nSYNTHETIC-LAN-MATRIX\n管理员账户：admin\n管理员密码：A7bK8L\n') &&
      deploymentRuns.every(item => !item.log.includes('A7bK8L') && !item.log.includes('管理员账户')),
    terminalEntryMatrices: deploymentRuns.every(item => {
      const output = stripTerminalSgr(item.output).replaceAll('\r', '');
      if (['no-color', 'redirected', 'production'].includes(item.mode.key)) {
        return !/SYNTHETIC-(LAN|PUBLIC)-MATRIX/.test(output);
      }
      const tunneled = item.mode.key === 'tunnel';
      const origin = tunneled ? publicURL : gateway;
      const matrix = tunneled ? 'SYNTHETIC-PUBLIC-MATRIX' : 'SYNTHETIC-LAN-MATRIX';
      return ['/website/', '/admin/', '/'].every(route => output.includes(origin + route + '\n' + matrix + '\n')) &&
        (output.match(/SYNTHETIC-(LAN|PUBLIC)-MATRIX/g) ?? []).length === 3;
    }) && deploymentRuns.every(item => !/SYNTHETIC-(LAN|PUBLIC)-MATRIX/.test(item.log)),
    publicDebugCredentials: tunnel.verified && stripTerminalSgr(tunnel.output).replaceAll('\r', '').includes(
      publicURL + '/admin/\nSYNTHETIC-PUBLIC-MATRIX\n管理员账户：admin\n管理员密码：A7bK8L\n'),
    failedQR: failedQR.output.includes('扫码页准备失败') && !failedQR.output.includes('AccessQR/index.html') &&
      stripTerminalSgr(failedQR.output).replaceAll('\r', '').includes(gateway + '/admin/\nSYNTHETIC-LAN-MATRIX\n管理员账户'),
    productionPrivacy: production.output.includes('SYNTHETIC-BINDING-MATRIX') &&
      production.output.includes('输入设置密钥') && !production.log.includes('ABCDEFGHIJKLMNOPQRSTUVWXYZ234567') &&
      !production.output.includes('fixture_production_initialization_token') &&
      !production.verified && !production.output.includes('A7bK8L'),
    plainOutput: [noColor, redirected].every(item => !item.output.includes('\u001b')) &&
      !redirected.verified && !redirected.output.includes('A7bK8L')
  };
  const deploymentPassed = Object.values(checks).every(Boolean);
  const deploymentName = '部署结果只写一份，浏览器扫码页与正式私有验证器分开';
  results.push({ script: path.relative(root, script), name: deploymentName, exitCode: deploymentPassed ? 0 : 1,
    error: deploymentRuns.find(item => item.run.error)?.run.error?.code ?? null });
  if (!deploymentPassed) fs.writeFileSync(path.join(report, scriptIndex + '-deployment-checks.json'), JSON.stringify(checks, null, 2));
  process.stdout.write((deploymentPassed ? 'PASS ' : 'FAIL ') + scriptIndex + ' ' + deploymentName + '\n');
}
const after = files.map(p => ({ path: path.relative(root, p), sha256: digest(p) }));
const summary = { status: results.every(r => r.exitCode === 0) && JSON.stringify(before) === JSON.stringify(after) ? 'passed' : 'failed', passed: results.filter(r => r.exitCode === 0).length, failed: results.filter(r => r.exitCode !== 0).length, inputStable: JSON.stringify(before) === JSON.stringify(after), before, after, results, privateFixture: base, liveInstanceTouched: false };
fs.writeFileSync(path.join(report, 'summary.json'), JSON.stringify(summary, null, 2));
process.exitCode = summary.status === 'passed' ? 0 : 1;
