#!/bin/zsh
# shell: zsh
# Created by Jobs on 2026年11月14日，星期六.
initialize() {
    setopt NO_NOMATCH PIPE_FAIL
    set -eu
    SCRIPT_DIR="${${(%):-%x}:A:h}"
    PROJECT_ROOT="${SCRIPT_DIR}/../../../.."
    PROJECT_ROOT="${PROJECT_ROOT:A}"
    ANDROID_PROJECT="${PROJECT_ROOT}/代码/项目代码/项目代码/Android"
    REPORT_DIR="${PROJECT_ROOT}/项目相关报告/测试/前端/Android/$(date +%Y%m%d-%H%M%S)-$$"
    mkdir -p "$REPORT_DIR"
}
choose_target() {
    local mode="$1" kind serial state rest listing selected result
    local -a devices
    [[ "$mode" == emulator ]] && kind='模拟器' || kind='真机'
    while true; do
        listing="$("$ADB" devices)" || return $?
        devices=()
        while read -r serial state rest; do
            [[ "$state" == device ]] || continue
            if [[ "$mode" == emulator && "$serial" == emulator-* ]] || [[ "$mode" == device && "$serial" != emulator-* ]]; then
                devices+=("$serial")
            fi
        done <<< "$listing"
        if [[ -n "${ANDROID_SERIAL:-}" ]]; then
            [[ "${devices[(Ie)$ANDROID_SERIAL]}" != 0 ]] || {
                print -u2 -- "ANDROID_SERIAL 不在当前可用的 Android ${kind}列表中。"
                return 2
            }
            TARGET="$ANDROID_SERIAL"
            return 0
        fi
        (( ${#devices} > 0 )) || print -u2 -- "暂无可用的 Android ${kind}。请在 Android Studio 启动模拟器，或连接并授权真机。"
        if [[ ! -t 0 ]]; then
            if (( ${#devices} == 1 )); then
                TARGET="${devices[1]}"
                return 0
            fi
            print -u2 -- '请在终端选择目标，或设置已枚举的 ANDROID_SERIAL。'
            return 2
        fi
        if ! command -v fzf >/dev/null || ! fzf --version >/dev/null 2>&1; then
            print -u2 -- '设备选择需要可用的 fzf。请安装或修复 fzf，或设置已枚举的 ANDROID_SERIAL。'
            return 2
        fi
        result=0
        selected="$(print -rl -- '取消本轮' "${devices[@]}" '刷新设备' | env -u FZF_DEFAULT_OPTS -u FZF_DEFAULT_OPTS_FILE -u FZF_DEFAULT_COMMAND fzf --no-multi --prompt="选择 Android ${kind} > " --header='回车确认；Esc / Ctrl+C 取消')" || result=$?
        case "$result" in
            1|130) return 130 ;;
            0) ;;
            *) return "$result" ;;
        esac
        case "$selected" in
            ''|'取消本轮') return 130 ;;
            '刷新设备') continue ;;
        esac
        [[ "${devices[(Ie)$selected]}" != 0 ]] || return 2
        TARGET="$selected"
        return 0
    done
}
run_tests() {
    local mode="$1"
    case "$mode" in
        check) command -v java; java -version; print "Android SDK: ${ANDROID_HOME:-${ANDROID_SDK_ROOT:-未设置}}"; "$ANDROID_PROJECT/gradlew" -p "$ANDROID_PROJECT" --version ;;
        unit|build)
            local allow_unconfigured="${JOBS_IM_ALLOW_UNCONFIGURED_BUILD:-}"
            [[ "$mode" != unit ]] || allow_unconfigured=1
            JOBS_IM_ALLOW_UNCONFIGURED_BUILD="$allow_unconfigured" "$ANDROID_PROJECT/gradlew" -p "$ANDROID_PROJECT" --no-daemon :app:assembleDebug :app:testDebugUnitTest || return $?
            mkdir -p "$ANDROID_PROJECT/Dist"
            cp "$ANDROID_PROJECT/app/build/outputs/apk/debug/app-debug.apk" "$ANDROID_PROJECT/Dist/JobsIM-debug.apk"
            cp -R "$ANDROID_PROJECT/app/build/test-results/testDebugUnitTest" "$REPORT_DIR/单元测试" ;;
        emulator|device|live-emulator|live-device)
            ADB="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Library/Android/sdk}}/platform-tools/adb"
            [[ -x "$ADB" ]] || { print -u2 '缺Android platform-tools/adb'; return 2; }
            choose_target "${mode#live-}" || return $?
            local -a live_args
            live_args=()
            if [[ "$mode" == live-* ]]; then
                [[ -n "${JOBS_IM_TEST_URL:-}" && -n "${JOBS_IM_DEPLOYMENT_ID:-}" && -f "${JOBS_IM_CA_FILE:-}" ]] || { print -u2 "live模式需要JOBS_IM_TEST_URL/JOBS_IM_DEPLOYMENT_ID/JOBS_IM_CA_FILE，且仅面向隔离测试服务器。"; return 2; }
                live_args+=("-Pandroid.testInstrumentationRunnerArguments.liveUrl=$JOBS_IM_TEST_URL" "-Pandroid.testInstrumentationRunnerArguments.deploymentId=$JOBS_IM_DEPLOYMENT_ID" "-Pandroid.testInstrumentationRunnerArguments.caBase64=$(base64 < "$JOBS_IM_CA_FILE" | tr -d '\n')")
            fi
            print "测试模式=$mode 目标=$TARGET"
            ANDROID_SERIAL="$TARGET" JOBS_IM_ALLOW_UNCONFIGURED_BUILD=1 "$ANDROID_PROJECT/gradlew" -p "$ANDROID_PROJECT" --no-daemon :app:connectedDebugAndroidTest "${live_args[@]}" || return $?
            cp -R "$ANDROID_PROJECT/app/build/outputs/androidTest-results/connected/debug" "$REPORT_DIR/设备测试"
            "$ADB" -s "$TARGET" install -r "$ANDROID_PROJECT/app/build/outputs/apk/debug/app-debug.apk" || return $?
            "$ADB" -s "$TARGET" shell am start -W -n com.jobs.im/.MainActivity || return $?
            "$ADB" -s "$TARGET" exec-out screencap -p > "$REPORT_DIR/启动截图.png" || return $?
            "$ADB" -s "$TARGET" shell getprop ro.build.version.release > "$REPORT_DIR/系统版本.txt"
            ;;
        *) print -u2 '用法：运行测试.command check|unit|build|emulator|device|live-emulator|live-device'; return 2 ;;
    esac
}
main() {
    initialize
    local mode="${1:-check}"
    print 'JobsIM Android测试：check只检查；unit/build编译并运行逻辑测试；emulator/device会在所选设备安装测试App并运行Room隔离测试。Ctrl+C取消。'
    local result=0
    run_tests "$mode" 2>&1 | tee "$REPORT_DIR/运行日志.txt" || result=$?
    jobs_visible_result="$result"
    if [ -t 1 ] && [ -z "${NO_COLOR+x}" ] && [ "${TERM:-dumb}" != dumb ] &&
       [ "${PLAIN_OUTPUT:-0}" != 1 ] && [ "${IS_SOURCETREE_RUNTIME:-0}" != 1 ] &&
       ! env | LC_ALL=C /usr/bin/grep -iqE '^(SOURCETREE|SOURCE_TREE)'; then
      case "$jobs_visible_result" in
        0) jobs_visible_result="$(printf '\033[1;32m0\033[0m')" ;;
        *) jobs_visible_result="$(printf '\033[1;31m%s\033[0m' "$jobs_visible_result")" ;;
      esac
    fi
    print "退出码=${jobs_visible_result}；日志=$REPORT_DIR"
    return "$result"
}
main "$@"
