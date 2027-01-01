#!/usr/bin/env bash
# 仅回环和独立临时目录。可传入已核验制品，避免每次重新构建。
cleanup() {
    local rc=$1
    if (( ! PASSED && rc == 0 )); then rc=1; fi
    trap - EXIT INT HUP TERM
    if [[ -n "$peer_runner" ]]; then
        "$interpreter" "$stop" --instance=beta --stop >/dev/null 2>&1 || :
        wait "$peer_runner" 2>/dev/null || :
    fi
    if [[ -n "$runner" ]]; then
        "$interpreter" "$stop" --instance=alpha --stop >/dev/null 2>&1 || :
        "$interpreter" "$stop" --debug --stop >/dev/null 2>&1 || :
        wait "$runner" 2>/dev/null || :
    fi
    if (( rc == 0 )); then
        find "$work" -depth -delete || exit 1
        printf '部署回归通过，已清理临时实例\n'
    else
        printf '未通过，保留测试目录 %s\n' "$work" >&2
    fi
    exit "$rc"
}

wait_for_node() {
    local log="$1" process="$2" i
    for ((i=0; i<160; i++)); do
        grep -Fq '关闭此运行终端' "$log" && return 0
        kill -0 "$process" 2>/dev/null || break
        sleep 0.25
    done
    tail -15 "$log" >&2
    return 1
}

check_beta() {
    [[ "$peer_version" == "$(cat "$peer/current")" &&
       "$peer_pid" == "$(cat "$peer/$peer_version/pid")" ]] &&
        cmp -s "$peer/$peer_version/config.json" "$work/beta-config" ||
        { printf '另一节点身份、配置或版本发生变化\n' >&2; return 1; }
    "$interpreter" "$deploy" --instance=beta --status >/dev/null
}

# 复用刚验证的本机发布，避免三个实例分别编译。
dual_nodes() {
    local first="$JR_HOME/nodes/alpha/debug" peer="$JR_HOME/nodes/beta/debug"
    local first_version peer_version peer_pid previous
    export JR_BUNDLE="$JR_HOME/debug/$version"
    JR_RELAY_SHA256=$(cat "$JR_BUNDLE/jobs-relay.sha256")
    JR_MESH_SHA256=$(cat "$JR_BUNDLE/jobs-mesh.sha256")
    export JR_RELAY_SHA256 JR_MESH_SHA256
    unset JR_PORT JR_API_PORT JR_TLS_PORT JR_MIN_PORT JR_MAX_PORT
    for rejected in '../alpha' 'alpha-' 'CON' 'nul' '' 'default'; do
        if "$interpreter" "$stop" --instance="$rejected" --check 2>/dev/null; then exit 1; fi
    done
    JR_PORT_BASE="${JR_TEST_NODE_A_BASE:-26300}" "$interpreter" "$deploy" --instance=alpha --debug >"$work/alpha.log" 2>&1 &
    runner=$!
    wait_for_node "$work/alpha.log" "$runner"
    first_version=$(cat "$first/current")
    JR_INSTANCE=beta JR_PORT_BASE="${JR_TEST_NODE_B_BASE:-26500}" "$interpreter" "$deploy" --debug >"$work/beta.log" 2>&1 &
    peer_runner=$!
    wait_for_node "$work/beta.log" "$peer_runner"
    peer_version=$(cat "$peer/current")
    peer_pid=$(cat "$peer/$peer_version/pid")
    cp "$peer/$peer_version/config.json" "$work/beta-config"
    if JR_INSTANCE=alpha "$interpreter" "$stop" --instance=beta --stop 2>/dev/null; then exit 1; fi
    if JR_PORT_BASE="${JR_TEST_NODE_B_BASE:-26500}" "$interpreter" "$deploy" --instance=alpha --check --offline >"$work/conflict.log" 2>&1; then exit 1; fi
    grep -Fq '冲突' "$work/conflict.log"
    "$interpreter" "$deploy" --instance=alpha --drain >/dev/null
    check_beta
    "$interpreter" "$deploy" --instance=alpha --resume >/dev/null
    "$interpreter" "$deploy" --instance=alpha --debug >"$work/upgrade.log" 2>&1 &
    previous=$runner
    runner=$!
    wait_for_node "$work/upgrade.log" "$runner"
    wait "$previous"
    [[ "$first_version" == "$(cat "$first/previous")" && "$first_version" != "$(cat "$first/current")" ]]
    "$interpreter" "$deploy" --instance=alpha --status >/dev/null
    check_beta
    "$interpreter" "$stop" --instance=alpha --backup
    "$interpreter" "$stop" --instance=alpha --stop
    wait "$runner"
    runner=''
    check_beta
    "$interpreter" "$stop" --instance=beta --stop
    wait "$peer_runner"
    peer_runner=''
    printf '双节点回归通过，端口冲突已拒绝，乙节点版本、进程、配置和转发复验通过\n'
}

main() {
    set +o histexpand
    set -eu
    umask 077
    local here
    here=$(cd -P -- "$(dirname -- "$0")/.." && pwd -P)
    interpreter=bash
    work=$(mktemp -d "${TMPDIR:-/tmp}/jobsrelay-test.XXXXXXXX")
    runner=''
    peer_runner=''
    export JR_HOME="$work/测试 实例"
    export JR_PORT=${JR_TEST_PORT:-17386} JR_API_PORT=${JR_TEST_API_PORT:-17086} JR_TLS_PORT=${JR_TEST_TLS_PORT:-17586}
    unset JR_INSTANCE JR_PORT_BASE JR_MIN_PORT JR_MAX_PORT
    unset JR_PUBLIC_IP JR_RELAY_IP JR_SITE_DIR JR_CERT JR_KEY JR_TLS_NAME
    PASSED=0
    trap 'cleanup $?' EXIT
    trap 'exit 130' INT HUP TERM
    # 临时副本只保留本系统的部署入口，源码和可信制品仍按实际模式定位。
    if [[ -z ${JR_BUNDLE:-} && -z ${JOBS_DEPLOY_ROOT:-} ]]; then
        JOBS_DEPLOY_ROOT=$(cd -P -- "$here/../.." && pwd -P)
        export JOBS_DEPLOY_ROOT
    fi
    mkdir "$work/部署"
    cp -R "$here" "$work/部署/AlibabaCloudLinux"
    here="$work/部署/AlibabaCloudLinux"
    deploy="$here/【AlibabaCloudLinux】部署.sh/【AlibabaCloudLinux】部署.sh"
    stop="$here/【AlibabaCloudLinux】反部署.sh/【AlibabaCloudLinux】反部署.sh"
    cd "$work"
    "$interpreter" "$deploy" --check --offline
    [[ ! -e "$JR_HOME" ]]
    if JR_BUNDLE="$work" JR_MESH_SHA256=bad JR_RELAY_SHA256=bad "$interpreter" "$deploy" --check --offline 2>/dev/null; then
        printf '错误制品被接受\n' >&2
        exit 1
    fi
    "$interpreter" "$deploy" --debug "$@" > "$work/output.log" 2>&1 &
    runner=$!
    local i
    for ((i=0; i<900; i++)); do
        [[ ! -f "$JR_HOME/debug/current" || -d "$JR_HOME/.debug.lock" ]] || break
        kill -0 "$runner" 2>/dev/null || { tail -15 "$work/output.log"; exit 1; }
        sleep 1
    done
    [[ -f "$JR_HOME/debug/current" ]]
    "$interpreter" "$deploy" --status
    "$interpreter" "$deploy" --drain >/dev/null
    local draining
    draining=$("$interpreter" "$deploy" --status)
    [[ "$draining" == '{"draining":true,"active":0}' ]]
    [[ "$("$interpreter" "$stop" --status)" == "$draining" ]]
    "$interpreter" "$deploy" --resume >/dev/null
    "$interpreter" "$stop" --status
    "$interpreter" "$stop" --backup
    "$interpreter" "$stop" --stop
    "$interpreter" "$stop" --stop
    wait "$runner"
    runner=''
    [[ ! -e "$JR_HOME/.debug.lock" && -f "$JR_HOME/debug/current" ]]
    local version
    version=$(cat "$JR_HOME/debug/current")
    "$interpreter" "$deploy" --debug --restart > "$work/restart.log" 2>&1 &
    runner=$!
    for ((i=0; i<100; i++)); do
        grep -Fq '关闭此运行终端' "$work/restart.log" && break
        kill -0 "$runner" 2>/dev/null || { tail -15 "$work/restart.log"; exit 1; }
        sleep 0.25
    done
    [[ "$version" == "$(cat "$JR_HOME/debug/current")" ]]
    "$interpreter" "$deploy" --status >/dev/null
    "$interpreter" "$stop" --stop
    wait "$runner"
    runner=''
    dual_nodes
    PASSED=1
}

main "$@"
