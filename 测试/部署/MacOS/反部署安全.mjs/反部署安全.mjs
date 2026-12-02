#!/usr/bin/env node
// Created by Jobs on 2026年11月18日，星期三.
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { spawnSync } from 'node:child_process';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../../..');
const report = path.resolve(process.env.JOBSIM_UNDEPLOY_REPORT ?? path.join(root, '项目相关报告/测试/部署/20261118-成对部署反部署/MacOS/安全夹具-' + Date.now()));
fs.mkdirSync(report, { recursive: true });
const base = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'JobsIM-反部署 空格.')));
const files = ['Deployment/【MacOS】部署JobsIM.command/【MacOS】部署JobsIM.command', 'Undeployment/【MacOS】反部署JobsIM.command/【MacOS】反部署JobsIM.command'].map(p => path.join(root, '部署/MacOS', p));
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
const cases = [
  ['原点与新建资源', 'origin_verify_tree; [[ -f "$STATE/.Deployment/origin" ]]'],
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
  ['yes不能旁路EOF清理确认', 'if confirm_cleanup < /dev/null; then exit 28; fi; [[ -f "$STATE/MainDatabase/record" ]]'],
  ['非空输入取消', 'if confirm_cleanup <<< cancel; then exit 29; fi; [[ -f "$STATE/MainDatabase/record" ]]'],
  ['空行确认保留实际选择', 'confirm_cleanup <<< ""; [[ "$DATA_CHOICE" == clear ]]'],
  ['旧缺原点不得追认清理', 'mv "$STATE/.Deployment" "$2/old-ledger"; if origin_load; then exit 30; fi; [[ -f "$STATE/MainDatabase/record" ]]'],
  ['归零备份失败不开始清除', String.raw`
    source "$REPO/部署/公共组件/数据库数据归零/reset.sh"
    reset_target="$2/backup_target"; mkdir "$reset_target"
    ROLES=(identity); RESET_BACKUP_ROOT="$reset_target"
    jobsim_reset_execute_sql(){ [[ "$2" == 0 ]]; }
    backup_instance(){ return 31; }
    if jobsim_reset_apply; then exit 32; fi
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
  ['条件调用也必须传播broker清单失败', String.raw`stop_backend(){ return 0; }; stop_tunnel(){ return 0; }; stop_nats(){ return 0; }; prepare_clusters(){ return 0; }; require_host_space(){ return 0; }; BACKUPS="$2/backups"; RECOVERY="$2/recovery"; mkdir "$RECOVERY"; print synthetic > "$RECOVERY/key.pem"; print synthetic > "$RECOVERY/cert.pem"; write_nats_backup_manifest(){ return 42; }; OPENSSL=/usr/bin/false; PG_BIN=/usr/bin; ROLES=(identity); if backup_instance; then exit 33; fi; [[ -f "$STATE/MainDatabase/record" && -z "$(find "$BACKUPS" -name '*.cms' -print)" ]]`],
  ['dump失败不生成完整备份', String.raw`stop_backend(){ return 0; }; stop_tunnel(){ return 0; }; stop_nats(){ return 0; }; prepare_clusters(){ return 0; }; require_host_space(){ return 0; }; BACKUPS="$2/backups"; RECOVERY="$2/recovery"; mkdir "$RECOVERY"; print synthetic > "$RECOVERY/key.pem"; print synthetic > "$RECOVERY/cert.pem"; write_nats_backup_manifest(){ print synthetic > "$1"; }; OPENSSL=/usr/bin/false; PG_BIN=/nonexistent-tools; ROLES=(identity); if backup_instance; then exit 34; fi; [[ -f "$STATE/MainDatabase/record" && -z "$(find "$BACKUPS" -name '*.cms' -print)" ]]`],
  ['条件调用不能吞集群身份失败', String.raw`print synthetic > "$STATE/Secrets/operator.password"; print 18 > "$STATE/MainDatabase/PG_VERSION"; PG_BIN=/nonexistent-tools; check_cluster(){ return 42; }; code=0; prepare_clusters || code=$?; [[ "$code" == 42 && -f "$STATE/MainDatabase/record" ]]`],
  ['实际磁盘4GiB门禁及超大预算拒绝', 'available="$(/bin/df -Pk "$STATE" | awk \'END{print $4}\')"; result=0; require_host_space 0 "$STATE" || result=$?; if (( available < 4194304 )); then [[ "$result" == 2 ]]; else [[ "$result" == 0 ]]; fi; if require_host_space 9223372036854775807 "$STATE"; then exit 35; fi; [[ -f "$STATE/MainDatabase/record" ]]'],
  ['本地只能选择局域网调试且默认不准备穿透', String.raw`
    CLOUDFLARED_EXECUTABLE=''; prepare_selector(){ return 0; }
    wifi_lan_ip(){ print '192.168.50.77'; }
    pick_operation(){ if [[ "$1" == 部署模式 ]]; then [[ "$3" == $'local\t本地调试（同一 Wi-Fi 真机）' ]] || return 43; SELECTED_OPERATION=local; else SELECTED_OPERATION=lan; fi; }
    select_im_mode
    [[ "$DEPLOY_MODE" == local && "$LOCAL_ACCESS" == lan && "$JOBS_IM_PUBLIC_URL" == "https://192.168.50.77:$HTTPS_PORT" && -z "$CLOUDFLARED_EXECUTABLE" && -z "$NGROK_CA_SHARE" ]]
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
  ['正式上线从独立实例重新计算 broker 和备份路径', String.raw`
    MAIN_PORT=16543; JOURNAL_PORT=16544; HTTPS_PORT=9443; ROLE_PORT=18101; NATS_PORT=4222
    NATS_MAX_FILE=536870912; NATS_MAX_MEMORY=33554432; SERVICES=(gateway)
    DEFAULT_INSTANCE_STATE="$STATE"; ACTION=run; DEPLOY_MODE=''; PUBLIC_HOST=127.0.0.1
    REPO="$2/源码"; mkdir "$REPO"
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
    PUBLIC_URL=''; QR_PAGE=''; CLOUDFLARED_EXECUTABLE=''
    FZF_EXECUTABLE=/usr/bin/true
    confirm_action(){ return 0; }
    require_web_source(){ return 0; }
    local_api_json(){ printf 200; }
    configure_instance_paths(){ return 0; }
    prepare_selector(){ return 0; }
    pick_operation(){
        case "$1" in
            部署模式) SELECTED_OPERATION=local ;;
            本地证书交付)
                [[ "$3" == $'lan\t局域网和设备文件传输' && "$4" == $'ngrok\t另行确认 ngrok 临时分享公开 CA' ]] || return 44
                SELECTED_OPERATION=lan ;;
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
    handoff_lan_files_to_iphone(){ [[ $# == 0 || "$1" == initial ]]; }
    prepare_im_qr(){ return 0; }
    start_session_guardian(){ return 0; }
    monitor_im_session(){
        start_im_browser_menu
        wait "$BROWSER_MENU_PID"
    }
    run_instance < /dev/null
    [[ "$DEPLOY_MODE" == local && "$LOCAL_ACCESS" == lan && "$PUBLIC_HOST" == 192.168.50.77 ]]
    [[ -z "$CLOUDFLARED_EXECUTABLE" && -z "$PUBLIC_URL" ]]
    grep -Fxq $'lan\t局域网用户端' "$RUN_DIR/menu.tsv"
    grep -Fxq $'iphone\t重新发送 iPhone 联调文件' "$RUN_DIR/menu.tsv"
    grep -q '^retry[[:space:]]' "$RUN_DIR/menu.tsv"
    if grep -Eq '^(local|public)[[:space:]]' "$RUN_DIR/menu.tsv"; then exit 46; fi
    [[ "$(cat "$RUN_DIR/order")" == $'backend\nhealth\nreceipt\nweb' ]]
  `],
  ['iPhone 重发菜单调用实际会话分支且保持后端运行', String.raw`
    RUN_DIR="$2/诊断"; mkdir "$RUN_DIR"
    DEPLOY_MODE=local; LOCAL_ACCESS=lan; PUBLIC_URL=''; TUNNEL_PID=''; QR_PAGE=''; QR_TERMINAL_SHOWN=0
    FZF_EXECUTABLE=fixture_iphone_menu
    fixture_iphone_menu(){ grep -Fx $'iphone\t重新发送 iPhone 联调文件'; }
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
        ! grep -Eq '^iphone[[:space:]]' "$RUN_DIR/menu.tsv"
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
    for scenario in wrong-owner stale-process wrong-origin wrong-bind untrusted unhealthy wrong-bootstrap healthy; do
        cp "$2/original-owner" "$STATE/owner"
        cp "$2/original-start" "$STATE/Processes/server.start"
        origin_ip=192.168.50.77; wifi_ip=192.168.50.77
        case "$scenario" in
            wrong-owner) printf '/fixture/foreign-repo\n%s\n' "$(id -u)" > "$STATE/owner" ;;
            stale-process) print 'not this process' > "$STATE/Processes/server.start" ;;
            wrong-origin) origin_ip=127.0.0.1 ;;
            wrong-bind) wifi_ip=192.168.50.78; origin_ip="$wifi_ip" ;;
        esac
        printf '{"deploymentId":"%s","url":"https://%s:%s"}\n' "$deployment_id" "$origin_ip" "$HTTPS_PORT" > "$STATE/connection.json"
        : > "$RUN_DIR/strict-tls.calls"
        code=0
        sync_running_iphone > "$RUN_DIR/$scenario.log" 2>&1 || code=$?
        case "$scenario" in
            wrong-owner|stale-process|wrong-origin|wrong-bind) [[ "$code" == 2 && ! -s "$RUN_DIR/strict-tls.calls" ]] ;;
            untrusted) [[ "$code" == 60 && "$(wc -l < "$RUN_DIR/strict-tls.calls")" -eq 1 ]] ;;
            unhealthy) [[ "$code" == 22 && "$(wc -l < "$RUN_DIR/strict-tls.calls")" -eq 1 ]] ;;
            wrong-bootstrap) [[ "$code" == 2 && "$(wc -l < "$RUN_DIR/strict-tls.calls")" -eq 2 ]] ;;
            healthy)
                [[ "$code" == 0 && "$(wc -l < "$RUN_DIR/strict-tls.calls")" -eq 2 ]]
                grep -Fxq delivered "$RUN_DIR/iphone-delivered.tsv"
                grep -Eq 'iOS Debug 同 Wi-Fi 证书联调码：[0-9]{6}$' "$RUN_DIR/healthy.log" ;;
        esac
        if [[ "$scenario" != healthy ]]; then [[ ! -e "$RUN_DIR/iphone-delivered.tsv" ]]; fi
    done
    process_matches
    print done > "$STATE/Application/fixture-release"
    wait "$fixture_backend_pid"
  `],
  ['同一 Wi-Fi 真机接入说明写入纯文本日志', String.raw`
    DEPLOY_MODE=local; LOCAL_ACCESS=lan; PUBLIC_URL=''
    RUN_DIR="$2"; LOG_FILE="$2/部署.log"; TERM=xterm-256color; fixture_ca_ready=1
    url="https://192.168.50.77:$HTTPS_PORT"; JOBS_IM_PUBLIC_URL="$url"
    OPENSSL=fixture_openssl
    fixture_fingerprint='00:00:00:07'
    for byte in {1..28}; do fixture_fingerprint+=:00; done
    fixture_openssl(){ print -r -- "sha256 Fingerprint=$fixture_fingerprint"; }
    local_api_json(){
        case "$1" in
            /api/bootstrap) print '{"deploymentId":"fixture-id"}' ;;
            /api/deployment/connection.json) cmp "$STATE/connection.json" "$RUN_DIR/phone-connection.json" ;;
            /api/deployment/ca.crt) [[ "$fixture_ca_ready" == 1 ]] ;;
            *) return 45 ;;
        esac
    }
    origin_bind_deployment(){ :; }; write_instance_reference(){ :; }; origin_record(){ :; }
    write_connection > "$2/terminal.txt"
    grep -Fq "\"url\":\"$url\"" "$STATE/connection.json"
    for output in "$LOG_FILE" "$2/terminal.txt"; do
        grep -Fq 'iPhone 真机设置' "$output"
        grep -Fq '「导入部署地址」' "$output"
        grep -Fq '「部署地址.json」' "$output"
        grep -Fq '「信任证书.crt」' "$output"
        grep -Fq "$STATE/connection.json" "$output"
        grep -Fxq "$url" "$output"
        grep -Fxq "$url/api/deployment/connection.json" "$output"
        grep -Fxq "$url/api/deployment/ca.crt" "$output"
        grep -Fq '实例专用证书信任' "$output"
        grep -Fq "$STATE/TLS/ca.crt" "$output"
        grep -Fq "$fixture_fingerprint" "$output"
        grep -Fq 'iOS Debug 同 Wi-Fi 证书联调码：000007' "$output"
        grep -Fq '重新发送 iPhone 联调文件' "$output"
        if grep -q $'\033' "$output"; then exit 46; fi
    done
    fixture_ca_ready=0
    write_connection > "$2/offline.txt"
    grep -Fq '未启用手机文件下载' "$2/offline.txt"
    grep -Fq "$STATE/TLS/ca.crt" "$2/offline.txt"
    if grep -Fq '/api/deployment/' "$2/offline.txt"; then exit 46; fi
    LOCAL_ACCESS=quick; PUBLIC_URL='https://fixture.trycloudflare.com'
    write_connection > "$2/quick.txt"
    grep -Fq '「导入部署地址」' "$2/quick.txt"
    grep -Fq '"url":"https://fixture.trycloudflare.com"' "$STATE/connection.json"
    if grep -Eq '/api/deployment/|证书联调码' "$2/quick.txt"; then exit 46; fi
    LOCAL_ACCESS=private; PUBLIC_URL=''; JOBS_IM_PUBLIC_URL="https://127.0.0.1:$HTTPS_PORT"
    write_connection > "$2/local.txt"
    if grep -Eq '「导入部署地址」|证书联调码' "$2/local.txt"; then exit 46; fi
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
    grep -Fxq $'admin\t打开后端管理' "$RUN_DIR/menu.tsv"
    grep -Fxq $'website\t打开项目官网' "$RUN_DIR/menu.tsv"
    grep -q '^stop[[:space:]]' "$RUN_DIR/menu.tsv"
    ! grep -Eq '^(local|retry|qr)[[:space:]]' "$RUN_DIR/menu.tsv"
    if grep -q '^qr' "$RUN_DIR/menu.tsv"; then exit 47; fi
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
    mkdir -p "$current/Public" "$legacy/Public" "$2/工具"
    mkdir -p "$REPO/代码/项目官网" "$REPO/代码/项目代码/后端/Go/cmd/jobsimd"
    touch "$current/package-lock.json" "$current/vite.config.ts" "$legacy/package-lock.json" "$legacy/vite.config.ts"
    touch "$REPO/代码/项目官网/index.html" "$REPO/代码/项目官网/style.css" "$REPO/代码/项目官网/signal-valley.webp" \
        "$REPO/代码/项目代码/后端/Go/go.mod" "$REPO/代码/项目代码/后端/Go/cmd/jobsimd/main.go"
    print '{"engines":{"node":">=22.12.0"}}' > "$current/package.json"
    print '{"engines":{"node":">=99.0.0"}}' > "$legacy/package.json"
    print 'current widget' > "$current/Public/JobsIMHostChat.js"
    print 'legacy widget' > "$legacy/Public/JobsIMHostChat.js"
    printf '#!/bin/sh\nprintf "v24.22.1\\n"\n' > "$2/工具/node"
    printf '#!/bin/sh\nnode --version\n' > "$2/工具/npm"
    chmod +x "$2/工具/node" "$2/工具/npm"
    JOBS_IM_NODE="$2/工具/node"

    resolve_web_source
    [[ "$WEB_SOURCE" == "$current" ]]
    select_native_node ''
    [[ "$NODE_NATIVE_PATH" == "$JOBS_IM_NODE" ]]
    WEB_RUNTIME="$2/网页产物"; mkdir "$WEB_RUNTIME"
    run_deploy_stage() {
        [[ "$2" == "$current" && "$3" == node && "$4" == "$current/node_modules/"* ]] || return 41
        if [[ "$1" == '编译 Web 客户端' ]]; then
            local output="$7"
            mkdir -p "$output/website"
            touch "$output/index.html" "$output/website/index.html" "$output/website/style.css" "$output/website/signal-valley.webp"
        fi
    }
    build_web
    [[ -f "$WEB_RUNTIME/index.html" && -f "$WEB_RUNTIME/website/style.css" && -f "$WEB_RUNTIME/website/signal-valley.webp" ]]

    if typeset -f publish_host_chat_ready >/dev/null; then
        RUN_DIR="$2/宿主回执"; mkdir "$RUN_DIR"
        printf '{"url":"https://127.0.0.1:%s","caFile":"%s"}\n' "$HTTPS_PORT" "$STATE/TLS/ca.crt" > "$STATE/Application/host-chat-pending.json"
        local_api_json() { [[ "$1" == /JobsIMHostChat.js && "$2" == 5 ]] && cat "$current/Public/JobsIMHostChat.js"; }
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
  ['三个 Web 入口和官网主图均返回 HTTPS 200 后才打印地址', String.raw`
    PUBLIC_URL=''; JOBS_IM_PUBLIC_URL='https://fixture.invalid:443'; code=0; response=302
    local_api_json() {
        [[ "$2" == 5 && "$3" == --output && "$4" == /dev/null && "$5" == --write-out ]] || return 41
        if [[ "$1" == /website/signal-valley.webp ]]; then printf '%s' "$response"; else printf 200; fi
    }
    show_im_web_entries > "$2/entries" 2> "$2/entry-errors" || code=$?
    [[ "$code" == 2 && ! -s "$2/entries" ]]
    grep -Fq 'HTTP 302' "$2/entry-errors"
    response=200
    show_im_web_entries > "$2/entries"
    grep -Fxq '前端 Web：https://fixture.invalid:443/' "$2/entries"
    grep -Fxq '后端管理：https://fixture.invalid:443/admin/' "$2/entries"
    grep -Fxq '项目官网：https://fixture.invalid:443/website/' "$2/entries"
  `],
  ['官网须通过部署机默认信任才打开', String.raw`
    PUBLIC_URL=''; JOBS_IM_PUBLIC_URL='https://fixture.invalid:443'
    DEPLOY_MODE=server; trusted=0
    open() { printf '%s\n' "$1" >> "$opened"; }
    opened="$2/opened"
    browser_im_web_entry_ready() { [[ "$1" == "$JOBS_IM_PUBLIC_URL/website/" && "$trusted" == 1 ]]; }
    if open_im_web_entry /website/ > "$2/trust-hint"; then exit 41; fi
    [[ ! -e "$opened" ]]
    grep -Fq '浏览器信任检查未通过' "$2/trust-hint"
    trusted=1
    open_im_web_entry /website/
    grep -Fxq 'https://fixture.invalid:443/website/' "$opened"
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
    local_api_json(){ printf 200; }; tool_healthy(){ return 0; }; cloudflare_network_ready(){ return 0; }
    stop_browser_menu(){ return 0; }; expire_im_qr(){ return 0; }; stop_tunnel(){ return 0; }; stop_backend(){ return 0; }
    start_im_tunnel(){ PUBLIC_URL=https://synthetic.trycloudflare.com; TUNNEL_PID=999999999; return 7; }
    launch_im_backend(){ ACTUAL_ORIGIN="$1"; return 0; }; write_connection(){ [[ -z "$PUBLIC_URL" ]]; }; prepare_im_qr(){ return 0; }
    attempt_public_access <<< ""
    [[ -z "$PUBLIC_URL" && -z "$TUNNEL_PID" && "$ACTUAL_ORIGIN" == "$JOBS_IM_PUBLIC_URL" && "$LOCAL_ACCESS" == lan && -f "$STATE/MainDatabase/record" && -f "$STATE/Application/instance.json" ]]
  `],
  ['穿透晚退进入恢复路径', String.raw`SERVER_PID=$$; DEPLOY_MODE=local; LOCAL_ACCESS=quick; TUNNEL_PID=999999999; PUBLIC_URL=https://synthetic.trycloudflare.com; BROWSER_MENU_PID=''; CALLED=0; recover_private_after_tunnel(){ CALLED=1; PUBLIC_URL=''; TUNNEL_PID=''; SERVER_PID=999999999; }; code=0; monitor_im_session || code=$?; [[ "$CALLED" == 1 && -z "$PUBLIC_URL" && "$code" == 127 && -f "$STATE/Application/instance.json" ]]`],
];

const terminalStage = String.raw`
  LOG_FILE="$2/timer.log"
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

for (const [scriptIndex, script] of files.entries()) {
  const library = path.join(base, 'functions-' + scriptIndex + '.zsh');
  fs.writeFileSync(library, fs.readFileSync(script, 'utf8').replace(/\nmain "\$@"\s*$/, '\n'));
  for (const [index, [name, body]] of cases.entries()) {
    const directory = path.join(base, `${scriptIndex}-${index}`);
    fs.mkdirSync(directory);
    const component = '部署/公共组件/数据库数据归零';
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
  const terminal = spawnSync('/usr/bin/script',
    ['-q', '/dev/null', '/bin/zsh', '-c', setup + '\n' + terminalStage, 'probe', library, terminalDirectory],
    { cwd: '/', encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'], timeout: 12000, env });
  const output = terminal.stdout ?? '';
  const timerLog = path.join(terminalDirectory, 'timer.log');
  const log = fs.existsSync(timerLog) ? fs.readFileSync(timerLog, 'utf8') : '';
  const buildOutputStart = output.indexOf('BUILD-STDOUT\r\n');
  const frames = [...output.slice(buildOutputStart).matchAll(/\r\u001b\[K进行中，已用 (\d+) 秒/g)];
  const passed = terminal.status === 17 &&
    frames.length >= 2 && Number(frames[0][1]) < Number(frames[1][1]) &&
    buildOutputStart >= 0 &&
    /进行中，已用 \d+ 秒\r\u001b\[K\u001b\[0;32m部署阶段｜静默检查｜完成/.test(output) &&
    output.includes('\r\u001b[KBUILD-PART-TAIL\r\nBUILD-STDERR\r\n') &&
    output.includes('退出码 17') && !output.includes('parameter not set') &&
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
  const inlineProgress = /\r\u001b\[K下载 20\.00%(?:\r[^\n]*)*\r\u001b\[K下载 50\.00%(?:\r[^\n]*)*\r\u001b\[K下载 100\.00%\r?\n/.test(downloadOutput);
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
}
const after = files.map(p => ({ path: path.relative(root, p), sha256: digest(p) }));
const summary = { status: results.every(r => r.exitCode === 0) && JSON.stringify(before) === JSON.stringify(after) ? 'passed' : 'failed', passed: results.filter(r => r.exitCode === 0).length, failed: results.filter(r => r.exitCode !== 0).length, inputStable: JSON.stringify(before) === JSON.stringify(after), before, after, results, privateFixture: base, liveInstanceTouched: false };
fs.writeFileSync(path.join(report, 'summary.json'), JSON.stringify(summary, null, 2));
process.exitCode = summary.status === 'passed' ? 0 : 1;
