#!/bin/zsh
# shell: zsh
# Created by Jobs on 2026年11月14日，星期六.
set -eu
setopt NO_NOMATCH PIPE_FAIL
SCRIPT_DIR="${${(%):-%x}:A:h}"
REPO="${SCRIPT_DIR}/../../../.."; REPO="${REPO:A}"
RUN="$REPO/部署/MacOS/【MacOS】部署.command/【MacOS】部署.command"
STOP="$REPO/部署/MacOS/【MacOS】反部署.command/【MacOS】反部署.command"
MODE="${1:-unit}"
CONTROLLER=''
cleanup() {
    if [[ -n "$CONTROLLER" ]] && kill -0 "$CONTROLLER" 2>/dev/null; then
        kill -TERM "$CONTROLLER"
        wait "$CONTROLLER" 2>/dev/null || true
    fi
}
TRAPEXIT() { cleanup; }
TRAPINT() { cleanup; exit 130; }
TRAPTERM() { cleanup; exit 143; }
# 校验实际交付的组件包，防止 Web 脚本更新后遗漏清单摘要。
verify_kits_manifest() {
    local manifest="$REPO/代码/项目依赖/JobsIMKits/代码/项目代码/jobsim-kits.json"
    local widget="$REPO/代码/项目依赖/JobsIMKits/代码/项目代码/Web/JobsIMHostChat.js"
    local schema expected_sha actual_sha
    schema="$(/usr/bin/plutil -extract schema raw -expect string -o - "$manifest")" || return 1
    expected_sha="$(/usr/bin/plutil -extract webSHA256 raw -expect string -o - "$manifest")" || return 1
    actual_sha="$(/usr/bin/shasum -a 256 "$widget")" || return 1
    actual_sha="${actual_sha%% *}"
    if [[ "$schema" != jobsim-kits-v1 || "$expected_sha" != "$actual_sha" ]]; then
        print -u2 -r -- "JobsIMKits 清单版本或 Web SHA-256 不匹配。请核对 $manifest 与 $widget"
        return 1
    fi
}
unit_tests() {
    verify_kits_manifest || return 1
    local file
    for file in "$REPO"/部署/MacOS/**/*.command(.N); do zsh -n "$file"; done
    for file in "$REPO"/部署/{Ubuntu,Debian,RockyLinux,AlibabaCloudLinux}/**/*.sh(.N); do bash -n "$file"; done
    local fixture="$(mktemp -d "${TMPDIR:-/tmp/}JobsIM-deploy-test.XXXXXX")"
    fixture="${fixture:A}"
    "$RUN" check --state "$fixture/untouched" > /dev/null
    [[ ! -e "$fixture/untouched" ]] || { print -u2 'check创建了state'; return 2; }
    "$RUN" plan --state "$fixture/untouched" > /dev/null
    [[ ! -e "$fixture/untouched" ]] || return 2
    mkdir "$fixture/foreign"
    printf 'keep\n' > "$fixture/foreign/sentinel"
    if "$RUN" check --state "$fixture/foreign" >/dev/null 2>&1; then print -u2 '错误接管无收据state'; return 2; fi
    [[ "$(cat "$fixture/foreign/sentinel")" == keep ]] || return 2
    rm -- "$fixture/foreign/sentinel"; rmdir "$fixture/foreign" "$fixture"
    print 'PASS：JobsIMKits 清单与 Web SHA-256 一致，MacOS／Linux 语法通过，check／plan 不写入 state，拒绝接管陌生非空 state。'
}
wait_ready() {
    local count=0
    while (( count < 90 )); do
        if [[ -f "$JOBS_IM_TEST_STATE/TLS/ca.crt" ]] && curl --fail --silent --cacert "$JOBS_IM_TEST_STATE/TLS/ca.crt" --max-time 1 "https://127.0.0.1:$JOBS_IM_HTTPS_PORT/api/bootstrap" > "$REPORT/bootstrap.json"; then return 0; fi
        kill -0 "$CONTROLLER" 2>/dev/null || { print -u2 "入口提前退出，见$REPORT/run.log"; return 2; }
        sleep 0.5; (( count+=1 ))
    done
    print -u2 '等候入口启动超时'; return 2
}
integration_tests() {
    [[ "${2:-}" == --yes ]] || { print -u2 'integration需--yes，仅授权自动创建本轮新私密实例。'; return 2; }
    command -v python3 >/dev/null || { print -u2 '集成测试驱动需现有Python3，正式部署不依赖它。'; return 2; }
    python3 "$REPO/测试/部署/MacOS/成对原生集成.py/成对原生集成.py" --yes
}
main() {
    case "$MODE" in
        unit) unit_tests ;;
        integration) integration_tests "$@" ;;
        *) print -u2 '用法：运行测试.command unit | integration --yes'; return 2 ;;
    esac
}
main "$@"
