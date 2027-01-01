#!/bin/bash
# shell: bash
# Created by Jobs on 2026年11月14日，星期六.
# >>> Jobs terminal style protection v1 >>>
# 临时保护当前终端配色，业务进程自行管理原有退出清理。
# Waiting prompts use red bold only in an interactive terminal.
jobs_prompt_print() {
    if [ -t 0 ] && [ -t 1 ] && [ -z "${NO_COLOR+x}" ] &&
       [ -n "${TERM:-}" ] && [ "${TERM:-}" != dumb ] &&
       [ "${PLAIN_OUTPUT:-0}" != 1 ] && [ "${IS_SOURCETREE_RUNTIME:-0}" != 1 ] &&
       ! env | LC_ALL=C grep -iE '^(SOURCETREE|SOURCE_TREE)' >/dev/null; then
        printf '\033[1;31m%s\033[0m' "$1"
    else
        printf '%s' "$1"
    fi
}

jobs_terminal_style_run() {
    # 无法可靠保存原色时，沿用脚本已有的纯文本约定。
    jobs_terminal_style_plain() {
        PLAIN_OUTPUT=1
        NO_COLOR=1
        FORCE_COLOR=0
        CLICOLOR=0
        ANSI_COLORS_DISABLED=1
        npm_config_color=false
        export PLAIN_OUTPUT NO_COLOR FORCE_COLOR CLICOLOR ANSI_COLORS_DISABLED npm_config_color
        if "$@"; then
            jobs_style_exit_status=0
        else
            jobs_style_exit_status=$?
        fi
        exit "$jobs_style_exit_status"
    }
    if [ ! -t 0 ] || [ ! -t 1 ] || [ -z "${TERM:-}" ] ||
       [ "${TERM:-}" = dumb ] || [ "${NO_COLOR+x}" = x ] ||
       [ "${PLAIN_OUTPUT:-0}" = 1 ] || [ "${IS_SOURCETREE_RUNTIME:-0}" = 1 ] ||
       env | LC_ALL=C grep -qiE '^(SOURCETREE|SOURCE_TREE)'; then
        if "$@"; then
            jobs_style_exit_status=0
        else
            jobs_style_exit_status=$?
        fi
        exit "$jobs_style_exit_status"
    fi
    if [ -n "${TMUX:-}${STY:-}" ]; then
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_tty=$(tty 2>/dev/null) || jobs_terminal_style_plain "$@"
    if ! ps -o pgid= -o tpgid= -p "$$" 2>/dev/null |
         LC_ALL=C awk 'NF == 2 && $1 == $2 && $1 > 0 { foreground = 1 } END { exit !foreground }'; then
        jobs_terminal_style_plain "$@"
    fi
    case ${JOBS_TERMINAL_STYLE_OWNER:-} in
        ''|*[!0-9]*) ;;
        *)
            if [ "${JOBS_TERMINAL_STYLE_TTY:-}" = "$jobs_style_tty" ] &&
               kill -0 "$JOBS_TERMINAL_STYLE_OWNER" 2>/dev/null; then
                if "$@"; then
                    jobs_style_exit_status=0
                else
                    jobs_style_exit_status=$?
                fi
                exit "$jobs_style_exit_status"
            fi
            ;;
    esac
    jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || jobs_terminal_style_plain "$@"
    jobs_style_saved=''
    jobs_style_saved_rows=''
    jobs_style_original_rows=''
    jobs_style_applied_rows=''
    jobs_style_changed=0
    jobs_style_applied_complete=0
    jobs_style_query_active=0
    jobs_style_recovery=''
    jobs_style_exit_status=0
    jobs_style_esc=$(printf '\033')
    jobs_style_bel=$(printf '\007')
    # 完整颜色帧有界重发；设置核验与退出恢复容忍帧外回车和明确方向键。
    jobs_terminal_style_query() {
        jobs_style_query_key=$1
        jobs_style_reply=''
        jobs_style_query_buffer=''
        jobs_style_query_target_reply=''
        jobs_style_query_target_normalized=''
        jobs_style_query_target_rgb=''
        jobs_style_query_st="${jobs_style_esc}\\"
        jobs_style_query_stale_count=0
        jobs_style_query_phase=${2:-strict}
        jobs_style_query_cr=$(printf '\r')
        jobs_style_query_lf=$(printf '\n.')
        jobs_style_query_lf=${jobs_style_query_lf%.}
        jobs_style_query_failure='未收到目标颜色的完整答复（最多 3 次查询，每次约 2 秒）'
        for jobs_style_query_round in 1 2 3; do
            printf '\033]%s;?\007' "$jobs_style_query_key" > /dev/tty || {
                jobs_style_query_failure='无法向原终端发送配色查询'
                return 1
            }
            for jobs_style_attempt in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
                # 哨兵保留末尾换行，不能把只有回车的键盘输入误当成无答复。
                jobs_style_piece=$(dd bs=256 count=1 2>/dev/null < /dev/tty; printf '.')
                jobs_style_piece=${jobs_style_piece%.}
                jobs_style_query_buffer=$jobs_style_query_buffer$jobs_style_piece
                while [ -n "$jobs_style_query_buffer" ]; do
                    # 设置核验与退出恢复阶段允许帧外的明确控制键，普通文字仍然失败。
                    if [ "$jobs_style_query_phase" = cleanup ] || [ "$jobs_style_query_phase" = applied ]; then
                        jobs_style_query_control_sequence=''
                        jobs_style_query_control_partial=0
                        case $jobs_style_query_buffer in
                            "$jobs_style_query_cr"*) jobs_style_query_control_sequence=$jobs_style_query_cr ;;
                            "$jobs_style_query_lf"*) jobs_style_query_control_sequence=$jobs_style_query_lf ;;
                        esac
                        if [ -z "$jobs_style_query_control_sequence" ]; then
                            for jobs_style_query_direction in A B C D; do
                                for jobs_style_query_control_candidate in \
                                    "${jobs_style_esc}[${jobs_style_query_direction}" \
                                    "${jobs_style_esc}O${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;2${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;3${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;4${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;5${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;6${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;7${jobs_style_query_direction}" \
                                    "${jobs_style_esc}[1;8${jobs_style_query_direction}"; do
                                    case $jobs_style_query_buffer in
                                        "$jobs_style_query_control_candidate"*)
                                            jobs_style_query_control_sequence=$jobs_style_query_control_candidate
                                            break 2
                                            ;;
                                    esac
                                    case $jobs_style_query_control_candidate in
                                        "$jobs_style_query_buffer"*) jobs_style_query_control_partial=1 ;;
                                    esac
                                done
                            done
                        fi
                        if [ -n "$jobs_style_query_control_sequence" ]; then
                            jobs_style_phase_control_keys=$(( ${jobs_style_phase_control_keys:-0} + 1 ))
                            if [ "$jobs_style_phase_control_keys" -gt 64 ]; then
                                jobs_style_query_failure='本阶段已识别控制键超过 64 个，已停止自动恢复'
                                return 1
                            fi
                            jobs_style_query_buffer=${jobs_style_query_buffer#"$jobs_style_query_control_sequence"}
                            continue
                        fi
                        if [ "$jobs_style_query_control_partial" = 1 ]; then
                            break
                        fi
                    fi
                    case $jobs_style_query_buffer in
                        "$jobs_style_esc"|"$jobs_style_esc]") break ;;
                        "$jobs_style_esc]"*) ;;
                        *) jobs_style_query_failure='收到非配色查询输入，已停止读取'; return 1 ;;
                    esac
                    jobs_style_query_head=''
                    jobs_style_query_terminator=''
                    case $jobs_style_query_buffer in
                        *"$jobs_style_bel"*)
                            jobs_style_query_head=${jobs_style_query_buffer%%"$jobs_style_bel"*}
                            jobs_style_query_terminator=$jobs_style_bel
                            ;;
                    esac
                    case $jobs_style_query_buffer in
                        *"$jobs_style_query_st"*)
                            jobs_style_query_st_head=${jobs_style_query_buffer%%"$jobs_style_query_st"*}
                            if [ -z "$jobs_style_query_terminator" ] ||
                               [ "${#jobs_style_query_st_head}" -lt "${#jobs_style_query_head}" ]; then
                                jobs_style_query_head=$jobs_style_query_st_head
                                jobs_style_query_terminator=$jobs_style_query_st
                            fi
                            ;;
                    esac
                    [ -n "$jobs_style_query_terminator" ] || break
                    jobs_style_query_frame=$jobs_style_query_head$jobs_style_query_terminator
                    jobs_style_query_buffer=${jobs_style_query_buffer#"$jobs_style_query_frame"}
                    jobs_style_query_body=${jobs_style_query_head#"$jobs_style_esc]"}
                    case $jobs_style_query_body in
                        *';rgb:'*) ;;
                        *) jobs_style_query_failure='配色答复格式或 RGB 数据无效'; return 1 ;;
                    esac
                    jobs_style_query_frame_key=${jobs_style_query_body%%';rgb:'*}
                    case $jobs_style_query_frame_key in
                        10|11|12|'4;'[0-9]|'4;1'[0-5]) ;;
                        *) jobs_style_query_failure='收到不属于本次颜色协议的答复'; return 1 ;;
                    esac
                    jobs_style_query_frame_rgb=${jobs_style_query_body#"$jobs_style_query_frame_key;rgb:"}
                    jobs_style_query_frame_normalized=$(printf '%s\n' "$jobs_style_query_frame_rgb" | LC_ALL=C awk -F/ '
                        BEGIN { valid = 1 }
                        NR != 1 || NF != 3 { valid = 0; exit }
                        {
                            for (i = 1; i <= 3; i++) {
                                h = tolower($i)
                                if (length(h) < 1 || length(h) > 4 || h ~ /[^0-9a-f]/) {
                                    valid = 0
                                    exit
                                }
                                n = 0
                                for (j = 1; j <= length(h); j++) n = n * 16 + index("0123456789abcdef", substr(h, j, 1)) - 1
                                value[i] = int(n * 65535 / (16 ^ length(h) - 1) + 0.5)
                            }
                        }
                        END {
                            if (!valid || NR != 1) exit 1
                            printf "%d/%d/%d", value[1], value[2], value[3]
                        }
                    ')
                    if [ -z "$jobs_style_query_frame_normalized" ]; then
                        jobs_style_query_failure='配色答复格式或 RGB 数据无效'
                        return 1
                    fi
                    if [ "$jobs_style_query_frame_key" = "$jobs_style_query_key" ]; then
                        if [ -n "$jobs_style_query_target_reply" ] &&
                           [ "$jobs_style_query_target_normalized" != "$jobs_style_query_frame_normalized" ]; then
                            jobs_style_query_failure='同一颜色的重复答复不一致，已停止自动恢复'
                            return 1
                        fi
                        jobs_style_query_target_reply=$jobs_style_query_frame
                        jobs_style_query_target_normalized=$jobs_style_query_frame_normalized
                        jobs_style_query_target_rgb=$jobs_style_query_frame_rgb
                    else
                        jobs_style_query_stale_count=$((jobs_style_query_stale_count + 1))
                        if [ "$jobs_style_query_stale_count" -gt 128 ]; then
                            jobs_style_query_failure='收到过多旧颜色答复，已停止读取'
                            return 1
                        fi
                    fi
                done
                if [ -n "$jobs_style_query_target_reply" ] && [ -z "$jobs_style_query_buffer" ]; then
                    jobs_style_reply=$jobs_style_query_target_reply
                    jobs_style_normalized=$jobs_style_query_target_normalized
                    jobs_style_rgb=$jobs_style_query_target_rgb
                    return 0
                fi
            done
            # 残缺帧不能通过重发拼成另一个答复，更不能被当成键盘空输入。
            if [ -n "$jobs_style_query_buffer" ]; then
                jobs_style_query_failure='配色答复帧不完整，已停止自动恢复'
                return 1
            fi
        done
        return 1
    }
    # 查询可用不代表终端允许改色，按目标值核对实际生效结果。
    jobs_terminal_style_accepts_target() {
        jobs_style_requested_hex=''
        case $1 in
            10|12) jobs_style_requested_hex=ffffff ;;
            11) jobs_style_requested_hex=000000 ;;
            '4;'*)
                jobs_style_requested_index=0
                for jobs_style_requested_color in 000000 ff5f56 5fd787 ffd75f 5fafff d787ff 5fd7ff eeeeee 9e9e9e ff8787 87ffaf ffff87 87bfff ffafff afffff ffffff; do
                    if [ "4;$jobs_style_requested_index" = "$1" ]; then
                        jobs_style_requested_hex=$jobs_style_requested_color
                        break
                    fi
                    jobs_style_requested_index=$((jobs_style_requested_index + 1))
                done
                ;;
        esac
        [ -n "$jobs_style_requested_hex" ] || return 1
        printf '%s|%s\n' "$jobs_style_normalized" "$jobs_style_requested_hex" | LC_ALL=C awk -F'|' '
            function hexbyte(h) {
                return (index("0123456789abcdef", substr(h, 1, 1)) - 1) * 16 + index("0123456789abcdef", substr(h, 2, 1)) - 1
            }
            {
                if (split($1, actual, "/") != 3 || length($2) != 6) exit 1
                for (i = 1; i <= 3; i++) {
                    difference = actual[i] - hexbyte(substr($2, i * 2 - 1, 2)) * 257
                    if (difference < -255 || difference > 255) exit 1
                }
            }
        '
    }
    # 核验中断时重新读取当前值，只撤回仍等于本轮目标值的颜色。
    jobs_terminal_style_rollback() {
        jobs_style_rollback_issue='无法读取或设置原终端输入模式'
        jobs_style_rollback_safe=''
        jobs_style_rollback_conflicts=''
        jobs_style_phase_control_keys=0
        jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || jobs_style_stty=''
        if [ -n "$jobs_style_stty" ] && stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty; then
            jobs_style_query_active=1
            jobs_style_rollback_ok=1
            while IFS='|' read -r jobs_style_key jobs_style_original_normalized jobs_style_original; do
                [ -n "$jobs_style_key" ] || continue
                if ! jobs_terminal_style_query "$jobs_style_key" cleanup; then
                    jobs_style_rollback_ok=0
                    jobs_style_rollback_issue="回退颜色项 $jobs_style_key：$jobs_style_query_failure"
                    break
                fi
                if [ "$jobs_style_normalized" = "$jobs_style_original_normalized" ]; then
                    continue
                elif jobs_terminal_style_accepts_target "$jobs_style_key"; then
                    jobs_style_rollback_safe=$jobs_style_rollback_safe$jobs_style_original
                else
                    jobs_style_rollback_conflicts="$jobs_style_rollback_conflicts $jobs_style_key"
                fi
            done <<JOBS_STYLE_ROLLBACK
$jobs_style_original_rows
JOBS_STYLE_ROLLBACK
            stty "$jobs_style_stty" 2>/dev/null < /dev/tty || { jobs_style_rollback_ok=0; jobs_style_rollback_issue='无法恢复原终端输入模式'; }
            jobs_style_query_active=0
            if [ "$jobs_style_rollback_ok" = 1 ] && printf '%s\033[0m' "$jobs_style_rollback_safe" > /dev/tty; then
                if [ -z "$jobs_style_rollback_conflicts" ]; then
                    rm -f "$jobs_style_recovery"
                    rmdir "${jobs_style_recovery%/*}" 2>/dev/null || :
                    return 0
                fi
                printf '检测到运行期间的配色变更，已保留这些项：%s\n' "$jobs_style_rollback_conflicts" >&2
                jobs_style_rollback_issue="核验中断后检测到其它配色变更：$jobs_style_rollback_conflicts"
            fi
        fi
        printf '终端配色未能安全自动恢复（%s）；确认覆盖当前配色后可运行：sh "%s"\n' "$jobs_style_rollback_issue" "$jobs_style_recovery" >&2
        return 1
    }
    # 检测到后续改色时只恢复仍由本次保护持有的项，保留独立恢复入口。
    jobs_terminal_style_cleanup() {
        jobs_style_result=$1
        trap '' HUP INT TERM
        if [ "$jobs_style_query_active" = 1 ]; then
            stty "$jobs_style_stty" 2>/dev/null < /dev/tty || :
            jobs_style_query_active=0
        fi
        if [ "$jobs_style_changed" = 1 ] && [ "$jobs_style_applied_complete" != 1 ]; then
            if jobs_terminal_style_rollback; then
                jobs_style_changed=0
            else
                [ "$jobs_style_result" -ne 0 ] || jobs_style_result=1
            fi
            if [ "${2:-}" = continue ]; then
                jobs_style_cleanup_status=$jobs_style_result
                return 0
            fi
            exit "$jobs_style_result"
        fi
        if [ "$jobs_style_changed" = 1 ]; then
            jobs_style_cleanup_ok=0
            jobs_style_cleanup_issue='无法读取或设置原终端输入模式，或临时配色未完成核验'
            jobs_style_conflicts=''
            jobs_style_restore_safe=''
            jobs_style_phase_control_keys=0
            if [ "$jobs_style_applied_complete" = 1 ]; then
                jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || jobs_style_stty=''
                if [ -n "$jobs_style_stty" ] && stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty; then
                    jobs_style_query_active=1
                    jobs_style_cleanup_ok=1
                    while IFS='|' read -r jobs_style_key jobs_style_expected jobs_style_original; do
                        [ -n "$jobs_style_key" ] || continue
                        if ! jobs_terminal_style_query "$jobs_style_key" cleanup; then
                            jobs_style_cleanup_ok=0
                            jobs_style_cleanup_issue="颜色项 $jobs_style_key：$jobs_style_query_failure"
                            break
                        fi
                        if [ "$jobs_style_normalized" = "$jobs_style_expected" ]; then
                            jobs_style_restore_safe=$jobs_style_restore_safe$jobs_style_original
                        else
                            jobs_style_conflicts="$jobs_style_conflicts $jobs_style_key"
                        fi
                    done <<JOBS_STYLE_APPLIED
$jobs_style_applied_rows
JOBS_STYLE_APPLIED
                    stty "$jobs_style_stty" 2>/dev/null < /dev/tty || { jobs_style_cleanup_ok=0; jobs_style_cleanup_issue='无法恢复原终端输入模式'; }
                    jobs_style_query_active=0
                fi
            fi
            if [ "$jobs_style_cleanup_ok" = 1 ] && printf '%s\033[0m' "$jobs_style_restore_safe" > /dev/tty; then
                if [ -z "$jobs_style_conflicts" ]; then
                    rm -f "$jobs_style_recovery"
                    rmdir "${jobs_style_recovery%/*}" 2>/dev/null || :
                else
                    printf '检测到运行期间的配色变更，已保留这些项：%s\n' "$jobs_style_conflicts" >&2
                    printf '确认要覆盖后续改色时才使用恢复入口：sh "%s"\n' "$jobs_style_recovery" >&2
                    [ "$jobs_style_result" -ne 0 ] || jobs_style_result=1
                fi
            else
                printf '终端配色未能安全自动恢复（%s）；确认覆盖当前配色后可运行：sh "%s"\n' "$jobs_style_cleanup_issue" "$jobs_style_recovery" >&2
                [ "$jobs_style_result" -ne 0 ] || jobs_style_result=1
            fi
        fi
        if [ "${2:-}" = continue ]; then
            jobs_style_cleanup_status=$jobs_style_result
            return 0
        fi
        exit "$jobs_style_result"
    }
    trap 'jobs_terminal_style_cleanup "$jobs_style_exit_status"' 0
    trap 'jobs_style_exit_status=129; jobs_terminal_style_cleanup 129 continue; jobs_style_changed=0; exit 129' HUP
    trap 'jobs_style_exit_status=130; jobs_terminal_style_cleanup 130 continue; jobs_style_changed=0; exit 130' INT
    trap 'jobs_style_exit_status=143; jobs_terminal_style_cleanup 143 continue; jobs_style_changed=0; exit 143' TERM
    if ! stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty; then
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_query_active=1
    jobs_style_probe_ok=1
    for jobs_style_key in 10 11 12 '4;0' '4;1' '4;2' '4;3' '4;4' '4;5' '4;6' '4;7' '4;8' '4;9' '4;10' '4;11' '4;12' '4;13' '4;14' '4;15'; do
        if ! jobs_terminal_style_query "$jobs_style_key"; then
            jobs_style_probe_ok=0
            break
        fi
        jobs_style_saved=$jobs_style_saved$jobs_style_reply
        jobs_style_original_rows="$jobs_style_original_rows$jobs_style_key|$jobs_style_normalized|$jobs_style_reply
"
        jobs_style_saved_rows="$jobs_style_saved_rows$jobs_style_key|$jobs_style_reply
"
    done
    stty "$jobs_style_stty" 2>/dev/null < /dev/tty || { jobs_style_exit_status=1; exit 1; }
    jobs_style_query_active=0
    if [ "$jobs_style_probe_ok" != 1 ]; then
        printf '%s\n' '终端不支持完整配色保存，或启动时收到其它输入；保留原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_recovery_dir=$(umask 077; mktemp -d "${TMPDIR:-/tmp}/jobs-terminal-style.XXXXXX") || jobs_terminal_style_plain "$@"
    jobs_style_recovery=$jobs_style_recovery_dir/restore.sh
    if ! (umask 077; {
        printf '#!/bin/sh\n'
        printf '[ -t 0 ] && [ "$(tty)" = '\''%s'\'' ] || { printf '\''请在原终端运行恢复入口。\\n'\'' >&2; exit 1; }\n' "$jobs_style_tty"
        printf 'printf '\''本操作会覆盖此终端当前配色。确认恢复脚本启动前的配色，请输入全大写 YES（区分大小写）：'\'' >&2\n'
        printf 'IFS= read -r jobs_restore_choice\n[ "$jobs_restore_choice" = YES ] || exit 1\n'
        printf 'printf '\''%%s\\033[0m'\'' '\''%s'\'' > /dev/tty\n' "$jobs_style_saved"
    } > "$jobs_style_recovery"); then
        printf '%s\n' '无法保存终端配色恢复入口；保留原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    printf '正在准备本次终端临时配色；强退后恢复入口：sh "%s"\n' "$jobs_style_recovery" >&2
    jobs_style_changed=1
    printf '\033]10;#ffffff\007\033]11;#000000\007\033]12;#ffffff\007' > /dev/tty
    jobs_style_index=0
    for jobs_style_color in 000000 ff5f56 5fd787 ffd75f 5fafff d787ff 5fd7ff eeeeee 9e9e9e ff8787 87ffaf ffff87 87bfff ffafff afffff ffffff; do
        printf '\033]4;%s;#%s\007' "$jobs_style_index" "$jobs_style_color" > /dev/tty
        jobs_style_index=$((jobs_style_index + 1))
    done
    printf '\033[0m' > /dev/tty
    jobs_style_stty=$(stty -g 2>/dev/null < /dev/tty) || { jobs_style_exit_status=1; exit 1; }
    stty -echo -icanon min 0 time 1 2>/dev/null < /dev/tty || { jobs_style_exit_status=1; exit 1; }
    jobs_style_query_active=1
    jobs_style_probe_ok=1
    jobs_style_targets_ok=1
    jobs_style_phase_control_keys=0
    while IFS='|' read -r jobs_style_key jobs_style_original; do
        [ -n "$jobs_style_key" ] || continue
        if ! jobs_terminal_style_query "$jobs_style_key" applied; then
            jobs_style_probe_ok=0
            break
        fi
        jobs_style_applied_rows="$jobs_style_applied_rows$jobs_style_key|$jobs_style_normalized|$jobs_style_original
"
        if ! jobs_terminal_style_accepts_target "$jobs_style_key"; then
            jobs_style_targets_ok=0
        fi
    done <<JOBS_STYLE_ORIGINAL
$jobs_style_saved_rows
JOBS_STYLE_ORIGINAL
    stty "$jobs_style_stty" 2>/dev/null < /dev/tty || { jobs_style_exit_status=1; exit 1; }
    jobs_style_query_active=0
    if [ "$jobs_style_probe_ok" != 1 ]; then
        printf '临时配色核验失败（颜色项 %s：%s），正在核对原色恢复。\n' "$jobs_style_key" "$jobs_style_query_failure" >&2
        jobs_terminal_style_cleanup 0 continue
        jobs_style_changed=0
        if [ "$jobs_style_cleanup_status" != 0 ]; then
            jobs_style_exit_status=1
            exit 1
        fi
        trap 'jobs_style_exit_status=129; jobs_terminal_style_cleanup 129 continue; jobs_style_changed=0; exit 129' HUP
        trap 'jobs_style_exit_status=130; jobs_terminal_style_cleanup 130 continue; jobs_style_changed=0; exit 130' INT
        trap 'jobs_style_exit_status=143; jobs_terminal_style_cleanup 143 continue; jobs_style_changed=0; exit 143' TERM
        printf '%s\n' '已恢复原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    if [ "$jobs_style_targets_ok" != 1 ]; then
        jobs_terminal_style_cleanup 0 continue
        jobs_style_changed=0
        if [ "$jobs_style_cleanup_status" != 0 ]; then
            jobs_style_exit_status=1
            exit 1
        fi
        trap 'jobs_style_exit_status=129; jobs_terminal_style_cleanup 129 continue; jobs_style_changed=0; exit 129' HUP
        trap 'jobs_style_exit_status=130; jobs_terminal_style_cleanup 130 continue; jobs_style_changed=0; exit 130' INT
        trap 'jobs_style_exit_status=143; jobs_terminal_style_cleanup 143 continue; jobs_style_changed=0; exit 143' TERM
        printf '%s\n' '终端未接受本次配色，已恢复原配色并使用纯文本。' >&2
        jobs_terminal_style_plain "$@"
    fi
    jobs_style_applied_complete=1
    printf '%s\n' '本次终端已临时使用黑底白字。' >&2
    JOBS_TERMINAL_STYLE_TTY=$jobs_style_tty
    JOBS_TERMINAL_STYLE_OWNER=$$
    export JOBS_TERMINAL_STYLE_TTY JOBS_TERMINAL_STYLE_OWNER
    if "$@"; then
        jobs_style_exit_status=0
    else
        jobs_style_exit_status=$?
    fi
    exit "$jobs_style_exit_status"
}
# 仅监督直接执行的入口；被 source 时不切换配色、不重新执行业务。
jobs_terminal_style_bootstrap() {
    jobs_style_bootstrap_script=$1
    shift
    if [ -n "${ZSH_VERSION:-}" ]; then
        case ${ZSH_EVAL_CONTEXT:-} in
            *:file|*:file:*) return 0 ;;
        esac
    elif [ -n "${BASH_VERSION:-}" ] && [ "${BASH_SOURCE:-$jobs_style_bootstrap_script}" != "$jobs_style_bootstrap_script" ]; then
        return 0
    fi
    if [ "${JOBS_TERMINAL_STYLE_REEXEC:-}" = "$jobs_style_bootstrap_script" ]; then
        unset JOBS_TERMINAL_STYLE_REEXEC
        return 0
    fi
    if [ ! -t 0 ] || [ ! -t 1 ] || [ -z "${TERM:-}" ] ||
       [ "${TERM:-}" = dumb ] || [ "${NO_COLOR+x}" = x ] ||
       [ "${PLAIN_OUTPUT:-0}" = 1 ] || [ "${IS_SOURCETREE_RUNTIME:-0}" = 1 ] ||
       [ -n "${TMUX:-}${STY:-}" ] ||
       env | LC_ALL=C grep -qiE '^(SOURCETREE|SOURCE_TREE)'; then
        return 0
    fi
    case ${JOBS_TERMINAL_STYLE_OWNER:-} in
        ''|*[!0-9]*) ;;
        *)
            if kill -0 "$JOBS_TERMINAL_STYLE_OWNER" 2>/dev/null &&
               [ "${JOBS_TERMINAL_STYLE_TTY:-}" = "$(tty 2>/dev/null)" ]; then
                return 0
            fi
            ;;
    esac
    JOBS_TERMINAL_STYLE_REEXEC=$jobs_style_bootstrap_script
    export JOBS_TERMINAL_STYLE_REEXEC
    jobs_terminal_style_run /bin/bash "$jobs_style_bootstrap_script" "$@"
    jobs_style_bootstrap_result=$?
    exit "$jobs_style_bootstrap_result"
}
jobs_terminal_style_bootstrap "$0" "$@"
# <<< Jobs terminal style protection v1 <<<

DEFAULT_ACTION="undeploy"
DISTRO="AlibabaCloudLinux"
# 为Bash提供明确的stdout与stderr输出。
print() {
    local destination=1
    if [[ "${1:-}" == -u2 ]]; then destination=2; shift; fi
    if [[ "${1:-}" == -r ]]; then shift; fi
    if [[ "${1:-}" == -- ]]; then shift; fi
    printf '%s\n' "$*" >&"$destination"
    if [[ -n "${LOG_FILE:-}" && "$LOG_FILE" != /dev/null && -f "$LOG_FILE" && ! -L "$LOG_FILE" ]]; then printf '%s\n' "$*" >> "$LOG_FILE"; fi
}
# 初始化当前解释器、项目路径和实例参数。
initialize() {
    set -Eeuo pipefail
    umask 077
    SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
    REPO="$(cd -- "$SCRIPT_DIR/../../.." && pwd -P)"
    if [[ -n "${JOBS_DEPLOY_ROOT:-}" ]]; then
        if [[ "$JOBS_DEPLOY_ROOT" != /* || ! -f "$JOBS_DEPLOY_ROOT/项目代码/服务端代码/Go/go.mod" ]]; then
            print -u2 "JOBS_DEPLOY_ROOT 需指向本期 JobsIM 工程的绝对路径。"
            return 2
        fi
        REPO="$(cd -P -- "$JOBS_DEPLOY_ROOT" && pwd -P)" || return 2
    fi
    REPO_ID="$(printf '%s' "$REPO" | sha256sum | cut -c1-16)"
    STATE="${JOBS_IM_DEPLOY_STATE:-${XDG_STATE_HOME:-$HOME/.local/state}/JobsIM/Instances/$REPO_ID}"
    DEFAULT_INSTANCE_STATE="$STATE"
    if [[ -n "${JOBS_IM_DEPLOY_STATE:-}" ]]; then DEFAULT_INSTANCE_STATE=""; fi
    # 菜单允许往返选择实例，只保留启动时显式指定的 NATS 参数。
    NATS_TOKEN_OVERRIDE="${JOBS_IM_NATS_TOKEN_FILE:-}"
    NATS_URL_OVERRIDE="${JOBS_IM_NATS_URL:-}"
    NATS_MAX_FILE="${JOBS_IM_NATS_MAX_FILE_BYTES:-536870912}"; NATS_MAX_MEMORY="${JOBS_IM_NATS_MAX_MEMORY_BYTES:-33554432}"
    PUBLIC_HOST="${JOBS_IM_PUBLIC_HOST:-127.0.0.1}"
    ACTION="$DEFAULT_ACTION"; YES=0; NO_BACKUP=0; RUN_ACTIVE=0; LOCK_HELD=0; CLEANING=0
    DEPLOY_MODE="${JOBS_IM_DEPLOY_MODE:-server}"; MODE_EXPLICIT=0; STATE_EXPLICIT=0
    LOCAL_ACCESS=lan; ACCESS_REQUEST=""; QUICK_REQUESTED=0; DEBUG_ADMIN_CREDENTIALS_ORIGIN=''
    [[ -z "${JOBS_IM_DEPLOY_STATE:-}" ]] || STATE_EXPLICIT=1
    TUNNEL_PID=""; TUNNEL_START=""; RUN_DIR=""; QR_DIR=""; QR_PAGE=""; QR_BINARY=""; VERIFIED_WEB_ENTRY_ORIGIN=""; BROWSER_MENU_PID=""; RESOURCE_INITIAL=()
    LAN_CERT=""; STAGE_TIMER_PID=""; STAGE_FIFO_DIR=""; STAGE_LABEL=""; STAGE_STARTED=0
    NGROK_SHARE_TOKEN="${NGROK_AUTHTOKEN:-}"
    unset NGROK_AUTHTOKEN
    discover_roles
}
# 从当前Go入口读取端口顺序；治理沿用既有identity数据库，journal保持独立集群。
discover_roles() {
    local raw role
    raw="$(sed -n 's/^[[:space:]]*roles := \[\]string{\(.*\)}/\1/p' "$REPO/项目代码/服务端代码/Go/cmd/jobsimd/main.go" | tr '", ' '   ')"
    read -r -a SERVICES <<< "$raw"; ROLES=()
    (( ${#SERVICES[@]} > 0 )) || { print -u2 '无法从Go入口取得角色顺序，拒绝猜测端口。'; return 2; }
    for role in "${SERVICES[@]}"; do
        [[ "$role" =~ ^[a-z][a-z_]*$ ]] || return 2
        [[ "$role" == journal || "$role" == governance ]] || ROLES+=("$role")
    done
    [[ " ${SERVICES[*]} " == *' sync '* && " ${SERVICES[*]} " == *' journal '* ]] || { print -u2 '当前源码缺sync/journal角色；不发布不完整编排。'; return 2; }
}
# 仅生成展示；不把URL着色写回机器可读配置。
# 地址只在显示副本着色；同一行的其它文字与日志保留原状。
jobsim_display_text() {
    local color="$1" style="$2" log_path="${3:-/dev/null}"
    JOBSIM_DISPLAY_LOG="$log_path" LC_ALL=en_US.UTF-8 /usr/bin/awk -v color="$color" -v style="$style" '
    # URL 范围只在展示文本上识别；不会改写真实请求或输出数据。
    function urlInit() {
      urlPattern = "[A-Za-z][A-Za-z0-9+.-]*://[^[:space:]<>\"" sprintf("%c", 39) esc "]+"
      urlPunctuationCount = split("，|。|；|：|！|？|、|（|）|【|】|《|》|「|」|『|』|“|”|‘|’", urlPunctuation, "\\|")
    }
    function urlCount(value, token, total, idx) {
      total = 0
      for (idx = 1; idx <= length(value); idx++) if (substr(value, idx, 1) == token) total++
      return total
    }
    function urlTrim(value, idx, at, last) {
      for (idx = 1; idx <= urlPunctuationCount; idx++) {
        at = index(value, urlPunctuation[idx])
        if (at) value = substr(value, 1, at - 1)
      }
      while (length(value)) {
        last = substr(value, length(value), 1)
        if (index(".,;:!?", last) > 0 || (last == ")" && urlCount(value, ")") > urlCount(value, "(")) ||
            (last == "]" && urlCount(value, "]") > urlCount(value, "[")) || (last == "}" && urlCount(value, "}") > urlCount(value, "{"))) {
          value = substr(value, 1, length(value) - 1)
        } else break
      }
      return value
    }
    function urlClean(value, preserve, output, token, start, size) {
      gsub(esc "\\][^" esc sprintf("%c", 7) "]*(" sprintf("%c", 7) "|" esc "\\\\)", "", value)
      output = ""
      while (match(value, esc "\\[[0-?]*[ -/]*[@-~]")) {
        start = RSTART; size = RLENGTH; token = substr(value, start, size)
        output = output substr(value, 1, start - 1)
        if (preserve && token ~ /m$/) output = output token
        value = substr(value, start + size)
      }
      return output value
    }
    # 保存原 SGR 的有效序列；RGB 中的零值不能误认为整体复位。
    function urlTrack(tokens, token, code, idx, total, reset, fields) {
      while (match(tokens, esc "\\[[0-9;:]*m")) {
        token = substr(tokens, RSTART, RLENGTH)
        tokens = substr(tokens, RSTART + RLENGTH)
        code = substr(token, 3, length(token) - 3); reset = (code == "")
        total = split(code, fields, ";")
        for (idx = 1; idx <= total; idx++) {
          if (fields[idx] == "0") reset = 1
          if ((fields[idx] == "38" || fields[idx] == "48" || fields[idx] == "58") && idx < total) {
            if (fields[idx + 1] == "2") idx += 4
            else if (fields[idx + 1] == "5") idx += 2
          }
        }
        if (reset) urlActive = ""
        urlActive = urlActive token
      }
    }
    # 按可见字符映射 SGR，下载出口链接用蓝下划线，其余链接用绿下划线。
    function urlRender(value, output, visible, rest, key, at, size, token, idx, offset, url, inURL) {
      value = urlClean(value, color)
      if (!color) return value
      for (key in urlStyles) delete urlStyles[key]
      for (key in urlStarts) delete urlStarts[key]
      for (key in urlEnds) delete urlEnds[key]
      visible = ""; rest = value
      while (match(rest, esc "\\[[0-9;:]*m")) {
        at = RSTART; size = RLENGTH; token = substr(rest, at, size)
        visible = visible substr(rest, 1, at - 1)
        urlStyles[length(visible) + 1] = urlStyles[length(visible) + 1] token
        rest = substr(rest, at + size)
      }
      visible = visible rest; rest = visible; offset = 0
      while (match(rest, urlPattern)) {
        at = RSTART; size = RLENGTH; url = urlTrim(substr(rest, at, size))
        urlStarts[offset + at] = (substr(visible, 1, offset + at - 1) ~ /下载出口 [^[:space:]]+ · $/ ? "[34;4m" : "[32;4m")
        urlEnds[offset + at + length(url) - 1] = 1
        offset += at + length(url) - 1; rest = substr(visible, offset + 1)
      }
      for (key in exitStarts) delete exitStarts[key]
      for (key in exitEnds) delete exitEnds[key]
      rest = visible; offset = 0
      while (match(rest, /(退出码|退出状态码|[Ee]xit [Cc]ode|命令返回)[[:space:]:=：为]*-?[0-9]+/)) {
        at = RSTART; size = RLENGTH; token = substr(rest, at, size)
        match(token, /-?[0-9]+$/); token = substr(token, RSTART)
        offset += at + size - 1
        exitStarts[offset - length(token) + 1] = (token + 0 == 0 ? "[1;32m" : "[1;31m")
        exitEnds[offset] = 1; rest = substr(visible, offset + 1)
      }
      output = ""; inURL = 0
      for (idx = 1; idx <= length(visible) + 1; idx++) {
        if (idx in urlStyles) {
          token = urlStyles[idx]; output = output token; urlTrack(token)
          if (inURL) output = output esc inURL
        }
        if (idx > length(visible)) break
        if (idx in urlStarts) { inURL = urlStarts[idx]; output = output esc inURL }
        if (!inURL && idx in exitStarts) output = output esc exitStarts[idx]
        output = output substr(visible, idx, 1)
        if (!inURL && idx in exitEnds) output = output esc "[0m" urlActive
        if (idx in urlEnds) { output = output esc "[0m" urlActive; inURL = 0 }
      }
      return output
    }
    BEGIN { esc = sprintf("%c", 27); urlInit(); logPath = ENVIRON["JOBSIM_DISPLAY_LOG"] }
    {
      clean = urlClean($0, 0)
      if (logPath != "" && logPath != "/dev/null") { print clean >> logPath; fflush(logPath) }
      if (color) {
        urlActive = ""
        print urlRender(esc "[" style "m" $0 esc "[0m")
      } else print clean
      fflush()
    }'
}
jobsim_display_color() {
    [[ -t 1 && -z "${NO_COLOR+x}" && -n "${TERM:-}" && "$TERM" != dumb &&
       "${PLAIN_OUTPUT:-0}" != 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]] &&
       ! env | LC_ALL=C grep -qiE '^(SOURCETREE|SOURCE_TREE)'
}
show_endpoint() {
    deploy_notice '0' "$1"
}
deploy_notice() {
    local style="$1" message="$2" color=0
    jobsim_display_color && color=1
    printf '%s\n' "$message" | jobsim_display_text "$color" "$style" "${LOG_FILE:-/dev/null}"
}
# 只在可用的交互终端原地刷新。后台只显示计时并转发阶段输出。
deploy_interactive_output() {
    # 小数秒超时从 Bash 4 开始支持。
    (( BASH_VERSINFO[0] >= 4 )) && [[ -t 0 && -t 1 && -t 2 && "${TERM:-dumb}" != dumb && -z "${NO_COLOR+x}" &&
        "${PLAIN_OUTPUT:-0}" != 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]] &&
        ! env | LC_ALL=C grep -qiE '^(SOURCETREE|SOURCE_TREE)'
}
# 计时与下载共用转圈和清行逻辑，下载管道的标准输出只留给错误检测。
render_deploy_stage() {
    local started="$1" owner="$2" archive="${3:-}" total="${4:-}" frame=0 elapsed bytes
    local line pending="" read_result rendered=0 progress="" detail="" width="" previous="${5:-}" snapshot
    local -a turns=('|' '/' '-' '\')
    trap 'width=""' WINCH
    trap - EXIT ERR
    trap '[[ "$rendered" == 0 ]] || printf "\r\033[K" >&2; exit 0' HUP INT TERM
    while kill -0 "$owner" 2>/dev/null; do
        line=""
        if IFS= read -r -t 0.2 line; then
            line="$pending$line"
            pending=""
            if [[ "${STAGE_LABEL:-}" == '永久更新后端依赖' &&
                  "$line" =~ ^后端依赖｜归档已缓存\ ([0-9]+/[0-9]+)，下载中\ ([0-9]+)\ 字节，已用\ [0-9]+\ 秒$ ]]; then
                progress="已缓存 ${BASH_REMATCH[1]}，下载中 ${BASH_REMATCH[2]} 字节，"
            else
                if (( rendered )); then printf '\r\033[K' >&2; rendered=0; fi
                printf '%s\n' "$line"
                if [[ -n "$archive" ]]; then printf '%s\n' "$line" >&2; fi
                progress=""
                continue
            fi
        else
            read_result=$?
            pending+="$line"
            (( read_result > 128 )) || break
        fi
        if [[ -z "$width" ]]; then
            read -r _ width < <(stty size <&2 2>/dev/null) || width="${COLUMNS:-80}"
            [[ "$width" =~ ^[1-9][0-9]{0,4}$ ]] || width=80
        fi
        if [[ -n "$archive" ]]; then
            # 工具下载会重新获取，不能把上轮残留的部分文件计入本次。
            snapshot="$(stat -c '%s:%y' -- "$archive" 2>/dev/null)" || snapshot=""
            bytes="${snapshot%%:*}"
            if [[ "$snapshot" != "$previous" && "$bytes" =~ ^[0-9]{1,15}$ ]] && (( bytes <= total )); then
                progress="下载 $((bytes*100/total))%，"
            fi
        fi
        elapsed=$((SECONDS-started))
        detail="${progress}已用 $elapsed 秒"
        if (( 2 * ${#detail} + 2 >= width )); then detail="${elapsed}s"; fi
        printf '\r\033[K%s %s' "$detail" "${turns[frame]}" >&2
        frame=$(((frame+1)%4))
        rendered=1
    done
    if (( rendered )); then printf '\r\033[K' >&2; fi
    if [[ -n "$pending" ]]; then
        printf '%s\n' "$pending"
        if [[ -n "$archive" ]]; then printf '%s\n' "$pending" >&2; fi
    fi
}
# 构建保留前台进程和原退出码；输出经同一渲染器显示，避免覆盖日志行。
run_deploy_stage() {
    local label="$1" directory="$2" result=0
    shift 2
    STAGE_STARTED=$SECONDS
    STAGE_LABEL="$label"
    deploy_notice '1;31' "部署阶段｜${label}｜开始"
    if deploy_interactive_output &&
       STAGE_FIFO_DIR="$(mktemp -d "${RUN_DIR:-${TMPDIR:-/tmp}}/.stage-output.XXXXXX")" &&
       mkfifo "$STAGE_FIFO_DIR/output"; then
        render_deploy_stage "$STAGE_STARTED" "$$" < "$STAGE_FIFO_DIR/output" &
        STAGE_TIMER_PID=$!
        (cd -- "$directory" && "$@") > "$STAGE_FIFO_DIR/output" 2>&1 || result=$?
        wait "$STAGE_TIMER_PID" 2>/dev/null || true
        STAGE_TIMER_PID=""
    else
        (cd -- "$directory" && "$@") || result=$?
    fi
    finish_deploy_stage "$result"
    return "$result"
}
stop_stage_timer() {
    if [[ -n "${STAGE_TIMER_PID:-}" ]]; then
        kill -TERM "$STAGE_TIMER_PID" 2>/dev/null || true
        wait "$STAGE_TIMER_PID" 2>/dev/null || true
        STAGE_TIMER_PID=""
    fi
    if [[ -n "${STAGE_FIFO_DIR:-}" ]]; then
        rm -f -- "$STAGE_FIFO_DIR/output"
        rmdir -- "$STAGE_FIFO_DIR"
        STAGE_FIFO_DIR=""
    fi
}
finish_deploy_stage() {
    local result="$1" label="${STAGE_LABEL:-}" elapsed
    stop_stage_timer
    [[ -n "$label" ]] || return 0
    elapsed=$((SECONDS-STAGE_STARTED))
    STAGE_LABEL=""
    if (( result == 0 )); then
        deploy_notice '0;32' "部署阶段｜${label}｜完成，用时 $elapsed 秒"
    else
        deploy_notice '1;31' "部署阶段｜${label}｜退出码 ${result}，用时 $elapsed 秒"
    fi
}
# 恢复只读布局不执行脚本；显式进程环境仍由操作者优先选择。
load_restore_layout() {
    local layout="$STATE/restore-layout.conf" key value format=""
    [[ -e "$layout" ]] || return 0
    [[ -f "$layout" && ! -L "$layout" ]] || { print -u2 '恢复布局须为普通文件。'; return 2; }
    local seen="|" count=0
    while IFS='=' read -r key value; do
        [[ -n "$key" && "$seen" != *"|$key|"* ]] || { print -u2 '恢复布局为空键或重复键。'; return 2; }
        seen+="$key|"; (( count+=1 ))
        case "$key" in
            format) [[ "$value" == 1 ]] || return 2; format=1 ;;
            main_port|journal_port|https_port|role_port|nats_port) [[ "$value" =~ ^[1-9][0-9]{0,4}$ ]] || return 2
                case "$key" in
                    main_port) [[ -n "${JOBS_IM_PG_PORT:-}" ]] || MAIN_PORT="$value" ;;
                    journal_port) [[ -n "${JOBS_IM_JOURNAL_PORT:-}" ]] || JOURNAL_PORT="$value" ;;
                    https_port) [[ -n "${JOBS_IM_HTTPS_PORT:-}" ]] || HTTPS_PORT="$value" ;;
                    role_port) [[ -n "${JOBS_IM_INTERNAL_PORT:-}" ]] || ROLE_PORT="$value" ;;
                    nats_port) [[ -n "${JOBS_IM_NATS_PORT:-}" ]] || NATS_PORT="$value" ;;
                esac ;;
            public_host) [[ "$value" =~ ^[A-Za-z0-9][A-Za-z0-9.-]*$ ]] || return 2; [[ -n "${JOBS_IM_PUBLIC_HOST:-}" ]] || PUBLIC_HOST="$value" ;;
            *) print -u2 '恢复布局含未知字段。'; return 2 ;;
        esac
    done < "$layout"
    [[ "$format" == 1 && $count == 7 ]] || { print -u2 '恢复布局字段不完整。'; return 2; }
}
# 校验显式动作、私密目录、端口与保护范围。
parse_arguments() {
    if (( $# > 0 )) && [[ "$1" != --* ]]; then ACTION="$1"; shift; fi
    while (( $# > 0 )); do
        case "$1" in
            --yes) YES=1; shift ;;
            --no-backup) NO_BACKUP=1; shift ;;
            --state) (( $# >= 2 )) || return 2; STATE="$2"; STATE_EXPLICIT=1; shift 2 ;;
            --mode) (( $# >= 2 )) || return 2; DEPLOY_MODE="$2"; MODE_EXPLICIT=1; shift 2 ;;
            --access) (( $# >= 2 )) || return 2; ACCESS_REQUEST="$2"; shift 2 ;;
            --help) ACTION="help"; shift ;;
            *) print -u2 "未知参数：$1"; return 2 ;;
        esac
    done
    if [[ "$ACTION" == reset-database && "$MODE_EXPLICIT" == 0 ]]; then DEPLOY_MODE=local; fi
    [[ "$DEPLOY_MODE" == local || "$DEPLOY_MODE" == server ]] || return 2
    if [[ -n "$ACCESS_REQUEST" ]]; then
        [[ "$DEPLOY_MODE" == local && ( "$ACCESS_REQUEST" == lan || "$ACCESS_REQUEST" == quick ) ]] || return 2
    fi
    configure_mode_state || return $?
    [[ "$STATE" == /* && "$STATE" != / && "$STATE" != "$HOME" && ! -L "$STATE" ]] || { print -u2 'state须为独立、非符号链接的绝对目录。'; return 2; }
    assert_no_symlink_components "$STATE" || return $?
    MAIN_PORT="${JOBS_IM_PG_PORT:-16543}"; JOURNAL_PORT="${JOBS_IM_JOURNAL_PORT:-16544}"
    HTTPS_PORT="${JOBS_IM_HTTPS_PORT:-9443}"; ROLE_PORT="${JOBS_IM_INTERNAL_PORT:-18101}"
    NATS_PORT="${JOBS_IM_NATS_PORT:-4222}"
    load_restore_layout || return $?
    if [[ "$ACTION" == run && -f "$STATE/Application/restore.pending" ]]; then print -u2 '隔离恢复尚未完成；按原operation继续，当前实例不启动。'; return 2; fi
    BACKUPS="${JOBS_IM_BACKUP_DIR:-$(dirname -- "$STATE")/Backups/$(basename -- "$STATE")}"
    RECOVERY="${JOBS_IM_RECOVERY_DIR:-$(dirname -- "$STATE")/RecoveryKeys/$(basename -- "$STATE")}"
    assert_no_symlink_components "$BACKUPS" || return $?
    assert_no_symlink_components "$RECOVERY" || return $?
    local canonical_home
    STATE="$(realpath -m -- "$STATE")" || return $?
    BACKUPS="$(realpath -m -- "$BACKUPS")" || return $?
    RECOVERY="$(realpath -m -- "$RECOVERY")" || return $?
    canonical_home="$(realpath -m -- "$HOME")" || return $?
    [[ "$STATE" != / && "$STATE" != "$canonical_home" && "$REPO" != "$STATE"/* ]] || { print -u2 'state不能是用户主目录、根或源码祖先。'; return 2; }
    local private_path
    for private_path in "$STATE" "$BACKUPS" "$RECOVERY"; do
        [[ "$private_path" == /* && "$private_path" != / && "$private_path" != "$canonical_home" && "$private_path" != "$REPO" && "$private_path" != "$REPO"/* && ! -L "$private_path" ]] || { print -u2 '实例、归档和恢复钥须为源码外的独立绝对目录。'; return 2; }
    done
    [[ "$STATE" != *"'"* && "$STATE" != *$'\n'* && "$STATE" != *$'\r'* ]] || { print -u2 'state 不接受单引号或换行，避免 PostgreSQL 启动参数歧义。'; return 2; }
    [[ "$BACKUPS" != "$STATE" && "$BACKUPS" != "$STATE"/* && "$RECOVERY" != "$STATE" && "$RECOVERY" != "$STATE"/* && "$RECOVERY" != "$BACKUPS" && "$RECOVERY" != "$BACKUPS"/* && "$BACKUPS" != "$RECOVERY"/* ]] || { print -u2 '数据、加密备份与解密私钥必须在彼此独立的目录。'; return 2; }
    for value in "$MAIN_PORT" "$JOURNAL_PORT" "$HTTPS_PORT" "$ROLE_PORT" "$NATS_PORT"; do
        [[ "$value" =~ ^[1-9][0-9]{0,4}$ ]] && (( value > 1024 && value < 65536 )) || { print -u2 '端口须为1025～65535的整数。'; return 2; }
    done
    ROLE_LAST=$((ROLE_PORT+${#SERVICES[@]}-1))
    (( ROLE_LAST < 65536 )) || { print -u2 '动态角色端口越界。'; return 2; }
    [[ "$NATS_MAX_FILE" =~ ^[1-9][0-9]{0,12}$ && "$NATS_MAX_MEMORY" =~ ^[1-9][0-9]{0,12}$ ]] && (( NATS_MAX_FILE >= 536870912 && NATS_MAX_MEMORY >= 33554432 )) || { print -u2 'NATS资源下限为磁盘512MiB／内存32MiB，可显式调大。'; return 2; }
    NATS_CONFIG="$STATE/Secrets/nats.conf"; NATS_STORE="$STATE/Application/JetStream"
    JOBS_IM_NATS_TOKEN_FILE="${NATS_TOKEN_OVERRIDE:-$STATE/Secrets/nats.token}"
    [[ "$JOBS_IM_NATS_TOKEN_FILE" == "$STATE/Secrets/"* && "$JOBS_IM_NATS_TOKEN_FILE" != *'/../'* && ! -L "$JOBS_IM_NATS_TOKEN_FILE" ]] || { print -u2 'NATS token文件须在本实例Secrets内且不是链接。'; return 2; }
    JOBS_IM_NATS_URL="${NATS_URL_OVERRIDE:-nats://127.0.0.1:$NATS_PORT}"
    [[ "$JOBS_IM_NATS_URL" == "nats://127.0.0.1:$NATS_PORT" ]] || { print -u2 '本入口只管理匹配端口的loopback NATS；不接管外部broker。'; return 2; }
    export JOBS_IM_NATS_URL JOBS_IM_NATS_TOKEN_FILE
    [[ "$PUBLIC_HOST" =~ ^[A-Za-z0-9][A-Za-z0-9.-]*$ ]] || { print -u2 '公开主机须为DNS名或IPv4，不含协议、端口或换行。'; return 2; }
}
# 只读检查本平台所需的既有工具。
find_management_tools() {
    linux_platform_check || return $?
    jobsim_find_pg_tools pg_ctl pg_controldata psql pg_dump pg_restore || return $?
    OPENSSL="${JOBS_IM_OPENSSL:-$(command -v openssl || true)}"
    [[ -x "$OPENSSL" ]] && command -v lsof >/dev/null || { print -u2 '需要既有的 OpenSSL 和 lsof。'; return 2; }
}
# 在登记本轮服务前已持锁。主 Shell 异常退出时只回收这轮启动拥有的资源。
start_startup_guardian() {
    local owner="$$" identity parent="$PPID" parent_identity
    identity="$(LC_ALL=C ps -p "$owner" -o lstart= -o command=)" || return 1
    parent_identity="$(LC_ALL=C ps -p "$parent" -o lstart= -o command=)" || return 1
    [[ -n "$identity" && -n "$parent_identity" ]] || return 1
    (
        trap - EXIT ERR
        trap 'exit 0' TERM
        trap '' HUP INT
        while [[ "$(cat "$STATE/Lock/pid" 2>/dev/null || true)" == "$owner" ]]; do
            if [[ "$(LC_ALL=C ps -p "$owner" -o lstart= -o command= 2>/dev/null || true)" != "$identity" ]]; then
                transaction_owner_exited "$owner" || exit 0
                [[ "$(transaction_lock_identity)" == "$LOCK_IDENTITY" ]] || exit 0
                command -v flock >/dev/null 2>&1 && exec 9<"$STATE/Lock/pid" || exit 0
                flock -w 1 9 || exit 0
                [[ "$(transaction_lock_identity)" == "$LOCK_IDENTITY" &&
                   "$(cat "$STATE/Lock/pid" 2>/dev/null || true)" == "$owner" ]] || exit 0
                RUN_ACTIVE=1
                CLEANING=0
                cleanup 143
                exit 0
            fi
            if [[ "$(LC_ALL=C ps -p "$parent" -o lstart= -o command= 2>/dev/null || true)" != "$parent_identity" ]]; then
                kill -TERM "$owner" 2>/dev/null || true
            fi
            sleep 0.5
        done
    ) </dev/null &
    STARTUP_GUARD_PID=$!
    STARTUP_GUARD_IDENTITY="$(LC_ALL=C ps -p "$STARTUP_GUARD_PID" -o lstart= -o command= 2>/dev/null || true)"
}
stop_startup_guardian() {
    local pid="${STARTUP_GUARD_PID:-}"
    [[ -n "$pid" ]] || return 0
    if [[ -n "${STARTUP_GUARD_IDENTITY:-}" &&
          "$(LC_ALL=C ps -p "$pid" -o lstart= -o command= 2>/dev/null || true)" == "$STARTUP_GUARD_IDENTITY" &&
          "$(ps -p "$pid" -o ppid= 2>/dev/null | tr -d ' ')" == "$$" ]]; then
        kill -TERM "$pid" 2>/dev/null || true
        wait "$pid" 2>/dev/null || true
    fi
    STARTUP_GUARD_PID=""
}
start_parent_guardian() {
    local parent="$$" parent_start="$(LC_ALL=C ps -p "$$" -o lstart=)" original_server="$(cat "$STATE/Processes/server.pid")" original_start="$(cat "$STATE/Processes/server.start")" original_nats="$(cat "$STATE/Processes/nats.pid")"
    (
        trap - EXIT ERR INT TERM HUP
        while [[ "$(LC_ALL=C ps -p "$parent" -o lstart= 2>/dev/null || true)" == "$parent_start" ]]; do sleep 1; done
        # 事务仍持启动锁时由启动守护回收，防止交接中并发清理。
        [[ "$(cat "$STATE/Lock/pid" 2>/dev/null || true)" != "$parent" ]] || exit 0
        [[ "$(cat "$STATE/Processes/server.pid" 2>/dev/null)" == "$original_server" && "$(cat "$STATE/Processes/server.start" 2>/dev/null)" == "$original_start" && "$(cat "$STATE/Processes/nats.pid" 2>/dev/null)" == "$original_nats" ]] || exit 0
        LOCK_HELD=0; CLEANING=0; cleanup 143; exit 143
    ) &
    GUARDIAN_PID=$!; GUARDIAN_START="$(LC_ALL=C ps -p "$GUARDIAN_PID" -o lstart=)"
}
stop_parent_guardian() {
    if [[ -n "${GUARDIAN_PID:-}" && "$(LC_ALL=C ps -p "$GUARDIAN_PID" -o lstart= 2>/dev/null || true)" == "${GUARDIAN_START:-}" && "$(ps -p "$GUARDIAN_PID" -o ppid= 2>/dev/null | tr -d ' ')" == "$$" ]]; then kill -TERM "$GUARDIAN_PID" 2>/dev/null; wait "$GUARDIAN_PID" 2>/dev/null || true; fi
}

find_tools() {
    [[ "$(uname -s)" == Linux ]] || { print -u2 '此入口仅支持Linux，不代表本机已完成Linux验收。'; return 2; }
    [[ "${BASH_VERSINFO[0]}" -ge 4 ]] || { print -u2 '需要Bash4或更高。'; return 2; }
    GO_TOOL="${JOBS_IM_GO:-$(command -v go || true)}"
    jobsim_find_pg_tools initdb pg_ctl pg_controldata psql pg_dump pg_restore || return $?
    OPENSSL="${JOBS_IM_OPENSSL:-$(command -v openssl || true)}"
    [[ -x "$GO_TOOL" ]] || { print -u2 '需要满足后端 go.mod 的 Go，可用 JOBS_IM_GO 指定。'; return 2; }
    [[ -x "$OPENSSL" ]] && command -v curl >/dev/null && command -v npm >/dev/null && command -v node >/dev/null && command -v lsof >/dev/null || { print -u2 '缺OpenSSL、curl、Node/npm或lsof。'; return 2; }
    [[ "$(id -u)" != 0 ]] || { print -u2 'PostgreSQL 要求以普通专用用户运行。'; return 2; }
    "$GO_TOOL" version
    "$PG_BIN/pg_ctl" --version
    "$OPENSSL" version
    node --version
    find_nats
}
# 只发现已安装的NATS；不sudo、不调用包管理器、不远程安装。
find_nats() {
    NATS_BIN="${JOBS_IM_NATS_BIN:-$(command -v nats-server || true)}"
    [[ "$NATS_BIN" != *'://'* && "$NATS_BIN" != *$'\n'* && "$NATS_BIN" != *$'\r'* ]] || { print -u2 'NATS工具须为本地可执行路径；无效输入不回显。'; return 2; }
    [[ -n "$NATS_BIN" && -x "$NATS_BIN" ]] || { print -u2 "缺nats-server：检查位置=${NATS_BIN:-PATH}；用JOBS_IM_NATS_BIN指定已有文件，不自动安装。"; return 2; }
    NATS_BIN="$(realpath -- "$NATS_BIN")"; NC="$(command -v nc || true)"
    [[ -x "$NC" ]] || { print -u2 '缺nc，无法做有界NATS认证检查。'; return 2; }
    "$NATS_BIN" --version
}
# 旧根仍在时，仅接受父仓把原 JobsIM 子模块移到同名分组下的基础版。
relocation_source_allowed() {
    local former="$1" parent marker modules link
    [[ "$former" == /* && ! -L "$former" ]] || return 1
    [[ -e "$former" ]] || return 0
    [[ -d "$former" && -O "$former" && "$former" == */JobsIM &&
       "$REPO" == "$former/JobsIM@1" && ! -L "$REPO" && -O "$REPO" ]] || return 1
    for marker in .git .jobsim-local 项目代码 部署 .需求 代码 需求; do
        [[ ! -e "$former/$marker" && ! -L "$former/$marker" ]] || return 1
    done
    parent="${former%/*}"; modules="$parent/.gitmodules"
    [[ -f "$modules" && ! -L "$modules" && -O "$modules" ]] && command -v git >/dev/null || return 1
    [[ "$(git -C "$REPO" rev-parse --show-toplevel)" == "$REPO" &&
       "$(git -C "$REPO" rev-parse --show-superproject-working-tree)" == "$parent" &&
       "$(git -C "$REPO" symbolic-ref -q HEAD)" == refs/heads/main &&
       "$(git config --file "$modules" --get submodule.JobsIM.path)" == JobsIM/JobsIM@1 &&
       "$(git config --file "$modules" --get submodule.JobsIM.branch)" == main ]] || return 1
    link="$(git -C "$parent" ls-files --stage -- JobsIM/JobsIM@1)" || return 1
    [[ "$link" == "160000 "*$' 0\tJobsIM/JobsIM@1' ]] || return 1
    # 仅凭目录布局和复制的引用不能证明原实例归属。
    [[ ! -e "$STATE/.Deployment/undeploy" && ! -L "$STATE/.Deployment/undeploy" &&
       -O "$STATE/Application/instance.json" && ! -L "$STATE/Application" ]] || return 1
    resource_ledger_validate || return 1
    [[ "$(sed -n 's/^deployment=//p' "$STATE/.Deployment/resources.v1")" == "$REF_DEPLOYMENT" &&
       "$(awk -F '\t' '$4=="owner" && $2=="file"{print $3}' "$STATE/.Deployment/resources.tsv")" == "$(resource_identity "$STATE/owner")" ]]
}
# 拒绝其他项目或无收据的非空实例。
assert_owner() {
    RELOCATE_OWNER=0; RELOCATE_FROM=""
    if [[ -n "${REF_ID:-}" && "$STATE" == "$DEFAULT_INSTANCE_STATE" ]]; then
        [[ -f "$STATE/Application/instance.json" && ! -L "$STATE/Application/instance.json" ]] || { print -u2 '本机引用对应的原实例缺失，保留引用，不生成替代身份。'; return 2; }
        local bound
        bound="$(sed -n 's/.*"deploymentId":[[:space:]]*"\([^"]*\)".*/\1/p' "$STATE/Application/instance.json")"
        [[ "$bound" == "$REF_DEPLOYMENT" ]] || { print -u2 '本机引用与原部署身份不同，拒绝操作。'; return 2; }
    fi
    if [[ -e "$STATE/owner" || -L "$STATE/owner" ]]; then
        [[ -f "$STATE/owner" && ! -L "$STATE/owner" && -O "$STATE/owner" && "$(sed -n '2p' "$STATE/owner")" == "$(id -u)" ]] || { print -u2 '实例收据用户或文件归属不匹配，拒绝操作。'; return 2; }
        local former
        former="$(sed -n '1p' "$STATE/owner")"
        if [[ "$former" != "$REPO" ]]; then
            [[ -n "${REF_ID:-}" && "$STATE" == "$DEFAULT_INSTANCE_STATE" &&
               "${STATE_EXPLICIT:-0}" == 0 ]] && relocation_source_allowed "$former" || {
                print -u2 '原工作树仍在或搬迁凭据不匹配，拒绝接管。请核对分期目录、分支和本机实例引用。'
                return 2
            }
            RELOCATE_FROM="$former"
            RELOCATE_OWNER=1
            print '检测到工作树移动；只读动作保留原收据，确认运行／停止后接续原实例。'
        fi
    elif [[ -d "$STATE" && -n "$(ls -A "$STATE")" ]]; then
        print -u2 '既有非空state没有归属收据，拒绝接管。'; return 2
    fi
}
# 本机引用只存公开实例ID；随工作树移动，Git克隆仍各自初始化。
read_instance_reference() {
    REF_ID=""; REF_DEPLOYMENT=""; RELOCATE_OWNER=0
    REF_DIR="$REPO/.jobsim-local"; REF_FILE="$REF_DIR/${REFERENCE_NAME:-instance.ref}"
    [[ -e "$REF_DIR" || -L "$REF_DIR" ]] || return 0
    [[ -d "$REF_DIR" && ! -L "$REF_DIR" && -O "$REF_DIR" ]] || { print -u2 '本机实例引用目录归属不明，拒绝使用。'; return 2; }
    [[ "$(stat -c %a "$REF_DIR")" == 700 ]] || { print -u2 '本机实例引用目录须为私有目录。'; return 2; }
    [[ -e "$REF_FILE" || -L "$REF_FILE" ]] || return 0
    [[ -f "$REF_FILE" && ! -L "$REF_FILE" && -O "$REF_FILE" ]] || { print -u2 '本机实例引用必须是本人普通文件。'; return 2; }
    [[ "$(stat -c %a "$REF_DIR")" == 700 && "$(stat -c %a "$REF_FILE")" == 600 ]] || { print -u2 '本机实例引用须为私有目录及文件。'; return 2; }
    local format uid extra
    format="$(sed -n '1p' "$REF_FILE")"; REF_ID="$(sed -n '2p' "$REF_FILE")"
    REF_DEPLOYMENT="$(sed -n '3p' "$REF_FILE")"; uid="$(sed -n '4p' "$REF_FILE")"
    extra="$(sed -n '5,$p' "$REF_FILE")"
    [[ "$format" == JobsIM-instance-ref-v1 && "$uid" == "$(id -u)" && -z "$extra" && "$REF_ID" =~ ^[0-9a-f]{16}$ && "$REF_DEPLOYMENT" =~ ^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$ ]] || { print -u2 '本机实例引用格式或用户不匹配，保留原件。'; return 2; }
    REPO_ID="$REF_ID"
}
# 只在获得锁和操作确认后转移路径收据；绝不改变实例或CA。
apply_owner_relocation() {
    (( RELOCATE_OWNER == 1 )) || return 0
    [[ "$LOCK_HELD" == 1 && -n "${LOCK_IDENTITY:-}" && "$(transaction_lock_identity)" == "$LOCK_IDENTITY" &&
       "$(cat -- "$STATE/Lock/pid")" == "$$" ]] || { print -u2 '缺实例锁，拒绝转移路径收据。'; return 2; }
    local expected="$RELOCATE_FROM" instance="$REF_ID" deployment="$REF_DEPLOYMENT" backup next
    read_instance_reference || return $?
    [[ "$instance" == "$REF_ID" && "$deployment" == "$REF_DEPLOYMENT" ]] || return 2
    assert_owner || return $?
    [[ "$RELOCATE_OWNER" == 1 && "$RELOCATE_FROM" == "$expected" ]] || return 2
    resource_ledger_validate || return $?
    local former_owner_identity
    former_owner_identity="$(resource_identity "$STATE/owner")" || return 2
    # 留存旧 inode，登记更新失败时可连同原文件身份一起恢复。
    backup="$(mktemp -d "$STATE/.Deployment/owner-relocation.XXXXXX")" || return $?
    ln -- "$STATE/owner" "$backup/owner" || return $?
    next="$backup/next"
    printf '%s\n%s\n' "$REPO" "$(id -u)" > "$next" || return $?
    [[ "$backup/owner" -ef "$STATE/owner" && "$(transaction_lock_identity)" == "$LOCK_IDENTITY" &&
       "$(cat -- "$STATE/Lock/pid")" == "$$" ]] || return 2
    mv -- "$next" "$STATE/owner" || return $?
    if ! record_replacement owner "$former_owner_identity"; then
        mv -- "$backup/owner" "$STATE/owner" || print -u2 "归属回退失败，请保留现场：$backup"
        return 2
    fi
    RELOCATE_OWNER=0
    print '已保留旧归属凭据并接续原实例；部署身份、CA及数据未改变。'
}
# 默认实例的公开引用不包含密钥，也不写入分发版本。
write_instance_reference() {
    [[ "$STATE" == "$DEFAULT_INSTANCE_STATE" ]] || return 0
    local deployment="$1" next
    [[ -z "$REF_DEPLOYMENT" || "$REF_DEPLOYMENT" == "$deployment" ]] || { print -u2 '本机引用与服务端部署身份不同，拒绝替换。'; return 2; }
    [[ ! -L "$REF_DIR" ]] || return 2
    mkdir -p -- "$REF_DIR"
    [[ -d "$REF_DIR" && -O "$REF_DIR" ]] || return 2
    next="$(mktemp "$REF_DIR/.instance-ref.XXXXXX")"
    printf 'JobsIM-instance-ref-v1\n%s\n%s\n%s\n' "$REPO_ID" "$deployment" "$(id -u)" > "$next"
    mv -- "$next" "$REF_FILE"
}
# 展示前台终端生命周期。
terminal_notice() {
    deploy_notice '1;31' '关闭此运行终端，服务将结束'
}
# 展示变更范围并确认，显式自动化授权除外。
confirm_action() {
    jobs_intro_text "JobsIM Linux · $ACTION"
    jobs_intro_text "实例：$STATE"
    jobs_intro_text "HTTPS=${HTTPS_PORT}；业务 PostgreSQL=${MAIN_PORT}；独立日志 PostgreSQL=${JOURNAL_PORT}；内部角色=${ROLE_PORT}～$ROLE_LAST"
    jobs_intro_text '只操作此收据匹配实例；不安装全局工具、不清理数据、不修改系统CA。备份会暂停本实例，完成后保持停止。'
    if (( YES == 0 )); then
        [[ -t 0 ]] || { print -u2 '非交互执行须显式传--yes；check/plan不需确认。'; return 2; }
        local answer
        while true; do
            if [[ "${1:-0}" == 1 ]]; then
                jobs_config_read '按回车继续，Ctrl+C 取消。' || return $?
                answer="$JOBS_CONFIG_ANSWER"
            else
                jobs_prompt_print '按回车继续，Ctrl+C 取消。' >&2
                IFS= read -r answer || return 130
            fi
            [[ -z "$answer" ]] && break
        done
    fi
}
# 确认后创建仅本实例的私有状态结构。
prepare_state() {
    assert_owner || return $?
    [[ -d "$STATE/.Deployment" ]] || capture_resource_origin || return $?
    mkdir -p "$STATE" "$STATE/Processes" "$STATE/Logs" "$STATE/Secrets" "$STATE/TLS" "$STATE/Application" "$STATE/Bin" "$STATE/Sockets/Main" "$STATE/Sockets/Journal" || return $?
    [[ -f "$STATE/owner" ]] || printf '%s\n%s\n' "$REPO" "$(id -u)" > "$STATE/owner" || return $?
    chmod 700 "$STATE" "$STATE/Secrets" "$STATE/TLS"
}
# 老版和新版共用私有的单文件锁收据；用目录、文件 inode 识别并发替换。
transaction_lock_identity() (
    local directory="$STATE/Lock" receipt="$STATE/Lock/pid"
    [[ -d "$directory" && ! -L "$directory" && -O "$directory" &&
       -f "$receipt" && ! -L "$receipt" && -O "$receipt" ]] || return 1
    shopt -s dotglob nullglob
    local -a entries=("$directory"/*)
    [[ ${#entries[@]} == 1 && "$(stat -c %a -- "$directory")" == 700 &&
       "$(stat -c %h -- "$receipt")" == 1 && "$(stat -c %a -- "$receipt")" == 600 ]] || return 1
    stat -c '%d:%i:%u' -- "$directory" "$receipt"
)
# ps 在 PID 不存在时无输出且返回 1；其它查询错误不能作为恢复依据。
transaction_owner_exited() {
    local owner="$1" process_state code=0
    [[ "$owner" =~ ^[1-9][0-9]{0,6}$ ]] || return 1
    process_state="$(LC_ALL=C /bin/ps -p "$owner" -o stat= 2>&1)" || code=$?
    [[ "$code" == 1 && -z "$process_state" ]] || [[ "$code" == 0 && "$process_state" == Z* ]]
}
# 仅在原点账本吻合且旧 PID 退出时清理孤锁；恢复者和守护共享 util-linux 锁。
recover_abandoned_lock() (
    local receipt="$STATE/Lock/pid" identity owner
    identity="$(transaction_lock_identity)" || return 1
    owner="$(cat -- "$receipt")" || return 1
    transaction_owner_exited "$owner" || return 1
    [[ -f "$STATE/owner" ]] && assert_owner && resource_ledger_validate || return 1
    command -v flock >/dev/null 2>&1 && exec 9<"$receipt" || return 1
    flock -w 1 9 || return 1
    [[ "$(transaction_lock_identity)" == "$identity" && "$(cat -- "$receipt")" == "$owner" ]] &&
        transaction_owner_exited "$owner" || return 1
    rm -- "$receipt" && rmdir -- "$STATE/Lock" || return 1
    deploy_notice '0' "已恢复原进程 $owner 退出后留下的 JobsIM 实例事务锁。"
)
# 以 mkdir 原子取得锁，既有活锁与未知对象保留原状。
acquire_lock() {
    if ! mkdir -- "$STATE/Lock" 2>/dev/null; then
        if ! recover_abandoned_lock || ! mkdir -- "$STATE/Lock" 2>/dev/null; then
            print -u2 'JobsIM 实例事务锁仍被占用或归属无法核验，请核对 Lock/pid。'
            return 2
        fi
    fi
    if ! printf '%s\n' "$$" > "$STATE/Lock/pid"; then
        rmdir -- "$STATE/Lock" 2>/dev/null || true
        return 2
    fi
    LOCK_IDENTITY="$(transaction_lock_identity)" || return 2
    LOCK_HELD=1
}
# 仅释放本轮中登记过 inode 和 PID 的锁。
release_lock() {
    (( LOCK_HELD == 1 )) || return 0
    [[ "$(transaction_lock_identity)" == "${LOCK_IDENTITY:-}" && -n "${LOCK_IDENTITY:-}" &&
       "$(cat -- "$STATE/Lock/pid")" == "$$" ]] || return 2
    rm -- "$STATE/Lock/pid" && rmdir -- "$STATE/Lock" || return $?
    LOCK_HELD=0
    LOCK_IDENTITY=''
}
# 核验后端PID、启动时刻与原可执行路径。
process_matches() {
    [[ -f "$STATE/Processes/server.pid" && -f "$STATE/Processes/server.start" ]] || return 1
    local pid="$(cat "$STATE/Processes/server.pid")" start command
    [[ "$pid" =~ ^[0-9]+$ ]] || return 1
    start="$(LC_ALL=C ps -p "$pid" -o lstart= 2>/dev/null || true)"
    [[ -n "$start" && "$start" == "$(cat "$STATE/Processes/server.start")" ]] || return 1
    command="$(ps -ww -p "$pid" -o command=)"
    [[ "$command" == *"$STATE/Bin/JobsIMd"* && "$command" == *"$STATE/Application"* ]]
}
# 优雅结束本实例后端，身份不明或超时保留。
stop_backend() {
    if process_matches; then
        local pid="$(cat "$STATE/Processes/server.pid")"
        kill -TERM "$pid" || return $?
        local count=0
        while kill -0 "$pid" 2>/dev/null && (( count < 70 )); do sleep 0.1; (( count+=1 )); done
        if kill -0 "$pid" 2>/dev/null; then print -u2 '服务未按时退出，保留数据和进程，拒绝强杀。'; return 2; fi
    elif [[ -f "$STATE/Processes/server.pid" ]]; then
        local pid="$(cat "$STATE/Processes/server.pid")"
        if [[ "$pid" =~ ^[0-9]+$ ]] && kill -0 "$pid" 2>/dev/null; then print -u2 'PID存在但启动身份不匹配，不停止陌生进程。'; return 2; fi
    fi
    if lsof -nP -iTCP:"$HTTPS_PORT" -sTCP:LISTEN >/dev/null 2>&1; then print -u2 '应用端口仍有监听，未证明应用退出；保留broker与数据库。'; return 2; fi
}
# 校验本入口NATS的PID、启动时刻、原工具、配置及摘要；不按名称或端口认领。
nats_process_matches() {
    local name
    for name in pid start binary binary.sha256 config.sha256; do [[ -f "$STATE/Processes/nats.$name" && ! -L "$STATE/Processes/nats.$name" ]] || return 1; done
    local broker_pid="$(cat "$STATE/Processes/nats.pid")" binary="$(cat "$STATE/Processes/nats.binary")" started command
    [[ "$broker_pid" =~ ^[1-9][0-9]*$ && -f "$binary" && ! -L "$binary" && -f "$NATS_CONFIG" && ! -L "$NATS_CONFIG" ]] || return 1
    started="$(LC_ALL=C ps -p "$broker_pid" -o lstart= 2>/dev/null || true)"
    [[ -n "$started" && "$started" == "$(cat "$STATE/Processes/nats.start")" ]] || return 1
    [[ "$(sha256sum "$binary" | cut -d' ' -f1)" == "$(cat "$STATE/Processes/nats.binary.sha256")" && "$(sha256sum "$NATS_CONFIG" | cut -d' ' -f1)" == "$(cat "$STATE/Processes/nats.config.sha256")" ]] || return 1
    command="$(ps -ww -p "$broker_pid" -o command=)"
    [[ "$command" == "$binary -c $NATS_CONFIG" ]]
}
# 应用停止后才优雅停止本入口broker；未知身份或超时保留，不强杀。
stop_nats() {
    if nats_process_matches; then
        local broker_pid="$(cat "$STATE/Processes/nats.pid")" count=0
        kill -TERM "$broker_pid" || return $?
        while kill -0 "$broker_pid" 2>/dev/null && (( count < 100 )); do sleep 0.1; (( count+=1 )); done
        if kill -0 "$broker_pid" 2>/dev/null; then print -u2 '本实例NATS未退出；保留JetStream及进程，不强杀。'; return 2; fi
    elif [[ -f "$STATE/Processes/nats.pid" ]]; then
        local broker_pid="$(cat "$STATE/Processes/nats.pid")"
        if [[ "$broker_pid" =~ ^[1-9][0-9]*$ ]] && kill -0 "$broker_pid" 2>/dev/null; then print -u2 'NATS PID存在但身份/配置不匹配，不停止。'; return 2; fi
    fi
}
# 将路径编码到NATS字符串；凭据只经私有文件，不进入argv或日志。
nats_quoted() {
    local value="$1"; value="${value//\\/\\\\}"; value="${value//\"/\\\"}"; printf '%s' "$value"
}
# 在确认后的本实例内准备token与配置；既有数据缺钥或配置漂移拒绝覆盖。
prepare_nats() {
    [[ ! -L "$NATS_STORE" && ! -L "$NATS_CONFIG" && "$(dirname -- "$JOBS_IM_NATS_TOKEN_FILE")" == "$STATE/Secrets" ]] || { print -u2 'NATS状态/配置/密钥路径不合格。'; return 2; }
    if [[ ! -f "$JOBS_IM_NATS_TOKEN_FILE" ]]; then
        [[ ! -e "$NATS_CONFIG" && ! -e "$NATS_STORE" ]] || { print -u2 '既有JetStream或配置缺token，不生成替代密钥。'; return 2; }
        "$OPENSSL" rand -hex 32 > "$JOBS_IM_NATS_TOKEN_FILE"
    fi
    [[ ! -L "$JOBS_IM_NATS_TOKEN_FILE" && "$(stat -c '%a' "$JOBS_IM_NATS_TOKEN_FILE")" == 600 && "$(stat -c '%u' "$JOBS_IM_NATS_TOKEN_FILE")" == "$(id -u)" ]] || { print -u2 'NATS token须为当前用户0600普通文件。'; return 2; }
    local token="$(cat "$JOBS_IM_NATS_TOKEN_FILE")" quoted_store quoted_pid temporary="$STATE/Secrets/.nats-config-$$"
    [[ "$token" =~ ^[0-9a-f]{64}$ ]] || { print -u2 'NATS token格式无效；不输出或替换原秘密。'; return 2; }
    quoted_store="$(nats_quoted "$NATS_STORE")"; quoted_pid="$(nats_quoted "$STATE/Processes/nats.runtime.pid")"
    printf 'listen: "127.0.0.1:%s"\npid_file: "%s"\nauthorization { token: "%s" }\njetstream { store_dir: "%s", max_file_store: %s, max_memory_store: %s }\n' "$NATS_PORT" "$quoted_pid" "$token" "$quoted_store" "$NATS_MAX_FILE" "$NATS_MAX_MEMORY" > "$temporary"
    unset token
    if [[ -e "$NATS_CONFIG" ]]; then
        if ! cmp -s "$temporary" "$NATS_CONFIG"; then rm -- "$temporary"; print -u2 '既有NATS配置与所选参数不一致；保留原件，需受控变更。'; return 2; fi
        rm -- "$temporary"
    else mv -- "$temporary" "$NATS_CONFIG"; fi
    chmod 600 "$NATS_CONFIG"
    mkdir -p "$NATS_STORE"; chmod 700 "$NATS_STORE"
    "$NATS_BIN" -t -c "$NATS_CONFIG" > "$STATE/Logs/nats-config-check.log" 2>&1 || { print -u2 'NATS私有配置校验失败；错误日志仅留本实例私有目录。'; return 2; }
}
# 用token经标准输入做PING；认证内容不进入nc参数或输出。
nats_ready() {
    local token="$(cat "$JOBS_IM_NATS_TOKEN_FILE")" response
    response="$(printf 'CONNECT {"auth_token":"%s","verbose":true}\r\nPING\r\n' "$token" | "$NC" -w 1 127.0.0.1 "$NATS_PORT" 2>/dev/null)" || true
    unset token
    [[ "$response" == *PONG* && "$response" == *'"jetstream":true'* && "$response" != *'-ERR'* ]]
}
# 启动受管broker并在任何业务启动前验证认证就绪。
start_nats() {
    prepare_nats
    "$NATS_BIN" -c "$NATS_CONFIG" > "$STATE/Logs/nats.log" 2>&1 &
    local broker_pid=$! count=0
    print "$broker_pid" > "$STATE/Processes/nats.pid"
    LC_ALL=C ps -p "$broker_pid" -o lstart= > "$STATE/Processes/nats.start"
    print -r -- "$NATS_BIN" > "$STATE/Processes/nats.binary"
    sha256sum "$NATS_BIN" | cut -d' ' -f1 > "$STATE/Processes/nats.binary.sha256"
    sha256sum "$NATS_CONFIG" | cut -d' ' -f1 > "$STATE/Processes/nats.config.sha256"
    while (( count < 20 )); do
        if nats_process_matches && nats_ready; then return 0; fi
        kill -0 "$broker_pid" 2>/dev/null || break
        sleep 0.2; (( count+=1 ))
    done
    print -u2 'NATS认证未就绪，拒绝启动应用；保留数据与私有日志。'; return 2
}
# 记录冷态broker归档范围；从未启用时明确为空，不把PG导出写成broker备份。
write_nats_backup_manifest() {
    local destination="$1"
    if [[ -d "$NATS_STORE" && -f "$NATS_CONFIG" && -f "$JOBS_IM_NATS_TOKEN_FILE" ]]; then
        [[ -f "$STATE/Processes/nats.pid" && -f "$STATE/Processes/nats.config.sha256" ]] || { print -u2 'NATS原归属收据缺失，不能证明broker已停，保留原件。'; return 2; }
        local original_pid="$(cat "$STATE/Processes/nats.pid")"
        [[ "$original_pid" =~ ^[1-9][0-9]*$ ]] && ! kill -0 "$original_pid" 2>/dev/null || { print -u2 'NATS原PID未证实退出，拒绝冷态归档。'; return 2; }
        [[ "$(sha256sum "$NATS_CONFIG" | cut -d' ' -f1)" == "$(cat "$STATE/Processes/nats.config.sha256")" ]] || { print -u2 'NATS配置偏离原收据，保留并拒绝标完整。'; return 2; }
        printf 'component=NATS JetStream\nstate=stopped-before-archive\nstore=Application/JetStream\nconfig=Secrets/nats.conf\ntoken=Secrets/%s\nrestore=offline verification required; not tested by archive listing\n' "$(basename -- "$JOBS_IM_NATS_TOKEN_FILE")" > "$destination"
    elif [[ -e "$NATS_STORE" || -e "$NATS_CONFIG" ]]; then print -u2 'NATS备份范围材料不完整，拒绝标完整归档。'; return 2
    else printf 'component=NATS JetStream\nstate=never-initialized\nstoreIncluded=false\n' > "$destination"; fi
}
# 读取物理PostgreSQL集群标识。
cluster_identity() { "$PG_BIN/pg_controldata" "$1" | awk -F: '/Database system identifier/{gsub(/ /,"",$2);print $2}'; }
# 核对当前数据目录与原集群收据。
check_cluster() {
    local name="$1" data="$2"
    [[ -f "$data/PG_VERSION" ]] || return 1
    [[ -f "$STATE/Processes/$name.cluster" && "$(cluster_identity "$data")" == "$(cat "$STATE/Processes/$name.cluster")" ]] || { print -u2 "$name 集群身份不符，拒绝控制。"; return 2; }
}
# 仅停止收据匹配的本实例数据库。
stop_clusters() {
    local name data
    for name in Journal Main; do
        data="$STATE/${name}Database"
        if [[ -f "$data/PG_VERSION" ]]; then
            check_cluster "$name" "$data" || return $?
            if "$PG_BIN/pg_ctl" -D "$data" status >/dev/null 2>&1; then "$PG_BIN/pg_ctl" -D "$data" -m fast -w -t 30 stop || return $?; fi
        fi
    done
}
# 检查所有动态角色及依赖端口，不接管占用者。
check_ports() {
    local -a ports; ports=("$HTTPS_PORT" "$MAIN_PORT" "$JOURNAL_PORT" "$NATS_PORT")
    local i port
    for (( i=0; i<${#SERVICES[@]}; i++ )); do ports+=("$((ROLE_PORT+i))"); done
    local -a unique_ports; mapfile -t unique_ports < <(printf '%s\n' "${ports[@]}" | sort -u)
    [[ "${#ports}" == "${#unique_ports}" ]] || { print -u2 '端口配置重复。'; return 2; }
    for port in "${ports[@]}"; do
        if lsof -nP -iTCP:"$port" -sTCP:LISTEN >/dev/null 2>&1; then print -u2 "端口${port}已被占用，不接管。"; return 2; fi
    done
}
# 仅向当前PG子进程传递操作员凭据。
pg_operator() {
    local port="$1" database="$2"; shift 2
    PGPASSWORD="$(cat "$STATE/Secrets/operator.password")" "$PG_BIN/psql" -X -v ON_ERROR_STOP=1 -h 127.0.0.1 -p "$port" -U jobsim_operator -d "$database" "$@"
}
# 准备并验真业务与独立journal集群。
prepare_clusters() {
    RUN_ACTIVE=1
    local name port data
    if [[ ! -f "$STATE/Secrets/operator.password" ]]; then
        [[ ! -f "$STATE/MainDatabase/PG_VERSION" && ! -f "$STATE/JournalDatabase/PG_VERSION" ]] || { print -u2 '数据库已存在但操作密钥缺失，拒绝重置。'; return 2; }
        "$OPENSSL" rand -hex 32 > "$STATE/Secrets/operator.password" || return $?
    fi
    for name in Main Journal; do
        data="$STATE/${name}Database"; port="$MAIN_PORT"; [[ "$name" == Main ]] || port="$JOURNAL_PORT"
        if [[ ! -f "$data/PG_VERSION" ]]; then
            "$PG_BIN/initdb" -D "$data" -U jobsim_operator --pwfile="$STATE/Secrets/operator.password" --auth-local=trust --auth-host=scram-sha-256 --encoding=UTF8 --locale=C > "$STATE/Logs/init-$name.log" || return $?
            record_resource_if_managed "${data##*/}" || return $?
            cluster_identity "$data" > "$STATE/Processes/$name.cluster" || return $?
        fi
        check_cluster "$name" "$data" || return $?
        if ! "$PG_BIN/pg_ctl" -D "$data" status >/dev/null 2>&1; then
            "$PG_BIN/pg_ctl" -D "$data" -l "$STATE/Logs/pg-$name.log" -w -t 30 -o "-p $port -h 127.0.0.1 -k '' -c max_connections=80 -c shared_buffers=128MB -c fsync=on -c full_page_writes=on -c synchronous_commit=on" start || return $?
        fi
    done
    RUN_ACTIVE=1
}
# 按当前源码创建所属域库及最小用户。
prepare_databases() {
    local role password exists
    local -a all_roles; all_roles=("${ROLES[@]}" journal)
    for role in "${all_roles[@]}"; do
        local port="$MAIN_PORT"; [[ "$role" != journal ]] || port="$JOURNAL_PORT"
        if [[ ! -f "$STATE/Secrets/$role.password" ]]; then
            exists="$(pg_operator "$port" postgres -Atc "SELECT 1 FROM pg_roles WHERE rolname='jobsim_$role'")"
            [[ -z "$exists" ]] || { print -u2 "${role}密钥缺失，不重置既有角色。"; return 2; }
            "$OPENSSL" rand -hex 32 > "$STATE/Secrets/$role.password"
        fi
        password="$(cat "$STATE/Secrets/$role.password")"
        exists="$(pg_operator "$port" postgres -Atc "SELECT 1 FROM pg_roles WHERE rolname='jobsim_$role'")"
        if [[ -z "$exists" ]]; then pg_operator "$port" postgres -q -c "CREATE ROLE jobsim_$role LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE PASSWORD '$password'"; fi
        exists="$(pg_operator "$port" postgres -Atc "SELECT 1 FROM pg_database WHERE datname='jobsim_$role'")"
        if [[ -z "$exists" ]]; then pg_operator "$port" postgres -q -c "CREATE DATABASE jobsim_$role OWNER jobsim_$role"; fi
        pg_operator "$port" "jobsim_$role" -q -c "GRANT EXECUTE ON FUNCTION pg_control_system() TO jobsim_$role"
        export "JOBS_IM_${role^^}_DATABASE_URL=postgresql://jobsim_$role:$password@127.0.0.1:$port/jobsim_$role?sslmode=disable"
    done
    JOBS_IM_DATABASE_URL="$JOBS_IM_IDENTITY_DATABASE_URL"; export JOBS_IM_DATABASE_URL
    # Governance schema stays in the identity database covered by identity.dump.
    JOBS_IM_GOVERNANCE_DATABASE_URL="$JOBS_IM_IDENTITY_DATABASE_URL"; export JOBS_IM_GOVERNANCE_DATABASE_URL
}
# 准备实例专用TLS材料，不覆盖既有信任根。
prepare_tls() {
    if [[ -f "$STATE/TLS/server.crt" && -f "$STATE/TLS/server.key" && -f "$STATE/TLS/ca.crt" ]]; then
        "$OPENSSL" verify -x509_strict -purpose sslserver -CAfile "$STATE/TLS/ca.crt" "$STATE/TLS/server.crt" >/dev/null || { print -u2 '现有TLS证书未通过严格验证；保留CA、指纹与原文件，需区分CA与服务端证书：CA有效才可原CA重签，CA缺陷需受控信任迁移。'; return 2; }
        "$OPENSSL" x509 -in "$STATE/TLS/server.crt" -checkend 86400 -noout >/dev/null || { print -u2 '证书将到期；需受控轮换，当前入口不重置信任根。'; return 2; }
        return
    fi
    [[ -z "$(ls -A "$STATE/TLS")" ]] || { print -u2 'TLS材料不完整或存在未知内容，保留全部原件并停止。'; return 2; }
    local former_tls_identity="$(resource_identity "$STATE/TLS")"
    local tls_stage="$(mktemp -d "$STATE/.TLS-pending.XXXXXX")"
    record_resource_if_managed "${tls_stage##*/}"
    [[ -n "$tls_stage" && -d "$tls_stage" ]] || return 2
    "$OPENSSL" req -x509 -newkey rsa:3072 -nodes -days 365 -keyout "$tls_stage/ca.key" -out "$tls_stage/ca.crt" -subj '/CN=JobsIM Local Instance CA' -addext 'basicConstraints=critical,CA:TRUE' -addext 'keyUsage=critical,keyCertSign,cRLSign' -addext 'subjectKeyIdentifier=hash' > "$STATE/Logs/tls.log" 2>&1 || return $?
    "$OPENSSL" req -new -newkey rsa:2048 -nodes -keyout "$tls_stage/server.key" -out "$tls_stage/server.csr" -subj "/CN=$PUBLIC_HOST" >> "$STATE/Logs/tls.log" 2>&1 || return $?
    printf 'subjectAltName=DNS:localhost,IP:127.0.0.1,IP:10.0.2.2\n' > "$tls_stage/server.ext"
    if [[ "$PUBLIC_HOST" != 127.0.0.1 && "$PUBLIC_HOST" != localhost ]]; then
        if [[ "$PUBLIC_HOST" =~ ^[0-9.]+$ ]]; then print "subjectAltName=DNS:localhost,IP:127.0.0.1,IP:10.0.2.2,IP:$PUBLIC_HOST" > "$tls_stage/server.ext"; else print "subjectAltName=DNS:localhost,IP:127.0.0.1,IP:10.0.2.2,DNS:$PUBLIC_HOST" > "$tls_stage/server.ext"; fi
    fi
    printf 'basicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth\nsubjectKeyIdentifier=hash\nauthorityKeyIdentifier=keyid,issuer\n' >> "$tls_stage/server.ext"
    # 显式生成序列号，避免长路径下 OpenSSL 派生的 .srl 文件名超限。
    local serial
    serial="$("$OPENSSL" rand -hex 16)" || return $?
    "$OPENSSL" x509 -req -in "$tls_stage/server.csr" -CA "$tls_stage/ca.crt" -CAkey "$tls_stage/ca.key" -set_serial "0x$serial" -days 90 -out "$tls_stage/server.crt" -extfile "$tls_stage/server.ext" >> "$STATE/Logs/tls.log" 2>&1 || return $?
    "$OPENSSL" verify -x509_strict -purpose sslserver -CAfile "$tls_stage/ca.crt" "$tls_stage/server.crt" >> "$STATE/Logs/tls.log" 2>&1 || return $?
    # 生成或验真失败只留下私有pending；实例锁内提交前再次确认目标为空。
    rmdir -- "$STATE/TLS" || return $?
    mv -n -- "$tls_stage" "$STATE/TLS" || return $?
    record_replacement TLS "$former_tls_identity"
    [[ -f "$STATE/TLS/server.crt" && ! -e "$tls_stage" ]] || { print -u2 'TLS提交发生并发变化，保留材料并停止。'; return 2; }
}
# LAN 复用原 CA 和服务端密钥，只在本轮目录补发缺少的私有 IP SAN。
prepare_lan_tls() {
    [[ "$LOCAL_ACCESS" == lan ]] || return 0
    local tls="$STATE/TLS" stage serial
    LAN_CERT="$tls/server.crt"
    if "$OPENSSL" verify -x509_strict -purpose sslserver -verify_ip "$PUBLIC_HOST" -CAfile "$tls/ca.crt" "$LAN_CERT" >/dev/null 2>&1; then return 0; fi
    [[ -f "$tls/ca.key" && -O "$tls/ca.key" && ! -L "$tls/ca.key" && ! -L "$tls/server.key" ]] || { print -u2 '原实例缺可用 CA 签名材料，无法签发局域网证书。'; return 2; }
    stage="$(mktemp -d "$RUN_DIR/lan-tls.XXXXXX")" || return $?
    serial="$("$OPENSSL" rand -hex 16)" || return $?
    "$OPENSSL" req -new -key "$tls/server.key" -out "$stage/server.csr" -subj '/CN=JobsIM LAN Debug' >> "$LOG_FILE" 2>&1 || return $?
    printf 'subjectAltName=IP:%s\nbasicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth\nsubjectKeyIdentifier=hash\nauthorityKeyIdentifier=keyid,issuer\n' "$PUBLIC_HOST" > "$stage/server.ext" || return $?
    "$OPENSSL" x509 -req -in "$stage/server.csr" -CA "$tls/ca.crt" -CAkey "$tls/ca.key" -set_serial "0x$serial" -days 7 -extfile "$stage/server.ext" -out "$stage/server.crt" >> "$LOG_FILE" 2>&1 &&
        "$OPENSSL" verify -x509_strict -purpose sslserver -verify_ip "$PUBLIC_HOST" -CAfile "$tls/ca.crt" "$stage/server.crt" >> "$LOG_FILE" 2>&1 || { print -u2 "局域网证书签发或校验失败，详见 $LOG_FILE"; return 2; }
    LAN_CERT="$stage/server.crt"
}
# 后端先运行并验证；Web 使用本轮真实地址作为构建输入。
backend_module_update_complete() {
    local guard="$1/.jobsim-module-update"
    if [[ -e "$guard" || -L "$guard" ]]; then
        printf '源码依赖锁更新待核对，恢复资料保留在 %s。\n' "$guard" >&2
        return 2
    fi
}
build_backend() {
    backend_module_update_complete "$REPO/项目代码/服务端代码/Go" || return $?
    GOROOT= GOWORK=off GOOS=linux GOARCH="$MACHINE_ARCH" GOTOOLCHAIN=local run_deploy_stage '编译 Go 后端' "$REPO/项目代码/服务端代码/Go" "$GO_TOOL" build -buildvcs=false -mod=readonly -trimpath -o "$STATE/Bin/JobsIMd.new" ./cmd/jobsimd || return $?
    mv -- "$STATE/Bin/JobsIMd.new" "$STATE/Bin/JobsIMd"
}
prepare_web_runtime() {
    WEB_RUNTIME="$(mktemp -d "$STATE/WebDist.XXXXXX")" || return $?
    record_resource_if_managed "${WEB_RUNTIME##*/}"
}
resolve_web_source() {
    local web="$REPO/项目代码/大前端代码/PC／Web端代码/Web"
    assert_no_symlink_components "$web" || return $?
    if [[ ! -e "$web" && ! -L "$web" ]]; then
        web="$REPO/项目代码/前端/Web"
    fi
    assert_no_symlink_components "$web/package.json" || return $?
    if [[ ! -d "$web" || ! -f "$web/package.json" ]]; then
        printf '无法核验 JobsIM Web 源码目录或 package.json：%s\n' "$web" >&2
        return 2
    fi
    printf '%s\n' "$web"
}
# 验证发布所需的源码文件，然后才允许进入数据库归零或服务生命周期。
check_deployment_sources() {
    local web source platform website="$REPO/.官网"
    web="$(resolve_web_source)" || return $?
    local -a sources
    sources=("$web/package-lock.json" "$web/vite.config.ts" "$REPO/项目代码/服务端代码/Go/go.mod"
        "$REPO/项目代码/服务端代码/Go/cmd/jobsimd/main.go" "$REPO/项目代码/项目依赖/JobsIMKits/项目代码/Web/JobsIMHostChat.js"
        "$website/index.html" "$website/style.css" "$website/space.css" "$website/website.js" "$website/translations.js"
        "$website/diagram-viewport.js" "$website/page-jump.css" "$website/page-jump.js"
        "$website/Stars.svg" "$website/Layers.svg" "$website/Globe.svg" "$website/earth.js" "$website/component-sites.mjs"
        "$REPO/项目代码/项目依赖/JobsIMKits/.官网"/{index.html,kit.svg,postcard.svg,site.css,site.js,languages.js,report-help.js}
        "$REPO/项目代码/项目依赖/JobsMobileDB/.官网/Src/page.html.in"
        "$REPO/项目代码/项目依赖/JobsMobileDB/.官网/public"/{site.css,report-help.js,Results/latest.json}
        "$REPO/项目代码/项目依赖/JobsMobileDB/.官网/Src"/{main,layers,languages,measurement}.mjs
        "$REPO/项目代码/项目依赖/JobsMobileDB/项目代码"/{Tests/Example.cpp,Tests/Support.hpp,Include/jmdb.h})
    sources+=("$website/offline.js")
    for source in "${sources[@]}"; do
        assert_no_symlink_components "$source" || return $?
        if [[ ! -f "$source" || ! -r "$source" || ! -s "$source" ]]; then
            printf '部署源码预检失败，文件缺失、不可读或为空：%s\n' "$source" >&2
            return 2
        fi
    done
    local mermaid="$web/node_modules/mermaid/dist/mermaid.min.js"
    if [[ ! -f "$mermaid" || ! -r "$mermaid" || ! -s "$mermaid" ]]; then
        printf '%s\n' "缺少可用的 Web Mermaid 依赖。请在 $web 按 package-lock.json 运行 npm ci，再重新部署。" >&2
        return 2
    fi
    # 允许复用数据库官网缓存，精确版本由 Vite 按 Web 清单核对。
    local three
    for three in "$web/node_modules/three" "$REPO/项目代码/项目依赖/JobsMobileDB/.官网/node_modules/three"; do
        if [[ -f "$three/package.json" && -r "$three/package.json" && -s "$three/package.json" &&
              -f "$three/LICENSE" && -r "$three/LICENSE" && -s "$three/LICENSE" ]]; then
            # 构建必须加载当前工作树的本地包，不能误用另一版本的缓存。
            local db="$REPO/项目代码/项目依赖/JobsMobileDB/项目代码/Packages/Web"
            assert_no_symlink_components "$db" || return $?
            [[ "$web/node_modules/@jobs/mobile-db" -ef "$db" ]] || {
                printf 'JobsMobileDB 未指向本工程。请检查 %s/node_modules/@jobs/mobile-db。\n' "$web" >&2
                return 2
            }
            for source in "$web/node_modules"/{typescript/bin/tsc,vite/bin/vite.js} "$db"/{package.json,index.mjs,index.d.ts,vite.cjs,vite.d.ts}; do
                [[ -f "$source" && -r "$source" && -s "$source" ]] || {
                    printf '部署所需 Web 依赖缺失或不可读：%s\n' "$source" >&2
                    return 2
                }
            done
            deploy_notice '32' '部署源码预检通过。'
            return 0
        fi
    done
    printf '%s\n' "缺少可用的 Three.js 依赖。请在 $web 按 package-lock.json 运行 npm ci，再重新部署。" >&2
    return 2
}
build_web() (
    local receipt="$1" ca="$2" candidate="$WEB_RUNTIME/.candidate" web
    web="$(resolve_web_source)" || return $?
    run_deploy_stage '检查 Web 类型' "$web" node "$web/node_modules/typescript/bin/tsc" --noEmit || return $?
    JOBS_IM_FRONTEND_BUILD_RECEIPT="$receipt" JOBS_IM_FRONTEND_PUBLIC_CA_FILE="$ca" run_deploy_stage '编译 Web 客户端' "$web" node "$web/node_modules/vite/bin/vite.js" build --outDir "$candidate" || return $?
    local asset
    for asset in index.html website/{index.html,style.css,space.css,website.js,translations.js} \
        website/{diagram-viewport.js,page-jump.css,page-jump.js,Stars.svg,Layers.svg,Globe.svg,earth.js} \
        website/{deployment-flowcharts.json,architecture-flowcharts.json,mermaid.min.js} \
        website/JobsIMKits/{index.html,kit.svg,postcard.svg,site.css,site.js,languages.js,report-help.js} \
        website/JobsMobileDB/{index.html,site.css,report-help.js,Results/latest.json} \
        website/JobsMobileDB/Dist/{main.js,layers.js,THREE-LICENSE.txt,Example.cpp.txt,Support.hpp.txt,jmdb.h.txt}; do
        assert_no_symlink_components "$candidate/$asset" || return $?
        [[ -f "$candidate/$asset" && -r "$candidate/$asset" && -s "$candidate/$asset" ]] || { print -u2 "Web运行资产不完整：$asset"; return 2; }
    done
    [[ -f "$candidate/frontend-build.json" && ! -L "$candidate/frontend-build.json" ]] || return 2
    tar -czf "$RUN_DIR/.frontend-web.tar.gz" -C "$candidate" . &&
        mv -- "$RUN_DIR/.frontend-web.tar.gz" "$RUN_DIR/frontend-web.tar.gz" || return $?
    mv -- "$candidate" "$WEB_RUNTIME/site"
)
# 公网需通过系统 HTTPS 信任且指向当前本机实例。
public_origin_curl() (
    unset CURL_CA_BUNDLE SSL_CERT_FILE SSL_CERT_DIR
    curl --disable --proto '=https' "$@"
)
probe_quick_public_endpoint() {
    local url="$1" route="$2" response="$3" deadline="$4"
    local status code remaining request_timeout log="$RUN_DIR/quick-probe.log" reason='验证等待超时'
    while (( SECONDS < deadline )); do
        if ! tunnel_matches; then
            print -u2 "公网 HTTPS 验证期间隧道进程已退出。诊断：$RUN_DIR/tunnel.log"
            return 2
        fi
        remaining=$(( deadline - SECONDS ))
        (( remaining > 0 )) || break
        request_timeout=$(( remaining < 5 ? remaining : 5 ))
        : > "$response" || return $?
        code=0
        status="$(public_origin_curl --silent --show-error --max-time "$request_timeout" --output "$response" --write-out '%{http_code}' "$url$route" 2>> "$log")" || code=$?
        if (( code == 0 )); then
            case "$status" in
                2[0-9][0-9]) return 0 ;;
                502|503|504|530) reason="HTTP $status" ;;
                *) print -u2 "公网 HTTPS 验证失败：${route}（HTTP ${status}）。诊断：$log"; return 2 ;;
            esac
        else
            case "$code" in
                5|6) reason="DNS 解析失败，curl $code" ;;
                7|28|52|55|56) reason="连接暂未就绪，curl $code" ;;
                *) print -u2 "公网 HTTPS 验证失败：${route}（curl ${code}）。诊断：$log"; return "$code" ;;
            esac
        fi
        printf '%s：%s\n' "$route" "$reason" >> "$log" || return $?
        remaining=$(( deadline - SECONDS ))
        (( remaining > 0 )) || break
        sleep "$(( remaining < 2 ? remaining : 2 ))"
    done
    print -u2 "公网 HTTPS 验证超时：${route}（${reason}）。诊断：$log"
    return 124
}
verify_public_origin() {
    local url="$1" quick_deadline="${2:-}" local_json local_id remote_id
    local_json="$(local_api_json /api/bootstrap 5)" || return $?
    local_id="$(printf '%s\n' "$local_json" | sed -n 's/.*"deploymentId":"\([^"]*\)".*/\1/p')" || return $?
    [[ -n "$local_id" ]] || return 2
    if [[ -n "$quick_deadline" ]]; then
        probe_quick_public_endpoint "$url" /api/health "$RUN_DIR/public-health.json" "$quick_deadline" || return $?
        probe_quick_public_endpoint "$url" /api/bootstrap "$RUN_DIR/public-bootstrap.json" "$quick_deadline" || return $?
    else
        public_origin_curl --fail --silent --show-error --max-time 10 "$url/api/health" > "$RUN_DIR/public-health.json" || return $?
        public_origin_curl --fail --silent --show-error --max-time 10 "$url/api/bootstrap" > "$RUN_DIR/public-bootstrap.json" || return $?
    fi
    remote_id="$(sed -n 's/.*"deploymentId":"\([^"]*\)".*/\1/p' "$RUN_DIR/public-bootstrap.json")"
    [[ "$local_id" == "$remote_id" ]] || { print -u2 '公开入口身份与本机实例不符。'; return 2; }
}
write_frontend_build_receipt() {
    local url="$PUBLIC_URL" mode=debug label='本地调试（同一局域网）' exposed="$PUBLIC_URL" response deployment receipt_id stage old='' recorded
    if [[ "$DEPLOY_MODE" == server ]]; then
        verify_public_origin "$url" || return $?
        mode=online; label='正式上线'
    fi
    [[ "${url#https://}" == *:* ]] || exposed="$url:443"
    response="$(local_api_json /api/bootstrap 5)" || return $?
    deployment="$(printf '%s\n' "$response" | sed -n 's/.*"deploymentId":"\([^"]*\)".*/\1/p')"
    receipt_id="$(sed -n 's/.*"deploymentId":[[:space:]]*"\([^"]*\)".*/\1/p' "$STATE/Application/instance.json")"
    [[ "$deployment" =~ ^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$ && "$deployment" == "$receipt_id" ]] || { print -u2 'HTTPS 实例身份与部署收据不符。'; return 2; }
    resource_path_safe frontend-build.json || return $?
    if [[ -e "$STATE/frontend-build.json" ]]; then
        [[ -f "$STATE/frontend-build.json" ]] || return 2
        old="$(resource_identity "$STATE/frontend-build.json")" || return $?
        recorded="$(awk -F '\t' '$4=="frontend-build.json"{print $3}' "$STATE/.Deployment/resources.tsv")"
        [[ "$old" == "$recorded" &&
           "$(awk -F '\t' '$4=="frontend-build.json"{print $1}' "$STATE/.Deployment/resources.tsv")" == created ]] ||
            { print -u2 '前端收据原点不符，保留原文件。'; return 2; }
    fi
    stage="$(mktemp "$STATE/.Deployment/.frontend-build.XXXXXX")" || return $?
    if ! printf '{"mode":"%s","url":"%s","deploymentId":"%s"}\n' "$mode" "$exposed" "$deployment" > "$stage" ||
       ! mv -- "$stage" "$STATE/frontend-build.json"; then
        rm -f -- "$stage"
        return 2
    fi
    if [[ -n "$old" ]]; then record_replacement frontend-build.json "$old" || return $?; else record_resource frontend-build.json || return $?; fi
    [[ "${1:-}" != quiet ]] || return 0
    deploy_notice '1;31' "部署方式：$label"
    deploy_notice '1' "JobsIM HTTPS 网关：$exposed"
    deploy_notice '0' "前端构建收据：$STATE/frontend-build.json"
    if [[ "$mode" == debug ]]; then deploy_notice '0' "调试公开 CA：$STATE/TLS/ca.crt"; fi
}

# 应用与broker停止后生成范围明确的加密归档。
backup_instance() {
    stop_backend || return $?
    stop_nats || return $?
    prepare_clusters || return $?
    assert_no_symlink_components "$BACKUPS" || return $?
    assert_no_symlink_components "$RECOVERY" || return $?
    mkdir -p "$BACKUPS" "$RECOVERY" || return $?
    chmod 700 "$BACKUPS" "$RECOVERY" || return $?
    local measured
    measured="$(files_actual_bytes "$STATE/MainDatabase" "$STATE/JournalDatabase" "$STATE/Application" "$STATE/TLS" "$STATE/Secrets")" || return $?
    disk_budget_bytes "$BACKUPS" "$((measured*2))" || return $?
    if [[ ! -f "$RECOVERY/key.pem" ]]; then
        [[ ! -e "$RECOVERY/cert.pem" ]] || { print -u2 '恢复密钥材料不完整。'; return 2; }
        "$OPENSSL" req -x509 -newkey rsa:3072 -nodes -days 3650 -keyout "$RECOVERY/key.pem" -out "$RECOVERY/cert.pem" -subj '/CN=JobsIM Backup Recovery' > "$STATE/Logs/backup-key.log" 2>&1 || return $?
    fi
    local staging="$BACKUPS/.staging-$(date +%Y%m%d-%H%M%S)-$$" file="$BACKUPS/JobsIM-$(date +%Y%m%d-%H%M%S)-$$.cms" verified role port operator_password
    mkdir "$staging" || return $?
    write_nats_backup_manifest "$staging/broker-manifest.txt" || return $?
    [[ -s "$staging/broker-manifest.txt" && ! -L "$staging/broker-manifest.txt" ]] || return 2
    operator_password="$(cat "$STATE/Secrets/operator.password")" || return $?
    for role in "${ROLES[@]}" journal; do
        port="$MAIN_PORT"; [[ "$role" != journal ]] || port="$JOURNAL_PORT"
        PGPASSWORD="$operator_password" "$PG_BIN/pg_dump" -h 127.0.0.1 -p "$port" -U jobsim_operator -d "jobsim_$role" --format=custom --file="$staging/$role.dump" || return $?
        [[ -s "$staging/$role.dump" && ! -L "$staging/$role.dump" ]] || return 2
        "$PG_BIN/pg_restore" --list "$staging/$role.dump" > "$staging/$role.list" || return $?
        [[ -s "$staging/$role.list" ]] || return 2
    done
    measured="$(files_actual_bytes "$STATE/Application" "$STATE/TLS" "$STATE/Secrets" "$staging")" || return $?
    disk_budget_bytes "$BACKUPS" "$((measured*2))" || return $?
    (set -o pipefail; tar -czf - -C "$STATE" owner Application TLS Secrets -C "$staging" . | "$OPENSSL" cms -encrypt -aes-256-gcm -binary -outform DER -out "$file" "$RECOVERY/cert.pem") || return $?
    (set -o pipefail; "$OPENSSL" cms -decrypt -binary -inform DER -in "$file" -inkey "$RECOVERY/key.pem" | tar -tzf -) > "$file.manifest" || return $?
    grep -Eq '(^|/)broker-manifest\.txt$' "$file.manifest" || return 2
    for role in "${ROLES[@]}" journal; do grep -Eq "(^|/)$role\\.dump$" "$file.manifest" || return 2; done
    verified="$(mktemp -d "$BACKUPS/.verify-logical-XXXXXX")" || return $?
    local -a members; members=(./broker-manifest.txt)
    for role in "${ROLES[@]}" journal; do members+=("./$role.dump"); done
    (set -o pipefail; "$OPENSSL" cms -decrypt -binary -inform DER -in "$file" -inkey "$RECOVERY/key.pem" | tar -xzf - -C "$verified" "${members[@]}") || return $?
    [[ -f "$verified/broker-manifest.txt" && ! -L "$verified/broker-manifest.txt" ]] && cmp -s "$staging/broker-manifest.txt" "$verified/broker-manifest.txt" || return 2
    for role in "${ROLES[@]}" journal; do
        [[ -s "$verified/$role.dump" && ! -L "$verified/$role.dump" ]] && cmp -s "$staging/$role.dump" "$verified/$role.dump" || return 2
        "$PG_BIN/pg_restore" --list "$verified/$role.dump" >/dev/null || return $?
        rm -- "$verified/$role.dump" || return $?
    done
    rm -- "$verified/broker-manifest.txt" || return $?
    rmdir "$verified" || return $?
    sha256sum "$file" > "$file.sha256" || return $?
    for role in "${ROLES[@]}" journal; do rm -- "$staging/$role.dump" "$staging/$role.list" || return $?; done
    rm -- "$staging/broker-manifest.txt" || return $?
    rmdir "$staging" || return $?
    print "已生成并解密验真：$file"
    print "恢复私钥独立保存于：$RECOVERY/key.pem；请另行离线保管。备份不包含这把解密私钥。"
    print '备份包含独立journal导出，但不自动覆盖当前journal。尚未实现安全恢复向导，不以归档验真冒充恢复演练。'
}
# 原状态描述保留已登记 inode，只有本轮下载副本以同目录改名原子发布。
publish_lan_connection_file() {
    local pending target="$RUN_DIR/phone-connection.json"
    [[ "$RUN_DIR" == /* && -d "$RUN_DIR" && ! -L "$RUN_DIR" && ! -L "$target" ]] || return 2
    if [[ -e "$target" ]]; then
        [[ -f "$target" && -O "$target" ]] && cmp -s "$STATE/connection.json" "$target"
        return $?
    fi
    pending="$(mktemp "$RUN_DIR/.phone-connection.XXXXXX")" || return $?
    if ! cp -- "$STATE/connection.json" "$pending" || ! mv -- "$pending" "$target"; then
        rm -f -- "$pending"
        return 2
    fi
}
# 仅展示无秘密连接身份及CA指纹。
write_connection() {
    local url="$PUBLIC_URL" response deployment fingerprint
    response="$(local_api_json /api/bootstrap 5)" || return $?
    deployment="$(print -r -- "$response" | sed -n 's/.*"deploymentId":"\([^"]*\)".*/\1/p')"
    [[ -n "$deployment" ]] || { print -u2 '公开实例身份缺失。'; return 2; }
    fingerprint="$(set -o pipefail; "$OPENSSL" x509 -in "$STATE/TLS/ca.crt" -noout -fingerprint -sha256 | cut -d= -f2)" || return $?
    write_instance_reference "$deployment" || return $?
    if [[ "$DEPLOY_MODE" == local && "$url" == https://*.trycloudflare.com ]]; then
        printf '{"deploymentId":"%s","name":"JobsIM","url":"%s","protocolVersion":"1","tlsTrust":"system","originCaSha256":"%s"}\n' "$deployment" "$url" "$fingerprint" > "$STATE/connection.json" || return $?
    else
        printf '{"deploymentId":"%s","name":"JobsIM","url":"%s","protocolVersion":"1","caSha256":"%s"}\n' "$deployment" "$url" "$fingerprint" > "$STATE/connection.json" || return $?
    fi
    if [[ "${1:-}" == quiet ]]; then
        if [[ "$DEPLOY_MODE" == local && "$LOCAL_ACCESS" == lan ]]; then publish_lan_connection_file || return $?; fi
        return 0
    fi
    deploy_notice '0' "客户端连接地址：$url"; print "deploymentId：$deployment"
    print "Origin CA SHA256（后端直连核对，非Quick公网证书根）：$fingerprint"
    print "公开连接描述：$STATE/connection.json"
    if [[ "$DEPLOY_MODE" == local && "$url" != https://*.trycloudflare.com ]]; then
        deploy_notice '0' "浏览器首次打开本地 HTTPS 前，请核对指纹并手动信任本实例公开 CA：$STATE/TLS/ca.crt"
    fi
    if [[ "$DEPLOY_MODE" == local && "$LOCAL_ACCESS" == lan ]]; then
        deploy_notice '1;31' '手机真机设置（手机与部署电脑接入同一局域网）'
    elif [[ "$DEPLOY_MODE" == server ]]; then
        deploy_notice '1;31' '手机设置（服务器部署）'
    elif [[ "$LOCAL_ACCESS" == quick && "$url" == https://*.trycloudflare.com ]]; then
        deploy_notice '1;31' '手机真机设置（本轮临时公网入口）'
    else
        deploy_notice '1;31' '手机真机联调请选择「本地部署 → 同一局域网真机调试」。'
        return 0
    fi
    deploy_notice '0' '在 JobsIM 登录设置的「服务器连接」选择「导入部署地址」。也可手工填入下方地址。'
    deploy_notice '1' "$url"
    if [[ "$DEPLOY_MODE" == local && "$LOCAL_ACCESS" == lan ]]; then
        local transfer_file="$STATE/connection.json"
        if publish_lan_connection_file; then transfer_file="$RUN_DIR/phone-connection.json"; fi
        deploy_notice '0' "本轮局域网连接文件：$transfer_file"
        if [[ "$transfer_file" == "$RUN_DIR/phone-connection.json" ]] &&
            local_api_json /api/deployment/connection.json 5 >/dev/null 2>&1 &&
            local_api_json /api/deployment/ca.crt 5 >/dev/null 2>&1; then
            deploy_notice '0' '手机浏览器已信任本实例证书时，可下载这两份公开文件。'
            deploy_notice '1' "$url/api/deployment/connection.json"
            deploy_notice '1' "$url/api/deployment/ca.crt"
        else
            deploy_notice '0' '本轮 HTTPS 文件下载未就绪，可直接传输这两份本地公开文件。'
        fi
        deploy_notice '0;34' "浏览器尚未信任本实例时，可直接传输上方连接描述和这份公开 CA：$STATE/TLS/ca.crt"
        deploy_notice '0;34' "核对 CA 的完整 SHA256 指纹：${fingerprint}。保持部署终端开启。"
    else
        deploy_notice '0' "把这份公开连接描述传到手机的「文件」：$STATE/connection.json"
        if [[ "$LOCAL_ACCESS" == quick && -f "$RUN_DIR/phone-connection.json" ]]; then
            deploy_notice '0' "同网真机仍可使用局域网连接文件：$RUN_DIR/phone-connection.json"
        fi
        deploy_notice '0' '选择「验证并连接」并核对实例身份。'
    fi
}
# 只打印网关进程验真的本轮证书下载地址；认证不出现在终端或日志。
show_ngrok_ca_share() {
    local result="$RUN_DIR/phone-ca-ngrok-url" url count=0
    if [[ -n "${NGROK_SHARE_TOKEN:-}" ]] && command -v ngrok >/dev/null 2>&1; then
        deploy_notice '0' '正在等待核验 ngrok 公开 CA 地址，局域网交付已可用。'
        while (( count < 45 )); do
            if [[ -f "$result" && ! -L "$result" && -O "$result" ]]; then
                IFS= read -r url < "$result" || return 0
                if printf '%s\n' "$url" | LC_ALL=C grep -Eq '^https://[A-Za-z0-9][A-Za-z0-9.-]*/ca[.]crt$'; then
                    deploy_notice '1;31' "ngrok 公开 CA（最长 10 分钟）：$url"
                    deploy_notice '0' '导入前与本终端显示的完整 SHA256 核对。'
                    return 0
                fi
                break
            fi
            sleep 1
            count=$((count+1))
        done
    fi
    deploy_notice '0' "ngrok 公开 CA 尚未就绪，可继续使用局域网或设备文件交付。诊断：$STATE/Logs/server.log；如稍后验真，地址写入 $result"
}
# 仅在已运行的局域网会话中显式请求短时公开 CA。
request_ngrok_ca_share() {
    [[ "$DEPLOY_MODE" == local && "$LOCAL_ACCESS" == lan && -n "${NGROK_SHARE_TOKEN:-}" ]] || return 0
    command -v ngrok >/dev/null 2>&1 || return 0
    local request="$RUN_DIR/phone-ca-ngrok-request" pending
    [[ "$RUN_DIR" == /* && -d "$RUN_DIR" && -O "$RUN_DIR" && ! -L "$RUN_DIR" ]] || return 2
    if [[ -e "$request" || -L "$request" ]]; then
        if [[ -f "$RUN_DIR/phone-ca-ngrok-url" ]]; then show_ngrok_ca_share; else deploy_notice '0' '本轮已申请公开 CA。可使用现有局域网文件交付。'; fi
        return 0
    fi
    confirm_enter 'ngrok 仅公开本轮 CA 证书，最长 10 分钟，导入时须核对完整 SHA256' || return 0
    pending="$(mktemp "$RUN_DIR/.phone-ca-ngrok-request.XXXXXX")" || return $?
    if ! printf 'share-ca-v1\n' > "$pending" || ! ln -- "$pending" "$request"; then
        rm -f -- "$pending"
        return 2
    fi
    rm -- "$pending" || return $?
    show_ngrok_ca_share
}
# 本地和服务器各自使用独立实例；公网就绪后才发布菜单。
run_instance() {
    check_deployment_sources || return $?
    configure_deployment || return $?
    capture_resource_origin || return $?
    prepare_state || return $?
    if (( LOCK_HELD == 0 )); then acquire_lock || return $?; fi
    if [[ -e "$STATE/Application/database-reset.pending" || -L "$STATE/Application/database-reset.pending" ]]; then
        print -u2 '数据库归零尚未全部完成，请重新运行「数据库数据归零」。'
        return 2
    fi
    initialize_resource_ledger || return $?
    apply_owner_relocation || return $?
    [[ ! -e "$STATE/.Deployment/undeploy" ]] || { print -u2 '此实例已有反部署检查点；须先核对原备份和受保护journal，禁止重建身份。'; return 2; }
    machine_budget_check || return $?
    prepare_current_tools || return $?
    RUN_ACTIVE=1
    stop_tunnel || return $?
    if [[ -f "$STATE/Application/instance.json" && "${RESET_COMPLETED:-0}" != 1 ]]; then
        backup_instance || return $?
        stop_clusters || return $?
    fi
    stop_backend || return $?
    stop_nats || return $?
    stop_clusters || return $?
    check_ports || return $?
    start_startup_guardian || return $?
    prepare_clusters || return $?
    prepare_databases || return $?
    import_server_tls || return $?
    prepare_tls || return $?
    prepare_lan_tls || return $?
    build_backend && prepare_web_runtime || return $?
    start_nats || return $?
    start_backend_for_url "$PUBLIC_URL" || return $?
    write_frontend_build_receipt quiet || return $?
    local public_ca=''
    [[ "$DEPLOY_MODE" != local ]] || public_ca="$STATE/TLS/ca.crt"
    printf 'project=%s\nuid=%s\nmode=%s\npg_main=%s\npg_journal=%s\nhttps=%s\nrole_base=%s\n' "$REPO" "$(id -u)" "$DEPLOY_MODE" "$MAIN_PORT" "$JOURNAL_PORT" "$HTTPS_PORT" "$ROLE_PORT" > "$STATE/receipt.txt"
    record_resource receipt.txt
    write_connection quiet || return $?
    build_web "$STATE/frontend-build.json" "$public_ca" || return $?
    if (( QUICK_REQUESTED )); then
        attempt_quick_access quiet || return $?
    fi
    local deployment
    deployment="$(sed -n 's/.*"deploymentId":[[:space:]]*"\([^"]*\)".*/\1/p' "$STATE/Application/instance.json")"
    bind_resource_deployment "$deployment"
    [[ ! -f "$STATE/connection.json" ]] || record_resource connection.json
    [[ ! -f "$STATE/connection.png" ]] || record_resource connection.png
    show_im_web_entries quiet || return $?
    if [[ "$DEPLOY_MODE" == server || "$LOCAL_ACCESS" != local ]]; then
        prepare_qr_encoder || deploy_notice '1;33' '二维码编码器未就绪，结果保留完整网址。'
    fi
    start_parent_guardian; release_lock; stop_startup_guardian
    print_deployment_summary "$deployment" || return $?
    prepare_mobile_builds
    if (( YES == 0 )) && [[ -t 0 && -t 1 ]]; then
        wait_to_open_deployed_pages || return $?
    fi
    monitor_instance
}
# 只读发现工具、归属和状态，不初始化资源。
read_only() {
    print "动作=${ACTION}；不会创建state、启动/停止服务、生成密钥或安装环境。"
    find_tools || return $?
    assert_owner || return $?
    print "源码=$REPO"
    print "state=$STATE"
    print "HTTPS=${HTTPS_PORT}；PostgreSQL 业务库=$MAIN_PORT；独立日志库=${JOURNAL_PORT}；内部端口=${ROLE_PORT}～$ROLE_LAST"
    print '当前是单机原生开发切片：两套独立 PostgreSQL 集群、按角色数据库与用户、TLS、WebDist；不宣称完整生产／强保护／RPO0。'
    if process_matches; then print '匹配本实例后端仍运行。'; else print '没有已匹配的本实例后端。'; fi
    print '本实例NATS：'; show_endpoint "$JOBS_IM_NATS_URL"
    print "JetStream=$NATS_STORE；token仅私有文件。"
    if nats_process_matches; then print '匹配本实例NATS运行中。'; else print '没有匹配的本实例NATS。'; fi
}
# 按反依赖顺序回收本轮资源并保留数据。
cleanup() {
    local result="${1:-$?}"
    (( ${CLEANING:-0} == 0 )) || return 0
    CLEANING=1
    stop_startup_guardian
    set +e
    finish_deploy_stage "$result"
    if (( RUN_ACTIVE == 1 )); then
        stop_parent_guardian
        expire_access_qr
        stop_instance_browser_menu
        stop_tunnel || print -u2 "本轮隧道未完全退出；保留并记录。"
        if [[ -d "$STATE/Lock" && "$(cat "$STATE/Lock/pid" 2>/dev/null)" != "$$" ]]; then
            print '服务已退出，持锁的本实例控制事务将完成 PostgreSQL 收尾。'
        else
            if stop_backend && stop_nats; then stop_clusters; else print -u2 '应用或broker未证实停止，保留下游资源。'; fi
        fi
    fi
    RUN_ACTIVE=0
    release_lock || print -u2 '本轮事务锁收据已变化或清理失败，请核对实例 Lock 目录。'
    return "$result"
}
# 只在参数校验后注册本轮清理，不在加载函数时改变调用者trap。
install_cleanup_hooks() {
    trap 'result=$?; trap - EXIT; cleanup "$result"; jobsim_clear_assets; exit "$result"' EXIT
    trap 'result=$?; if (( ${CLEANING:-0} == 0 )); then cleanup "$result"; exit "$result"; fi' ERR
    trap 'cleanup 130; exit 130' INT
    trap 'cleanup 143; exit 143' TERM HUP
}
# 展示入口能力，检查模式不写状态或启停资源。
jobs_intro_text() {
  if [[ -t 1 && -n "${TERM:-}" && "$TERM" != dumb && -z "${NO_COLOR+x}" &&
        "${PLAIN_OUTPUT:-0}" != 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]]; then
    printf '\033[0;32m%s\033[0m\n' "$@"
  else
    printf '%s\n' "$@"
  fi
}
show_script_intro() {
    jobs_intro_text "JobsIM $DISTRO 原生成对部署：fzf选择本地同网调试／正式上线；反部署单独选择保留或备份／清零清理。"
    jobs_intro_text '影响：本项目独立实例、机器级工具缓存；不安装系统服务、不改全局PATH、CA或防火墙。关闭运行终端，服务将结束。'
}
# 每次部署保存原点；历史实例只登记复用，不能追认成新建资源。
resource_identity() { stat -c '%d:%i:%u' -- "$1"; }
resource_top_known() {
    case "$1" in
        Processes|Logs|Secrets|TLS|Application|Bin|Sockets|Sessions|MainDatabase|JournalDatabase|owner|receipt.txt|connection.json|frontend-build.json|connection.png|restore-layout.conf|Lock|.Deployment) return 0 ;;
        WebDist.*|.TLS-pending.*|owner-relocation.*|owner-new.*) [[ "$1" != */* ]] ;;
        *) return 1 ;;
    esac
}
resource_path_safe() {
    local relative="$1" component current="$STATE"
    [[ -n "$relative" && "$relative" != /* && "$relative" != *$'\t'* && "$relative" != *$'\n'* && "$relative" != *$'\r'* ]] || return 2
    local -a pieces; IFS='/' read -r -a pieces <<< "$relative"
    for component in "${pieces[@]}"; do
        [[ -n "$component" && "$component" != . && "$component" != .. ]] || return 2
        current="$current/$component"
        [[ ! -L "$current" ]] || return 2
        if [[ -e "$current" ]]; then
            [[ -O "$current" && ( -f "$current" || -d "$current" ) && "$(stat -c %d -- "$current")" == "$(stat -c %d -- "$STATE")" ]] || return 2
        fi
    done
}
capture_resource_origin() {
    RESOURCE_ORIGIN=new; [[ ! -e "$STATE" ]] || RESOURCE_ORIGIN=reused
    RESOURCE_INITIAL=()
    local relative kind identity status
    for relative in Processes Logs Secrets TLS Application Bin Sockets Sessions MainDatabase JournalDatabase owner receipt.txt connection.json frontend-build.json connection.png restore-layout.conf; do
        kind=file; case "$relative" in Processes|Logs|Secrets|TLS|Application|Bin|Sockets|Sessions|MainDatabase|JournalDatabase) kind=directory ;; esac
        status=created; identity=-
        if [[ -e "$STATE/$relative" || -L "$STATE/$relative" ]]; then
            resource_path_safe "$relative" || { print -u2 "原点资源不安全，保留：$relative"; return 2; }
            status=reused; identity="$(resource_identity "$STATE/$relative")"
        fi
        RESOURCE_INITIAL+=("$status"$'\t'"$kind"$'\t'"$identity"$'\t'"$relative")
    done
}
resource_ledger_validate() {
    local metadata="$STATE/.Deployment" expected_root expected_uid format status kind identity relative seen='|'
    [[ -d "$metadata" && ! -L "$metadata" && -O "$metadata" && -f "$metadata/resources.v1" && ! -L "$metadata/resources.v1" && -O "$metadata/resources.v1" && -f "$metadata/resources.tsv" && ! -L "$metadata/resources.tsv" && -O "$metadata/resources.tsv" ]] || { print -u2 '缺可信原点清单；保留旧实例，未完成反部署。'; return 2; }
    format="$(sed -n 's/^format=//p' "$metadata/resources.v1")"
    expected_root="$(sed -n 's/^root=//p' "$metadata/resources.v1")"; expected_uid="$(sed -n 's/^uid=//p' "$metadata/resources.v1")"
    [[ "$(stat -c %a -- "$metadata")" == 700 && "$(stat -c %a -- "$metadata/resources.v1")" == 600 && "$(stat -c %a -- "$metadata/resources.tsv")" == 600 ]] || return 2
    [[ "$format" == JobsIM-resources-v1 && "$expected_uid" == "$(id -u)" && "$expected_root" == "$(resource_identity "$STATE")" ]] || { print -u2 '原点根目录身份变化，保留现场。'; return 2; }
    while IFS=$'\t' read -r status kind identity relative; do
        [[ "$status" == created || "$status" == reused ]] && [[ "$kind" == file || "$kind" == directory ]] && [[ "$identity" == - || "$identity" =~ ^[0-9]+:[0-9]+:[0-9]+$ ]] || return 2
        resource_top_known "$relative" && [[ "$relative" != Lock && "$relative" != .Deployment && "$relative" != */* && "$seen" != *"|$relative|"* ]] || return 2
        seen+="$relative|"; resource_path_safe "$relative" || return 2
        if [[ -e "$STATE/$relative" && "$identity" != - ]]; then
            [[ "$(resource_identity "$STATE/$relative")" == "$identity" ]] || { print -u2 "资源身份偏离清单，保留：$relative"; return 2; }
        fi
    done < "$metadata/resources.tsv"
}
initialize_resource_ledger() {
    (( LOCK_HELD == 1 )) || return 2
    if [[ -e "$STATE/.Deployment" || -L "$STATE/.Deployment" ]]; then resource_ledger_validate; return $?; fi
    [[ ${#RESOURCE_INITIAL[@]} -gt 0 ]] || { print -u2 '没有部署前原点，拒绝生成追认清单。'; return 2; }
    mkdir "$STATE/.Deployment"
    printf 'format=JobsIM-resources-v1\nuid=%s\nroot=%s\norigin=%s\ndeployment=-\n' "$(id -u)" "$(resource_identity "$STATE")" "$RESOURCE_ORIGIN" > "$STATE/.Deployment/resources.v1"
    printf '%s\n' "${RESOURCE_INITIAL[@]}" > "$STATE/.Deployment/resources.tsv"
    local row status kind identity relative
    for row in "${RESOURCE_INITIAL[@]}"; do
        IFS=$'\t' read -r status kind identity relative <<< "$row"
        if [[ "$status" == created && -e "$STATE/$relative" ]]; then record_resource "$relative"; fi
    done
}
# 仅由实际创建点登记；不扫描未知目录并追认归属。
record_resource() {
    local relative="$1" metadata="$STATE/.Deployment" status kind former row output="$STATE/.Deployment/.resources-$$"
    (( LOCK_HELD == 1 )) && resource_top_known "$relative" && resource_path_safe "$relative" || return 2
    [[ -e "$STATE/$relative" && "$relative" != Lock && "$relative" != .Deployment ]] || return 2
    kind=file; [[ ! -d "$STATE/$relative" ]] || kind=directory
    row="$(awk -F '\t' -v p="$relative" '$4==p{print}' "$metadata/resources.tsv")"
    if [[ -n "$row" ]]; then
        IFS=$'\t' read -r status kind former relative <<< "$row"
        if [[ "$status" == reused ]]; then return 0; fi
        [[ "$former" == - || "$former" == "$(resource_identity "$STATE/$relative")" ]] || { print -u2 "登记前资源已替换，保留：$relative"; return 2; }
        awk -F '\t' -v p="$relative" '$4!=p{print}' "$metadata/resources.tsv" > "$output"
    else
        case "$relative" in WebDist.*|.TLS-pending.*|owner-relocation.*|owner-new.*|frontend-build.json) ;; *) return 2 ;; esac
        status=created; cat "$metadata/resources.tsv" > "$output"
    fi
    printf '%s\t%s\t%s\t%s\n' "$status" "$kind" "$(resource_identity "$STATE/$relative")" "$relative" >> "$output"
    mv -- "$output" "$metadata/resources.tsv"
}
bind_resource_deployment() {
    local deployment="$1" file="$STATE/.Deployment/resources.v1" original output="$STATE/.Deployment/.binding-$$"
    resource_ledger_validate || return $?
    original="$(sed -n 's/^deployment=//p' "$file")"
    [[ "$deployment" =~ ^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$ && ( "$original" == - || "$original" == "$deployment" ) ]] || return 2
    sed "s/^deployment=.*/deployment=$deployment/" "$file" > "$output"; mv -- "$output" "$file"
}
undeploy_protected() {
    case "$1" in
        JournalDatabase|JournalDatabase/*|Secrets|Secrets/*|TLS|TLS/*|owner|Application|Application/instance.json) return 0 ;;
        MainDatabase|MainDatabase/*|Application/*) [[ "${DATA_POLICY:-}" == preserve ]] ;;
        *) return 1 ;;
    esac
}
undeploy_select() {
    local selected
    selected="$(select_config_item "${1:-0}" '反部署范围' '↑/↓ 选择，回车确认，Esc 取消' $'stop\t仅停止并保留部署资料' $'cleanup\t进入反部署资源清理')" || return $?
    case "$selected" in
        $'stop\t'*) UNDEPLOY_CHOICE=stop ;;
        $'cleanup\t'*) UNDEPLOY_CHOICE=cleanup; DATA_POLICY=preserve ;;
        *) return 130 ;;
    esac
}
undeploy_confirm() {
    print "反部署实例：$STATE"
    if [[ "${UNDEPLOY_CHOICE:-cleanup}" == stop ]]; then
        print '只停止当前实例，保留数据与部署资料。'
    elif [[ "$DATA_POLICY" == preserve ]]; then
        print '按本次登记清理部署资源，保留数据库目录、应用数据、密钥和备份。进入归零后另行选择业务表数据的处理方式。'
    else
        print "继续原反部署检查点（${DATA_POLICY}），按原数据策略与已登记资源范围执行。"
    fi
    jobs_config_read '确认此准确范围（--yes不跳过），回车继续；其它输入或EOF取消：' || return $?
    [[ -z "$JOBS_CONFIG_ANSWER" ]] || return 130
}
undeploy_read_checkpoint() {
    local checkpoint="$1" control phase policy
    [[ -d "$checkpoint" && ! -L "$checkpoint" && -O "$checkpoint" ]] || return 2
    for control in phase policy plan.tsv attempted.txt; do
        [[ -f "$checkpoint/$control" && ! -L "$checkpoint/$control" && -O "$checkpoint/$control" && "$(stat -c %a "$checkpoint/$control")" == 600 ]] || {
            print -u2 '反部署检查点不是可信普通文件，保留现场。'; return 2;
        }
    done
    phase="$(cat -- "$checkpoint/phase")" || return $?
    policy="$(cat -- "$checkpoint/policy")" || return $?
    case "$phase:$policy" in
        prepared:backup|prepared:wipe|prepared:preserve|deleting:backup|deleting:wipe|deleting:preserve|partial:backup|partial:wipe|partial:preserve|complete:preserve) ;;
        *) print -u2 '反部署检查点尚未完成准备，保留源与备份供核对。'; return 2 ;;
    esac
    printf '%s\t%s\n' "$phase" "$policy"
}
undeploy_snapshot() {
    local base="$1" destination="$2" absolute relative top kind identity mode size digest links
    local listing="$destination.paths"
    [[ -d "$base" && ! -L "$base" && -O "$base" ]] || return 2
    find -P "$base" -mindepth 1 -print0 | LC_ALL=C sort -z > "$listing" || return 2
    : > "$destination" || return $?
    while IFS= read -r -d '' absolute; do
        relative="${absolute#"$base/"}"; top="${relative%%/*}"
        case "$top" in Lock|.Deployment) continue ;; esac
        if [[ "${DATA_POLICY:-}" == preserve ]] && undeploy_protected "$relative"; then continue; fi
        resource_top_known "$top" || { print -u2 "未知顶层资源保留，反部署未完成：$relative"; return 2; }
        [[ "$relative" != *$'\t'* && "$relative" != *$'\n'* && "$relative" != *$'\r'* && ! -L "$absolute" && -O "$absolute" ]] || return 2
        kind=file; size=0; digest=-
        if [[ -d "$absolute" ]]; then kind=directory
        elif [[ -f "$absolute" ]]; then
            links="$(stat -c %h -- "$absolute")"; [[ "$links" == 1 ]] || { print -u2 '发现硬链接，保留资源。'; return 2; }
            size="$(stat -c %s -- "$absolute")"; digest="$(sha256sum -- "$absolute" | cut -d' ' -f1)"
        else print -u2 '存在特殊资源，保留不清理。'; return 2; fi
        [[ "$(stat -c %d -- "$absolute")" == "$(stat -c %d -- "$base")" ]] || { print -u2 '存在挂载边界，保留不清理。'; return 2; }
        identity="$(resource_identity "$absolute")" || return $?
        mode="$(stat -c %a -- "$absolute")" || return $?
        printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$kind" "$identity" "$mode" "$size" "$digest" "$relative" >> "$destination" || return $?
    done < "$listing"
    rm -- "$listing" || return $?
}
undeploy_content_manifest() { awk -F '\t' 'BEGIN{OFS="\t"}{print $1,$3,$4,$5,$6}' "$1"; }
undeploy_verify_backup() {
    local original="$1" checkpoint="$STATE/.Deployment/undeploy" file="$BACKUPS/JobsIM-undeploy-$(date +%Y%m%d-%H%M%S)-$$.cms" verify staging
    [[ ! -L "$BACKUPS" && ! -L "$RECOVERY" ]] || return 2
    assert_no_symlink_components "$BACKUPS" || return $?
    assert_no_symlink_components "$RECOVERY" || return $?
    mkdir -p -- "$BACKUPS" "$RECOVERY" || return $?
    chmod 700 "$BACKUPS" "$RECOVERY" || return $?
    local needed="$(awk -F '\t' '{sum+=$4}END{printf "%.0f",(sum+1023)/1024}' "$original")" available="$(/bin/df -Pk -- "$BACKUPS" | awk 'NR==2{print $4}')"
    [[ "$needed" =~ ^[0-9]+$ && "$available" =~ ^[0-9]+$ ]] && (( available > needed*2+4194304 )) || { print -u2 '备份及验真空间不足，保留源数据。'; return 2; }
    if [[ ! -f "$RECOVERY/key.pem" ]]; then
        [[ ! -e "$RECOVERY/cert.pem" ]] || return 2
        "$OPENSSL" req -x509 -newkey rsa:3072 -nodes -days 3650 -keyout "$RECOVERY/key.pem" -out "$RECOVERY/cert.pem" -subj '/CN=JobsIM Backup Recovery' > "$checkpoint/backup-key.log" 2>&1 || return $?
    fi
    [[ -f "$RECOVERY/key.pem" && ! -L "$RECOVERY/key.pem" && -O "$RECOVERY/key.pem" && -f "$RECOVERY/cert.pem" && ! -L "$RECOVERY/cert.pem" && -O "$RECOVERY/cert.pem" ]] || return 2
    "$OPENSSL" pkey -in "$RECOVERY/key.pem" -pubout 2>/dev/null > "$checkpoint/key-public.pem" || return $?
    "$OPENSSL" x509 -in "$RECOVERY/cert.pem" -pubkey -noout > "$checkpoint/cert-public.pem" || return $?
    cmp -s "$checkpoint/key-public.pem" "$checkpoint/cert-public.pem" || { print -u2 '恢复证书与私钥不匹配，保留源数据。'; return 2; }
    (set -o pipefail; tar --exclude='./Lock' --exclude='./.Deployment' -czf - -C "$STATE" . -C "$checkpoint" broker-manifest.txt | "$OPENSSL" cms -encrypt -aes-256-gcm -binary -outform DER -out "$file" "$RECOVERY/cert.pem") || return $?
    verify="$(mktemp -d "$BACKUPS/.verify-XXXXXX")" || return $?
    (set -o pipefail; "$OPENSSL" cms -decrypt -binary -inform DER -in "$file" -inkey "$RECOVERY/key.pem" | tar -xzf - -C "$verify") || { print -u2 '备份解密失败，源及现场保留。'; return 2; }
    [[ -f "$verify/broker-manifest.txt" && ! -L "$verify/broker-manifest.txt" ]] && cmp -s "$checkpoint/broker-manifest.txt" "$verify/broker-manifest.txt" || { print -u2 '冷备份broker清单未验真，保留源。'; return 2; }
    rm -- "$verify/broker-manifest.txt" || return $?
    undeploy_snapshot "$verify" "$checkpoint/backup-content.tsv" || return $?
    undeploy_content_manifest "$original" > "$checkpoint/source-content.tsv" || return $?
    undeploy_content_manifest "$checkpoint/backup-content.tsv" > "$checkpoint/verified-content.tsv" || return $?
    cmp -s "$checkpoint/source-content.tsv" "$checkpoint/verified-content.tsv" || { print -u2 '备份内容与所选源快照不同，禁止清理。'; return 2; }
    sha256sum -- "$file" > "$file.sha256" || return $?
    printf '%s\n' "$file" > "$checkpoint/backup.path" || return $?
    # 验真副本逐文件清除；原加密包、恢复钥及失败现场保留。
    find -P "$verify" -depth -type f -exec rm -- {} + || return $?
    find -P "$verify" -depth -type d -exec rmdir -- {} + || return $?
    print "已外置解密并逐文件验真：$file"
}
undeploy_delete_plan() {
    local checkpoint="$STATE/.Deployment/undeploy" plan="$STATE/.Deployment/undeploy/plan.tsv" remaining="$STATE/.Deployment/undeploy/current.tsv" status kind identity mode size digest relative top current row
    undeploy_snapshot "$STATE" "$remaining" || return $?
    while IFS=$'\t' read -r kind identity mode size digest relative; do
        row="$kind"$'\t'"$identity"$'\t'"$mode"$'\t'"$size"$'\t'"$digest"$'\t'"$relative"
        grep -Fx -- "$row" "$plan" >/dev/null || { print -u2 "清理范围出现新对象或内容已变，保留：$relative"; return 2; }
    done < "$remaining"
    while IFS=$'\t' read -r kind identity mode size digest relative; do
        top="${relative%%/*}"; undeploy_protected "$relative" && continue
        status="$(awk -F '\t' -v p="$top" '$4==p{print $1}' "$STATE/.Deployment/resources.tsv")"
        [[ "$status" == created ]] || continue
        resource_path_safe "$relative" || return 2
        if [[ ! -e "$STATE/$relative" ]]; then
            grep -Fx -- "$relative" "$checkpoint/attempted.txt" >/dev/null || { print -u2 "对象未由本轮登记移除，保留现场：$relative"; return 2; }
            continue
        fi
        current="$(resource_identity "$STATE/$relative")"; [[ "$current" == "$identity" ]] || return 2
        if [[ "$kind" == file ]]; then
            [[ "$(stat -c %s -- "$STATE/$relative")" == "$size" && "$(sha256sum -- "$STATE/$relative" | cut -d' ' -f1)" == "$digest" ]] || return 2
        fi
        if [[ "$relative" == frontend-build.json && -d "$REPO/.jobsim-local/mobile" ]]; then
            mobile_files clear || print -u2 '移动端构建资料未清理，请核对本期实例归属和 Node 环境。'
        fi
        printf '%s\n' "$relative" >> "$checkpoint/attempted.txt"
        if [[ "$kind" == directory ]]; then rmdir -- "$STATE/$relative" || return $?
        else rm -- "$STATE/$relative" || return $?; fi
    done < <(LC_ALL=C sort -t $'\t' -k6,6r "$plan")
}
remove_matching_reference() {
    [[ "$STATE" == "$DEFAULT_INSTANCE_STATE" ]] || return 0
    [[ -n "${REF_ID:-}" && -f "$REF_FILE" && ! -L "$REF_FILE" ]] || return 0
    local deployment="$(sed -n 's/^deployment=//p' "$STATE/.Deployment/resources.v1")"
    [[ "$(sed -n '2p' "$REF_FILE")" == "$REF_ID" && "$(sed -n '3p' "$REF_FILE")" == "$deployment" && "$(sed -n '4p' "$REF_FILE")" == "$(id -u)" ]] || return 2
    rm -- "$REF_FILE" || return $?
    rmdir -- "$REF_DIR" 2>/dev/null || print '本机引用目录仍有其他内容，已保留。'
}
configure_undeployment() {
    local page=scope has_mode=0 result phase
    if [[ "$MODE_EXPLICIT" == 0 && "$STATE_EXPLICIT" == 0 ]]; then
        page=mode
        has_mode=1
    fi
    while true; do
        result=0
        case "$page" in
            mode)
                select_instance_mode || return $?
                parse_arguments || return $?
                page=scope
                ;;
            scope)
                find_management_tools || return $?
                assert_owner || return $?
                [[ -d "$STATE" && -f "$STATE/owner" ]] || { print '实例尚未部署，没有移除资源。'; return 11; }
                resource_ledger_validate || return $?
                undeploy_select "$has_mode" || result=$?
                case "$result" in
                    10) page=mode; continue ;;
                    0) ;;
                    *) return "$result" ;;
                esac
                UNDEPLOY_CHECKPOINT="$STATE/.Deployment/undeploy"
                UNDEPLOY_OBSERVED=''
                if [[ "$UNDEPLOY_CHOICE" == cleanup && ( -e "$UNDEPLOY_CHECKPOINT" || -L "$UNDEPLOY_CHECKPOINT" ) ]]; then
                    UNDEPLOY_OBSERVED="$(undeploy_read_checkpoint "$UNDEPLOY_CHECKPOINT")" || return $?
                    IFS=$'\t' read -r phase DATA_POLICY <<< "$UNDEPLOY_OBSERVED"
                    if [[ "$phase" == complete ]]; then
                        print '已完成反部署。数据库目录、应用数据与密钥按约定保留。'
                        return 11
                    fi
                fi
                page=confirm
                ;;
            confirm)
                undeploy_confirm || result=$?
                case "$result" in
                    10) page=scope ;;
                    0)
                        if [[ "$UNDEPLOY_CHOICE" == cleanup && -z "$UNDEPLOY_OBSERVED" && "$DATA_POLICY" == preserve ]]; then page=reset
                        else return 0
                        fi
                        ;;
                    *) return "$result" ;;
                esac
                ;;
            reset)
                RESET_KEEP_LOCK=1 jobsim_reset_maybe undeploy 1 || result=$?
                case "$result" in
                    10) page=confirm ;;
                    *) return "$result" ;;
                esac
                ;;
        esac
    done
}
undeploy_instance() {
    local UNDEPLOY_CHECKPOINT='' UNDEPLOY_OBSERVED='' result=0 phase='' current count=0
    configure_undeployment || result=$?
    case "$result" in
        11) return 0 ;;
        0) ;;
        *) return "$result" ;;
    esac
    local checkpoint="$UNDEPLOY_CHECKPOINT" observed="$UNDEPLOY_OBSERVED"
    if [[ -n "$observed" ]]; then IFS=$'\t' read -r phase DATA_POLICY <<< "$observed"; fi
    if (( LOCK_HELD == 0 )); then acquire_lock || return $?; fi
    resource_ledger_validate || return $?
    if [[ "$UNDEPLOY_CHOICE" == cleanup ]]; then
        if [[ -e "$checkpoint" || -L "$checkpoint" ]]; then
            current="$(undeploy_read_checkpoint "$checkpoint")" || return $?
        else
            current=''
        fi
        [[ "$current" == "$observed" ]] || { print -u2 '反部署检查点在确认期间变化，请重新核对。'; return 2; }
    fi
    RUN_ACTIVE=0
    stop_tunnel || return $?
    stop_backend || return $?
    stop_nats || return $?
    stop_clusters || return $?
    if [[ "$UNDEPLOY_CHOICE" == stop ]]; then release_lock; print '仅停止；部署资料和数据保留，未执行反部署清理。'; return 0; fi
    if [[ -z "$observed" ]]; then
        mkdir "$checkpoint" || return $?
        printf '%s\n' "$DATA_POLICY" > "$checkpoint/policy" || return $?
        if [[ "$DATA_POLICY" != preserve ]]; then write_nats_backup_manifest "$checkpoint/broker-manifest.txt" || return $?; fi
        undeploy_snapshot "$STATE" "$checkpoint/plan.tsv" || return $?
        if [[ "$DATA_POLICY" == backup ]]; then undeploy_verify_backup "$checkpoint/plan.tsv" || return $?; fi
        undeploy_snapshot "$STATE" "$checkpoint/check.tsv" || return $?
        cmp -s "$checkpoint/plan.tsv" "$checkpoint/check.tsv" || { print -u2 '确认后的源内容变化，源与原备份保留，不重新备份后续删。'; return 2; }
        : > "$checkpoint/attempted.txt" || return $?
        print prepared > "$checkpoint/phase" || return $?
    fi
    print deleting > "$checkpoint/phase" || return $?
    undeploy_delete_plan || return $?
    remove_matching_reference || return $?
    local child relative
    while IFS= read -r -d '' child; do
        relative="${child##*/}"
        case "$relative" in Lock|.Deployment) continue ;; esac
        if [[ "$DATA_POLICY" == preserve ]] && undeploy_protected "$relative"; then
            print "按约定保留：$child"
            continue
        fi
        print "保留资源／原点尚未完全还原：$child"; (( count+=1 ))
    done < <(find -P "$STATE" -mindepth 1 -maxdepth 1 -print0)
    if (( count > 0 )); then print partial > "$checkpoint/phase"; release_lock; print -u2 '反部署部分完成；受保护journal／密钥、复用或未知资源保留。禁止将此实例当新部署重建。'; return 2; fi
    print complete > "$checkpoint/phase"; release_lock
    print '已清理清单中本次新建的部署资源，原点审计及应保留的数据仍在。'
}

# 只对本入口持锁且已有清单的实际创建点登记。
record_resource_if_managed() {
    [[ -f "$STATE/.Deployment/resources.v1" && "${LOCK_HELD:-0}" == 1 ]] || return 0
    record_resource "$1"
}
record_replacement() {
    [[ -f "$STATE/.Deployment/resources.v1" && "${LOCK_HELD:-0}" == 1 ]] || return 0
    local relative="$1" old="$2" row status kind identity output="$STATE/.Deployment/.replace-$$"
    row="$(awk -F '\t' -v p="$relative" '$4==p{print}' "$STATE/.Deployment/resources.tsv")"
    IFS=$'\t' read -r status kind identity relative <<< "$row"
    [[ "$identity" == "$old" ]] && resource_path_safe "$relative" || return 2
    printf '%s\t%s\t%s\n' "$relative" "$old" "$(resource_identity "$STATE/$relative")" >> "$STATE/.Deployment/replacements.tsv" || return $?
    awk -F '\t' -v p="$relative" '$4!=p{print}' "$STATE/.Deployment/resources.tsv" > "$output" || return $?
    printf '%s\t%s\t%s\t%s\n' "$status" "$kind" "$(resource_identity "$STATE/$relative")" "$relative" >> "$output" || return $?
    mv -- "$output" "$STATE/.Deployment/resources.tsv"
}

# 回到上一页前消化当前页排队的重复键和回车。
jobs_config_drain_input() {
    local pending discarded=0
    [[ -t 0 ]] || return 0
    while (( discarded < 128 )); do
        IFS= read -rsN 1 -t 0.2 pending || return 0
        discarded=$((discarded + 1))
    done
    return 130
}

# 左箭头和取消走独立状态，输入和回车继续保留原用途。
jobs_config_read() {
    local key kind ending
    JOBS_CONFIG_ANSWER=''
    if [[ ! -t 0 ]]; then
        jobs_prompt_print "$1"
        IFS= read -r JOBS_CONFIG_ANSWER || return 130
        return 0
    fi
    local prompt="$1"
    if [[ "${2:-1}" == 1 ]]; then prompt+="（← 回到上一页配置）"; fi
    jobs_prompt_print "$prompt"
    while IFS= read -rsN 1 key; do
        case "$key" in
            $'\n'|$'\r') printf '\n'; return 0 ;;
            $'\x04') break ;;
            $'\x7f'|$'\b')
                if [[ -n "$JOBS_CONFIG_ANSWER" ]]; then
                    JOBS_CONFIG_ANSWER="${JOBS_CONFIG_ANSWER%?}"
                    printf '\b \b'
                fi
                ;;
            $'\e')
                IFS= read -rsN 1 -t 0.2 kind || break
                if [[ "$kind" == $'\e' ]]; then
                    IFS= read -rsN 1 -t 0.2 kind || break
                fi
                if [[ "$kind" == '[' || "$kind" == O ]]; then
                    ending=''
                    while :; do
                        IFS= read -rsN 1 -t 0.2 key || { key=''; break; }
                        case "$key" in
                            [[:alpha:]]|'~') break ;;
                            *) ending+="$key" ;;
                        esac
                    done
                    if [[ "$key" == D || "$key" == d ]]; then
                        case "$ending" in *[!0-9\:\;]*) break ;; esac
                        JOBS_CONFIG_ANSWER=''
                        jobs_config_drain_input || return $?
                        printf '\n'
                        return 10
                    fi
                    [[ -n "$key" ]] || break
                fi
                ;;
            [[:print:]]|$'\t')
                JOBS_CONFIG_ANSWER+="$key"
                printf '%s' "$key"
                ;;
        esac
    done
    printf '\n'
    return 130
}

# fzf 报告的左键必须先于无匹配状态解析。
select_config_item() {
    local allow_back="$1" prompt="$2" header="$3" selected result=0
    shift 3
    local -a keys=(--bind='up:up,down:down,esc:abort,ctrl-c:abort')
    if [[ "$allow_back" == 1 ]]; then
        keys+=(--expect=left,shift-left,alt-left,ctrl-left,ctrl-shift-left,alt-shift-left,ctrl-alt-left,ctrl-alt-shift-left)
        header="$header ← 回到上一页配置。"
    fi
    selected="$(printf '%s\n' "$@" | FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' "$FZF_BIN" --no-sort --no-multi --delimiter=$'\t' --with-nth=2 --layout=reverse --no-height --border "${keys[@]}" --prompt="$prompt > " --header="$header")" || result=$?
    if [[ "$allow_back" == 1 ]]; then
        case "$result:${selected%%$'\n'*}" in
            0:left|1:left|0:*-left|1:*-left)
                jobs_config_drain_input < /dev/tty || return $?
                return 10
                ;;
        esac
    fi
    if (( result == 1 || result == 130 )); then return 130; fi
    (( result == 0 )) || return "$result"
    selected="${selected#$'\n'}"
    [[ -n "$selected" ]] || return 130
    printf '%s\n' "$selected"
}

confirm_enter() {
    local answer
    jobs_prompt_print "$1 [回车继续；其它输入或EOF取消]："
    IFS= read -r answer || return 130
    [[ -z "$answer" ]] || return 130
}
linux_platform_check() {
    [[ "$(uname -s)" == Linux && "${BASH_VERSINFO[0]}" -ge 4 ]] || { print -u2 '须在对应Linux发行版使用Bash4+；当前宿主未执行Linux部署。'; return 2; }
    local actual="$(sed -n 's/^ID=//p' /etc/os-release | tr -d '"')"
    case "$DISTRO:$actual" in Ubuntu:ubuntu|Debian:debian|RockyLinux:rocky|AlibabaCloudLinux:alinux|AlibabaCloudLinux:alibaba) ;; *) print -u2 "发行版不匹配：本入口=$DISTRO，当前=$actual。"; return 2 ;; esac
}
assert_no_symlink_components() {
    local path="$1" component current=''; local -a pieces
    [[ "$path" == /* ]] || return 2
    IFS='/' read -r -a pieces <<< "$path"
    for component in "${pieces[@]}"; do [[ -n "$component" ]] || continue; current="$current/$component"; [[ ! -L "$current" ]] || { print -u2 '路径含符号链接祖先，保留并停止。'; return 2; }; done
}
configure_mode_state() {
    if [[ -n "${JOBS_DEPLOY_ROOT:-}" ]]; then
        if [[ "$JOBS_DEPLOY_ROOT" != /* || ! -f "$JOBS_DEPLOY_ROOT/项目代码/服务端代码/Go/go.mod" ]]; then
            print -u2 "JOBS_DEPLOY_ROOT 需指向本期 JobsIM 工程的绝对路径。"
            return 2
        fi
        REPO="$(cd -P -- "$JOBS_DEPLOY_ROOT" && pwd -P)" || return 2
    fi
    REPO_ID="$(printf '%s' "$REPO" | sha256sum | cut -c1-16)"
    if (( STATE_EXPLICIT == 0 )); then
        REFERENCE_NAME="linux-$DISTRO-$DEPLOY_MODE.ref"
        read_instance_reference || return $?
        STATE="${XDG_STATE_HOME:-$HOME/.local/state}/JobsIM/Instances/$REPO_ID-$DISTRO-$DEPLOY_MODE"; DEFAULT_INSTANCE_STATE="$STATE"
    else
        DEFAULT_INSTANCE_STATE=''; REF_ID=''; REF_DEPLOYMENT=''; RELOCATE_OWNER=0
        REF_DIR=''; REF_FILE=''
    fi
}
bootstrap_tool() {
    local tool="$1" row version filename digest url kind archive stage candidate
    row="$(awk -F '\t' -v t="$tool" -v a="$MACHINE_ARCH" '$1==t&&$2=="linux"&&$3==a{print}' "$JOBSIM_ASSETS/deploy-tools.lock.tsv")"
    [[ "$(printf '%s\n' "$row" | wc -l | tr -d ' ')" == 1 && -n "$row" ]] || return 2
    install_tool_row "$row"
}
tool_version() {
    case "$1" in
        go) GOROOT= GOTOOLCHAIN=local "$2" version | sed -nE 's/^go version go([0-9]+\.[0-9]+\.[0-9]+).*/\1/p' ;;
        node) "$2" --version | sed -nE 's/^v([0-9]+\.[0-9]+\.[0-9]+)$/\1/p' ;;
        fzf) "$2" --version | sed -nE 's/^([0-9]+\.[0-9]+\.[0-9]+).*/\1/p' ;;
        nats-server) "$2" --version | sed -nE 's/.*v([0-9]+\.[0-9]+\.[0-9]+).*/\1/p' ;;
        cloudflared) "$2" --version | sed -nE 's/^cloudflared version ([0-9]+\.[0-9]+\.[0-9]+).*/\1/p' ;;
    esac
}
tool_healthy() {
    [[ -n "$2" && -x "$2" && -n "$(tool_version "$1" "$2")" ]] || return 1
    case "$1" in
        go) GOROOT= GOTOOLCHAIN=local "$2" env GOOS GOARCH >/dev/null ;;
        node) "$2" -e 'if(!globalThis.fetch||!AbortSignal.any||!globalThis.crypto)process.exit(1)' && [[ -x "$(dirname -- "$2")/npm" ]] && PATH="$(dirname -- "$2"):$PATH" "$(dirname -- "$2")/npm" --version >/dev/null ;;
        fzf) FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' "$2" --help | grep -F -- --expect >/dev/null ;;
        cloudflared)
            local help binary_format binary_machine
            binary_format="$(od -An -v -t x1 -N 6 -- "$2" | tr -d '[:space:]')" || return 1
            binary_machine="$(od -An -v -t x1 -j 18 -N 2 -- "$2" | tr -d '[:space:]')" || return 1
            case "${MACHINE_ARCH:-}:$binary_format:$binary_machine" in
                amd64:7f454c460201:3e00|arm64:7f454c460201:b700) ;;
                *) return 1 ;;
            esac
            help="$("$2" tunnel --help 2>&1)" || return 2
            [[ "$help" == *--url* && "$help" == *--config* && "$help" == *--origin-ca-pool* &&
               "$help" == *--origin-server-name* && "$help" == *--no-autoupdate* ]] ;;
        nats-server) "$2" --help 2>&1 | grep -F -- --config >/dev/null ;;
    esac
}
# 仅解析公网出口地区，不输出或保存 IP。
jobs_download_region() {
  local trace code=0
  JOBS_ROUTE_REGION="${JOBS_DOWNLOAD_REGION:-}"
  if [ -z "$JOBS_ROUTE_REGION" ]; then
    trace="$(curl -q -fsS --proto '=https' --connect-timeout 2 --max-time 3 --max-filesize 4096 \
      https://www.cloudflare.com/cdn-cgi/trace 2>/dev/null)" || code=$?
    [ "$code" -lt 128 ] || return "$code"
    if [ "$code" -eq 0 ]; then
      JOBS_ROUTE_REGION="$(printf '%s\n' "$trace" | LC_ALL=C awk '/^loc=/{n++; if ($0 ~ /^loc=[A-Z][A-Z]$/) c=substr($0,5)} END{if (n==1) print c}')"
    fi
  fi
  case "$JOBS_ROUTE_REGION" in
    CN|cn) JOBS_ROUTE_REGION=CN ;;
    XX|T1|'') JOBS_ROUTE_REGION=unknown ;;
    [A-Z][A-Z]|overseas|OVERSEAS) JOBS_ROUTE_REGION=overseas ;;
    *) JOBS_ROUTE_REGION=unknown ;;
  esac
}
jobs_download_route_notice() {
  if [ -n "$2" ] && jobsim_display_color >&2; then
    printf '下载出口 %s · \033[34;4m%s\033[0m\n' "$1" "$2" >&2
  else
    printf '下载出口 %s · %s\n' "$1" "${2:-未取得有效样本，沿用原配置}" >&2
  fi
}
# 只查询公网出口地区。包索引做小流量传输探测，失败不重放安装命令。
jobs_package_source() {
  local official="$1" mirror="$2" probe="$3" region
  local origin rate best=0 code
  JOBS_PACKAGE_SOURCE=''
  command -v curl >/dev/null 2>&1 || return 0
  jobs_download_region || return $?
  region="$JOBS_ROUTE_REGION"
  case "$region" in CN) set -- "$mirror" "$official" ;; *) set -- "$official" ;; esac
  for origin in "$@"; do
    code=0
    rate="$( { curl -q -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 2 --max-time 4 \
      --max-filesize 1048576 --speed-limit 32768 --speed-time 3 \
      --write-out '\n%{http_code} %{size_download} %{speed_download} %{time_starttransfer}\n' \
      "$origin/$probe" 2>/dev/null || printf '\nFAILED %s\n' "$?"; } | LC_ALL=C awk '
        /"name"[[:space:]]*:/ || /<a [^>]*href=.*(whl|tar\.gz)/ || /^v[0-9]+\.[0-9]+\.[0-9]+/ {valid=1}
        END{if ($1=="FAILED") exit $2; if (valid && $1==200 && $2>0 && $3>0) print int(($2<16384 && $4<1) ? 65536 : $3)}')" || code=$?
    [ "$code" -lt 128 ] || return "$code"
    [ "$code" -eq 0 ] || continue
    case "$rate" in ''|*[!0-9]*) continue ;; esac
    if [ "$rate" -gt "$best" ]; then best="$rate"; JOBS_PACKAGE_SOURCE="$origin"; fi
    if [ "$rate" -ge 32768 ]; then break; fi
  done
  jobs_download_route_notice "$region" "$JOBS_PACKAGE_SOURCE"
}
# 保留用户 GOENV、私有源、显式空值和离线配置，不改变校验数据库。
jobs_go_source() {
  local config proxy
  [ -z "${GOPROXY+x}" ] || return 0
  config="$(GOTOOLCHAIN=local "$1" env GOENV 2>/dev/null)" || return 0
  if [ "$config" != off ] && [ -f "$config" ]; then
    [ -r "$config" ] && ! grep -q '^GOPROXY=' "$config" || return 0
  fi
  proxy="$(GOTOOLCHAIN=local "$1" env GOPROXY 2>/dev/null)" || return 0
  [ "$proxy" = 'https://proxy.golang.org,direct' ] || return 0
  jobs_package_source https://proxy.golang.org https://goproxy.cn 'golang.org/x/text/@v/list' || return $?
  case "$JOBS_PACKAGE_SOURCE" in
    https://goproxy.cn) export GOPROXY='https://goproxy.cn|https://proxy.golang.org|direct' ;;
    https://proxy.golang.org) export GOPROXY='https://proxy.golang.org|direct' ;;
  esac
}
# 只为有官方 SHA256 锁的 Go / Node 归档切换传输源，校验仍由原流程执行。
jobs_archive_source() {
  local mirror
  JOBS_ARCHIVE_URL="$1" JOBS_ARCHIVE_NEXT='' JOBS_ARCHIVE_SPEED=1024 JOBS_ARCHIVE_SECONDS=45
  command -v curl >/dev/null 2>&1 || return 0
  case "$1" in
    https://go.dev/dl/go[0-9]*.tar.gz) mirror="https://mirrors.aliyun.com/golang/${1##*/}" ;;
    https://nodejs.org/dist/v[0-9]*/node-v*.tar.*) mirror="https://npmmirror.com/mirrors/node/${1#https://nodejs.org/dist/}" ;;
    *) return 0 ;;
  esac
  jobs_download_region || return $?
  if [ "$JOBS_ROUTE_REGION" = CN ]; then
    JOBS_ARCHIVE_URL="$mirror" JOBS_ARCHIVE_NEXT="$1"
  else
    case "$1" in
      https://go.dev/dl/*) JOBS_ARCHIVE_NEXT="https://dl.google.com/go/${1##*/}" ;;
      https://nodejs.org/dist/*) JOBS_ARCHIVE_NEXT="https://nodejs.org/download/release/${1#https://nodejs.org/dist/}" ;;
    esac
  fi
  JOBS_ARCHIVE_SPEED=32768 JOBS_ARCHIVE_SECONDS=20
  jobs_download_route_notice "$JOBS_ROUTE_REGION" "$JOBS_ARCHIVE_URL"
}

jobs_archive_fallback() {
  [ -n "$JOBS_ARCHIVE_NEXT" ] || return 1
  case "$1:${2:-}" in
    5:*|6:*|7:*|16:*|18:*|28:*|33:*|35:*|52:*|55:*|56:*|92:*|22:403|22:404|22:408|22:429|22:5??|22:) ;;
    *) return 1 ;;
  esac
  JOBS_ARCHIVE_URL="$JOBS_ARCHIVE_NEXT" JOBS_ARCHIVE_NEXT='' JOBS_ARCHIVE_SPEED=1024 JOBS_ARCHIVE_SECONDS=45
  printf '下载过慢或不可用，切换到 %s，仍核对官方摘要。\n' "$JOBS_ARCHIVE_URL" >&2
}

install_tool_row() {
    local row="$1" single_attempt="${2:-0}" tool os arch version filename digest url kind target archive stage candidate count status bytes headers
    IFS=$'\t' read -r tool os arch version filename digest url kind <<< "$row"
    [[ "$os/$arch" == "linux/$MACHINE_ARCH" && "$version" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ && "$digest" =~ ^[0-9a-f]{64}$ && "$filename" != */* && "$url" == https://* && "$kind" != unsupported ]] || return 2
    case "$tool" in go|fzf|cloudflared|node|nats-server) ;; *) return 2 ;; esac
    target="$TOOLS_ROOT/$tool/$version-$MACHINE_ARCH"
    [[ ! -L "$target" && ! -L "$TOOLS_ROOT/$tool" ]] || return 2
    if [[ -f "$target/receipt.tsv" ]] && cmp -s <(printf '%s\n' "$row") "$target/receipt.tsv"; then
        TOOL_RESULT="$(find -P "$target" -type f -name "$tool" ! -path '*/node_modules/*' -perm /111 | head -1)"
        [[ "$tool" != node ]] || TOOL_RESULT="$target/Content/bin/node"
        [[ "$tool" != go ]] || TOOL_RESULT="$target/Content/go/bin/go"
        tool_healthy "$tool" "$TOOL_RESULT" && return 0
        print -u2 '原机器工具缓存损坏；保留原件，不覆盖。'; return 2
    fi
    [[ ! -e "$target" ]] || { print -u2 '机器工具目标已有未知对象，保留。'; return 2; }
    mkdir -p "$TOOLS_ROOT/Downloads" "$TOOLS_ROOT/$tool" || return $?
    archive="$TOOLS_ROOT/Downloads/$digest-$filename"
    if [[ ! -f "$archive" || "$(sha256sum "$archive" | cut -d' ' -f1)" != "$digest" ]]; then
        local delay=1
        jobs_archive_source "$url" || return $?
        url="$JOBS_ARCHIVE_URL"
        while :; do
            headers="$(curl -q --proto-redir '=https' --fail --silent --show-error --head --location --proto '=https' --tlsv1.2 --connect-timeout 10 --max-time 30 "$url")" || {
                status=$?
                if jobs_archive_fallback "$status"; then url="$JOBS_ARCHIVE_URL"; continue; fi
                return "$status"
            }
            bytes="$(printf '%s\n' "$headers" | tr -d '\r' | awk 'tolower($1)~/^http\//{n=""}tolower($1)=="content-length:"{n=$2}END{print n}')"
            if [[ ! "$bytes" =~ ^[1-9][0-9]{0,14}$ ]] && jobs_archive_fallback 18; then url="$JOBS_ARCHIVE_URL"; continue; fi
            [[ "$bytes" =~ ^[1-9][0-9]{0,14}$ ]] || { print -u2 '官方资产未提供可核对字节数，无法预留下载空间；保留现有工具。'; return 2; }
            deploy_notice '0;34' "来源｜$tool ${version}｜$url → $archive"
            local transfer_error previous
            local -a transfer_display=(tee -a /dev/stderr)
            disk_budget_bytes "$TOOLS_ROOT/Downloads" "$bytes" || return $?
            if deploy_interactive_output; then
                previous="$(stat -c '%s:%y' -- "$archive.part" 2>/dev/null)" || previous=""
                transfer_display=(render_deploy_stage "$SECONDS" "$$" "$archive.part" "$bytes" "$previous")
            fi
            status=0
            transfer_error="$(
                LC_ALL=C curl -q --proto-redir '=https' --fail --location --proto '=https' --tlsv1.2 \
                    --connect-timeout 10 --speed-limit "$JOBS_ARCHIVE_SPEED" --speed-time "$JOBS_ARCHIVE_SECONDS" --max-filesize "$bytes" \
                    --silent --show-error --output "$archive.part" "$url" 2>&1 | "${transfer_display[@]}"
                exit "${PIPESTATUS[0]}"
            )" || status=$?
            if (( status == 0 )); then break; fi
            if jobs_archive_fallback "$status"; then url="$JOBS_ARCHIVE_URL"; continue; fi
            (( ! single_attempt )) || return "$status"
            disk_budget_bytes "$TOOLS_ROOT/Downloads" 0 || return $?
            if (( status == 23 )) || grep -Eiq 'failure writing output|failed writing (body|received data)|no space left|disk quota exceeded' <<< "$transfer_error"; then
                print -u2 '本地下载写入失败，停止重试并保留现场。'
                return "$status"
            fi
            case "$status" in 6|7|18|28|35|52|55|56) print "网络暂不可用，${delay}秒后重试；Ctrl+C取消。"; sleep "$delay"; (( delay < 15 )) && delay=$((delay*2)); (( delay <= 15 )) || delay=15 ;; *) return "$status" ;; esac
        done
        [[ "$(sha256sum "$archive.part" | cut -d' ' -f1)" == "$digest" ]] || { print -u2 '官方下载摘要不一致，保留部分文件并停止。'; return 2; }
        mv -- "$archive.part" "$archive" || return $?
    fi
    if [[ "$kind" == binary ]]; then bytes="$(stat -c %s -- "$archive")" || return $?
    else bytes="$(set -o pipefail; gzip -dc -- "$archive" | wc -c | tr -d ' ')" || return $?; fi
    disk_budget_bytes "$TOOLS_ROOT/$tool" "$bytes" || return $?
    stage="$(mktemp -d "$TOOLS_ROOT/$tool/.prepare-XXXXXX")" || return $?
    mkdir "$stage/Content" || return $?
    if [[ "$kind" == binary ]]; then cp -- "$archive" "$stage/Content/$tool" || return $?; chmod 700 "$stage/Content/$tool" || return $?
    else
        [[ "$kind" == tar.gz || "$kind" == tgz ]] || return 2
        tar -tzf "$archive" > "$stage/archive.list" || return $?
        if grep -Eq '(^/|(^|/)\.\.(/|$))' "$stage/archive.list"; then print -u2 '归档路径异常，保留现场。'; return 2; fi
        if [[ "$tool" == node ]]; then tar -xzf "$archive" --strip-components=1 -C "$stage/Content" || return $?
        else tar -xzf "$archive" -C "$stage/Content" || return $?; fi
    fi
    candidate="$(find -P "$stage/Content" -type f -name "$tool" ! -path '*/node_modules/*' -perm /111 | head -1)"
    tool_healthy "$tool" "$candidate" || { print -u2 '机器工具候选实际健康检查失败，不采用。'; return 2; }
    printf '%s\n' "$row" > "$stage/receipt.tsv" || return $?
    mv -T -- "$stage" "$target" || return $?
    TOOL_RESULT="${candidate/"$stage"/"$target"}"
}
prepare_menu_tools() {
    linux_platform_check || return $?
    case "$(uname -m)" in x86_64) MACHINE_ARCH=amd64 ;; aarch64|arm64) MACHINE_ARCH=arm64 ;; *) print -u2 '不支持的CPU架构。'; return 2 ;; esac
    TOOLS_ROOT="${JOBS_IM_TOOLS_ROOT:-${XDG_DATA_HOME:-$HOME/.local/share}/JobsTools/JobsIM}"
    assert_no_symlink_components "$TOOLS_ROOT" || return $?
    [[ "$TOOLS_ROOT" == /* && "$TOOLS_ROOT" != "$REPO" && "$TOOLS_ROOT" != "$REPO"/* && "$TOOLS_ROOT" != "$STATE" && "$TOOLS_ROOT" != "$STATE"/* && "$STATE" != "$TOOLS_ROOT"/* && ! -L "$TOOLS_ROOT" ]] || return 2
    FZF_BIN="${JOBS_IM_FZF_BIN:-$(command -v fzf || true)}"
    if ! tool_healthy fzf "$FZF_BIN"; then
        if (( YES == 0 )) && [[ "$ACTION" != menu ]]; then
            [[ -t 0 ]] || { print -u2 '缺少可用的 fzf；非交互执行须显式传 --yes 才可准备工具。'; return 2; }
            confirm_enter "缺少可用的 fzf，将下载锁定版本到：$TOOLS_ROOT" || return $?
        fi
        bootstrap_tool fzf || return $?
        FZF_BIN="$TOOL_RESULT"
    fi
}

# 只在配置尚未完成时处理返回；业务流程在本函数成功返回后启动。
configure_deployment() {
    local page=mode previous=mode result chosen initial_url="${JOBS_IM_PUBLIC_URL:-}" mode_page=1
    if [[ "$ACTION" != menu && "$MODE_EXPLICIT" == 1 ]]; then
        mode_page=0
        configure_public_mode || return $?
        if [[ "$DEPLOY_MODE" == local ]]; then page=lan; else previous=''; page=confirm; fi
    fi
    ACTION=run
    while true; do
        result=0
        case "$page" in
            mode)
                JOBS_IM_PUBLIC_URL="$initial_url"
                chosen="$(select_config_item 0 '部署模式' '↑/↓ 选择，回车确认，Esc 取消。' $'local\t本地调试（同一网络真机）' $'server\t正式上线（正式 HTTPS）')" || return $?
                DEPLOY_MODE="${chosen%%$'\t'*}"
                configure_mode_state || return $?
                if [[ "$DEPLOY_MODE" == server && -z "$initial_url" ]]; then page=server; continue; fi
                configure_public_mode || return $?
                if [[ "$DEPLOY_MODE" == local ]]; then page=lan; else previous=mode; page=confirm; fi
                ;;
            server)
                jobs_config_read '服务器正式HTTPS地址（仅origin；空行取消）：' || result=$?
                case "$result" in
                    10) page=mode; continue ;;
                    0) JOBS_IM_PUBLIC_URL="$JOBS_CONFIG_ANSWER" ;;
                    *) return "$result" ;;
                esac
                configure_public_mode || return $?
                previous=server
                page=confirm
                ;;
            lan)
                parse_arguments || return $?
                configure_lan_access "$mode_page" || result=$?
                case "$result" in
                    10) page=mode ;;
                    0) page=delivery ;;
                    *) return "$result" ;;
                esac
                ;;
            delivery)
                QUICK_REQUESTED=0
                local delivery_back=1
                if [[ -n "${JOBS_IM_LAN_IP:-}" ]] && (( mode_page == 0 )); then delivery_back=0; fi
                if [[ -n "$ACCESS_REQUEST" ]]; then
                    chosen="$ACCESS_REQUEST"
                else
                    chosen="$(select_config_item "$delivery_back" '本地调试访问方式' '↑/↓ 选择，按回车确认当前项。默认局域网 IP。Esc 取消。' $'lan\t局域网 IP（同网真机，默认）' $'quick\t局域网 IP ＋ 临时 HTTPS 域名（Cloudflare Tunnel）')" || result=$?
                fi
                case "$result" in
                    10)
                        if [[ -z "${JOBS_IM_LAN_IP:-}" ]]; then page=lan
                        elif (( mode_page )); then page=mode
                        else return 130
                        fi
                        ;;
                    0)
                        case "${chosen%%$'\t'*}" in
                            quick)
                                QUICK_REQUESTED=1
                                deploy_notice '0' '已选本地调试访问方式：局域网和 Cloudflare Tunnel。'
                                ;;
                            lan) deploy_notice '0' '已选本地调试访问方式：仅局域网。' ;;
                            *) return 2 ;;
                        esac
                        previous=delivery
                        page=confirm
                        ;;
                    *) return "$result" ;;
                esac
                ;;
            confirm)
                parse_arguments || return $?
                assert_owner || return $?
                if [[ -n "$previous" ]]; then confirm_action 1 || result=$?; else confirm_action || result=$?; fi
                case "$result" in
                    10) page="$previous" ;;
                    0) page=reset ;;
                    *) return "$result" ;;
                esac
                ;;
            reset)
                RESET_KEEP_LOCK=1 jobsim_reset_maybe deploy 1 || result=$?
                case "$result" in
                    10) page=confirm ;;
                    *) return "$result" ;;
                esac
                ;;
        esac
    done
}

# 只接受当前活动接口的 RFC1918 地址。多网卡时通过选择器明确目标。
private_lan_addresses() {
    ip -o -4 address show up scope global | awk '
        { split($4, cidr, "/"); split(cidr[1], octet, ".");
          if ($3 == "inet" && (octet[1] == 10 || (octet[1] == 172 && octet[2]>=16 && octet[2]<=31) || (octet[1] == 192 && octet[2] == 168)))
              printf "%s\t%s\n", cidr[1], $2 }
    '
}
configure_lan_access() {
    local allow_back="${1:-0}" candidates selected address="${JOBS_IM_LAN_IP:-}"
    local -a rows
    candidates="$(private_lan_addresses)" || { print -u2 '无法读取活动接口，请核对 iproute2 和网络连接。'; return 2; }
    [[ -n "$candidates" ]] || { print -u2 '未发现可用的局域网 IPv4。'; return 2; }
    if [[ -n "$address" ]]; then
        printf '%s\n' "$candidates" | cut -f1 | grep -Fxq -- "$address" || { print -u2 '指定的 JOBS_IM_LAN_IP 不在活动私网接口上。'; return 2; }
    else
        mapfile -t rows < <(printf '%s\n' "$candidates" | awk -F '\t' '{ printf "%s\t%s ｜ %s\n", $1, $1, $2 }')
        selected="$(select_config_item "$allow_back" '选择与手机同网的 IP' '↑/↓ 选择，回车确认，Esc 取消。' "${rows[@]}")" || return $?
        address="${selected%%$'\t'*}"
        printf '%s\n' "$candidates" | cut -f1 | grep -Fxq -- "$address" || return 2
    fi
    PUBLIC_HOST="$address"; PUBLIC_URL="https://$address:$HTTPS_PORT"
    print '局域网调试只开放选定私网地址的 HTTPS 网关；手机设置在健康检查后显示。'
}
select_instance_mode() {
    local selected
    selected="$(printf '%s\n' $'local\t本地部署实例（局域网调试／历史实例）' $'server\t服务器部署实例' | FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' "$FZF_BIN" --no-sort --no-multi --delimiter=$'\t' --with-nth=2 --layout=reverse --no-height --border --prompt='选择原实例模式 > ')" || return 130
    case "$selected" in local$'\t'*) DEPLOY_MODE=local ;; server$'\t'*) DEPLOY_MODE=server ;; *) return 130 ;; esac
    configure_mode_state
}
configure_public_mode() {
    case "$DEPLOY_MODE" in local) LOCAL_ACCESS=lan ;; server)
        LOCAL_ACCESS=local
        PUBLIC_URL="${JOBS_IM_PUBLIC_URL:-}"
        [[ "$PUBLIC_URL" =~ ^https://([a-zA-Z0-9][a-zA-Z0-9.-]*)(:[1-9][0-9]{0,4})?/?$ ]] || { print -u2 '服务器模式须显式提供真实HTTPS origin，不接受凭据、路径、查询或片段。'; return 2; }
        local public_port="${BASH_REMATCH[2]#:}"
        [[ -z "$public_port" ]] || (( 10#$public_port <= 65535 )) || { print -u2 '正式 HTTPS 端口超过 65535。'; return 2; }
        PUBLIC_HOST="${BASH_REMATCH[1]}"; PUBLIC_URL="${PUBLIC_URL%/}"
        case "$(printf '%s' "$PUBLIC_HOST" | LC_ALL=C tr '[:upper:]' '[:lower:]')" in localhost|127.*|0.0.0.0) print -u2 '服务器模式拒绝回环或监听地址，不能把本地模式贴成服务器标签。'; return 2 ;; esac
        ;;
        *) return 2 ;;
    esac
}
machine_budget_check() {
    local cores="$(getconf _NPROCESSORS_ONLN)" total available
    total="$(awk '/^MemTotal:/{print $2}' /proc/meminfo)"; available="$(awk '/^MemAvailable:/{print $2}' /proc/meminfo)"
    print "机器体检｜CPU=$cores｜总内存KiB=$total｜可用内存KiB=$available；未测定最低硬件档。"
    disk_budget_bytes "$STATE" 0
}
disk_budget_bytes() {
    local directory="$1" bytes="$2" available available_bytes reserve_bytes=4294967296 report
    [[ "$bytes" =~ ^[0-9]{1,15}$ ]] || return 2
    available="$(/bin/df -Pk -- "$directory" | awk 'NR==2{print $4}')" || return $?
    [[ "$available" =~ ^[0-9]+$ ]] || { print -u2 '无法读取实际可用磁盘容量。'; return 2; }
    available_bytes=$((available*1024))
    report="$(LC_ALL=C awk -v available="$available_bytes" -v reserve="$reserve_bytes" -v budget="$bytes" 'BEGIN {
        printf "磁盘门禁：实际可用=%.2f GB；保留=%.2f GB；本步预算=%.2f GB", available/1e9, reserve/1e9, budget/1e9
    }')" || return $?
    deploy_notice '0' "$report"
    (( available_bytes >= bytes+reserve_bytes )) || { print -u2 '预留本步预算后，可用磁盘不足 4.29 GB，暂停下载、解包或构建。'; return 2; }
}
files_actual_bytes() {
    local list file size total=0
    list="$(mktemp "$BACKUPS/.byte-budget-XXXXXX")" || return $?
    find -P "$@" -type f -print0 > "$list" || return $?
    while IFS= read -r -d '' file; do
        [[ ! -L "$file" ]] || return 2
        size="$(stat -c %s -- "$file")" || return $?
        [[ "$size" =~ ^[0-9]{1,15}$ ]] || return 2
        total=$((total+size))
    done < "$list"
    rm -- "$list" || return $?
    printf '%s\n' "$total"
}
collect_module_update_report() {
    local output="$1"; shift
    "$VERSION_TOOL" --module-report "$@" > "$output"
}
offer_backend_upgrade() {
    local module="$1" manifest="$2" report="$3" answer go result=0
    if (( YES == 1 )) || [[ ! -t 0 || ! -t 1 ]]; then
        deploy_notice '0' '非交互部署跳过后端依赖更新。'
        return 0
    fi
    deploy_notice '0' '更新将在隔离清单中核对版本并运行回归，通过后写回源码 go.mod 和 go.sum。'
    jobs_prompt_print '直接回车更新后端依赖，输入任意字符后回车跳过：'
    if ! IFS= read -r answer || [[ -n "$answer" ]]; then
        deploy_notice '0' '已跳过后端依赖更新。'
        return 0
    fi
    go="$(realpath -- "$GO_TOOL")" || return $?
    run_deploy_stage '永久更新后端依赖' "$module" "$VERSION_TOOL" --upgrade-module-report \
        --go-bin "$go" --module-dir "$module" --modfile "$manifest" --update-report "$report" || result=$?
    backend_module_update_complete "$module" || return $?
    case "$result" in
        0) deploy_notice '1;32' '后端依赖已通过回归，源码依赖锁已更新。' ;;
        2) deploy_notice '1;33' '候选未能通过验证或提交，请查看上方诊断。部署继续读取当前源码锁。' ;;
        *) return "$result" ;;
    esac
}
# 保留原始列值，等全部工具检查结束后按内容决定列宽。
tool_version_row() {
    printf '%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" "$5"
}
show_tool_versions() {
    local table
    table="$(jobsim_render_tool_table "$@")" || return $?
    deploy_notice '0;34' "$table"
}
# 解析官方版本，核对后汇总当前工具、采用版本与路径。
prepare_current_tools() {
    local go="${JOBS_IM_GO:-$(command -v go || true)}" tool row status delay version explicit candidate target best best_version go_minimum
    local initial_go='' current_version selected_version tool_label installed_path postgresql_target='' postgresql_version
    local -a resolver_args version_rows=()
    go_minimum="$(awk '$1 == "go" {print $2; exit}' "$REPO/项目代码/服务端代码/Go/go.mod")" || return $?
    [[ "$go_minimum" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ ]] || { print -u2 '后端 go.mod 缺少有效的 Go 最低版本。'; return 2; }
    if [[ -x "$go" ]]; then initial_go="$(tool_version go "$go" || true)"; fi
    if ! tool_healthy go "$go"; then bootstrap_tool go || return $?; go="$TOOL_RESULT"; fi
    GO_TOOL="$go"
    jobs_go_source "$GO_TOOL" || return $?
    SESSIONS="$STATE/Sessions"; mkdir -p "$SESSIONS"; record_resource Sessions
    RUN_DIR="$(mktemp -d "$SESSIONS/run-XXXXXX")"; LOG_FILE="$RUN_DIR/operation.log"; : > "$LOG_FILE"
    terminal_notice
    GOROOT= GOWORK=off GOTOOLCHAIN=local run_deploy_stage '编译工具版本解析器' "$JOBSIM_ASSETS/依赖版本" "$go" build -buildvcs=false -mod=readonly -o "$RUN_DIR/versions" . || return $?
    VERSION_TOOL="$RUN_DIR/versions"
    for tool in go fzf node nats-server postgres; do
        resolver_args=(--tool "$tool" --os linux --arch "$MACHINE_ARCH" --locked-manifest "$JOBSIM_ASSETS/deploy-tools.lock.tsv")
        if [[ "$tool" == go ]]; then resolver_args+=(--minimum-go "$go_minimum"); fi
        tool_label="$tool"
        if [[ "$tool" == postgres ]]; then tool_label='PostgreSQL'; fi
        delay=1
        while :; do
            status=0
            row="$("$VERSION_TOOL" "${resolver_args[@]}")" || status=$?
            (( status == 0 )) && break
            (( status == 75 )) || { print -u2 "$tool_label 官方稳定版本未能确认，停止。"; return "$status"; }
            print "$tool_label 官方版本暂不可查询，${delay} 秒后重试。按 Ctrl+C 取消。"; sleep "$delay"; (( delay < 15 )) && delay=$((delay*2)); (( delay <= 15 )) || delay=15
        done
        printf '%s\n' "$row" >> "$RUN_DIR/official-targets.tsv"
        IFS=$'\t' read -r _ _ _ target _ <<< "$row"
        if [[ "$tool" == postgres ]]; then postgresql_target="$target"; continue; fi
        explicit=''; case "$tool" in go) explicit="${JOBS_IM_GO:-}" ;; node) explicit="${JOBS_IM_NODE:-}" ;; fzf) explicit="${JOBS_IM_FZF_BIN:-}" ;; nats-server) explicit="${JOBS_IM_NATS_BIN:-}" ;; esac
        installed_path="$(command -v "$tool" || true)"
        candidate="${explicit:-$installed_path}"
        current_version=''
        if [[ "$tool" == go ]]; then
            current_version="$initial_go"
        elif [[ -x "$candidate" ]]; then
            current_version="$(tool_version "$tool" "$candidate" || true)"
        fi
        best=''; best_version=''
        for candidate in "$explicit" "$installed_path" "$TOOLS_ROOT/$tool/"*/Content/{,bin/,go/bin/}"$tool"; do
            tool_healthy "$tool" "$candidate" || continue
            version="$(tool_version "$tool" "$candidate")"
            "$VERSION_TOOL" --compare "$version" --at-least "$target" >/dev/null || continue
            if [[ -z "$best" ]] || "$VERSION_TOOL" --compare "$version" --at-least "$best_version" >/dev/null; then best="$candidate"; best_version="$version"; fi
        done
        if [[ -n "$explicit" ]]; then
            tool_healthy "$tool" "$explicit" && "$VERSION_TOOL" --compare "$(tool_version "$tool" "$explicit")" --at-least "$target" >/dev/null || { print -u2 "显式$tool未达到官方目标或健康要求，未覆盖原文件。"; return 2; }
            best="$explicit"
        fi
        if [[ -z "$best" ]]; then install_tool_row "$row" || return $?; best="$TOOL_RESULT"; fi
        case "$tool" in go) GO_TOOL="$best" ;; node) export PATH="$(dirname -- "$best"):$PATH" ;; fzf) FZF_BIN="$best" ;; nats-server) NATS_BIN="$best"; export JOBS_IM_NATS_BIN="$best" ;; esac
        selected_version="$(tool_version "$tool" "$best")" || return $?
        printf '%s\t%s\t%s\tshared-machine-tool\n' "$tool" "$selected_version" "$best" >> "$STATE/.Deployment/shared-tools.tsv"
        version_rows+=("$(tool_version_row "$tool" "${current_version:--}" "$target" "$selected_version" "$best")")
    done
    export JOBS_IM_GO="$GO_TOOL"
    find_tools > /dev/null || return $?
    local postgresql_major
    postgresql_major="$(jobsim_pg_required_major)" || return $?
    postgresql_version="$(jobsim_pg_tool_version "$PG_BIN")" || return $?
    if [[ "$postgresql_version" != "$postgresql_major".* ]]; then
        version_rows+=("$(tool_version_row 'PostgreSQL' "${postgresql_version:--}" "$postgresql_target" '-' '-')")
        show_tool_versions "${version_rows[@]}"
        print -u2 "需要 PostgreSQL ${postgresql_major}.x 配套工具。请指定已安装的同主版本工具目录。"
        return 2
    fi
    version_rows+=("$(tool_version_row 'PostgreSQL' "$postgresql_version" "$postgresql_target" "$postgresql_version" "$PG_BIN/pg_ctl")")
    show_tool_versions "${version_rows[@]}"
    deploy_notice '0;34' "本实例使用 PostgreSQL ${postgresql_major}.x。现有集群跨主版本时须单独迁移并验证业务库和独立日志库的备份恢复。"
    "$PG_BIN/pg_dump" --version; "$PG_BIN/pg_restore" --version
    local module name temp report seconds
    for module in "$REPO/项目代码/服务端代码/Go" "$JOBSIM_ASSETS/地址二维码"; do
        if [[ "$module" == */地址二维码 && "$DEPLOY_MODE" == local && "$LOCAL_ACCESS" == local ]]; then continue; fi
        name=backend
        seconds=45
        if [[ "$module" == */地址二维码 ]]; then
            name=qr
            seconds=30
        fi
        temp="$RUN_DIR/$name.mod"
        report="$RUN_DIR/module-$name.tsv"
        cp -- "$module/go.mod" "$temp" || return $?
        [[ ! -f "$module/go.sum" ]] || cp -- "$module/go.sum" "$RUN_DIR/$name.sum" || return $?
        if run_deploy_stage "检查 ${name} 依赖（最多 ${seconds} 秒）" "$module" collect_module_update_report "$report" --go-bin "$GO_TOOL" --module-dir "$module" --modfile "$temp" --timeout-seconds "$seconds"; then
            if [[ -s "$report" ]]; then
                deploy_notice '1;33' "业务库可更新｜$name｜需单独升级与回归："
                awk -F '\t' 'NF==3 { printf "%s %s -> %s\n", $1, $2, $3 }' "$report" | tee -a "$LOG_FILE"
                if [[ "$name" == backend ]]; then offer_backend_upgrade "$module" "$temp" "$report" || return $?; fi
            fi
        else
            status=$?
            [[ "$status" == 3 ]] || return "$status"
            deploy_notice '1;33' "业务库 ${name} 更新检查未完成，按已有锁构建，未确认最新。"
        fi
    done
    local web
    web="$(resolve_web_source)" || return $?
    timeout 30 npm --prefix "$web" outdated --json > "$RUN_DIR/web-updates.json" || { status=$?; [[ "$status" == 1 || "$status" == 124 ]] || print 'Web业务库只读更新检查未完成；未改变依赖锁。'; }
}
import_server_tls() {
    [[ "$DEPLOY_MODE" == server ]] || return 0
    local cert="${JOBS_IM_SERVER_CERT:-}" key="${JOBS_IM_SERVER_KEY:-}" ca="${JOBS_IM_SERVER_CA:-}" file
    [[ -n "$cert" && -n "$key" && -n "$ca" ]] || { print -u2 '服务器模式需要真实域名配套证书、私钥、CA；设置JOBS_IM_SERVER_CERT/KEY/CA，不自动生成公网信任。'; return 2; }
    for file in "$cert" "$key" "$ca"; do [[ -f "$file" && ! -L "$file" ]] || return 2; done
    [[ -O "$key" && "$(stat -c %a "$key")" == 600 ]] || return 2
    "$OPENSSL" pkey -in "$key" -pubout > "$RUN_DIR/server-key-public.pem" 2>/dev/null || return $?
    "$OPENSSL" x509 -in "$cert" -pubkey -noout > "$RUN_DIR/server-cert-public.pem" || return $?
    cmp -s "$RUN_DIR/server-key-public.pem" "$RUN_DIR/server-cert-public.pem" || { print -u2 '服务器证书与私钥不匹配，未提交到实例。'; return 2; }
    "$OPENSSL" verify -x509_strict -purpose sslserver -verify_hostname "$PUBLIC_HOST" -CAfile "$ca" "$cert" || return $?
    for file in ca.crt server.crt server.key; do
        local source="$ca"; [[ "$file" != server.crt ]] || source="$cert"; [[ "$file" != server.key ]] || source="$key"
        if [[ -e "$STATE/TLS/$file" ]]; then cmp -s "$source" "$STATE/TLS/$file" || { print -u2 '已部署证书不同，保留并停止，不静默覆盖。'; return 2; }
        else cp -- "$source" "$STATE/TLS/$file"; fi
    done
}
local_api_json() {
    local route="$1" timeout="$2" ip=127.0.0.1
    shift 2
    if [[ "$DEPLOY_MODE" == local && ( "$LOCAL_ACCESS" == lan || "$LOCAL_ACCESS" == quick ) ]]; then ip="$PUBLIC_HOST"; fi
    curl --disable --proto '=https' --noproxy '*' --fail --silent --show-error --cacert "$STATE/TLS/ca.crt" --resolve "$PUBLIC_HOST:$HTTPS_PORT:$ip" --max-time "$timeout" "$@" "https://$PUBLIC_HOST:$HTTPS_PORT$route"
}
start_backend_for_url() {
    local url="$1" count=0 ip=127.0.0.1 certificate="$STATE/TLS/server.crt" lan_connection_file='' ngrok_share='' ngrok_token=''
    if [[ "$DEPLOY_MODE" == local && ( "$LOCAL_ACCESS" == lan || "$LOCAL_ACCESS" == quick ) ]]; then
        [[ -n "${LAN_CERT:-}" ]] && private_lan_addresses | cut -f1 | grep -Fxq -- "$PUBLIC_HOST" || { print -u2 '选定的局域网地址已失效或证书缺失，请重新启动局域网模式。'; return 2; }
        ip="$PUBLIC_HOST"; certificate="$LAN_CERT"
        lan_connection_file="$RUN_DIR/phone-connection.json"
        [[ "$RUN_DIR" == /* && -d "$RUN_DIR" && ! -L "$RUN_DIR" && ! -L "$lan_connection_file" &&
           ( ! -e "$lan_connection_file" || ( -f "$lan_connection_file" && -O "$lan_connection_file" ) ) ]] || {
            print -u2 '本轮局域网下载目录或文件与预期不符，拒绝启动。'; return 2;
        }
        if [[ "$LOCAL_ACCESS" == lan ]]; then
            ngrok_share=on-demand
            ngrok_token="${NGROK_SHARE_TOKEN:-}"
        fi
    fi
    local deployment_mode=online
    if [[ "$DEPLOY_MODE" == local ]]; then deployment_mode=debug; fi
    local -a registration_flags=()
    if [[ "$DEPLOY_MODE" == local && "$LOCAL_ACCESS" != quick ]]; then
        registration_flags=(--local-test-registration)
    fi
    NGROK_AUTHTOKEN="$ngrok_token" JOBS_IM_NGROK_CA_SHARE="$ngrok_share" JOBS_IM_JOURNAL_DATABASE_URL="$JOBS_IM_JOURNAL_DATABASE_URL" JOBS_IM_PUBLIC_URL="$url" JOBS_IM_LAN_CONNECTION_FILE="$lan_connection_file" "$STATE/Bin/JobsIMd" --service all --deployment-mode "$deployment_mode" --addr "$ip:$HTTPS_PORT" --internal-base-port "$ROLE_PORT" --state-dir "$STATE/Application" --tls-cert "$certificate" --tls-key "$STATE/TLS/server.key" --web-dir "$WEB_RUNTIME/site" "${registration_flags[@]}" >> "$STATE/Logs/server.log" 2>&1 &
    SERVER_PID=$!
    print "$SERVER_PID" > "$STATE/Processes/server.pid" || return $?
    LC_ALL=C ps -p "$SERVER_PID" -o lstart= > "$STATE/Processes/server.start" || return $?
    while (( count < 60 )); do
        if local_api_json /api/health 1 >/dev/null 2>&1; then return 0; fi
        kill -0 "$SERVER_PID" 2>/dev/null || break
        sleep 0.5; (( count+=1 ))
    done
    print -u2 '本轮Go严格HTTPS健康检查失败，保留私有日志。'; return 2
}
load_tunnel_receipt() {
    [[ -z "${TUNNEL_PID:-}" ]] || return 0
    local receipt="$STATE/Processes/tunnel.receipt" binary_hash
    [[ -e "$receipt" ]] || return 0
    [[ -f "$receipt" && ! -L "$receipt" && -O "$receipt" && "$(stat -c %a "$receipt")" == 600 ]] || return 2
    TUNNEL_PID="$(sed -n '1p' "$receipt")"; TUNNEL_START="$(sed -n '2p' "$receipt")"
    CLOUDFLARED_BIN="$(sed -n '3p' "$receipt")"; TUNNEL_RUN_DIR="$(sed -n '4p' "$receipt")"; binary_hash="$(sed -n '5p' "$receipt")"
    [[ "$TUNNEL_PID" =~ ^[1-9][0-9]*$ && "$TUNNEL_RUN_DIR" == "$STATE/Sessions/"* && "$TUNNEL_RUN_DIR" != *'/../'* && -f "$CLOUDFLARED_BIN" && "$(sha256sum "$CLOUDFLARED_BIN" | cut -d' ' -f1)" == "$binary_hash" ]] || return 2
}
tunnel_matches() {
    [[ -n "${TUNNEL_PID:-}" && -n "${TUNNEL_START:-}" && -n "${CLOUDFLARED_BIN:-}" ]] || return 1
    [[ "$(LC_ALL=C ps -p "$TUNNEL_PID" -o lstart= 2>/dev/null || true)" == "$TUNNEL_START" && "$(ps -ww -p "$TUNNEL_PID" -o command= 2>/dev/null || true)" == *"$CLOUDFLARED_BIN tunnel "*"${TUNNEL_RUN_DIR:-$RUN_DIR}/quick-empty.yml"* ]]
}
stop_tunnel() {
    load_tunnel_receipt || { print -u2 '隧道收据不可信，保留现场。'; return 2; }
    if tunnel_matches; then
        kill -TERM "$TUNNEL_PID" || return $?
        local count=0
        while kill -0 "$TUNNEL_PID" 2>/dev/null && (( count < 50 )); do sleep 0.1; (( count+=1 )); done
        ! kill -0 "$TUNNEL_PID" 2>/dev/null || return 2
    elif [[ -n "${TUNNEL_PID:-}" ]] && kill -0 "$TUNNEL_PID" 2>/dev/null; then print -u2 '隧道PID身份改变，保留陌生进程。'; return 2; fi
    TUNNEL_PID=''; TUNNEL_START=''
}
start_quick_tunnel() {
    [[ "$DEPLOY_MODE" == local ]] || return 0
    local count=0 candidate startup_deadline=$(( SECONDS + 45 ))
    printf '{}\n' > "$RUN_DIR/quick-empty.yml" || return $?
    (
        local variable
        while IFS='=' read -r variable _; do case "$variable" in TUNNEL_*) unset "$variable" ;; esac; done < <(env)
        exec "$CLOUDFLARED_BIN" tunnel --config "$RUN_DIR/quick-empty.yml" --no-autoupdate --protocol http2 --url "https://$PUBLIC_HOST:$HTTPS_PORT" --origin-ca-pool "$STATE/TLS/ca.crt" --origin-server-name "$PUBLIC_HOST"
    ) > "$RUN_DIR/tunnel.log" 2>&1 &
    TUNNEL_PID=$!; TUNNEL_START="$(LC_ALL=C ps -p "$TUNNEL_PID" -o lstart=)" || return $?
    TUNNEL_RUN_DIR="$RUN_DIR"
    printf '%s\n%s\n%s\n%s\n%s\n' "$TUNNEL_PID" "$TUNNEL_START" "$CLOUDFLARED_BIN" "$RUN_DIR" "$(sha256sum "$CLOUDFLARED_BIN" | cut -d' ' -f1)" > "$STATE/Processes/tunnel.receipt" || return $?
    while ! tunnel_matches && kill -0 "$TUNNEL_PID" 2>/dev/null && (( count < 20 )); do
        sleep 0.05
        (( count+=1 ))
    done
    tunnel_matches || { print -u2 "本轮隧道进程未就绪。诊断：$RUN_DIR/tunnel.log"; return 2; }
    deploy_notice '0' '正在等待 Cloudflare 分配临时域名并注册隧道。'
    while (( SECONDS < startup_deadline )); do
        tunnel_matches || { print -u2 "本轮隧道进程已退出。诊断：$RUN_DIR/tunnel.log"; return 2; }
        candidate="$(grep -Eo 'https://[a-z0-9-]+\.trycloudflare\.com' "$RUN_DIR/tunnel.log" | tail -1 || true)"
        if [[ -n "$candidate" ]]; then PUBLIC_URL="$candidate"; break; fi
        sleep 0.5
    done
    [[ -n "${candidate:-}" ]] || { print -u2 "Cloudflare 未在等待期限内分配临时域名。诊断：$RUN_DIR/tunnel.log"; return 2; }
    # BFF严格同源要求真实PublicURL，复用本轮PG/NATS/身份而只重启自己的Go。
    stop_backend || return $?
    rm -f -- "$RUN_DIR/phone-ca-ngrok-request" "$RUN_DIR/phone-ca-ngrok-url" || return $?
    LOCAL_ACCESS=quick
    start_backend_for_url "$PUBLIC_URL" || return $?
    # 先等连接注册，避免对刚分配的域名过早查询 DNS。
    while (( SECONDS < startup_deadline )); do
        tunnel_matches || { print -u2 "Cloudflare 注册隧道前进程已退出。诊断：$RUN_DIR/tunnel.log"; return 2; }
        if grep -Fq 'Registered tunnel connection' "$RUN_DIR/tunnel.log"; then
            wait_for_quick_public_https
            return $?
        fi
        sleep 0.5
    done
    print -u2 "Cloudflare 未在等待期限内注册隧道。诊断：$RUN_DIR/tunnel.log"
    return 2
}
prepare_quick_tool() {
    local row target='-' candidate version best='' best_version='' current_version code=0
    local explicit="${JOBS_IM_CLOUDFLARED_BIN:-${JOBS_IM_CLOUDFLARED:-}}"
    local -a candidates
    if [[ -n "$explicit" ]]; then
        [[ "$explicit" == /* ]] || explicit="$REPO/$explicit"
        tool_healthy cloudflared "$explicit" || { print -u2 '显式 cloudflared 未通过能力检查；保留原件与本地服务。'; return 2; }
        candidates=("$explicit")
    else
        candidates=("${CLOUDFLARED_BIN:-}" "$(command -v cloudflared || true)" "$TOOLS_ROOT/cloudflared/"*/Content/cloudflared)
    fi
    for candidate in "${candidates[@]}"; do
        tool_healthy cloudflared "$candidate" || continue
        version="$(tool_version cloudflared "$candidate")" || continue
        if [[ -z "$best" ]] || "$VERSION_TOOL" --compare "$version" --at-least "$best_version" >/dev/null; then
            best="$candidate"; best_version="$version"
        fi
    done
    current_version="${best_version:--}"
    row="$("$VERSION_TOOL" --tool cloudflared --os linux --arch "$MACHINE_ARCH" --locked-manifest "$JOBSIM_ASSETS/deploy-tools.lock.tsv")" || code=$?
    (( code < 128 )) || return "$code"
    if (( code == 0 )); then
        IFS=$'\t' read -r _ _ _ target _ _ _ _ <<< "$row"
        printf '%s\n' "$row" >> "$RUN_DIR/official-targets.tsv" || return $?
        if [[ -z "$best" ]] || ! "$VERSION_TOOL" --compare "$best_version" --at-least "$target" >/dev/null; then
            install_tool_row "$row" 1 || code=$?
            (( code < 128 )) || return "$code"
            if (( code == 0 )); then
                tool_healthy cloudflared "$TOOL_RESULT" || return 2
                version="$(tool_version cloudflared "$TOOL_RESULT")" || return $?
                "$VERSION_TOOL" --compare "$version" --at-least "$target" >/dev/null || return 2
                best="$TOOL_RESULT"; best_version="$version"
            fi
        fi
    fi
    tool_healthy cloudflared "$best" || return 2
    if (( code != 0 )); then
        deploy_notice '0' "cloudflared 官方稳定版更新未完成（退出码 ${code}）；复用通过回源能力检查的 ${best_version}。"
    fi
    CLOUDFLARED_BIN="$best"
    show_tool_versions "$(tool_version_row cloudflared "$current_version" "$target" "$best_version" "$best")"
    printf '%s\t%s\t%s\tshared-machine-tool\n' cloudflared "$best_version" "$best" >> "$STATE/.Deployment/shared-tools.tsv" || return $?
}
withdraw_access() {
    VERIFIED_WEB_ENTRY_ORIGIN=''
    expire_access_qr || return $?
    QR_PAGE=''
    if [[ -e "$STATE/connection.json" ]]; then
        [[ -f "$STATE/connection.json" && ! -L "$STATE/connection.json" && -O "$STATE/connection.json" ]] || return 2
        printf '{"status":"unavailable"}\n' > "$STATE/connection.json" || return $?
    fi
}
recover_local_access() {
    [[ "$DEPLOY_MODE" == local ]] || return 2
    withdraw_access || return $?
    stop_tunnel || return $?
    stop_backend || return $?
    rm -f -- "$RUN_DIR/phone-ca-ngrok-request" "$RUN_DIR/phone-ca-ngrok-url" || return $?
    PUBLIC_URL="https://$PUBLIC_HOST:$HTTPS_PORT"; LOCAL_ACCESS=lan
    start_backend_for_url "$PUBLIC_URL" || { print -u2 '本地严格健康恢复失败，保留数据与日志，不报告可用。'; return 2; }
    write_connection quiet || return $?
    show_im_web_entries quiet || return $?
    if [[ "${1:-}" != quiet ]]; then
        deploy_notice '1;33' "公开入口已撤回，局域网服务健康：$PUBLIC_URL"
        print_summary_web_entries || return $?
    fi
}
# Preflight on the deployment host before a public tunnel can be created.
cloudflare_network_ready() {
    local edge reachable=0
    for edge in region1.v2.argotunnel.com region2.v2.argotunnel.com; do
        if timeout 6 "${NC:-nc}" -vz -w 4 "$edge" 7844; then reachable=1; break; fi
    done
    (( reachable == 1 )) || return 2
    public_origin_curl --noproxy '*' --silent --show-error --max-time 8 --output /dev/null https://api.trycloudflare.com/
}
wait_for_quick_public_https() {
    run_deploy_stage 'Cloudflare Tunnel｜等待临时域名公网 HTTPS 就绪（最多 60 秒）' "$RUN_DIR" \
        verify_public_origin "$PUBLIC_URL" "$(( SECONDS + 60 ))"
}
select_quick_timeout_action() {
    [[ -t 0 && -t 1 ]] || return 130
    local selected previous_status="${1:-124}"
    local -a options=()
    if [[ "$previous_status" == 124 ]]; then options+=($'wait\t继续等待当前临时域名'); fi
    options+=($'retry\t重新建立临时穿透' $'lan\t回退到局域网')
    selected="$(select_config_item 0 '临时公网 HTTPS 尚未就绪' '↑/↓ 选择，回车确认。Esc 回退到局域网。' "${options[@]}")" || return $?
    printf '%s\n' "${selected%%$'\t'*}"
}
attempt_quick_access() {
    [[ "$DEPLOY_MODE" == local && "$LOCAL_ACCESS" == lan ]] || return 0
    local_api_json /api/health 5 >/dev/null || { print -u2 '局域网严格 HTTPS 健康未通过；未启动穿透。'; return 0; }
    confirm_enter '穿透将公开本轮 JobsIM 网页及 API，取得链接者可访问入口。关闭运行终端后地址失效。仅使用合成资料' || return 0
    local code=0 choice
    prepare_quick_tool || code=$?
    (( code < 128 )) || return "$code"
    if (( code != 0 )) || ! cloudflare_network_ready >> "$RUN_DIR/quick-preflight.log" 2>&1; then
        deploy_notice '0' "穿透工具准备或网络检查未通过；局域网服务继续。诊断：$RUN_DIR/quick-preflight.log"
        return 0
    fi
    local guardian_active=0
    [[ -z "${GUARDIAN_PID:-}" ]] || guardian_active=1
    stop_parent_guardian || return $?
    withdraw_access || return $?
    stop_tunnel || return $?
    code=0
    start_quick_tunnel || code=$?
    while (( code != 0 && code < 128 )); do
        choice="$(select_quick_timeout_action "$code")" || choice=lan
        code=0
        case "$choice" in
            wait) wait_for_quick_public_https || code=$? ;;
            retry)
                stop_tunnel || return $?
                start_quick_tunnel || code=$?
                ;;
            *) code=124; break ;;
        esac
    done
    (( code < 128 )) || return "$code"
    if (( code == 0 )) && show_im_web_entries quiet && write_connection quiet; then
        if [[ "${1:-}" != quiet ]]; then
            deploy_notice '1;32' '本轮临时公网 HTTPS 健康通过。'
            print_summary_web_entries || return $?
        fi
    else
        deploy_notice '1;33' '临时公网入口未发布，正在恢复局域网 HTTPS。'
        recover_local_access "${1:-}" || return $?
    fi
    (( guardian_active == 0 )) || start_parent_guardian
}
handle_tunnel_exit() {
    [[ "$DEPLOY_MODE" == local && "$LOCAL_ACCESS" == quick ]] || return 0
    tunnel_matches && return 0
    acquire_lock || return $?
    stop_parent_guardian || return $?
    stop_instance_browser_menu
    recover_local_access || return $?
    release_lock || return $?
    start_instance_browser_menu
    start_parent_guardian || return $?
}
# 本轮访问二维码与验证器码共用离线编码器，只有访问二维码会落盘。
prepare_qr_encoder() {
    [[ -n "$QR_BINARY" && -x "$QR_BINARY" ]] && return 0
    local binary="$RUN_DIR/access-qr"
    GOROOT= GOWORK=off GOTOOLCHAIN=local run_deploy_stage '编译二维码编码器' "$JOBSIM_ASSETS/地址二维码" "$GO_TOOL" build -buildvcs=false -mod=readonly -o "$binary" . || return $?
    QR_BINARY="$binary"
}
prepare_access_qr() {
    if [[ "$DEPLOY_MODE" == local && "$LOCAL_ACCESS" == local ]]; then
        expire_access_qr
        return 0
    fi
    access_qr_page_available && return 0
    if ! prepare_qr_encoder; then
        deploy_notice '0' '网页二维码未能生成，可使用完整网址。'
        return 0
    fi
    local directory="$RUN_DIR/AccessQR"
    if [[ -e "$directory" || -L "$directory" ]]; then
        directory="$(mktemp -d "$RUN_DIR/AccessQR.XXXXXXXX")" || {
            deploy_notice '0' '网页二维码未能生成，可使用完整网址。'
            return 0
        }
    fi
    QR_DIR="$directory"
    if "$QR_BINARY" --output-dir "$QR_DIR" --title 'JobsIM 访问入口' --matrix-only \
        --entry "项目官网|$PUBLIC_URL/website/" --entry "后端管理|$PUBLIC_URL/admin/" --entry "用户端|$PUBLIC_URL/" > "$RUN_DIR/qr-output.txt" 2>&1; then
        QR_PAGE="$QR_DIR/index.html"
        access_qr_page_available && return 0
    fi
    expire_access_qr
    deploy_notice '0' '网页二维码未能生成，可使用完整网址。'
}
access_qr_page_available() {
    [[ -n "${QR_PAGE:-}" && -f "$QR_PAGE" && ! -L "$QR_PAGE" && ! -L "${QR_PAGE%/*}" && -O "$QR_PAGE" ]]
}
print_access_qr_path() {
    if access_qr_page_available; then deploy_notice '0' "网页二维码：$QR_PAGE"; fi
}
# 地址变化和关闭当前轮次时保留失效提示，撤下本轮生成的码图。
expire_access_qr() {
    QR_PAGE=''
    [[ -n "${QR_BINARY:-}" && -n "${QR_DIR:-}" && -d "$QR_DIR" && ! -L "$QR_DIR" && -O "$QR_DIR" ]] || return 0
    "$QR_BINARY" --expire --output-dir "$QR_DIR" >/dev/null 2>> "$RUN_DIR/qr-output.txt" || print -u2 '旧二维码页标记失效失败。'
    local image
    for image in "$QR_DIR"/{01,02,03}.{png,svg}; do
        if [[ -f "$image" && ! -L "$image" && -O "$image" ]]; then
            rm -- "$image" || print -u2 '旧二维码图片未能撤下。'
        fi
    done
    QR_DIR=''
}
# 离线本地文件无需连网或证书预检，手动选择后才调用桌面关联。
open_access_qr_page() {
    if ! access_qr_page_available; then
        deploy_notice '0' '网页二维码暂不可用，请使用部署结果中的网址。'
    elif [[ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" || -n "${SSH_CONNECTION:-}" ]]; then
        deploy_notice '0' '当前无桌面浏览器，可手动打开部署结果中的网页二维码文件。'
    elif command -v xdg-open >/dev/null; then
        xdg-open "$QR_PAGE" >/dev/null 2>&1 || deploy_notice '0' '浏览器未能打开网页二维码，可手动打开该文件。'
    elif command -v gio >/dev/null; then
        gio open "$QR_PAGE" >/dev/null 2>&1 || deploy_notice '0' '浏览器未能打开网页二维码，可手动打开该文件。'
    else
        deploy_notice '0' '当前无桌面浏览器，可手动打开部署结果中的网页二维码文件。'
    fi
}
# 检查活动 HTTPS 地址及本轮 Web 入口，再打印完整 URL。
show_im_web_entries() {
    local route status format expected
    VERIFIED_WEB_ENTRY_ORIGIN=''
    for route in / /admin/ /website/ /website/earth.js \
        /website/JobsIMKits/ /website/JobsMobileDB/ /website/JobsIMKits/site.js \
        /website/JobsMobileDB/Dist/main.js /website/JobsMobileDB/Dist/layers.js; do
        format='%{http_code}'
        expected='^200$'
        if [[ "$route" == *.js ]]; then
            format+=' %{content_type}'
            expected='^200 (text|application)/javascript([[:space:]]*;.*)?$'
        fi
        if [[ "$LOCAL_ACCESS" == quick ]]; then
            status="$(public_origin_curl --fail --silent --show-error --max-time 5 --output /dev/null --write-out "$format" "$PUBLIC_URL$route")" || return $?
        else
            status="$(local_api_json "$route" 5 --output /dev/null --write-out "$format")" || return $?
        fi
        if [[ ! "$status" =~ $expected ]]; then
            printf 'Web 入口 HTTPS 验证失败：%s（HTTP %s）\n' "$route" "$status" >&2
            return 2
        fi
    done
    VERIFIED_WEB_ENTRY_ORIGIN="$PUBLIC_URL"
    [[ "${1:-}" != quiet ]] || return 0
    deploy_notice '1' "前端 Web：$PUBLIC_URL/"
    deploy_notice '1' "后端管理：$PUBLIC_URL/admin/"
    deploy_notice '1' "项目官网：$PUBLIC_URL/website/"
}
# 浏览器打开前以当前系统的常规信任链连接实际官网地址。
website_passes_desktop_https() (
    local url="$1" status
    [[ "$url" == https://* ]] || return 1
    unset CURL_CA_BUNDLE SSL_CERT_FILE SSL_CERT_DIR
    local -a arguments=(--disable --proto '=https' --fail --silent --max-time 5 --output /dev/null --write-out '%{http_code}')
    if [[ "$DEPLOY_MODE" == local && "$LOCAL_ACCESS" != quick ]]; then
        arguments+=(--noproxy '*')
    fi
    status="$(curl "${arguments[@]}" -- "$url")" || return 1
    [[ "$status" == 200 ]]
)
# 浏览器仍打开请求的地址，由使用者核对证书、按需建立信任。
show_website_trust_instructions() {
    local url="$1" fingerprint
    deploy_notice '1;33' "浏览器信任检查未通过，仍打开浏览器：$url"
    if [[ "$DEPLOY_MODE" == local && "$LOCAL_ACCESS" != quick ]]; then
        deploy_notice '0' "请核对本实例公开根证书：$STATE/TLS/ca.crt"
        if fingerprint="$("$OPENSSL" x509 -in "$STATE/TLS/ca.crt" -noout -fingerprint -sha256 2>/dev/null)"; then
            deploy_notice '0' "公开 CA SHA256：${fingerprint#*=}"
        fi
        deploy_notice '0' '核对指纹后，可在系统或浏览器的证书管理中导入公开 CA，再重新打开相应网页。'
    else
        deploy_notice '0' '请核对当前域名及公有证书链后重新打开相应网页。'
    fi
}
# 只从本机运维入口读取管理员凭据。
deployment_admin_receipt() {
    local origin="${1:-}" action=--ensure-deployment-admin-file
    if [[ "${2:-}" == verify ]]; then action=--verify-deployment-admin-file; fi
    local -a arguments=("$action" "$STATE/Secrets/admin-bootstrap.json" --deployment-mode debug
                        --state-dir "$STATE/Application" --internal-base-port "$ROLE_PORT")
    if [[ -n "$origin" ]]; then arguments+=(--admin-prefill-origin "$origin"); fi
    "$STATE/Bin/JobsIMd" "${arguments[@]}" 2>> "$RUN_DIR/admin-bootstrap.log"
}
admin_receipt_field() {
    node -e 'const value = JSON.parse(require("node:fs").readFileSync(0, "utf8"))[process.argv[1]];
             if (typeof value === "boolean") process.stdout.write(String(value));
             else if (typeof value === "string" && value) process.stdout.write(value);
             else process.exit(1);' "$1"
}
# 私有绑定资料只通过标准输入传给编码器，二维码只显示在交互终端。
show_admin_authenticator_qr() {
    [[ -t 0 && -t 1 ]] || return 1
    local size rows columns rendered
    size="$({ stty size < /dev/tty; } 2>/dev/null)" || return 1
    [[ "$size" =~ ^[1-9][0-9]*[[:space:]]+[1-9][0-9]*$ ]] || return 1
    read -r rows columns <<< "$size"
    local -a arguments=(--authenticator --terminal-width "$columns" --terminal-height "$rows")
    jobsim_display_color && arguments+=(--ansi)
    prepare_qr_encoder || return $?
    rendered="$("$QR_BINARY" "${arguments[@]}" <<< "$1" 2>/dev/null)" || return $?
    [[ -n "$rendered" ]] || return 1
    printf '%s\n%s\n' '管理员验证器绑定二维码（验证器 → ＋ → 扫描二维码）' "$rendered"
}
redisplay_admin_authenticator_qr() {
    [[ "${DEPLOY_MODE:-}" == server ]] || return 0
    show_production_admin_setup
}
# 仅按本轮调试穿透实际公布的 Cloudflare HTTPS 来源显示终端资料。
debug_quick_origin() {
    [[ "$DEPLOY_MODE" == local && "$LOCAL_ACCESS" == quick &&
       "$PUBLIC_URL" =~ ^https://[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.trycloudflare\.com$ ]]
}
# 只在部署机的调试交互终端交付凭据。
debug_admin_console() {
    [[ -t 0 && -t 1 ]] || return 1
    [[ "$LOCAL_ACCESS" == lan || "$LOCAL_ACCESS" == local ]] || debug_quick_origin
}
# 保留本机初始化，凭据只直接写终端。
show_debug_admin_credentials() {
    [[ "${DEPLOY_MODE:-}" == local && "${DEBUG_ADMIN_CREDENTIALS_ORIGIN:-}" != "$PUBLIC_URL" ]] || return 0
    local receipt admin_status username password
    receipt="$(deployment_admin_receipt)" && admin_status="$(admin_receipt_field status <<< "$receipt")" || return 1
    debug_admin_console || return 0
    case "$admin_status" in
        ready)
            username="$(admin_receipt_field username <<< "$receipt")" &&
                password="$(admin_receipt_field password <<< "$receipt")" || return 1
            [[ "$username" =~ ^[A-Za-z0-9_.-]+$ && "$password" != *[[:cntrl:]]* ]] || return 1
            if jobsim_display_color; then
                printf '\033[1;31m管理员账户：%s\n管理员密码：%s\033[0m\n' "$username" "$password" || return $?
            else
                printf '管理员账户：%s\n管理员密码：%s\n' "$username" "$password" || return $?
            fi
            DEBUG_ADMIN_CREDENTIALS_ORIGIN="$PUBLIC_URL"
            ;;
        managed-elsewhere|credentials-changed)
            deploy_notice '0' '本实例已有管理员，请用当前账号和密码登录。'
            ;;
        *) return 1 ;;
    esac
}
# 单行红色加粗标题兼容终端和纯文本日志。
deployment_summary_title() {
    deploy_notice '1;31' "${1:-━━━━━━━━━━ 部署结果 ━━━━━━━━━━}"
}
public_network_summary() {
    curl --disable --proto '=https' --silent --fail --connect-timeout 2 --max-time 4 \
        'https://ipwho.is/?fields=success,ip,region,city,native' |
        node -e 'try {
          const value=JSON.parse(require("node:fs").readFileSync(0,"utf8"));
          if(value.success!==true || !require("node:net").isIP(value.ip)) process.exit(1);
          const safe = value => typeof value==="string" ? value.replace(/[\p{C}]/gu,"").trim().slice(0,80) : "";
          const labels = [safe(value.native?.region ?? value.region),safe(value.native?.city ?? value.city)];
          process.stdout.write(value.ip+"（"+([...new Set(labels.filter(Boolean))].join("·")||"地理位置未知")+"）");
        } catch {process.exitCode=1;}' 2>/dev/null
}
production_admin_receipt() {
    "$STATE/Bin/JobsIMd" --prepare-production-admin --production-admin-origin "$PUBLIC_URL" \
        --state-dir "$STATE/Application" --internal-base-port "$ROLE_PORT" 2>> "$RUN_DIR/admin-bootstrap.log"
}
# 重开页面和重新显示二维码共用有效资料，避免使正在进行的邮件验证失效。
ensure_production_admin_receipt() {
    local issued_at="$SECONDS"
    if [[ "${PRODUCTION_ADMIN_ORIGIN:-}" == "$PUBLIC_URL" ]] &&
        (( issued_at < ${PRODUCTION_ADMIN_CACHE_UNTIL:-0} )); then
        return 0
    fi
    PRODUCTION_ADMIN_RECEIPT="$(production_admin_receipt)" || return $?
    PRODUCTION_ADMIN_ORIGIN="$PUBLIC_URL"
    PRODUCTION_ADMIN_CACHE_UNTIL=$(( issued_at + 1800 ))
}
show_production_admin_setup() {
    local status email_delivery seed account
    [[ -t 0 && -t 1 ]] || { deploy_notice '0' '首位管理员的设置与绑定资料可在部署机的交互终端查看。'; return 0; }
    ensure_production_admin_receipt || return $?
    status="$(admin_receipt_field status <<< "$PRODUCTION_ADMIN_RECEIPT")" || return $?
    case "$status" in
        setup-required)
            deploy_notice '1;31' '正式后台首次使用需创建管理员，并使用验证器完成绑定。'
            email_delivery="$(admin_receipt_field emailDelivery <<< "$PRODUCTION_ADMIN_RECEIPT")" || email_delivery=''
            if [[ "$email_delivery" == false ]]; then
                deploy_notice '1;33' '首次设置需要邮箱验证码，请配置 JOBS_IM_CONTACT_BINDING_DELIVERY_FILE 后重新启动生产部署。'
            fi
            show_admin_authenticator_qr "$PRODUCTION_ADMIN_RECEIPT" || deploy_notice '1;33' '验证器二维码暂不可用，可放大终端后从运行菜单重新显示。'
            seed="$(admin_receipt_field totpSecret <<< "$PRODUCTION_ADMIN_RECEIPT")" &&
                account="$(admin_receipt_field username <<< "$PRODUCTION_ADMIN_RECEIPT")" || return 1
            [[ "$seed" =~ ^[A-Z2-7]{32}$ && "$account" =~ ^[A-Za-z0-9_-]{3,32}$ ]] || return 1
            printf '手动绑定：在 Google Authenticator 或其他 TOTP 验证器点「＋ → 输入设置密钥」。\n'
            printf '条目名称：JobsIM %s\n设置密钥（Base32）：%s\n类型选「基于时间」，使用当前 6 位动态验证码完成绑定。\n' "$account" "$seed"
            ;;
        configured) deploy_notice '0' '此实例已有管理员，请用既有账号、密码和验证器登录。' ;;
        *) return 1 ;;
    esac
}
# 终端码仅使用本轮已验真的当前调试来源。
debug_access_qr_origin() {
    [[ "$DEPLOY_MODE" == local && "${VERIFIED_WEB_ENTRY_ORIGIN:-}" == "$PUBLIC_URL" ]] || return 1
    case "$LOCAL_ACCESS" in
        quick) debug_quick_origin ;;
        lan) [[ "$PUBLIC_URL" == "https://$PUBLIC_HOST:$HTTPS_PORT" &&
                 "$PUBLIC_HOST" =~ ^(10[.][0-9]{1,3}|172[.](1[6-9]|2[0-9]|3[01])|192[.]168)([.][0-9]{1,3}){2}$ ]] ;;
        *) return 1 ;;
    esac
}
# 入口标题及网址写日志，终端码只写交互终端。
print_summary_web_entries() {
    local entry title route url size rows=0 columns=0 matrix qr_reason='' inline_qr=0
    local -a entries=('项目官网|/website/' '后端管理|/admin/' '用户端|/')
    prepare_access_qr || return $?
    if [[ -t 0 && -t 1 ]] && debug_access_qr_origin; then
        inline_qr=1
        if ! jobsim_display_color; then
            qr_reason='终端已关闭彩色显示'
        elif [[ ! -x "${QR_BINARY:-}" ]]; then
            qr_reason='终端二维码编码器不可用'
        elif size="$(stty size 2>/dev/null)" && [[ "$size" =~ ^[1-9][0-9]*[[:space:]]+[1-9][0-9]*$ ]]; then
            IFS=$' \t' read -r rows columns <<< "$size"
        else
            qr_reason='未读到当前终端的行列数'
        fi
    fi
    for entry in "${entries[@]}"; do
        title="${entry%%|*}"; route="${entry#*|}"; url="$PUBLIC_URL$route"
        deployment_summary_title "━━━━━━━━━━ $title ━━━━━━━━━━"
        deploy_notice '1' "$url"
        if (( inline_qr )); then
            if (( columns > 0 )) &&
                matrix="$("$QR_BINARY" --terminal-entry "$url" --terminal-width "$columns" --terminal-height "$rows" --ansi </dev/null 2>/dev/null)" &&
                [[ -n "$matrix" ]]; then
                printf '%s\n' "$matrix"
            else
                deploy_notice '1;33' "${qr_reason:-终端尺寸不足或二维码绘制失败}，可使用网页二维码或上述网址。"
            fi
        fi
        if [[ "$route" == /admin/ && "$DEPLOY_MODE" == local ]]; then
            show_debug_admin_credentials || deploy_notice '1;33' "调试管理员初始化或核对未完成。诊断：$RUN_DIR/admin-bootstrap.log"
        fi
    done
    deploy_notice '0' "JobsIMKits 官网：$PUBLIC_URL/website/JobsIMKits/"
    deploy_notice '0' "JobsMobileDB 官网：$PUBLIC_URL/website/JobsMobileDB/"
    print_access_qr_path
}
# 汇总实际运行状态后再显示本轮三个网页入口。
print_deployment_summary() {
    local deployment="$1" operating_system network fingerprint lan='' mode='调试模式' tunnel='未选择'
    operating_system="$(awk -F= '$1=="PRETTY_NAME" {sub(/^[^=]*=/,""); gsub(/^"|"$/,""); print; exit}' /etc/os-release 2>/dev/null)" || operating_system=''
    network="$(ip -o address show scope global 2>/dev/null | awk '{print $2" "$4}' | paste -sd ',' -)" || network=''
    [[ "$DEPLOY_MODE" != server ]] || mode='正式生产环境'
    if [[ "$LOCAL_ACCESS" == quick ]]; then tunnel='已启用（Cloudflare Quick Tunnel）'
    elif (( QUICK_REQUESTED )); then tunnel='已选择 Cloudflare Quick Tunnel，当前已回退局域网'; fi
    if [[ "$DEPLOY_MODE" == local && ( "$LOCAL_ACCESS" == lan || "$LOCAL_ACCESS" == quick ) ]]; then
        lan="https://$PUBLIC_HOST:$HTTPS_PORT"
    fi
    fingerprint="$("$OPENSSL" x509 -in "$STATE/TLS/ca.crt" -noout -fingerprint -sha256 2>/dev/null)" || fingerprint=''
    deployment_summary_title
    deploy_notice '1;31' "设备：$(hostname) / $(uname -m) / ${operating_system:-$(uname -sr)}"
    deploy_notice '1' "本机网卡地址：${network:-未取得}"
    deploy_notice '1' "公网出口 IP：$(public_network_summary || printf '暂未取得公网 IP 或地理位置')"
    deploy_notice '1' "部署时间：$(date '+%Y-%m-%d %H:%M:%S %Z (%z)')"
    deploy_notice '1;31' "部署模式：$mode"
    deploy_notice '1' "内网穿透：$tunnel"
    deploy_notice '1' "Web 构建归档：$RUN_DIR/frontend-web.tar.gz"
    deploy_notice '1' "deploymentId：$deployment"
    deploy_notice '1' "CA SHA256：${fingerprint#*=}"
    deploy_notice '1' "公开连接描述：$STATE/connection.json"
    if [[ -n "$lan" && "${lan%/}" != "${PUBLIC_URL%/}" ]]; then
        deploy_notice '1' "JobsIM HTTPS 网关：$lan"
    fi
    deploy_notice '1' "前端构建收据：$STATE/frontend-build.json"
    if [[ "$DEPLOY_MODE" == local ]]; then
        deploy_notice '1' "调试公开 CA：$STATE/TLS/ca.crt"
        if [[ -n "$lan" && -f "$RUN_DIR/phone-connection.json" ]]; then
            deploy_notice '1' "本轮局域网联调文件：$RUN_DIR/phone-connection.json"
            if local_api_json /api/deployment/connection.json 5 >/dev/null 2>&1 &&
                local_api_json /api/deployment/ca.crt 5 >/dev/null 2>&1; then
                deploy_notice '1' "局域网部署地址下载：$lan/api/deployment/connection.json"
                deploy_notice '1' "公开 CA 证书下载：$lan/api/deployment/ca.crt"
            fi
        fi
    fi
    print_summary_web_entries || return $?
    if [[ "$DEPLOY_MODE" == server ]]; then
        show_production_admin_setup || deploy_notice '1;33' "首次生产管理员资料尚未准备，详见 $RUN_DIR/admin-bootstrap.log"
    fi
}
wait_to_open_deployed_pages() {
    local answer
    jobs_prompt_print '按回车打开项目官网和后端管理，再进入运行菜单：'
    while IFS= read -r answer; do
        if [[ ! -t 0 ]]; then printf '\n'; fi
        if [[ -z "$answer" ]]; then
            if [[ "$LOCAL_ACCESS" == quick ]] && ! tunnel_matches; then
                acquire_lock || return $?
                stop_parent_guardian || return $?
                recover_local_access quiet || return $?
                start_parent_guardian || return $?
                release_lock || return $?
                deploy_notice '1;33' "等待期间临时公网已失效，打开已验证的局域网入口：$PUBLIC_URL"
                print_summary_web_entries || return $?
            fi
            open_im_web_entry /website/
            open_im_web_entry /admin/
            return 0
        fi
        jobs_prompt_print '请输入空行（直接回车）继续：'
    done
}
# 独立终端只接手本轮地址、公开 CA 和构建工具，不加载部署清理钩子。
run_deployed_cli_window() {
    local owner="$1" original_tty="$2" RUN_DIR="$3" source="$4" go="$5" LOG_FILE=/dev/null
    local cli="$RUN_DIR/jobsim-cli" candidate="$0.new" result=0 STAGE_TIMER_PID='' STAGE_FIFO_DIR=''
    shift 5
    umask 077
    [[ -t 0 && -t 1 && -t 2 && ! /dev/stdin -ef "$original_tty" ]] || {
        printf '%s\n' '请在另一个交互终端运行。' >&2
        return 1
    }
    # 删除一次性入口即为接手回执。自动开窗慢于手动接手时也只允许一个窗口登录。
    [[ "$0" == "$RUN_DIR"/cli-* && "$0" == "${BASH_SOURCE[0]}" ]] && rm -- "$0" || return 1
    trap 'rm -f -- "$0.new"' EXIT
    if ! kill -0 "$owner" 2>/dev/null; then
        deploy_notice '1;33' '本轮部署已结束，请从当前部署的运行菜单重新打开。'
        result=1
    elif [[ ! -x "$cli" && ( ! -f "$source/go.mod" || ! -f "$source/cmd/jobsim/main.go" ) ]]; then
        deploy_notice '1;33' '当前工作树缺少 CLI 用户端源码，请检查项目目录。'
        result=1
    elif [[ ! -x "$cli" ]]; then
        # 两个窗口同时首次打开时各自编译，完成后才发布可执行文件。
        GOROOT= GOWORK=off GOTOOLCHAIN=local run_deploy_stage '编译 CLI 用户端' "$source" \
            "$go" build -buildvcs=false -mod=readonly -o "$candidate" ./cmd/jobsim &&
            mv -- "$candidate" "$cli" || result=$?
    fi
    if (( result == 0 )); then "$cli" "$@" interactive || result=$?; fi
    if (( result )); then
        jobs_prompt_print 'CLI 未完成。按回车关闭此窗口：'
        IFS= read -r _ || true
    fi
    return "$result"
}
# 仅向一台桌面终端转交私有启动文件。启动器的输出和输入都与部署窗口隔离。
open_deployed_cli() {
    local source="$REPO/项目代码/大前端代码/CLI端代码" entry original_tty attempt fzf_path
    local -a parameters=(--server "$PUBLIC_URL") terminal=()
    if [[ "$DEPLOY_MODE" == local && "$LOCAL_ACCESS" != quick ]]; then
        parameters+=(--ca "$STATE/TLS/ca.crt")
    fi
    if [[ -n "${FZF_BIN:-}" && -f "$FZF_BIN" && -x "$FZF_BIN" ]] && fzf_path="$(realpath -- "$FZF_BIN")"; then
        parameters+=(--fzf "$fzf_path")
    fi
    if [[ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" && -z "${SSH_CONNECTION:-}${SSH_TTY:-}" ]]; then
        if command -v gnome-terminal >/dev/null; then terminal=(gnome-terminal --window --)
        elif command -v konsole >/dev/null; then terminal=(konsole --separate -e)
        elif command -v xfce4-terminal >/dev/null; then terminal=(xfce4-terminal --disable-server --execute)
        elif command -v x-terminal-emulator >/dev/null; then terminal=(x-terminal-emulator -e)
        elif command -v xterm >/dev/null; then terminal=(xterm -e)
        fi
    fi
    original_tty="$(tty)" || original_tty=''
    entry="$(mktemp "$RUN_DIR/cli-XXXXXXXX" 2>/dev/null)" || {
        deploy_notice '1;33' '无法创建 CLI 启动文件，请检查本轮目录权限和可用空间。'
        return 1
    }
    (
        export LC_ALL=C
        declare -f jobs_prompt_print jobsim_display_color jobsim_display_text deploy_notice \
            deploy_interactive_output render_deploy_stage run_deploy_stage stop_stage_timer \
            finish_deploy_stage run_deployed_cli_window &&
        printf '%q ' run_deployed_cli_window "$$" "$original_tty" "$RUN_DIR" "$source" "$GO_TOOL" "${parameters[@]}" &&
        printf '\n'
    ) 2>/dev/null > "$entry" || {
        rm -f -- "$entry"
        deploy_notice '1;33' '无法写入 CLI 启动文件，请检查本轮目录权限和可用空间。'
        return 1
    }
    if (( ${#terminal[@]} )); then
        (
            trap - EXIT ERR INT TERM HUP
            unset "${!JOBS_IM_@}"
            exec "${terminal[@]}" /bin/bash "$entry"
        ) </dev/null >/dev/null 2>&1 &
        # 启动器可能在窗口创建之前退出，等启动文件被接手即可返回菜单。
        for (( attempt=0; attempt<30; attempt++ )); do
            sleep 0.1
            [[ -e "$entry" ]] || return 0
        done
    fi
    local LC_ALL=C
    printf 'CLI 未自动打开。请以同一用户另开本机终端或 SSH 会话运行 /bin/bash %q\n' "$entry" >&2
    return 1
}
# 仅传递公开资料，三端代码都从本期工作树构建。设备离线不影响工程就绪。
mobile_files() {
    local output code=0
    output="$(node "$JOBSIM_ASSETS/移动端联调/mobile.mjs" "$1" "$REPO" "$STATE" "${2:-}" 2>&1)" || code=$?
    if [[ -n "$output" ]]; then
        if (( code == 0 )); then deploy_notice '0' "$output"; else deploy_notice '1;33' "$output"; fi
    fi
    return "$code"
}
prepare_mobile_builds() {
    local target
    if [[ "$DEPLOY_MODE" == local && ( "${LOCAL_ACCESS:-}" == lan || "${LOCAL_ACCESS:-}" == quick ) ]]; then
        target="https://$PUBLIC_HOST:$HTTPS_PORT"
    elif [[ "$DEPLOY_MODE" == server ]]; then
        target=online
    else
        return 0
    fi
    if ! mobile_files prepare "$target"; then
        deploy_notice '1;33' '移动端构建资料未就绪，请检查本期目录权限、部署收据和证书。'
        return 0
    fi
    deploy_notice '1;32' '移动端构建资料已就绪，可手动运行 iOS、Android 或鸿蒙任一端。'
    if [[ "$DEPLOY_MODE" == local ]]; then
        deploy_notice '0' 'iOS 可手动导入本轮地址和 CA。Android 核对指纹后勾选信任。鸿蒙核对实例 ID 和证书 PEM，填写完整 SHA256 指纹。'
        mobile_files send all || deploy_notice '1;33' '设备直传未完成，仍可手动传输本轮公开文件。'
    fi
}
resend_mobile_debug_files() {
    mobile_files send all || deploy_notice '1;33' '请按本轮部署结果手动传输公开资料。'
    deploy_notice '0' "iOS 可手动传输本轮资料，三端均可在 JobsIM 的服务器连接设置中导入。"
}
# 浏览器不可用时仍保留本轮地址，预填凭证不进入常规 URL 或日志。
open_im_web_entry() {
    local url="$PUBLIC_URL$1" receipt token trusted=0
    local -a browser=(xdg-open)
    [[ "$url" == https://* ]] || return 0
    if [[ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" || -n "${SSH_CONNECTION:-}" ]]; then
        deploy_notice '0' "当前无桌面浏览器，请使用：$url"
        return 0
    fi
    if ! command -v xdg-open >/dev/null; then browser=(gio open); fi
    if website_passes_desktop_https "$url"; then trusted=1; fi
    if (( trusted == 0 )); then
        show_website_trust_instructions "$url"
        if [[ "$1" == /admin/ && "$DEPLOY_MODE" == local ]]; then
            deploy_notice '0' '信任证书后，请在运行菜单重新选「后端管理页面」，以填充调试账号和密码。'
        fi
    elif [[ "$1" == /admin/ ]]; then
        if [[ "$DEPLOY_MODE" == local ]]; then
            if receipt="$(deployment_admin_receipt "$PUBLIC_URL" verify)" &&
               token="$(admin_receipt_field prefillToken <<< "$receipt" 2>/dev/null)" && [[ "$token" =~ ^[A-Za-z0-9_-]{43}$ ]] &&
               "${browser[@]}" "$url#jobsim-admin=$token" >/dev/null 2>&1; then
                return 0
            fi
            deploy_notice '0' '未能为本次打开填充调试凭据。可从运行菜单重试，或使用当前管理员账号和密码。'
        elif [[ "$DEPLOY_MODE" == server ]] && ensure_production_admin_receipt &&
            token="$(admin_receipt_field setupToken <<< "$PRODUCTION_ADMIN_RECEIPT" 2>/dev/null)" && [[ "$token" =~ ^[A-Za-z0-9_-]{43}$ ]]; then
            "${browser[@]}" "$url#jobsim-setup=$token" >/dev/null 2>&1 && return 0
        fi
    fi
    "${browser[@]}" "$url" >/dev/null 2>&1 || deploy_notice '0' "浏览器不可用，请复制：$url"
}
# 退出选择器只收起菜单，主动停止另有明确选项。
browser_menu_loop() {
    trap - EXIT ERR INT TERM HUP
    local selected selector_pid='' paused=0 answer panel=main key
    local header
    local -a keys
    trap 'if [[ -n "$selector_pid" ]] && kill -0 "$selector_pid" 2>/dev/null; then kill -TERM "$selector_pid"; wait "$selector_pid" 2>/dev/null || true; fi; exit 143' TERM HUP INT
    while :; do
        if (( paused )); then
            jobs_prompt_print '服务运行中。按回车重新打开运行菜单，Ctrl+C 停止本轮服务。' < /dev/tty
            while :; do
                IFS= read -r answer < /dev/tty || return 0
                [[ -n "$answer" ]] || break
            done
            paused=0
        fi
        keys=(--bind='ctrl-c:print(__jobsim_interrupt)+accept')
        if [[ "$panel" == main ]]; then
            header='↑/↓ 选择，回车运行；Esc 返回部署结果；Ctrl+C 停止本轮服务。'
            printf '%s\n' $'result\t返回部署结果' $'website\t项目官网' $'admin\t后端管理页面' $'open\t浏览器 Web 用户端' $'cli\tCLI 终端 / 命令行用户端' > "$RUN_DIR/menu-options"
            if access_qr_page_available; then printf '%s\n' $'qr\t打开网页二维码' >> "$RUN_DIR/menu-options"; fi
            printf '%s\n' $'other\t其他' >> "$RUN_DIR/menu-options"
        else
            header='↑/↓ 选择，回车运行；← 返回上一层；Esc 返回；Ctrl+C 停止本轮服务。'
            keys+=(--expect=left,shift-left,alt-left,ctrl-left,ctrl-shift-left,alt-shift-left,ctrl-alt-left,ctrl-alt-shift-left)
            printf '%s\n' $'stop\t停止本轮服务并保留资料' $'diagnose\t查看穿透诊断' $'mobile\t重新发送移动端联调文件' > "$RUN_DIR/menu-options"
            if [[ "$DEPLOY_MODE" == server ]]; then
                printf '%s\n' $'admin-qr\t显示首次管理员验证器绑定二维码' >> "$RUN_DIR/menu-options"
            elif [[ "$LOCAL_ACCESS" == lan ]]; then
                printf '%s\n' $'quick\t开启或重试临时穿透' >> "$RUN_DIR/menu-options"
                if [[ -n "${NGROK_SHARE_TOKEN:-}" ]] && command -v ngrok >/dev/null 2>&1; then
                    printf '%s\n' $'ngrok-ca\t临时分享公开 CA（ngrok）' >> "$RUN_DIR/menu-options"
                fi
            fi
        fi
        FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' "$FZF_BIN" --no-sort --no-multi \
            --delimiter=$'\t' --with-nth=2 --layout=reverse --no-height --border --prompt='JobsIM > ' "${keys[@]}" \
            --header="$header" < "$RUN_DIR/menu-options" > "$RUN_DIR/menu-selected" &
        selector_pid=$!
        selected=''
        if wait "$selector_pid"; then selected="$(cat "$RUN_DIR/menu-selected")"; fi
        selector_pid=''
        if [[ "$panel" == other ]]; then
            key="${selected%%$'\n'*}"
            case "$key" in
                left|*-left)
                    panel=main
                    jobs_config_drain_input < /dev/tty || return $?
                    continue
                    ;;
                __jobsim_interrupt) ;;
                *) selected="${selected#$'\n'}" ;;
            esac
        fi
        key="${selected%%$'\n'*}"
        key="${key%%$'\t'*}"
        case "$key" in
            result) paused=1; continue ;;
            other) panel=other; continue ;;
            __jobsim_interrupt) key=stop ;;
            website|admin|open|cli|qr|stop|diagnose|mobile|admin-qr|quick|ngrok-ca) ;;
            *)
                if [[ "$panel" == other ]]; then panel=main; else paused=1; fi
                continue
                ;;
        esac
        printf '%s\n' "$key" > "$RUN_DIR/menu-request.new"
        mv -- "$RUN_DIR/menu-request.new" "$RUN_DIR/menu-request"
        [[ "$key" != stop ]] || return 0
        while [[ -e "$RUN_DIR/menu-request" ]]; do sleep 0.1; done
        if [[ "$key" == cli && -f "$RUN_DIR/cli-paused" ]]; then
            rm -- "$RUN_DIR/cli-paused"
            paused=1
        fi
        if [[ "$key" == admin-qr || "$key" == diagnose || "$key" == mobile ]]; then paused=1; fi
    done
}
start_instance_browser_menu() {
    if [[ -t 0 && -t 1 ]]; then browser_menu_loop & BROWSER_MENU_PID=$!; fi
}
stop_instance_browser_menu() {
    local pid="${BROWSER_MENU_PID:-}"
    [[ -n "$pid" ]] || return 0
    if [[ "$(ps -p "$pid" -o ppid= 2>/dev/null | tr -d ' ')" == "$$" ]]; then kill -TERM "$pid" 2>/dev/null || true; fi
    wait "$pid" 2>/dev/null || true
    BROWSER_MENU_PID=''
}
monitor_instance() {
    start_instance_browser_menu
    while process_matches; do
        handle_tunnel_exit || return $?
        if [[ -f "$RUN_DIR/menu-request" && ! -L "$RUN_DIR/menu-request" ]]; then
            local action diagnostic
            action="$(cat "$RUN_DIR/menu-request")"
            case "$action" in
                open) open_im_web_entry / ;;
                admin) open_im_web_entry /admin/ ;;
                website) open_im_web_entry /website/ ;;
                cli) open_deployed_cli || : > "$RUN_DIR/cli-paused" ;;
                qr) open_access_qr_page ;;
                admin-qr) redisplay_admin_authenticator_qr || deploy_notice '1;33' '首次管理员绑定二维码暂不可用。' ;;
                quick)
                    stop_instance_browser_menu
                    acquire_lock || return $?
                    attempt_quick_access || return $?
                    release_lock || return $?
                    rm -- "$RUN_DIR/menu-request"
                    start_instance_browser_menu
                    continue
                    ;;
                ngrok-ca)
                    stop_instance_browser_menu
                    request_ngrok_ca_share || deploy_notice '0' '证书分享请求未创建，可继续使用局域网文件。'
                    rm -- "$RUN_DIR/menu-request"
                    start_instance_browser_menu
                    continue
                    ;;
                diagnose)
                    for diagnostic in quick-preflight.log tunnel.log quick-probe.log; do
                        if [[ -f "$RUN_DIR/$diagnostic" && ! -L "$RUN_DIR/$diagnostic" ]]; then
                            deploy_notice '0' "$RUN_DIR/$diagnostic"
                            tail -n 12 -- "$RUN_DIR/$diagnostic"
                        fi
                    done
                    deploy_notice '0' "本轮私有日志：$RUN_DIR；后端：$STATE/Logs/server.log"
                    ;;
                mobile) resend_mobile_debug_files ;;
                stop) rm -- "$RUN_DIR/menu-request"; return 0 ;;
            esac
            rm -- "$RUN_DIR/menu-request"
        fi
        sleep 0.2
    done
    print -u2 '本轮后端退出，停止剩余本轮资源。'
    return 2
}

dispatch_action() {
    case "$ACTION" in
        check|plan|status) read_only ;;
        menu|run)
            prepare_menu_tools || return $?
            run_instance
            ;;
        undeploy) prepare_menu_tools || return $?; undeploy_instance ;;
        reset-database)
            find_database_reset_tools || return $?
            jobsim_reset_main
            ;;
        stop|backup)
            find_management_tools || return $?
            assert_owner || return $?
            [[ -f "$STATE/owner" ]] || { print '本实例尚未创建；没有停止或清理任何资源。'; return 0; }
            confirm_action || return $?
            prepare_state || return $?
            acquire_lock || return $?
            apply_owner_relocation || return $?
            RUN_ACTIVE=1; stop_tunnel || return $?
            if [[ "$ACTION" == backup || "$NO_BACKUP" == 0 ]]; then backup_instance || return $?; else stop_backend || return $?; fi
            stop_nats || return $?
            stop_clusters || return $?
            RUN_ACTIVE=0; release_lock || return $?
            print '仅运维停止；数据库、对象、独立journal、CA与备份保留，未执行反部署清理。'
            ;;
        *) print -u2 '未知动作，使用--help。'; return 2 ;;
    esac
}
# 本平台原生函数随入口交付。只有编译器、数据库和 Node 使用的文件在本轮临时目录展开。
# --- 依赖版本/postgres.sh ---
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

# --- 依赖版本/tool-table.sh ---
# 计算 UTF-8 显示宽度。
jobsim_tool_table_width() {
    printf '%s' "$1" | od -An -v -tu1 | awk '
        {
            for (i = 1; i <= NF; i++) {
                byte = $i
                if (byte < 128) { point = byte; pending = 0 }
                else if (byte < 192) { point = point * 64 + byte - 128; pending-- }
                else if (byte < 224) { point = byte - 192; pending = 1 }
                else if (byte < 240) { point = byte - 224; pending = 2 }
                else { point = byte - 240; pending = 3 }
                if (pending != 0) continue
                cells = 1
                if ((point >= 768 && point <= 879) || point == 8205 || point == 65039) cells = 0
                if ((point >= 4352 && point <= 4447) ||
                    (point >= 11904 && point <= 42191) ||
                    (point >= 44032 && point <= 55203) ||
                    (point >= 63744 && point <= 64255) ||
                    (point >= 65040 && point <= 65135) ||
                    (point >= 65281 && point <= 65376) ||
                    (point >= 127744 && point <= 129791) ||
                    (point >= 131072 && point <= 262141)) cells = 2
                width += cells
            }
        }
        END { print width + 0 }
    '
}

# 从左侧逐个省略完整路径段，最右侧文件名也保持完整。
jobsim_tool_table_path_preview() {
    local suffix="${1#/}" limit="$2" candidate width
    while :; do
        candidate="…/$suffix"
        width="$(jobsim_tool_table_width "$candidate")" || return $?
        if (( width <= limit )); then
            printf '%s\n' "$candidate"
            return 0
        fi
        [[ "$suffix" == */* ]] || break
        suffix="${suffix#*/}"
    done
    printf '%s\n' '…'
}

jobsim_tool_table_rule() {
    local first="$1" middle="$2" last="$3" width padding
    shift 3
    printf '%s' "$first"
    while (( $# > 0 )); do
        width="$1"
        shift
        printf -v padding '%*s' "$((width + 2))" ''
        printf '%s' "${padding// /─}"
        if (( $# > 0 )); then printf '%s' "$middle"; fi
    done
    printf '%s\n' "$last"
}

jobsim_render_tool_table() {
    local field1 field2 field3 field4 field5 value length row column index total=0
    local path_limit=32
    local -a widths cells lengths full_paths=()
    local data=$'工具\t当前版本\t官方稳定目标\t采用版本\t可执行文件'
    for row in "$@"; do
        [[ "${row%%$'\t'*}" != fzf ]] || continue
        data+=$'\n'"$row"
    done
    [[ "$data" == *$'\n'* ]] || return 0
    while IFS=$'\t' read -r field1 field2 field3 field4 field5; do
        # 路径列设固定上限，完整路径放在边框外，避免终端折行拆开表格。
        length="$(jobsim_tool_table_width "$field5")" || return $?
        if (( length > path_limit )); then
            full_paths+=("可执行文件｜${field1}｜$field5")
            field5="$(jobsim_tool_table_path_preview "$field5" "$path_limit")" || return $?
        fi
        column=1
        for value in "$field1" "$field2" "$field3" "$field4" "$field5"; do
            length="$(jobsim_tool_table_width "$value")"
            if (( length > ${widths[column]:-0} )); then widths[column]="$length"; fi
            total=$((total + 1))
            cells[total]="$value"
            lengths[total]="$length"
            column=$((column + 1))
        done
    done <<< "$data"
    jobsim_tool_table_rule '┌' '┬' '┐' "${widths[@]}"
    for (( index=1; index<=total; index++ )); do
        column=$(((index - 1) % 5 + 1))
        if (( column == 1 )); then printf '│'; fi
        printf ' %s%*s │' "${cells[index]}" "$((widths[column] - lengths[index]))" ''
        if (( column == 5 )); then printf '\n'; fi
        if (( index == 5 )); then jobsim_tool_table_rule '├' '┼' '┤' "${widths[@]}"; fi
    done
    jobsim_tool_table_rule '└' '┴' '┘' "${widths[@]}"
    if (( ${#full_paths[@]} > 0 )); then printf '%s\n' "${full_paths[@]}"; fi
}

# --- 数据库数据归零/reset.sh ---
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
    FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=/dev/null FZF_DEFAULT_COMMAND='' "$reset_fzf" "$@"
}
# 将左键返回、取消和启动失败分别传回归零流程。
jobsim_reset_select() {
    local header="$1" allow_back="$2" initial_position="$3" reply code=0 item
    shift 3
    local -a keys
    keys=(--bind='up:up,down:down,esc:abort,ctrl-c:abort')
    if (( initial_position > 1 )); then keys+=("--bind=load:pos($initial_position)"); fi
    if [[ "$allow_back" == 1 ]]; then keys+=(--expect=left,shift-left,alt-left,ctrl-left,ctrl-shift-left,alt-shift-left,ctrl-alt-left,ctrl-alt-shift-left); fi
    reply="$(printf '%s\n' "$@" | jobsim_reset_fzf --no-sort --no-multi --layout=reverse --no-height \
        --border --disabled --delimiter=$'\t' --with-nth=2 "${keys[@]}" --header="$header")" || code=$?
    if [[ "$allow_back" == 1 ]]; then
        case "$code:${reply%%$'\n'*}" in
            0:left|1:left|0:*-left|1:*-left)
                jobs_config_drain_input < /dev/tty || return $?
                printf '%s\n' back
                return 0
                ;;
        esac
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
    local can_go_back="${1:-0}" key_hint="，← 返回" result=0
    if [[ "$can_go_back" == 1 ]]; then key_hint="，← 回到上一页配置"; fi
    [[ -t 0 ]] || { printf '%s\n' '数据库归零须在交互终端执行。' >&2; return 2; }
    if ! reset_fzf="$(jobsim_reset_find_fzf)" || ! jobsim_reset_fzf --version >/dev/null 2>&1; then
        printf '%s\n' '数据库归零需要可用的 fzf。请用 brew install fzf 或系统包管理器安装，或设置 JOBS_IM_FZF_BIN。' >&2
        return 2
    fi
    printf '%s\n' "实例：$STATE" '清除账号、会话、消息及其他业务表数据，调试服务将停止。' \
        '请先退出本实例的 CLI。归零将删除本机当前用户默认目录中本实例所有账号的 CLI SQLite，包括待核对登录和未发送消息。业务库备份不含这些本地数据。' \
        '保留数据库结构、部署标识、配置、恢复日志、应用文件、既有备份和恢复密钥。旧 JetStream 将隔离保存。'
    while true; do
        if [[ "$page" == operation ]]; then
            choice="$(jobsim_reset_select "归零方式 · ↑/↓ 选择，回车确认${key_hint}，Esc/Ctrl+C 取消" 1 2 \
                $'back\t返回' $'backup\t备份后归零（默认）' $'clear\t不备份直接归零')" || return $?
            case "$choice" in
                back)
                    if [[ "$can_go_back" == 1 ]]; then return 10; fi
                    return 1
                    ;;
                clear)
                    if command -v jobs_config_drain_input >/dev/null 2>&1; then
                        jobs_config_drain_input || return $?
                    fi
                    while true; do
                        result=0
                        jobsim_reset_print_confirmation
                        jobsim_reset_read '' 1 0 || result=$?
                        case "$result" in
                            10) break ;;
                            0) answer="$JOBS_CONFIG_ANSWER" ;;
                            *) return "$result" ;;
                        esac
                        if [[ "$answer" == YES ]]; then
                            RESET_BACKUP_ROOT=''
                            return 0
                        fi
                        jobsim_reset_notice '1;33' '确认未通过，数据库未清理。'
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
        choice="$(jobsim_reset_select '备份目录 · ↑/↓ 选择，回车确认，← 返回上一层，Esc/Ctrl+C 取消' 1 1 \
            $'desktop\t使用系统桌面（默认）' $'custom\t指定其他目录' $'cancel\t取消' $'back\t← 返回')" || return $?
        case "$choice" in
            cancel) return 1 ;;
            back) page=operation; continue ;;
            desktop) chosen="$desktop" ;;
            custom)
                result=0
                jobsim_reset_read '请输入或拖入绝对目录，空行返回备份目录菜单：' 1 || result=$?
                case "$result" in
                    10) continue ;;
                    0) chosen="$JOBS_CONFIG_ANSWER" ;;
                    *) return "$result" ;;
                esac
                [[ -n "$chosen" ]] || continue
                ;;
        esac
        if RESET_BACKUP_ROOT="$(jobsim_reset_backup_path "$chosen")"; then return 0; fi
        printf '%s\n' '请选择既有、可写且位于源码、实例和解密密钥之外的绝对目录。'
    done
}
# 分段着色只作用于终端，日志保留同一行纯文本。
jobsim_reset_print_confirmation() {
    local warning_icon='⚠️  ' pointer_icon='  👉  '
    local warning='高危操作' instruction='输入大写' confirmation='进行二次确认。← 回到上一页配置。'
    local message="${warning_icon}${warning}${pointer_icon}${instruction}YES${confirmation}"
    if jobsim_display_color; then
        if [[ -n "${LOG_FILE:-}" && "$LOG_FILE" != /dev/null ]]; then printf '%s\n' "$message" >> "$LOG_FILE"; fi
        printf '%s\033[33m%s\033[0m%s\033[37m%s\033[31mYES\033[37m%s\033[0m\n' \
            "$warning_icon" "$warning" "$pointer_icon" "$instruction" "$confirmation"
    else
        jobsim_reset_notice '0' "$message"
    fi
}

jobsim_reset_validate_instance() {
    assert_owner || return $?
    if [[ "${RELOCATE_OWNER:-0}" == 1 ]]; then
        printf '%s\n' '工作树已移动，请先保留数据完成部署，再按新调试收据归零。' >&2
        return 2
    fi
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
        --set="reset_apply=$apply" --file="$JOBSIM_ASSETS/数据库数据归零/reset.sql"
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

jobsim_reset_step() {
    local label="$1" started="$SECONDS" result=0
    shift
    jobsim_reset_notice '1;31' "数据库归零｜${label}｜开始"
    "$@" || result=$?
    if (( result == 0 )); then
        jobsim_reset_notice '1;32' "数据库归零｜${label}｜完成，用时 $((SECONDS - started)) 秒"
    else
        jobsim_reset_notice '1;31' "数据库归零｜${label}｜失败，退出码 ${result}，用时 $((SECONDS - started)) 秒"
    fi
    return "$result"
}

jobsim_reset_sql_step() {
    local label="$1" role="$2" apply="$3"
    if command -v run_deploy_stage >/dev/null 2>&1; then
        run_deploy_stage "数据库归零 · $label" "$STATE" jobsim_reset_execute_sql "$role" "$apply"
    else
        jobsim_reset_step "$label" jobsim_reset_execute_sql "$role" "$apply"
    fi
}

# 归零早于部署工具准备阶段，只使用本机已有的编译器和模块缓存。
jobsim_reset_cli() {
    local phase="$1" config cache candidate version minimum
    local -a go_candidates
    case "$(uname -s)" in
        Darwin) config="$HOME/Library/Application Support" ;;
        Linux) config="${XDG_CONFIG_HOME:-$HOME/.config}" ;;
        *) return 2 ;;
    esac
    [[ "$config" == /* && ! -L "$config/JobsIM" && ! -L "$config/JobsIM/CLI" ]] ||
        { printf '%s\n' 'CLI 数据目录路径异常，已停止归零。' >&2; return 2; }
    if [[ ! -e "$config/JobsIM/CLI" ]]; then
        printf '%s\n' '本机未创建 CLI 默认数据目录，无需清理。'
        return 0
    fi
    [[ -d "$config/JobsIM/CLI" && -O "$config/JobsIM/CLI" ]] || return 2
    if [[ -z "${reset_cli_go:-}" ]]; then
        if [[ -n "${JOBS_IM_GO:-}" ]]; then
            reset_cli_go="$JOBS_IM_GO"
            [[ "$reset_cli_go" == /* ]] || reset_cli_go="$REPO/$reset_cli_go"
        else
            if command -v read_go_candidates >/dev/null 2>&1; then
                read_go_candidates || return $?
            else
                cache="${JOBS_IM_TOOLS_ROOT:-${XDG_DATA_HOME:-$HOME/.local/share}/JobsTools/JobsIM}"
                go_candidates=("$(command -v go || true)" "$cache"/go/*/Content/go/bin/go)
            fi
            minimum="$(awk -F '[ .]' '$1 == "go" {print $3; exit}' "$REPO/项目代码/大前端代码/CLI端代码/go.mod")" || return 2
            [[ "$minimum" =~ ^[0-9]+$ ]] || return 2
            for candidate in "${go_candidates[@]}"; do
                [[ -x "$candidate" && -f "$candidate" ]] || continue
                version="$(GOROOT= GOTOOLCHAIN=local "$candidate" env GOVERSION 2>/dev/null)" || continue
                version="${version#go1.}"
                version="${version%%.*}"
                if [[ "$version" =~ ^[0-9]+$ ]] && (( version >= minimum )); then
                    reset_cli_go="$candidate"
                    break
                fi
            done
        fi
    fi
    [[ -x "${reset_cli_go:-}" ]] ||
        { printf '%s\n' '核对本机 CLI 需要已有的 Go 工具，可用 JOBS_IM_GO 指定。' >&2; return 2; }
    (
        cd "$REPO/项目代码/大前端代码/CLI端代码" || exit 2
        GOROOT= GOOS= GOARCH= GOWORK=off GOFLAGS= GOTOOLCHAIN=local GOPROXY=off GONOPROXY=none \
            "$reset_cli_go" run -buildvcs=false -mod=readonly ./cmd/jobsim-reset \
                --phase "$phase" --state "$STATE" --deployment "$RESET_DEPLOYMENT"
    )
}

jobsim_reset_apply() {
    local pending="$STATE/Application/database-reset.pending" role index=0 total="${#ROLES[@]}"
    local reset_cli_go=''
    if [[ -e "$pending" || -L "$pending" ]]; then
        [[ -f "$pending" && ! -L "$pending" && -O "$pending" && "$(cat -- "$pending")" == "$RESET_DEPLOYMENT" ]] ||
            { printf '%s\n' '归零断点归属不明，请核对原实例。' >&2; return 2; }
        printf '%s\n' '继续上次尚未全部完成的数据库归零。'
    fi
    for role in "${ROLES[@]}"; do
        index=$((index + 1))
        if ! jobsim_reset_sql_step "预检 $index/$total · $role" "$role" 0; then
            printf '域 %s 未通过归零前检查，本轮未执行清空。\n' "$role" >&2
            return 2
        fi
    done
    jobsim_reset_step '预检本机 CLI SQLite' jobsim_reset_cli check ||
        { printf '%s\n' '本机 CLI 未通过预检，本轮未清空数据。请退出 CLI 并检查本机 Go 工具及离线缓存。' >&2; return 2; }
    if [[ -n "$RESET_BACKUP_ROOT" ]]; then
        BACKUPS="$(mktemp -d "$RESET_BACKUP_ROOT/JobsIM-数据库归零-XXXXXX")" || return $?
        jobsim_reset_step '备份并验证业务库' backup_instance ||
            { printf '%s\n' '备份失败，本轮未执行归零。' >&2; return 2; }
    fi
    if [[ ! -e "$pending" ]]; then
        # Noclobber avoids replacing an existing marker and persists before any database commits.
        (set -C; printf '%s\n' "$RESET_DEPLOYMENT" > "$pending") || return $?
    fi
    index=0
    for role in "${ROLES[@]}"; do
        index=$((index + 1))
        if ! jobsim_reset_sql_step "清理 $index/$total · $role" "$role" 1; then
            printf '域 %s 归零未完成。此前成功的域已提交，正常启动已暂停；可重新运行本入口。\n' "$role" >&2
            return 2
        fi
    done
    if ! jobsim_reset_step '隔离旧 JetStream' jobsim_reset_retire_broker; then
        printf '%s\n' '业务域已清理，但旧 JetStream 未隔离。正常启动已暂停，可重新运行本入口。' >&2
        return 2
    fi
    jobsim_reset_step '停止归零用数据库' stop_clusters || return $?
    jobsim_reset_step '清理本机 CLI SQLite' jobsim_reset_cli apply ||
        { printf '%s\n' '业务库已清理，本机 CLI 归零未完成。已保留断点，请退出 CLI 后重新执行归零。' >&2; return 2; }
    rm -- "$pending" || return $?
    RUN_ACTIVE=0
    if [[ "${RESET_KEEP_LOCK:-0}" == 1 ]]; then
        printf '%s\n' '业务数据库归零完成，继续当前流程。'
    else
        printf '%s\n' '业务数据库归零完成。重新使用本机部署入口启动调试服务。'
    fi
}

jobsim_reset_stop_services() {
    stop_backend || return $?
    stop_tunnel || return $?
    stop_nats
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
    if jobsim_reset_prompt "${1:-0}"; then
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
    jobsim_reset_step '停止调试服务、穿透及消息代理' jobsim_reset_stop_services || return $?
    jobsim_reset_step '准备归零用数据库' prepare_clusters || return $?
    jobsim_reset_apply || return $?
    if [[ "${RESET_KEEP_LOCK:-0}" != 1 ]]; then release_lock || return $?; fi
    RESET_COMPLETED=1
}
# 保留独立入口与非交互调用的原生整行输入。
jobsim_reset_read() {
    if [[ "$2" == 1 ]] && command -v jobs_config_read >/dev/null 2>&1; then
        jobs_config_read "$1" "${3:-1}"
    else
        jobs_prompt_print "$1"
        IFS= read -r JOBS_CONFIG_ANSWER || return 130
    fi
}
jobsim_reset_notice() {
    if command -v log_message >/dev/null 2>&1; then
        log_message "$1" "$2"
    elif command -v deploy_notice >/dev/null 2>&1; then
        deploy_notice "$1" "$2"
    else
        printf '%s\n' "$2"
    fi
}
# 按部署方向解释完整输入行；脚本化调用跳过可选归零。
jobsim_reset_maybe() {
    local flow="$1" can_go_back="${2:-0}" prompt answer mode result action skipped_input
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
        deploy)
            action='部署'
            prompt='是否保留PostgreSQL里的生产数据？（回车 = 保留；任意字符 + 回车 = 归零）'
            skipped_input='空行'
            ;;
        undeploy)
            action='反部署'
            prompt='是否保留PostgreSQL里的生产数据？（回车 = 进入归零菜单；任意字符 + 回车 = 保留）'
            skipped_input='非空输入'
            ;;
        *) return 2 ;;
    esac
    while true; do
        # 完成退页后的每次选择都读取一条新输入。
        if [[ "$can_go_back" == 1 ]] && command -v jobs_config_drain_input >/dev/null 2>&1; then
            jobs_config_drain_input || return $?
        fi
        jobsim_reset_read "$prompt " "$can_go_back" 0 || return $?
        answer="$JOBS_CONFIG_ANSWER"
        if [[ ( "$flow" == deploy && -z "$answer" ) || ( "$flow" == undeploy && -n "$answer" ) ]]; then
            jobsim_reset_notice '0' "数据库归零选择：收到${skipped_input}，保留现有数据，继续${action}。"
            return 0
        fi
        jobsim_reset_notice '0' '数据库归零选择：进入归零菜单，等待确认归零方式。'
        find_database_reset_tools || return $?
        result=0
        jobsim_reset_main "$can_go_back" || result=$?
        [[ "$result" == 10 ]] || return "$result"
    done
}

# --- 数据库数据归零/reset-linux.sh ---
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

JOBSIM_ASSETS=''
jobsim_clear_assets() {
    if [[ -n "$JOBSIM_ASSETS" && "$JOBSIM_ASSETS" == /*/JobsIM-assets.???????? && ! -L "$JOBSIM_ASSETS" ]]; then
        rm -r -- "$JOBSIM_ASSETS"
        JOBSIM_ASSETS=''
    fi
}
jobsim_prepare_assets() {
    local base
    base="$(cd -P -- "${TMPDIR:-/tmp}" && pwd -P)" || return 2
    JOBSIM_ASSETS="$(mktemp -d "$base/JobsIM-assets.XXXXXXXX")" || return 2
    mkdir "$JOBSIM_ASSETS"/{依赖版本,地址二维码,移动端联调,数据库数据归零} || return 2
    cat > "$JOBSIM_ASSETS/deploy-tools.lock.tsv" <<'JOBS_IM_FILE' || return 2
tool	os	arch	version	filename	sha256	url	kind
cloudflared	darwin	amd64	2026.10.7	cloudflared-darwin-amd64.tgz	02f3edfd87684dd5b705607688e4eb4b323f6e777b81e7b3a85af556aa356848	https://github.com/cloudflare/cloudflared/releases/download/2026.10.7/cloudflared-darwin-amd64.tgz	tar.gz
cloudflared	darwin	arm64	2026.10.7	cloudflared-darwin-arm64.tgz	3586ccf397e98e5f437e60e7c307ca6ac463e110580503af8bb8e6f9ebf831bd	https://github.com/cloudflare/cloudflared/releases/download/2026.10.7/cloudflared-darwin-arm64.tgz	tar.gz
cloudflared	linux	amd64	2026.10.7	cloudflared-linux-amd64	1f99fb518b83dec2ba8d870a7cc991d82a77e6196295a3d2754ba17ab9f91872	https://github.com/cloudflare/cloudflared/releases/download/2026.10.7/cloudflared-linux-amd64	binary
cloudflared	linux	arm64	2026.10.7	cloudflared-linux-arm64	3df43aedc9ff291d1735b5cb576cb97e0b157488796db2e32b28aecabb445775	https://github.com/cloudflare/cloudflared/releases/download/2026.10.7/cloudflared-linux-arm64	binary
cloudflared	windows	amd64	2026.10.7	cloudflared-windows-amd64.exe	2493dbc168923bb3e59e5e7716f71deced92992eea9acd6e9d74f84ac7751343	https://github.com/cloudflare/cloudflared/releases/download/2026.10.7/cloudflared-windows-amd64.exe	binary
fzf	darwin	amd64	0.74.5	fzf-0.74.5-darwin_amd64.tar.gz	aca6cab692e6c069e724a43070a448e18586c7c0fdd1139f6d487ec1680599ed	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-darwin_amd64.tar.gz	tar.gz
fzf	darwin	arm64	0.74.5	fzf-0.74.5-darwin_arm64.tar.gz	ada808c7401b9949ce8842274ac16a6b6193fd32dcada396884a6a9a89e5985a	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-darwin_arm64.tar.gz	tar.gz
fzf	freebsd	amd64	0.74.5	fzf-0.74.5-freebsd_amd64.tar.gz	a1740d86e8e061d99d13925ba85432948d23d9cf9d0a9d0f7ab547931a2d6fdb	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-freebsd_amd64.tar.gz	tar.gz
fzf	linux	amd64	0.74.5	fzf-0.74.5-linux_amd64.tar.gz	d47d7f882972c7d674dbbba998ffa4116e68379616ffac7695d0671e9a722c5f	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-linux_amd64.tar.gz	tar.gz
fzf	linux	arm64	0.74.5	fzf-0.74.5-linux_arm64.tar.gz	cf058001da21724a469b714a29cf4aab9cbe860d218a0d6c1b5b661efad7784c	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-linux_arm64.tar.gz	tar.gz
fzf	windows	amd64	0.74.5	fzf-0.74.5-windows_amd64.zip	01f854ec8b9b47c99a7d78023638f7d2056cfb0af56b72dabd112032eed3993e	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-windows_amd64.zip	zip
fzf	windows	arm64	0.74.5	fzf-0.74.5-windows_arm64.zip	45d8f69b7660ac0c59118c9ccaccdea305d56fdd74a3599aa357cbb374ebd61e	https://github.com/junegunn/fzf/releases/download/v0.74.5/fzf-0.74.5-windows_arm64.zip	zip
go	darwin	amd64	1.27.3	go1.27.3.darwin-amd64.tar.gz	b6f8e931e4ab497fcde6da8ae4499a58f9d258e55c8a80824a516eae5950a750	https://go.dev/dl/go1.27.3.darwin-amd64.tar.gz	tar.gz
go	darwin	arm64	1.27.3	go1.27.3.darwin-arm64.tar.gz	dd3908cf20959d798c1e06ebe5b72213f0505ce01373b40ce3110975a6cd99c2	https://go.dev/dl/go1.27.3.darwin-arm64.tar.gz	tar.gz
go	freebsd	amd64	1.27.3	go1.27.3.freebsd-amd64.tar.gz	c15c88d07d6b2d2db5df7b65d9b9c73d631ac4e787da04e2bef2a5b6952c2cbb	https://go.dev/dl/go1.27.3.freebsd-amd64.tar.gz	tar.gz
go	freebsd	arm64	1.27.3	go1.27.3.freebsd-arm64.tar.gz	cca2dd0aa1cf6df18df55762ee9fe6ee31c77ebcfc51e8c635d333e14aa9e2c1	https://go.dev/dl/go1.27.3.freebsd-arm64.tar.gz	tar.gz
go	linux	amd64	1.27.3	go1.27.3.linux-amd64.tar.gz	65efbc80fdc1fa2cd2631cad5b481777a68e8725f34e89f50fc6ac714e379b40	https://go.dev/dl/go1.27.3.linux-amd64.tar.gz	tar.gz
go	linux	arm64	1.27.3	go1.27.3.linux-arm64.tar.gz	a06e99309dbcbdca1a8ccd2282c3ee146e55930886e26b4f1193269587165f49	https://go.dev/dl/go1.27.3.linux-arm64.tar.gz	tar.gz
go	windows	amd64	1.27.3	go1.27.3.windows-amd64.zip	f26081f438319757f8a1b46d7d0b2c5ec7583d4038e485e0aa725cfde7885fff	https://go.dev/dl/go1.27.3.windows-amd64.zip	zip
go	windows	arm64	1.27.3	go1.27.3.windows-arm64.zip	c507872ff21f8a7cd3c1c217b059c6f7271a4a9d8e692810ef9dd3e1f601197c	https://go.dev/dl/go1.27.3.windows-arm64.zip	zip
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/依赖版本/go.mod" <<'JOBS_IM_FILE' || return 2
module jobs.local/deployversions

go 1.24.0
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/依赖版本/jobsim_tools.go" <<'JOBS_IM_FILE' || return 2
// Jobs · JobsIM 的构建与存储工具元数据；不安装或升级数据库。
package main

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"strings"
)

const nodeMetadataURL = "https://nodejs.org/dist/index.json"
const postgresMetadataURL = "https://www.postgresql.org/versions.json"

type nodeRelease struct {
	Version string          `json:"version"`
	LTS     json.RawMessage `json:"lts"`
	Files   []string        `json:"files"`
}

func (v versionResolver) resolveNode(ctx context.Context, platform, arch string) (releaseRecord, error) {
	var releases []nodeRelease
	if err := v.readJSON(ctx, nodeMetadataURL, &releases); err != nil {
		return releaseRecord{}, err
	}
	var latest *nodeRelease
	var version string
	for i := range releases {
		r := &releases[i]
		candidate := strings.TrimPrefix(r.Version, "v")
		var lts string
		if !strings.HasPrefix(r.Version, "v") || json.Unmarshal(r.LTS, &lts) != nil || lts == "" {
			continue
		}
		if _, err := parseVersion(candidate); err != nil || strings.Count(candidate, ".") != 2 {
			continue
		}
		if latest == nil {
			latest, version = r, candidate
			continue
		}
		if order, _ := compareVersion(candidate, version); order > 0 {
			latest, version = r, candidate
		}
	}
	if latest == nil {
		return releaseRecord{}, errors.New("官方目录没有有效 Node.js LTS 正式发布")
	}
	targetArch := arch
	if arch == "amd64" {
		targetArch = "x64"
	}
	targetOS := platform
	kinds := []string{"tar.gz"}
	switch platform {
	case "darwin":
		kinds = []string{"tar.xz", "tar.gz"}
	case "windows":
		targetOS = "win"
		kinds = []string{"zip"}
	}
	fileType := targetOS + "-" + targetArch
	if platform == "darwin" {
		fileType = "osx-" + targetArch + "-tar"
	}
	if platform == "windows" {
		fileType += "-zip"
	}
	found := false
	for _, item := range latest.Files {
		if item == fileType {
			found = true
		}
	}
	if !found {
		return unsupported("node", platform, arch, version), nil
	}
	url := "https://nodejs.org/dist/v" + version + "/"
	sums, err := v.readMetadata(ctx, url+"SHASUMS256.txt")
	if err != nil {
		return releaseRecord{}, err
	}
	stem := "node-v" + version + "-" + targetOS + "-" + targetArch
	lines := strings.Split(string(sums), "\n")
	for _, kind := range kinds {
		filename := stem + "." + kind
		digest, err := nodeArchiveDigest(lines, filename, kind == "tar.xz")
		if err != nil {
			return releaseRecord{}, err
		}
		if digest != "" {
			return releaseRecord{"node", platform, arch, version, filename, digest, url + filename, kind}, nil
		}
	}
	return releaseRecord{}, errors.New("Node.js 官方摘要清单缺少目标归档")
}

// 仅官方清单完全没有首选归档时回退，坏记录须显式失败。
func nodeArchiveDigest(lines []string, filename string, rejectMalformed bool) (string, error) {
	digest := ""
	for _, line := range lines {
		fields := strings.Fields(line)
		if len(fields) == 2 && strings.TrimPrefix(fields[1], "*") == filename {
			if digest != "" || !shaPattern.MatchString(fields[0]) {
				return "", errors.New("Node.js 归档摘要无效或重复")
			}
			digest = strings.ToLower(fields[0])
			continue
		}
		if rejectMalformed {
			for _, field := range fields {
				if strings.Trim(field, "*()") == filename {
					return "", errors.New("Node.js 归档摘要格式无效")
				}
			}
		}
	}
	return digest, nil
}

type postgresRelease struct {
	Major       string `json:"major"`
	LatestMinor string `json:"latestMinor"`
	Supported   bool   `json:"supported"`
	Current     bool   `json:"current"`
}

func (v versionResolver) resolvePostgres(ctx context.Context, platform, arch string) (releaseRecord, error) {
	var releases []postgresRelease
	if err := v.readJSON(ctx, postgresMetadataURL, &releases); err != nil {
		return releaseRecord{}, err
	}
	version := ""
	for _, r := range releases {
		if !r.Supported || !r.Current {
			continue
		}
		candidate := r.Major + "." + r.LatestMinor
		if _, err := parseVersion(candidate); err != nil || strings.Count(candidate, ".") != 1 {
			return releaseRecord{}, fmt.Errorf("PostgreSQL 官方当前版本无效")
		}
		if version != "" {
			return releaseRecord{}, errors.New("PostgreSQL 官方目录含多个当前版本")
		}
		version = candidate
	}
	if version == "" {
		return releaseRecord{}, errors.New("PostgreSQL 官方目录没有当前受支持版本")
	}
	// 官方版本目录不提供通用二进制资产；原生入口检查包源与兼容主版本，禁止拿源码包冒充原生SDK。
	return unsupported("postgres", platform, arch, version), nil
}
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/依赖版本/main.go" <<'JOBS_IM_FILE' || return 2
// Jobs · 只读解析官方稳定版本与资产摘要；安装和生命周期留在各平台入口。
package main

import (
	"bytes"
	"context"
	"crypto/x509"
	"encoding/csv"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"net"
	"net/http"
	"os"
	"regexp"
	"strconv"
	"strings"
	"time"
)

const (
	goMetadataURL = "https://go.dev/dl/?mode=json"
	metadataLimit = 8 * 1024 * 1024
	queryTimeout  = 15 * time.Second
)

var (
	versionPattern    = regexp.MustCompile(`^(?:go|v)?(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(?:\.(0|[1-9][0-9]*))?$`)
	shaPattern        = regexp.MustCompile(`^[0-9a-fA-F]{64}$`)
	manifestHeader    = []string{"tool", "os", "arch", "version", "filename", "sha256", "url", "kind"}
	errSourceRedirect = errors.New("官方元数据接口重定向，拒绝切换来源")
)

type retryableMetadataError struct{ err error }

func (e retryableMetadataError) Error() string { return e.err.Error() }
func (e retryableMetadataError) Unwrap() error { return e.err }

type releaseRecord struct {
	Tool, OS, Arch, Version, Filename, SHA256, URL, Kind string
}

func (r releaseRecord) fields() []string {
	return []string{r.Tool, r.OS, r.Arch, r.Version, r.Filename, r.SHA256, r.URL, r.Kind}
}

func unsupported(tool, platform, arch, version string) releaseRecord {
	return releaseRecord{tool, platform, arch, version, "-", "-", "-", "unsupported"}
}

func parseVersion(value string) ([3]uint64, error) {
	var result [3]uint64
	match := versionPattern.FindStringSubmatch(value)
	if match == nil {
		return result, errors.New("版本须为正式数字版本，例如 1.27.4、v0.75.0；不接受预发布或附加文字")
	}
	for i := range result {
		if match[i+1] == "" {
			continue
		}
		n, err := strconv.ParseUint(match[i+1], 10, 32)
		if err != nil {
			return result, errors.New("版本数字超出范围")
		}
		result[i] = n
	}
	return result, nil
}

func compareVersion(left, right string) (int, error) {
	a, err := parseVersion(left)
	if err != nil {
		return 0, err
	}
	b, err := parseVersion(right)
	if err != nil {
		return 0, err
	}
	for i := range a {
		if a[i] < b[i] {
			return -1, nil
		}
		if a[i] > b[i] {
			return 1, nil
		}
	}
	return 0, nil
}

func officialClient() *http.Client {
	transport := http.DefaultTransport.(*http.Transport).Clone()
	transport.DialContext = (&net.Dialer{Timeout: 5 * time.Second, KeepAlive: 30 * time.Second}).DialContext
	transport.TLSHandshakeTimeout = 5 * time.Second
	transport.ResponseHeaderTimeout = 8 * time.Second
	return &http.Client{
		Timeout:   queryTimeout,
		Transport: transport,
		CheckRedirect: func(_ *http.Request, _ []*http.Request) error {
			return errSourceRedirect
		},
	}
}

type versionResolver struct{ client *http.Client }

func (v versionResolver) readJSON(ctx context.Context, endpoint string, target any) error {
	raw, err := v.readMetadata(ctx, endpoint)
	if err != nil {
		return err
	}
	return decodeMetadataJSON(raw, target)
}

func (v versionResolver) readMetadata(ctx context.Context, endpoint string) ([]byte, error) {
	request, err := http.NewRequestWithContext(ctx, http.MethodGet, endpoint, nil)
	if err != nil {
		return nil, err
	}
	request.Header.Set("User-Agent", "JobsDeployVersionResolver/1")
	request.Header.Set("Accept", "application/json")
	if strings.HasPrefix(endpoint, "https://api.github.com/") {
		request.Header.Set("Accept", "application/vnd.github+json")
		request.Header.Set("X-GitHub-Api-Version", "2022-11-28")
	}
	response, err := v.client.Do(request)
	if err != nil {
		var unknown x509.UnknownAuthorityError
		var invalid x509.CertificateInvalidError
		var hostname x509.HostnameError
		if errors.Is(err, errSourceRedirect) || errors.As(err, &unknown) || errors.As(err, &invalid) || errors.As(err, &hostname) {
			return nil, fmt.Errorf("官方元数据来源或证书校验失败: %w", err)
		}
		return nil, retryableMetadataError{fmt.Errorf("查询官方版本元数据暂时失败: %w", err)}
	}
	defer response.Body.Close()
	if response.StatusCode != http.StatusOK {
		err := fmt.Errorf("官方版本元数据返回 HTTP %d", response.StatusCode)
		if response.StatusCode == 429 || response.StatusCode >= 500 && response.StatusCode <= 599 || response.StatusCode == 403 && strings.HasPrefix(endpoint, "https://api.github.com/") && response.Header.Get("X-RateLimit-Remaining") == "0" {
			return nil, retryableMetadataError{err}
		}
		return nil, err
	}
	raw, err := io.ReadAll(io.LimitReader(response.Body, metadataLimit+1))
	if err != nil {
		return nil, retryableMetadataError{fmt.Errorf("读取官方元数据暂时失败: %w", err)}
	}
	if len(raw) > metadataLimit {
		return nil, errors.New("官方版本元数据超出大小限制")
	}
	return raw, nil
}

func decodeMetadataJSON(raw []byte, target any) error {
	decoder := json.NewDecoder(bytes.NewReader(raw))
	if err := decoder.Decode(target); err != nil {
		return errors.New("官方版本元数据不是有效 JSON")
	}
	var trailing any
	if err := decoder.Decode(&trailing); err != io.EOF {
		return errors.New("官方版本元数据含额外内容")
	}
	return nil
}

type goRelease struct {
	Version string `json:"version"`
	Stable  bool   `json:"stable"`
	Files   []struct {
		Filename string `json:"filename"`
		OS       string `json:"os"`
		Arch     string `json:"arch"`
		Version  string `json:"version"`
		SHA256   string `json:"sha256"`
		Kind     string `json:"kind"`
	} `json:"files"`
}

func (v versionResolver) resolveGo(ctx context.Context, platform, arch, minimum string) (releaseRecord, error) {
	var releases []goRelease
	if err := v.readJSON(ctx, goMetadataURL, &releases); err != nil {
		return releaseRecord{}, err
	}
	var latest *goRelease
	for i := range releases {
		candidate := &releases[i]
		if !candidate.Stable {
			continue
		}
		if !strings.HasPrefix(candidate.Version, "go") {
			return releaseRecord{}, errors.New("Go 正式版本缺少 go 前缀")
		}
		if _, err := parseVersion(candidate.Version); err != nil {
			return releaseRecord{}, fmt.Errorf("Go 正式版本标记无效: %w", err)
		}
		if latest == nil {
			latest = candidate
			continue
		}
		order, _ := compareVersion(candidate.Version, latest.Version)
		if order > 0 {
			latest = candidate
		} else if order == 0 {
			return releaseRecord{}, errors.New("Go 官方元数据含重复正式版本")
		}
	}
	if latest == nil {
		return releaseRecord{}, errors.New("Go 官方元数据没有正式稳定版")
	}
	version := strings.TrimPrefix(latest.Version, "go")
	if minimum != "" {
		order, err := compareVersion(version, minimum)
		if err != nil {
			return releaseRecord{}, err
		}
		if order < 0 {
			return releaseRecord{}, fmt.Errorf("最新 Go %s 低于项目要求 %s", version, minimum)
		}
	}
	result := unsupported("go", platform, arch, version)
	extension, kind := ".tar.gz", "tar.gz"
	if platform == "windows" {
		extension, kind = ".zip", "zip"
	}
	expected := "go" + version + "." + platform + "-" + arch + extension
	found := false
	for _, file := range latest.Files {
		if file.OS != platform || file.Arch != arch || file.Kind != "archive" {
			continue
		}
		if found || file.Filename != expected || file.Version != latest.Version || !shaPattern.MatchString(file.SHA256) {
			return releaseRecord{}, errors.New("Go 目标归档名称、版本或 SHA256 不符合官方合同")
		}
		found = true
		result = releaseRecord{"go", platform, arch, version, expected, strings.ToLower(file.SHA256), "https://go.dev/dl/" + expected, kind}
	}
	return result, nil
}

type githubRelease struct {
	Tag        string `json:"tag_name"`
	Draft      bool   `json:"draft"`
	Prerelease bool   `json:"prerelease"`
	Assets     []struct {
		Name   string `json:"name"`
		URL    string `json:"browser_download_url"`
		Digest string `json:"digest"`
	} `json:"assets"`
}

func githubTarget(tool, platform, arch, version string) (repo, tag, name, kind string) {
	if tool == "nats-server" {
		extension, kind := ".tar.gz", "tar.gz"
		if platform == "windows" {
			extension, kind = ".zip", "zip"
		}
		return "nats-io/nats-server", "v" + version, "nats-server-v" + version + "-" + platform + "-" + arch + extension, kind
	}
	if tool == "fzf" {
		extension := ".tar.gz"
		kind = "tar.gz"
		if platform == "windows" {
			extension, kind = ".zip", "zip"
		}
		return "junegunn/fzf", "v" + version, "fzf-" + version + "-" + platform + "_" + arch + extension, kind
	}
	name, kind = "cloudflared-"+platform+"-"+arch, "binary"
	if platform == "darwin" {
		name, kind = name+".tgz", "tar.gz"
	} else if platform == "windows" {
		name += ".exe"
	}
	return "cloudflare/cloudflared", version, name, kind
}

func (v versionResolver) resolveGitHub(ctx context.Context, tool, platform, arch, lockPath string) (releaseRecord, error) {
	repo, _, _, _ := githubTarget(tool, platform, arch, "0.0.0")
	var release githubRelease
	if err := v.readJSON(ctx, "https://api.github.com/repos/"+repo+"/releases/latest", &release); err != nil {
		return releaseRecord{}, err
	}
	if release.Draft || release.Prerelease {
		return releaseRecord{}, errors.New("GitHub latest 不是正式稳定发布")
	}
	version := release.Tag
	if tool == "fzf" || tool == "nats-server" {
		if !strings.HasPrefix(version, "v") {
			return releaseRecord{}, errors.New("fzf 正式版本标记须以 v 开头")
		}
		version = strings.TrimPrefix(version, "v")
	}
	if _, err := parseVersion(version); err != nil || strings.HasPrefix(version, "go") || strings.HasPrefix(version, "v") || strings.Count(version, ".") != 2 {
		return releaseRecord{}, errors.New("GitHub 正式版本标记不是三段数字版本")
	}
	_, tag, name, kind := githubTarget(tool, platform, arch, version)
	expectedURL := "https://github.com/" + repo + "/releases/download/" + tag + "/" + name
	result := unsupported(tool, platform, arch, version)
	found := false
	for _, asset := range release.Assets {
		if asset.Name != name {
			continue
		}
		if found || asset.URL != expectedURL {
			return releaseRecord{}, errors.New("GitHub 目标资产重复或下载地址不符合官方合同")
		}
		found = true
		result = releaseRecord{tool, platform, arch, version, name, "", expectedURL, kind}
		if asset.Digest == "" {
			digest, err := lockedDigest(lockPath, result)
			if err != nil {
				return releaseRecord{}, err
			}
			result.SHA256 = digest
		} else {
			if !strings.HasPrefix(asset.Digest, "sha256:") || !shaPattern.MatchString(strings.TrimPrefix(asset.Digest, "sha256:")) {
				return releaseRecord{}, errors.New("GitHub 目标资产没有有效 SHA256 digest")
			}
			result.SHA256 = strings.ToLower(strings.TrimPrefix(asset.Digest, "sha256:"))
		}
	}
	return result, nil
}

// 旧锁只能补同一最新发布、平台及资产的缺失摘要，不能回退版本。
func lockedDigest(path string, expected releaseRecord) (string, error) {
	if path == "" {
		return "", errors.New("最新官方资产缺少 digest，且未提供可精确匹配的受控锁清单")
	}
	file, err := os.Open(path)
	if err != nil {
		return "", fmt.Errorf("读取受控锁清单失败: %w", err)
	}
	defer file.Close()
	raw, err := io.ReadAll(io.LimitReader(file, 1024*1024+1))
	if err != nil || len(raw) > 1024*1024 {
		return "", errors.New("受控锁清单不可读或超出大小限制")
	}
	reader := csv.NewReader(bytes.NewReader(raw))
	reader.Comma = '\t'
	reader.FieldsPerRecord = 8
	header, err := reader.Read()
	if err != nil || strings.Join(header, "\t") != strings.Join(manifestHeader, "\t") {
		return "", errors.New("受控锁清单表头无效")
	}
	digest := ""
	for {
		fields, err := reader.Read()
		if err == io.EOF {
			break
		}
		if err != nil {
			return "", errors.New("受控锁清单 TSV 格式无效")
		}
		if fields[0] != expected.Tool || fields[1] != expected.OS || fields[2] != expected.Arch || fields[3] != expected.Version || fields[4] != expected.Filename || fields[6] != expected.URL || fields[7] != expected.Kind {
			continue
		}
		if digest != "" || !shaPattern.MatchString(fields[5]) {
			return "", errors.New("受控锁清单摘要无效或目标条目重复")
		}
		digest = strings.ToLower(fields[5])
	}
	if digest == "" {
		return "", errors.New("最新官方资产缺少 digest，受控锁清单没有同版本、平台、文件及URL的摘要")
	}
	return digest, nil
}

func run(args []string, out, errOut io.Writer, client *http.Client) int {
	flags := flag.NewFlagSet("deploy-versions", flag.ContinueOnError)
	flags.SetOutput(errOut)
	tool := flags.String("tool", "", "go、fzf、cloudflared、node、nats-server 或 postgres")
	platform := flags.String("os", "", "darwin、linux、windows 或 freebsd")
	arch := flags.String("arch", "", "amd64 或 arm64")
	minimum := flags.String("minimum-go", "", "项目最低 Go 正式版本")
	lockPath := flags.String("locked-manifest", "", "仅补同版本资产缺失摘要的受控 TSV")
	installed := flags.String("compare", "", "比较已安装正式版本")
	latest := flags.String("at-least", "", "比较要求的正式版本")
	moduleReport := flags.Bool("module-report", false, "只读检查临时模块副本的可用更新")
	upgradeReport := flags.Bool("upgrade-module-report", false, "按报告更新、回归并持久发布源码锁")
	publishUpdate := flags.Bool("publish-module-update", false, "发布已回归的候选模块锁")
	updateReport := flags.String("update-report", "", "本轮模块更新 TSV")
	candidateModfile := flags.String("candidate-modfile", "", "模块外已验证的候选 modfile")
	goBin := flags.String("go-bin", "", "调用方已验证的Go SDK绝对路径")
	moduleDir := flags.String("module-dir", "", "源码Go模块目录")
	modfile := flags.String("modfile", "", "模块外运行目录中的临时.mod副本")
	reportSeconds := flags.Int("timeout-seconds", 30, "只读模块检查时限，1—300秒")
	failure := func(err error) int {
		fmt.Fprintln(errOut, err)
		var retry retryableMetadataError
		if errors.As(err, &retry) {
			return 75
		}
		return 2
	}
	if err := flags.Parse(args); err != nil {
		return 2
	}
	if flags.NArg() != 0 {
		return failure(errors.New("不接受位置参数"))
	}
	if *upgradeReport || *publishUpdate {
		if *upgradeReport == *publishUpdate || *moduleReport || *tool != "" || *platform != "" || *arch != "" || *minimum != "" || *lockPath != "" || *installed != "" || *latest != "" ||
			*goBin == "" || *moduleDir == "" || *modfile == "" || (*updateReport != "") != *upgradeReport || (*candidateModfile != "") != *publishUpdate {
			return failure(errors.New("模块更新参数不完整或互相冲突"))
		}
		var err error
		if *upgradeReport {
			err = upgradeModuleReport(*goBin, *moduleDir, *modfile, *updateReport, out, errOut)
		} else {
			err = publishModuleUpdate(*goBin, *moduleDir, *modfile, *candidateModfile)
		}
		if err != nil {
			return failure(err)
		}
		fmt.Fprintln(out, "后端依赖已写入源码 go.mod 与 go.sum。")
		return 0
	}
	if *updateReport != "" || *candidateModfile != "" {
		return failure(errors.New("候选参数须与模块更新模式一起使用"))
	}
	if *moduleReport {
		if *goBin == "" || *moduleDir == "" || *modfile == "" || *tool != "" || *platform != "" || *arch != "" || *minimum != "" || *lockPath != "" || *installed != "" || *latest != "" {
			return failure(errors.New("module-report仅接受go-bin、module-dir、modfile及timeout-seconds"))
		}
		return runModuleReport(*goBin, *moduleDir, *modfile, *reportSeconds, out, errOut)
	}
	reportFlags := false
	flags.Visit(func(f *flag.Flag) {
		if f.Name == "go-bin" || f.Name == "module-dir" || f.Name == "modfile" || f.Name == "timeout-seconds" {
			reportFlags = true
		}
	})
	if reportFlags {
		return failure(errors.New("报告参数须与module-report模式一起使用"))
	}
	if *installed != "" || *latest != "" {
		if *installed == "" || *latest == "" || *tool != "" || *platform != "" || *arch != "" || *minimum != "" || *lockPath != "" {
			return failure(errors.New("比较模式仅接受 --compare 与 --at-least"))
		}
		order, err := compareVersion(*installed, *latest)
		if err != nil {
			return failure(err)
		}
		if order >= 0 {
			fmt.Fprintln(out, "1")
		} else {
			fmt.Fprintln(out, "0")
			return 1
		}
		return 0
	}
	if *tool != "go" && *tool != "fzf" && *tool != "cloudflared" && *tool != "node" && *tool != "nats-server" && *tool != "postgres" {
		return failure(errors.New("请选择受支持的 tool"))
	}
	if *platform != "darwin" && *platform != "linux" && *platform != "windows" && *platform != "freebsd" {
		return failure(errors.New("请选择受支持的 os"))
	}
	if *arch != "amd64" && *arch != "arm64" {
		return failure(errors.New("请选择受支持的 arch"))
	}
	if *minimum != "" {
		if *tool != "go" {
			return failure(errors.New("minimum-go 仅适用于 Go 查询"))
		}
		if _, err := parseVersion(*minimum); err != nil {
			return failure(err)
		}
	}
	if client == nil {
		client = officialClient()
	}
	ctx, cancel := context.WithTimeout(context.Background(), queryTimeout)
	defer cancel()
	resolver := versionResolver{client: client}
	var record releaseRecord
	var err error
	if *tool == "go" {
		record, err = resolver.resolveGo(ctx, *platform, *arch, *minimum)
	} else if *tool == "node" {
		record, err = resolver.resolveNode(ctx, *platform, *arch)
	} else if *tool == "postgres" {
		record, err = resolver.resolvePostgres(ctx, *platform, *arch)
	} else {
		record, err = resolver.resolveGitHub(ctx, *tool, *platform, *arch, *lockPath)
	}
	if err != nil {
		return failure(err)
	}
	fmt.Fprintln(out, strings.Join(record.fields(), "\t"))
	return 0
}

func main() { os.Exit(run(os.Args[1:], os.Stdout, os.Stderr, nil)) }
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/依赖版本/module_report.go" <<'JOBS_IM_FILE' || return 2
package main

import (
	"bytes"
	"context"
	"crypto/sha256"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"os"
	"os/exec"
	"os/signal"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
	"syscall"
	"time"
)

const (
	reportOutputLimit  = 4 * 1024 * 1024
	defaultModuleProxy = "https://proxy.golang.org,direct"
)

var reportField = regexp.MustCompile(`^[A-Za-z0-9][A-Za-z0-9._~+/-]*$`)
var errModuleReportTimeout = errors.New("依赖检查未完成：达到本次时限，已停止本次Go及其子进程")

type sourceSnapshot struct {
	path   string
	info   os.FileInfo
	hash   [32]byte
	exists bool
}

func snapshotFile(path string, required bool) (sourceSnapshot, error) {
	result := sourceSnapshot{path: path}
	info, err := os.Lstat(path)
	if os.IsNotExist(err) && !required {
		return result, nil
	}
	if err != nil || !info.Mode().IsRegular() {
		return result, errors.New("模块清单必须是可读普通文件，不能是符号链接")
	}
	raw, err := os.ReadFile(path)
	if err != nil {
		return result, errors.New("无法读取模块清单")
	}
	result.info, result.hash, result.exists = info, sha256.Sum256(raw), true
	return result, nil
}
func unchanged(before sourceSnapshot) bool {
	after, err := snapshotFile(before.path, before.exists)
	return err == nil && before.exists == after.exists && before.hash == after.hash && (!before.exists || os.SameFile(before.info, after.info))
}
func withinDirectory(root, path string) bool {
	relative, err := filepath.Rel(root, path)
	return err == nil && (relative == "." || relative != ".." && !strings.HasPrefix(relative, ".."+string(filepath.Separator)) && !filepath.IsAbs(relative))
}
func validateReportPaths(goBin, moduleDir, modfile string) (string, string, string, []sourceSnapshot, error) {
	if !filepath.IsAbs(goBin) {
		return "", "", "", nil, errors.New("go-bin须为已验证SDK的绝对可执行路径")
	}
	sdk, err := filepath.EvalSymlinks(goBin)
	if err != nil {
		return "", "", "", nil, errors.New("Go SDK路径不可用")
	}
	info, err := os.Stat(sdk)
	if err != nil || !info.Mode().IsRegular() {
		return "", "", "", nil, errors.New("Go SDK必须为普通可执行文件")
	}
	module, err := filepath.Abs(moduleDir)
	if err != nil {
		return "", "", "", nil, errors.New("模块路径无效")
	}
	module, err = filepath.EvalSymlinks(module)
	if err != nil {
		return "", "", "", nil, errors.New("模块目录不存在")
	}
	info, err = os.Stat(module)
	if err != nil || !info.IsDir() {
		return "", "", "", nil, errors.New("模块目录不存在")
	}
	sourceMod, err := snapshotFile(filepath.Join(module, "go.mod"), true)
	if err != nil {
		return "", "", "", nil, err
	}
	sourceSum, err := snapshotFile(filepath.Join(module, "go.sum"), false)
	if err != nil {
		return "", "", "", nil, err
	}
	temporary, err := filepath.Abs(modfile)
	if err != nil || filepath.Ext(temporary) != ".mod" || filepath.Base(temporary) == "go.mod" {
		return "", "", "", nil, errors.New("modfile须为模块外运行目录中的临时.mod副本")
	}
	tempMod, err := snapshotFile(temporary, true)
	if err != nil {
		return "", "", "", nil, err
	}
	canonical, err := filepath.EvalSymlinks(temporary)
	if err != nil || withinDirectory(module, canonical) {
		return "", "", "", nil, errors.New("临时modfile不能位于源码模块内")
	}
	sumPath := strings.TrimSuffix(temporary, ".mod") + ".sum"
	tempSum, err := snapshotFile(sumPath, sourceSum.exists)
	if err != nil {
		return "", "", "", nil, err
	}
	if tempSum.exists {
		sumCanonical, err := filepath.EvalSymlinks(sumPath)
		if err != nil || withinDirectory(module, sumCanonical) {
			return "", "", "", nil, errors.New("临时sum不能指向源码模块")
		}
	}
	if tempMod.hash != sourceMod.hash || sourceSum.exists != tempSum.exists || sourceSum.hash != tempSum.hash {
		return "", "", "", nil, errors.New("临时modfile及sum须为当前源码清单的完整副本")
	}
	for _, temp := range []sourceSnapshot{tempMod, tempSum} {
		for _, source := range []sourceSnapshot{sourceMod, sourceSum} {
			if temp.exists && source.exists && os.SameFile(temp.info, source.info) {
				return "", "", "", nil, errors.New("临时模块副本不能与源码清单共用文件或硬链接")
			}
		}
	}
	return sdk, module, temporary, []sourceSnapshot{sourceMod, sourceSum}, nil
}

type limitedReportBuffer struct {
	bytes.Buffer
	overflow bool
}

func (b *limitedReportBuffer) Write(value []byte) (int, error) {
	if b.Len()+len(value) > reportOutputLimit {
		b.overflow = true
		return 0, errors.New("module report output limit")
	}
	return b.Buffer.Write(value)
}
func reportEnvironment() []string {
	result := []string{}
	for _, entry := range os.Environ() {
		key, _, _ := strings.Cut(entry, "=")
		if !strings.EqualFold(key, "GOWORK") && !strings.EqualFold(key, "GOTOOLCHAIN") {
			result = append(result, entry)
		}
	}
	return append(result, "GOWORK=off", "GOTOOLCHAIN=local")
}
func captureModuleCommand(ctx context.Context, cmd *exec.Cmd) ([]byte, error) {
	if ctx.Err() != nil {
		return nil, ctx.Err()
	}
	cmd.WaitDelay = time.Second
	var output, stderr limitedReportBuffer
	cmd.Stdout = &output
	cmd.Stderr = &stderr
	scope, err := newProcessScope(cmd)
	if err != nil {
		return nil, err
	}
	defer scope.close()
	if err = cmd.Start(); err != nil {
		return nil, errors.New("依赖检查未完成：无法启动已验证Go SDK")
	}
	if err = scope.attach(cmd); err != nil {
		_ = scope.kill(cmd)
		_ = cmd.Process.Kill()
		_ = cmd.Wait()
		return nil, err
	}
	done := make(chan error, 1)
	go func() { done <- cmd.Wait() }()
	select {
	case err = <-done:
		if cleanupErr := scope.kill(cmd); cleanupErr != nil {
			return nil, cleanupErr
		}
		if err != nil || output.overflow || stderr.overflow {
			return nil, errors.New("依赖检查未完成：Go查询失败或输出超限；未修改已确认版本")
		}
	case <-ctx.Done():
		if err = scope.kill(cmd); err != nil {
			_ = cmd.Process.Kill()
			return nil, err
		}
		select {
		case <-done:
		case <-time.After(2 * time.Second):
			return nil, errors.New("依赖检查超时；子进程回收仍未完成")
		}
		if errors.Is(ctx.Err(), context.Canceled) {
			return nil, errors.New("依赖检查已中止：已停止本次Go及其子进程")
		}
		return nil, errModuleReportTimeout
	}
	return output.Bytes(), nil
}

func executeModuleReport(ctx context.Context, sdk, module, modfile string, stderr io.Writer) ([]byte, error) {
	env := reportEnvironment()
	query := func(queryContext context.Context, direct bool) ([]byte, error) {
		cmd := exec.Command(sdk, "list", "-m", "-u", "-json", "-mod=readonly", "-modfile="+modfile, "all")
		cmd.Dir, cmd.Env = module, env
		if direct {
			// Go uses the last value for duplicate environment keys.
			cmd.Env = append(cmd.Env, "GOPROXY=direct")
		}
		return captureModuleCommand(queryContext, cmd)
	}
	deadline, _ := ctx.Deadline()
	budget := time.Until(deadline)
	// Keep short checks and explicit module-source policies on their original route.
	if budget < 4*time.Second {
		return query(ctx, false)
	}
	probe := exec.Command(sdk, "env", "GOPROXY")
	probe.Dir, probe.Env = module, env
	probeContext, stopProbe := context.WithTimeout(ctx, time.Second)
	proxy, err := captureModuleCommand(probeContext, probe)
	stopProbe()
	if err != nil || strings.TrimSpace(string(proxy)) != defaultModuleProxy {
		return query(ctx, false)
	}

	proxyContext, stopProxy := context.WithTimeout(ctx, min(8*time.Second, budget/3))
	output, err := query(proxyContext, false)
	stopProxy()
	if !errors.Is(err, errModuleReportTimeout) || ctx.Err() != nil {
		return output, err
	}
	fmt.Fprintln(stderr, "默认 Go 模块代理响应超时，使用剩余时间直接查询上游。")
	return query(ctx, true)
}
func formatModuleReport(raw []byte) (string, error) {
	decoder := json.NewDecoder(bytes.NewReader(raw))
	rows := map[string]string{}
	count := 0
	for {
		var item struct {
			Path, Version string
			Main          bool
			Update        *struct{ Path, Version string }
			Error         *struct{ Err string }
		}
		err := decoder.Decode(&item)
		if err == io.EOF {
			break
		}
		if err != nil {
			return "", errors.New("依赖检查未完成：Go报告不是有效JSON")
		}
		count++
		if item.Error != nil {
			return "", errors.New("依赖检查未完成：部分模块查询失败")
		}
		if item.Main || item.Update == nil {
			continue
		}
		if !reportField.MatchString(item.Path) || !reportField.MatchString(item.Version) || !reportField.MatchString(item.Update.Version) || item.Update.Path != "" && item.Update.Path != item.Path {
			return "", errors.New("依赖检查未完成：模块报告字段无效")
		}
		if _, exists := rows[item.Path]; exists {
			return "", errors.New("依赖检查未完成：模块报告含重复记录")
		}
		rows[item.Path] = item.Path + "\t" + item.Version + "\t" + item.Update.Version + "\n"
	}
	if count == 0 {
		return "", errors.New("依赖检查未完成：Go未返回模块报告")
	}
	paths := make([]string, 0, len(rows))
	for path := range rows {
		paths = append(paths, path)
	}
	sort.Strings(paths)
	var result strings.Builder
	for _, path := range paths {
		result.WriteString(rows[path])
	}
	return result.String(), nil
}
func runModuleReport(goBin, moduleDir, modfile string, seconds int, out, stderr io.Writer) int {
	fail := func(message string, code int) int { fmt.Fprintln(stderr, message); return code }
	if seconds < 1 || seconds > 300 {
		return fail("报告时限须为1—300秒", 2)
	}
	sdk, module, temporary, snapshots, err := validateReportPaths(goBin, moduleDir, modfile)
	if err != nil {
		return fail(err.Error(), 2)
	}
	signalContext, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	ctx, cancel := context.WithTimeout(signalContext, time.Duration(seconds)*time.Second)
	defer cancel()
	raw, queryErr := executeModuleReport(ctx, sdk, module, temporary, stderr)
	for _, before := range snapshots {
		if !unchanged(before) {
			return fail("依赖检查未完成：源码mod/sum已变化，请核对；未自动恢复或提交", 2)
		}
	}
	if queryErr != nil {
		return fail(queryErr.Error(), 3)
	}
	report, err := formatModuleReport(raw)
	if err != nil {
		return fail(err.Error(), 3)
	}
	fmt.Fprint(out, report)
	return 0
}
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/依赖版本/module_update.go" <<'JOBS_IM_FILE' || return 2
package main

import (
	"errors"
	"fmt"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strings"
	"time"
)

var updateVersion = regexp.MustCompile(`^v[0-9][A-Za-z0-9.+-]*$`)

func moduleUpdateEnvironment() []string {
	var env []string
	for _, entry := range reportEnvironment() {
		name, _, _ := strings.Cut(entry, "=")
		if !strings.EqualFold(name, "GOFLAGS") && !strings.EqualFold(name, "GOROOT") && !strings.EqualFold(name, "GOTELEMETRY") {
			env = append(env, entry)
		}
	}
	return append(env, "GOFLAGS=-buildvcs=false", "GOTELEMETRY=off")
}

func moduleUpdateTargets(path string) ([]string, map[string]string, error) {
	raw, err := os.ReadFile(path)
	if err != nil || len(raw) == 0 || len(raw) > reportOutputLimit {
		return nil, nil, errors.New("无法读取非空的业务依赖更新报告")
	}
	var args []string
	wanted := make(map[string]string)
	for _, line := range strings.Split(strings.TrimSpace(string(raw)), "\n") {
		row := strings.Split(strings.TrimSuffix(line, "\r"), "\t")
		if len(row) != 3 || !reportField.MatchString(row[0]) || !updateVersion.MatchString(row[1]) || !updateVersion.MatchString(row[2]) || wanted[row[0]] != "" {
			return nil, nil, errors.New("业务依赖更新报告行无效")
		}
		wanted[row[0]] = row[2]
		args = append(args, row[0]+"@"+row[2])
	}
	return args, wanted, nil
}

func moduleZipProgress(cache string, wanted map[string]string) (int, int64) {
	var ready int
	var transferred int64
	for module, version := range wanted {
		escaped := strings.Builder{}
		for _, ch := range module + "/@v/" + version {
			if ch >= 'A' && ch <= 'Z' {
				escaped.WriteByte('!')
				ch += 'a' - 'A'
			}
			escaped.WriteRune(ch)
		}
		path := filepath.Join(cache, "cache", "download", filepath.FromSlash(escaped.String())+".zip")
		if _, err := os.Stat(path + "hash"); err == nil {
			if file, err := os.Stat(path); err == nil && file.Size() > 0 {
				ready++
				continue
			}
		}
		parts, _ := filepath.Glob(path + "*.tmp")
		for _, partial := range parts {
			if file, err := os.Stat(partial); err == nil && file.Mode().IsRegular() {
				transferred += file.Size()
			}
		}
	}
	return ready, transferred
}

func runModuleDownload(cmd *exec.Cmd, wanted map[string]string, progress io.Writer) error {
	probe := exec.Command(cmd.Path, "env", "GOMODCACHE")
	probe.Dir, probe.Env = cmd.Dir, cmd.Env
	cache, err := probe.Output()
	cacheDir := strings.TrimSpace(string(cache))
	if err != nil || !filepath.IsAbs(cacheDir) {
		return cmd.Run()
	}
	if err := cmd.Start(); err != nil {
		return err
	}
	done := make(chan error, 1)
	go func() { done <- cmd.Wait() }()
	start := time.Now()
	ticker := time.NewTicker(4 * time.Second)
	defer ticker.Stop()
	for {
		select {
		case err := <-done:
			return err
		case <-ticker.C:
			ready, bytes := moduleZipProgress(cacheDir, wanted)
			fmt.Fprintf(progress, "后端依赖｜归档已缓存 %d/%d，下载中 %d 字节，已用 %d 秒\n",
				ready, len(wanted), bytes, int(time.Since(start).Seconds()))
		}
	}
}

func upgradeModuleReport(goBin, moduleDir, baseline, report string, out, errOut io.Writer) error {
	sdk, source, baseline, _, err := validateReportPaths(goBin, moduleDir, baseline)
	if err != nil {
		return err
	}
	pins, wanted, err := moduleUpdateTargets(report)
	if err != nil {
		return err
	}
	dir, err := os.MkdirTemp(filepath.Dir(baseline), "module-update-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(dir)
	candidate := filepath.Join(dir, "candidate.mod")
	for _, ext := range []string{".mod", ".sum"} {
		from := strings.TrimSuffix(baseline, ".mod") + ext
		raw, err := os.ReadFile(from)
		if os.IsNotExist(err) && ext == ".sum" {
			continue
		}
		if err != nil {
			return err
		}
		if err := os.WriteFile(strings.TrimSuffix(candidate, ".mod")+ext, raw, 0600); err != nil {
			return err
		}
	}
	run := func(output io.Writer, args ...string) error {
		cmd := exec.Command(sdk, args...)
		cmd.Dir, cmd.Env, cmd.Stdout, cmd.Stderr = source, moduleUpdateEnvironment(), output, errOut
		return cmd.Run()
	}
	fmt.Fprintln(out, "按报告更新后端 Go 模块，显示归档下载和校验进度。")
	download := exec.Command(sdk, append([]string{"get", "-modfile=" + candidate}, pins...)...)
	download.Dir, download.Env = source, moduleUpdateEnvironment()
	download.Stdout, download.Stderr = errOut, errOut
	if err := runModuleDownload(download, wanted, out); err != nil {
		return err
	}
	var selected limitedReportBuffer
	if err := run(&selected, "list", "-m", "-mod=readonly", "-modfile="+candidate, "-f", "{{.Path}} {{.Version}}{{if .Replace}} replaced{{end}}", "all"); err != nil {
		return err
	}
	for _, line := range strings.Split(selected.String(), "\n") {
		row := strings.Fields(line)
		if len(row) == 2 && wanted[row[0]] == row[1] {
			delete(wanted, row[0])
		}
	}
	if len(wanted) != 0 {
		return errors.New("候选未解析到报告指定版本")
	}
	if err := run(out, "test", "-count=1", "-mod=readonly", "-modfile="+candidate, "./..."); err != nil {
		return err
	}
	return publishModuleUpdate(sdk, source, baseline, candidate)
}

// Commit the pair under a single writer guard. Each rename is atomic. If the
// process is interrupted mid-commit, the retained guard carries the originals.
func publishModuleUpdate(goBin, moduleDir, baseline, candidate string) error {
	_, module, baseline, source, err := validateReportPaths(goBin, moduleDir, baseline)
	if err != nil {
		return err
	}
	candidate, err = filepath.Abs(candidate)
	if err != nil || filepath.Ext(candidate) != ".mod" || candidate == baseline {
		return errors.New("候选模块清单路径无效")
	}
	guard := filepath.Join(module, ".jobsim-module-update")
	if err := os.Mkdir(guard, 0700); err != nil {
		return fmt.Errorf("无法取得源码锁更新的独占目录 %s: %w", guard, err)
	}
	keepGuard := false
	defer func() {
		if !keepGuard {
			_ = os.RemoveAll(guard)
		}
	}()
	compiled := []string{candidate, strings.TrimSuffix(candidate, ".mod") + ".sum"}
	updated := make([]sourceSnapshot, len(source))
	for i, file := range source {
		next, err := snapshotFile(compiled[i], file.exists)
		if err != nil {
			return err
		}
		if !next.exists {
			continue
		}
		canonical, err := filepath.EvalSymlinks(compiled[i])
		if err != nil || withinDirectory(module, canonical) || file.exists && os.SameFile(next.info, file.info) {
			return errors.New("候选必须是模块外的普通独立文件")
		}
		if !unchanged(file) || !unchanged(next) {
			return errors.New("准备期间模块锁发生变化")
		}
		mode := os.FileMode(0644)
		if file.exists {
			mode = file.info.Mode().Perm()
			data, err := os.ReadFile(file.path)
			if err != nil {
				return err
			}
			if err := os.WriteFile(filepath.Join(guard, filepath.Base(file.path)+".old"), data, mode); err != nil {
				return err
			}
		}
		data, err := os.ReadFile(compiled[i])
		if err != nil {
			return err
		}
		newPath := filepath.Join(guard, filepath.Base(file.path)+".new")
		if err := os.WriteFile(newPath, data, mode); err != nil {
			return err
		}
		newFile, err := snapshotFile(newPath, true)
		if err != nil || newFile.hash != next.hash {
			return errors.New("候选模块锁发生变化")
		}
		updated[i] = newFile
	}
	for _, file := range source {
		if !unchanged(file) {
			return errors.New("源码依赖锁已被其他操作修改，保留现有文件")
		}
	}
	var committed []int
	for i, file := range source {
		if !updated[i].exists {
			continue
		}
		err := errors.New("源码依赖锁在发布期间发生变化")
		if unchanged(file) {
			err = os.Rename(updated[i].path, file.path)
		}
		if err == nil {
			committed = append(committed, i)
			continue
		}
		for j := len(committed) - 1; j >= 0; j-- {
			prior := committed[j]
			previous := source[prior]
			replaced := updated[prior]
			replaced.path = previous.path
			if !unchanged(replaced) {
				keepGuard = true
				continue
			}
			var restoreErr error
			if previous.exists {
				restoreErr = os.Rename(filepath.Join(guard, filepath.Base(previous.path)+".old"), previous.path)
			} else {
				restoreErr = os.Remove(previous.path)
			}
			keepGuard = keepGuard || restoreErr != nil
		}
		if keepGuard {
			return fmt.Errorf("发布未完成，恢复材料保留于 %s: %w", guard, err)
		}
		return err
	}
	return nil
}
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/依赖版本/process_unix.go" <<'JOBS_IM_FILE' || return 2
//go:build !windows

package main

import (
	"os/exec"
	"syscall"
)

type processScope struct{}

func newProcessScope(cmd *exec.Cmd) (*processScope, error) {
	cmd.SysProcAttr = &syscall.SysProcAttr{Setpgid: true}
	return &processScope{}, nil
}
func (*processScope) attach(_ *exec.Cmd) error { return nil }
func (*processScope) kill(cmd *exec.Cmd) error {
	if cmd.Process == nil {
		return nil
	}
	err := syscall.Kill(-cmd.Process.Pid, syscall.SIGKILL)
	if err == syscall.ESRCH {
		return nil
	}
	return err
}
func (*processScope) close() {}
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/依赖版本/process_windows.go" <<'JOBS_IM_FILE' || return 2
//go:build windows

package main

import (
	"errors"
	"os/exec"
	"syscall"
	"unsafe"
)

var (
	kernel32       = syscall.NewLazyDLL("kernel32.dll")
	createJob      = kernel32.NewProc("CreateJobObjectW")
	setJobInfo     = kernel32.NewProc("SetInformationJobObject")
	assignJob      = kernel32.NewProc("AssignProcessToJobObject")
	terminateJob   = kernel32.NewProc("TerminateJobObject")
	threadSnapshot = kernel32.NewProc("CreateToolhelp32Snapshot")
	threadFirst    = kernel32.NewProc("Thread32First")
	threadNext     = kernel32.NewProc("Thread32Next")
	openThread     = kernel32.NewProc("OpenThread")
	resumeThread   = kernel32.NewProc("ResumeThread")
)

type processScope struct{ job syscall.Handle }
type jobBasicLimits struct {
	ProcessTime, JobTime                 int64
	Flags                                uint32
	MinimumWorkingSet, MaximumWorkingSet uintptr
	ActiveProcesses                      uint32
	Affinity                             uintptr
	Priority, Scheduling                 uint32
}
type jobLimits struct {
	Basic                                                      jobBasicLimits
	IO                                                         [6]uint64
	ProcessMemory, JobMemory, PeakProcessMemory, PeakJobMemory uintptr
}
type threadEntry struct {
	Size, Usage, ID, Owner      uint32
	BasePriority, DeltaPriority int32
	Flags                       uint32
}

// 先以挂起态创建，再绑定独占Job；SDK不能抢在归属登记前派生进程。
func newProcessScope(cmd *exec.Cmd) (*processScope, error) {
	job, _, _ := createJob.Call(0, 0)
	if job == 0 {
		return nil, errors.New("无法创建本次依赖检查的Windows Job")
	}
	scope := &processScope{job: syscall.Handle(job)}
	limits := jobLimits{}
	limits.Basic.Flags = 0x2000 // KILL_ON_JOB_CLOSE
	ok, _, _ := setJobInfo.Call(job, 9, uintptr(unsafe.Pointer(&limits)), unsafe.Sizeof(limits))
	if ok == 0 {
		scope.close()
		return nil, errors.New("无法设置本次Windows Job回收边界")
	}
	cmd.SysProcAttr = &syscall.SysProcAttr{CreationFlags: 0x4 | 0x200} // CREATE_SUSPENDED | CREATE_NEW_PROCESS_GROUP
	return scope, nil
}
func (s *processScope) attach(cmd *exec.Cmd) error {
	handle, err := syscall.OpenProcess(0x100|0x1|0x1000, false, uint32(cmd.Process.Pid))
	if err != nil {
		return errors.New("无法核对本次Go检查进程")
	}
	defer syscall.CloseHandle(handle)
	ok, _, _ := assignJob.Call(uintptr(s.job), uintptr(handle))
	if ok == 0 {
		return errors.New("无法把本次Go检查绑定Windows Job")
	}
	snapshot, _, _ := threadSnapshot.Call(0x4, 0) // TH32CS_SNAPTHREAD
	if snapshot == ^uintptr(0) {
		return errors.New("无法定位本次挂起的Go检查线程")
	}
	defer syscall.CloseHandle(syscall.Handle(snapshot))
	entry := threadEntry{Size: uint32(unsafe.Sizeof(threadEntry{}))}
	ok, _, _ = threadFirst.Call(snapshot, uintptr(unsafe.Pointer(&entry)))
	resumed := false
	for ok != 0 {
		if entry.Owner == uint32(cmd.Process.Pid) {
			thread, _, _ := openThread.Call(0x2, 0, uintptr(entry.ID)) // THREAD_SUSPEND_RESUME
			if thread == 0 {
				return errors.New("无法打开本次Go检查线程")
			}
			count, _, _ := resumeThread.Call(thread)
			syscall.CloseHandle(syscall.Handle(thread))
			if uint32(count) == 0xffffffff {
				return errors.New("无法恢复本次Go检查线程")
			}
			resumed = true
		}
		entry.Size = uint32(unsafe.Sizeof(entry))
		ok, _, _ = threadNext.Call(snapshot, uintptr(unsafe.Pointer(&entry)))
	}
	if !resumed {
		return errors.New("未找到本次Go检查线程")
	}
	return nil
}
func (s *processScope) kill(_ *exec.Cmd) error {
	ok, _, _ := terminateJob.Call(uintptr(s.job), 1)
	if ok == 0 {
		return errors.New("本次Windows依赖检查进程树回收失败")
	}
	return nil
}
func (s *processScope) close() {
	if s.job != 0 {
		syscall.CloseHandle(s.job)
		s.job = 0
	}
}
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/地址二维码/LICENSE-go-qrcode.txt" <<'JOBS_IM_FILE' || return 2
Copyright (c) 2014 Tom Harwood

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in
all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
THE SOFTWARE.
JOBS_IM_FILE
    base64 -d > "$JOBSIM_ASSETS/地址二维码/Logo.png" <<'JOBS_IM_FILE' || return 2
iVBORw0KGgoAAAANSUhEUgAAAIAAAACACAYAAADDPmHLAAAABmJLR0QA/wD/AP+gvaeTAAAaNElEQVR4nO2deZwdVZXHv/f1687anZCQjayGbJBRQRYlqGxRURaRPYZEZBTBDUZH0cE/2s+oI6gwAoIsgzijAxhi2IZAJCSAbCEknaVDlk5Ctk5itu6kk053v3fP/PGWrqp3a6/XCdrn8+l+Xafuuefc8ztLVb2qauimbuqmbuqmbuqmbuqmfzhSR9qActDZCyQ9sC+jKjKMzQqjlHCMQE+gGqGvhh5o+iG0ChwWoVkp2rKaFoEWpdlLio0qy8anp6qdR3o95aT3fQBctViOV8IULXwUmIAwVjSjgEoRQEAA699IfjvPt/5tGH9ICRu1YiPCGoS3O1K88eKn1OauXms56H0XANcslo9k4FwlnCnCxwSGOgG1gYgZ/KCB4DG+EXgL4Q2tePXji1hUW6t02R2QML0vAmBanUxWWa5AmCYwIWw2e4HuVSGKfwfTs1sJc7Vm1sB2Xph1pWovp0+SoqM2AK5ZJhPRfE00lwuMjJS5Jl7w0h8nuJq08JwS/mfhcuZxFFeGoysARNTMpZwnipu0cAGC8s3OBEA0BU5SerSwXmkerKzgofmXqj2J+ywmHRUBcO1G6Zlp5isI30KYEBn0qHJJgW7idf59COFRleKuVy9XyxN0Xyw6sgEgombUcTmK20T4QJkP2jwzPsnjCp/xooQnMllufWu6WpeQJyPTEQuAmctlqmhuF+FkiOhch1yX9/t4ejqA36Xgx69NU42xnBmDujwArl0qY7Ip7kM4v+wl2Q3ELtATolUcEuHO3h38ZOGX1eF43g1PXRoAM5bLFWjuB46J5FwTLyaIocb7yMW0a70ovrJ4hloY3cPhqUsC4Np6Gaoz3C/CxRDNWbGca+KVB8RYrQJBEB5s7c13669ULdG8HY7KHgAz6uRSpXhIJJ/1hADdwCsHiGFbhZdcQnat18LMuuvU66EdHpJSZZtZRM1cLregmOUGvpgX3+ksx6f1x3NfAD1Wvuv4gDaU8MLqKV3/8Qgvf/ghuSVpWJxUlgrwrXXSo/kQD4owA0JkiIkXMpsDlWS38V2lJ8haO8c+kOnHt+rLdGk58QDI9/snJfftXLIlOWEQywJ6Anqc44HXsh1cXv8NtSMoDkEp0QCYWSfDgYUC40I7F3dnJdRXvcdH0JOkXb56YJPKcu6Kr6sNfjiEocQCYNoKGZLWLEA4IQlnRSiV5S3JbnOWSY/L+C1acd67NyR3BTGRAJi2Qoaks7wEnBh40SZe2KyJ49yE9ES2K/r6dyhh6qpvqvpg6HhT7ACYsUwGAwsLmV925xItWBKzy2WOxPV4rB9hR0pzXv231SpfgHwoVgBcv1gqD1XwIvDJooFui7DwCmPL3VfDtopE9JRx/eR5eUZjNq1OX3uj2mZGJxjFug7QmuYeDOCLyVli4QfgWR3o5azAoPjpcdvnoie0XTHXj+1HQDiuokOeOuV+6R0Hw8gBMKNObhDhetdFWBbv5yzP8WGcJaV6nE4MDWLUAEpw/ZastwwGhFMOtckjiESu5JEEZy6RM7RigQg9SuwyRT/BFp1USQ6kx218CLmy2OWQs4Nv3e78FOTW1TdX/MwIlg+FDoDrVkt1eysrRRiFw3DTwgq2l925HnJdYlcEPQo4ZzSs3AU7DpSuxx98KejSovXUNd+tXEBICt0C2lv5uRX8UGXRtA8LzzJfcd1OPZbx4K4nkl0B9LjaFUJP30qYPhnmXg3fOwP+1mJfP7YfcWxTNKJgI5BSKvXwxNukOiye6TCDZy6RM7LCDV1akoOA0VV63MYH1HPCQLh8Elw4HnrmPX/P25DVneODlHwQw3jGpCqytwM3EoICt4DPrpMeAw6wVIQTEnOuideVwRVCLqpdaZUr85dNgo8Nt/tUC3zmj7Btf54RAHwpKnfuz+2UlHxuzXcqnycgBa4AA5r5kahO8MNmTaLO9ZBL0i6vjPfTc2xvuGgcTDsRBvcx+/SNrWHAt5V8E/gASmXV/R/6hZy4/HvqoFmrnQIFwLTFcqwobortXBOvzCCGbRVeeoKMP2kwfHEynDsaKnyOsJ5YhRuQFh5BwS98jmpD3wz81Ft7jgK1gC8ull8JfKecIIZtFV5yidvlo6dXGj47Fq46EcYfE8Sj0HQYzn4E2rNWJRg+jf2+c8O8r5lM+vjV/+b/IIpvBbhmsQzTcEPUUhk4O2OCaBxfZj0ja+CS8XDpROjXw8+Tdnp6jT/4Pv3eRU4A+qmKzC3A9/3s8K0AV78jd6P5ZllKstv4rtLjBrqJl/87BZw6FL54Inx8ZPQvU77wOKzZ5QZ+qJLvBL+wfTidSU9Y+SO1xcsOzwpwxRIZRJavBnauiecjl2i/N/CSsqumKpftl0+C4/p6ec2fVv4tafCN/J6ZVPYW4JtetngGQEozA6FH2fu9RS6snkTs8pCbNAAunQCfG9t57u5FW/M3c4/wCJIn6t2BLOn3NiPNMq4VAT1zcq38oL7W/RZz7yUJX4pzcFSuPlycs0x6KhV8chR8YQJ8dJinh2y0YCukU/CJ49zHHM7A3ML9PBbAYvR7VxmB6kxlx5XAw272uAbA1Yvlo5LlQ2UB0WWOqHpC2+UiN6AXXDAWrpoEg0N8ydrcBgt3Qi8F53iAD/BCAxxowwZiwUZKPgOA78K37P4qUQKADP9ckungDawPKEdrv580AK6eBJ8ek8vgMLRoJ7SmIS3w6VH+42fbyn9i/d6yqM41IqDgY+N/2n7Sulur6kz2GAPg+sVS2ZThqqOt34fS4zY+/1mVgvNGw/QTgp+7W6k1C/O2wshj4cBuuHC0v8yWZnhnG0UjrRW8HOAXGCmtvgzcZLLJGABNmjNEqLE5F7OTw4IYGXQTL4Jdw/vC58fBJeOgJuS5e4HWNcGGwzB6EGzdFQx8yB385WyLALCPjJhkOqPhMkRuRilryAEuAaAzTC2qjQuiyxwFua7o9wo4dUjuNO6ckZCKePIuwItboF8/GFID7/0NLhkTTDar4alVZer3/jLDT/hxx8nvwhKnXW7HAFOLc0QEMTboCejpk4apo+HqiTCmn8tKA9KuVnhjD4wamNveFAJ8gFfeE3YeJCT4/kFhKvmm8ZKS8wkSANPflJq2LKdFBtFFzpid5QguYHQ1XDoOLjo+d50+Lr26HVK9YNSA3PamXXDxmHBzzK7niIGf85GcBZTcNlbintYMZytFusv7vY+cX9VIAVOOgysnwGlDnauKRq0Z+Ms2GDWok/feLrh4VLhLwHsOwcsbnYAaAPbaZ+FLCR8P8IuTn3nK9VL5zgOqw2pbSQAoOKno5CAgmngRQYwSXMf0hM+NgcvGw5BYN0jbacUe2Jm1g79pN1wY4RjiyVVCJpvfCJjdrlkfQSa/3Wf/cR2TAdvpYEkAaMUkNCUOL8yX2EGbyxxecta/J/bPZfvUUeHP3b1IS+707thj4FjLvJt2wwUjoumaU28Fwju7S/l0gu8HvNc+gZRkT8YvAESYpLzAwB2UqNls1GMYX6ly5+5XTYDx/Z2Wx6ctLbC8GYYPtPM374Xzh0cDf0kjrN9L+cEPMp+SDzvtswVArUhq2atMLEu/jyonMKwPfH4sXDgW+lU5l5AMvdwIlX1guOOi0Ja98Klh0KMi2ryzV1gXiiFbvYNCSvhEAx9BiRrntM8WAHULGUWK3qaMT6z0BwQd4NTBcPFYOGt49HN3P9rfBgv+BqMHlu7btg/OGQK9IoJ/qANeWKd9s7s0OKKA7x8UojjeaaOzBYxJDHSHXNDS3ycN546EK8bBmBqnucnSst2wR8zgNzbBWYNy9/BHpedWCwfb8huBspSiM+L2e5Mu0Yxx2mgLAJ2iBu2YMwKIUcaPrIZLxsIFY5I5d/eijIbnt+Z6/QBDZdmxH6YMgL4x280TK0zAJAC+33wGmfxmz4nfl+o1t6sDhWF2V2uqi4PjgO4i55xDAWcMhcvGwSmDu+alhQ3N0NAKI4417995AE7rD/17xtOzYS8s2+4Exw18iVDy/eezihe3U22DAJcAgOqu6PfHVMH5o3MZn+S5ux/N3wZ9q2GoS2vZ3QInVcPAmOADzFqe7/1+QJap31uHWfkabbsobm8BQnXBaD8QvTLerWqM7wcXjcl9bx71qDoK7T4Mr+/uvJRroj0tMLlPMgHZkYVnVkkJIMFLvmUjQfAB0Mr2HagtAJSmuhC0SfZ7BUyfADMmQlUXAg/wxg7oqPIGv+kQTOydO91MghZuEPYchGjghyz5BhlX8AXSKWWrb/YKYB3vBbqJ51E1BPjv1TC7AT5+HJw9HE4fkuwVPCe1ZuEvW2HkIOjlMa65FcZUed/EGZaeWG51CEYQw5X8TjkvfkkwuQWMhewVAFqKQRCk9HuAbhrf0gFz34O5G6G6CqYMg8+Mzh0AJnmev7YJ3muzX8c30YE2OC6V7OnmzhZ4bYOj/4MNrHDgxyz5js+MiO2V9LYAyAoHiscAATM+bKsojGluywXCcxtyN2CePSJ3/v/BQdHPBgR4YQsM7A+DfZ6UP9gGg4l2O5gXzVmhyVrBdwDZpf3eNF+KwpUJwFkBhBYncLFADyi38yA8tjr3M6Q3nDUid3fuRI++7aSdrfD2XhhhuKjjpNYOqMnCRJdTwagkwJyVJgDcwA8GsJdMMPA7+RWZVJPVZlsAiHCgHKU/TIXY3pILhEffhbH9cl/+fHZs7kKRG72yHdK9YESAbG7LQM/2XKVJmhZtFjbvdYLqdhtYQPADZX0wGQTSfXvustrsPAbYq+OAjjuwXnJu49fvg4Z9cP/SXDBcMA4uPD737D1ASzvM3wGjA2ZyewYqWuHkIcHGh6XZywqXUfO/LGvB9ukGfrCgCFXysfEOO58Ssl8IyrCWlDsoUft9qArhMsf6Jvj123DX23DaMDj3AzBoYHDwM1ngUO7BznLQgTb4yxrrAkxZamF2Ffg2vtrktNt2IvbcBWqHCPuKAFg+3XheweKV8U6gJaAereHNbfDoKhgQ8Lw9o6GtBU4vE/gAz9ZrDmdwB9+2cOePhe+USQx8QHSD0+6SM3HJ/YdsVxCtfJuNzoDwChaxz+1WNbyCq7HZnlhuJAItzXBmiGf8otDs5Z3GRj7YcwkKqx+8wRcPXYKAfwBoYbURKCewEBvEIEHitq+1A/YdclpvJxHYtzd34amctHaXUL9dW6t/APDt2R2o5AepIq66AKHk8bCSAEjBSieIRtADAuWX8WFbhXWuxman9XZq3Jc7pSw3zarTRRvB+ukFvomf/2UCP2jJLwmKzoAR1DKn7SUBkBUWGMu1Zb6iziggRg0gg55G2xltKQ0fAC/tzF0WLhd1ZHP9n7xNgTK1MNb2aY3yiOB78JVwqEdN75L/MVASAJ98hzqEXSWgh810j2AJ2yrc9PhVAIBBNVB3AHa3+Y+NQvPW6FwrCpPdxkzF5r8SGeNcwcAXAS28Vl9b+o+nSgKgtlZphPmBstkyxhVEl2AJ2ypMerb5VIAC9aqCNYdgb2uw8WFo9jLrPX/BsjtQyXcEhu0nREUozom8bLLf+H2cFl6MXK7BFcSwrcJPT5AKkF8P97wkzPyTZscB//FBaVuz8OZGh6d9AAkEvl92m4LC2XZscwqSSj1nWoMxAFJpnhchG6nfewRL2FbhpqewyH0Hc3fe+tFji4S6zcL6vTD9cc3Gff4yQejPyzRaOxxvAeBI9Xurn/O2bW24o7fxBRHGAHjpIrVNNPMCVQEIBaLr+AABVFyURXC7TxtYtFF4tq7TQY37hWn/m83drxeDtMAc26Vfx6dnpnaOLUe/lyI/v6GYA6XvBgCP18UL/FfBXq8+HKRch20VbsFiWrRXG9i8F+5dkH8Th0VZcyt8+U+avxbKdwR6fYOmsdkEmHUhUAqkfe3GwAgUFGAC38jPpn7ntg7XAKgYyFMi7EgCxLCtwqTHbdGN+8wgHmyDO+Zp2toLBtjnaW2Hr8/RzF0dLQjsB39m27zAt/MNcqagsPGDgY+oRQ1391nqtg7XAFh4jsoI/CEpEOP2e/PizBVAC9wzX9jZVJiQEjkQOjLC957J8thS7eYGIzW1wvzVAe/69QXfNN5rPgvf4XtTwCj0g15r8bwrTwl3i9DmVpKDgphIv3fJhm2GCvDYW7mDPi/wC9tZDT+ep/nVwuBB8PSKLO0Zy3xemRoafKvDnPtL+VLkG+drUT3bHvdai2cA/PVKtVngwVDl2rQP7Bha7XUJriCZJQg7mnMgFmjRBuHZOl0KSlHW7PiH3szy7/OyFO6H8KI/L7U+PuUTZM6ANgWMj20mP3Qmm5d/eGTN7YM8T3x978tNd/Az0RwqKg0BYtL93gk+kgN/Z36Jm/fAvQu0YR4wOt7B/+M7mu8/nSXjUQxWNAqrd3pladFA2xI8s9vLNoOMe7+36WqFitvcV5Ij3wB4dYbaLsJvwoIYqd/bFuG2OMH5mrXGfZI/6MvmD/pKnOE5n9XGZ1dqvvpohoMlF01z9MTSbAzwTeO91+oMCGO/L5lLUHBXw929t5pX0UmB7syXLLeJsCcIiKaACNzvA2RqQad10Vv3wj3zdf6gz7nf3/HO4Htjo+baP3SUfN18OANzV2ZdbQsPvn9gOkp6iR4XvzVVpuV2AlCgAFj0JbVHJPcvY4wgFnQ7A8Fpr8t4Z/SanCWIIVByMk8v0dRtMmWEt+OL9pXYACu2Cdf8voPt+ws74Pn6LPtbneMteowB7WWDiW8xyupPA99tPiXcXn9nv70EoMDP5rw9Q/1R4BkjiM6AcOHF7fdui27tcPDt2WD/yctIyVylNqzfJUz/XYaNe3KM2UtMV/46bfPs96agMNpWCr6ffxzBtKFnr0N3EZBCPZwliq+JsK/EVkdQYPk76X7f+enFd5/PGpiuoFhkGps00x/u4P9WaBZvcl788QLfZJv3Wp022fq961w2XVq0um75L4cG+o9hEOEhnFMeli+J4hGvgzxrhtmCpGC8n7PyAuYsdZEJ6PgwlcfLNisveL/3ts3KF185k23qrnW/qTa+FNqNQj+e+c516vcCvw0KfjG5rNHtFLQuQkDEvd+H76lSDKbY4BdtsKyvxL4wtpXaYO/3oebbUCWttxKSIj2f296HmxD+Guqo32asu+MDl3yT48UsIyVzedkQzPGR+72HDRH6feEzk0oxs/7ewa7/GsaNIgVA/ZWqPSNcLsIWa/YfNf3e4njXSuJig5lvtyFWv3c6y5okvraZdSmRm9fcU/MaESjWQ9n/9Fs5VSkWCPR1gl7MOj9n5QXMWeoiE9Dxf5f93rFPIfeuvbffN4hIsV7RsPIGtVhrzkc4GLXf49XvIzrYmkiRwS8uhmKG2tcVH/xI/d7qH61fqdxV8y/EoNjv6Ki/Ub1GlkuFzm8Ni8aCp+OLF3dK9otjsdgXXhJgBZmwT+IGc7yx34eyrdSGGP2+wF/Tprikflbpnb5hKJGXtKz8hpqn4PMi+ZcPBHD8P3y/9/GPlx9EWCvpzNTN9/WPfXdjYm/pqb9RvYDmcWM2gG1x5izN/wrFp+hEc+UJkKluMiVzhgTfhV9ce5AqYvbDu5XZ9NkNdw/0/aInCCX7Tk7FSX6Z5VryPWS8HG8OpijzuQEfTMbPhgRKPsC76Wz6vHcf6LOdhCixVzONu0tqKpXsBSpMiyjTf8aMlY0mG0JnfQBdiYAvLJHK1PkNd1fb3vARlxJrAWnFGRjBj9LvsTvLUCJL+r1Txm0uDxsilfwS28TGi9vv8/M8elAf/ETS4EOCLSAleooUCooNfLwXF5hP0YmhT/E85ooFvg+/U73HWr3sFrKC3Nrw2/6+d/ZEpcQCQFBTnAso7aVELIOdcomc35uyPoRM8GCKZdsehVy97r7+L1JGSqYF/EkqEE4H8va7HOy5Hvla9jll8nW0MMS+P0ZZdc7naV+Xg/+sksoPry0z+JBQBZi8jQ/qFDXRSj6+ZbU0S/1lQoGfRMm3zRnNNiXsA/nB2vv6P0AXUSIBoFOc2d3vA6zVy27hWVWR/tqae/o00oWUSAAI+oyShRX/7kLw/fglc0a3LZmSD2hZolPcuv6+fs9zBCiZg0DNmUDwRfs43lxJopVVc9Z7yHUZ+LJGwc/WDq35A7Uq3LNpCVLsC0En3CnDBN0YNYNcsz6ETDjwo9tm5cXo9+8J/GTE4OrfL6xVhQfMjhjFrgCa7JlKrOf/XVDyvfaVC3wLv7NCGeYzy2hEXhJJPTBiSN85C2tVpuSFfUeIYgeAEjUF6Drwg+opmTO6bTFKfjPwuGTUrxvur1kFhjc1HmFKIADkzM6MMHz6ON4sm2TJN8gZZBIDH3YrxVydZRYV1fMa7lZlej9ZMhTrGGDEHdKrr2SbEHL/YS8kkGHAVyKrNPJUCrVQtDoZkfNRTMnpLkPJt/B8wM8irFRK5kpWnlw3qObtI3lQF5ZiVYAaMqdqUQbwEyn5GngLxZNKy5Ora3uutaieB9w2uVb6ZjJt56LUJxA5ReAjQL8y9/udwFsKeSuLeiPd8/Biv0ewj2aKVQFO+EX2FlHy8wTBbwMWKNScCt3+dH1t3x3hLBI16Ydt47XSH0HUWAWjRBgFejSihoH0Q/KXv802NCG0ibBfwVZRbETLeyJqY4XSG1NUbHj3P5P7Lv5ooFgVQESmdG7kf4Xv980K5mrNk1qq5jbUqv3RLVKy+j9YC6x1G3F2raT3HG6ubmur6q0qVFVVuq1pX1u/w1vvVGV4jeTRT9ErgIia9MvsToRB+e08H8ensd/vBuYq9KxMTY95Dd8+ug+U/p4pcgWY8Csm5sAPXPI3IDwrqFlrM+nX308HSn/PFDkAlM5OCQD+KkRmqZR6ZvUPq96JYWc3lYmiHwMIjv4PCFmQN0UzK5vOzG64xf8VJd10ZClyAKSQKfnSfgjhJaXUrB5tFU/X1aqA7/DupqOBIgXAiDukl7RnX1Gaf+3oWzG/+yCum7qpm7qpm7qpm7qpm7qpm7qpm7rpfUH/Dy/I2kl1CuOtAAAAAElFTkSuQmCC
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/地址二维码/entry_images.go" <<'JOBS_IM_FILE' || return 2
// Created by Jobs on 2026年12月11日，星期五.

package main

import (
	"bytes"
	_ "embed"
	"encoding/base64"
	"fmt"
	"image"
	"image/draw"
	"image/png"
	"strings"

	qrcode "github.com/skip2/go-qrcode"
)

// Logo.png is the 128 px raster of Web/Public/Logo.svg.
//
//go:embed Logo.png
var entryLogoPNG []byte

func brandedEntryImages(c card) (string, []byte, error) {
	// The terminal keeps its original medium-correction matrix and dimensions.
	bitmap := c.Bitmap
	var badgeSize int
	if qr, err := qrcode.New(c.URL, qrcode.Highest); err == nil {
		bitmap = qr.Bitmap()
		badgeSize = min((len(bitmap)-8)/6, 7)
	}

	const scale = 8
	size := len(bitmap)
	var whiteArea image.Rectangle
	if badgeSize > 0 {
		// Reserve a centered, module-aligned white rim around the badge.
		rimStart := (size-badgeSize)/2 - 1
		whiteArea = image.Rect(rimStart, rimStart, size-rimStart, size-rimStart)
	}
	pixels := image.NewRGBA(image.Rect(0, 0, size*scale, size*scale))
	draw.Draw(pixels, pixels.Bounds(), image.White, image.Point{}, draw.Src)
	var svg strings.Builder
	fmt.Fprintf(&svg, `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" width="%d" height="%d" role="img" aria-label="访问二维码"><rect width="100%%" height="100%%" fill="white"/><path fill="black" shape-rendering="crispEdges" d="`, size, size, size*scale, size*scale)
	for y, row := range bitmap {
		for x, dark := range row {
			if dark && !image.Pt(x, y).In(whiteArea) {
				fmt.Fprintf(&svg, "M%d %dh1v1h-1z", x, y)
				module := image.Rect(x*scale, y*scale, (x+1)*scale, (y+1)*scale)
				draw.Draw(pixels, module, image.Black, image.Point{}, draw.Src)
			}
		}
	}
	svg.WriteString(`"/>`)
	if badgeSize > 0 {
		badgeStart := float64(size-badgeSize) / 2
		fmt.Fprintf(&svg, `<image data-logo="JobsIM" x="%.1f" y="%.1f" width="%d" height="%d" href="data:image/png;base64,%s"/>`, badgeStart, badgeStart, badgeSize, badgeSize, base64.StdEncoding.EncodeToString(entryLogoPNG))
		if err := drawEntryLogo(pixels, badgeSize*scale); err != nil {
			return "", nil, err
		}
	}
	svg.WriteString(`</svg>`)
	var raster bytes.Buffer
	if err := png.Encode(&raster, pixels); err != nil {
		return "", nil, err
	}
	return svg.String(), raster.Bytes(), nil
}

func drawEntryLogo(pixels *image.RGBA, size int) error {
	logo, err := png.Decode(bytes.NewReader(entryLogoPNG))
	if err != nil {
		return err
	}
	badge := image.NewRGBA(image.Rect(0, 0, size, size))
	bounds := logo.Bounds()
	for y := 0; y < size; y++ {
		for x := 0; x < size; x++ {
			badge.Set(x, y, logo.At(bounds.Min.X+x*bounds.Dx()/size, bounds.Min.Y+y*bounds.Dy()/size))
		}
	}
	start := (pixels.Bounds().Dx() - size) / 2
	draw.Draw(pixels, badge.Bounds().Add(image.Pt(start, start)), badge, image.Point{}, draw.Over)
	return nil
}
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/地址二维码/go.mod" <<'JOBS_IM_FILE' || return 2
module jobs.local/deployqr

go 1.24.0

require github.com/skip2/go-qrcode v0.0.0-20200617195104-da1b6568686e
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/地址二维码/go.sum" <<'JOBS_IM_FILE' || return 2
github.com/skip2/go-qrcode v0.0.0-20200617195104-da1b6568686e h1:MRM5ITcdelLK2j1vwZ3Je0FKVCfqOLp5zO6trqMLYs0=
github.com/skip2/go-qrcode v0.0.0-20200617195104-da1b6568686e/go.mod h1:XV66xRDqSt+GTGFMVlhk3ULuV0y9ZmzeVGR4mloJI3M=
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/地址二维码/main.go" <<'JOBS_IM_FILE' || return 2
// Deployment URL cards are generated locally; addresses never leave this process.
package main

import (
	"bytes"
	"encoding/base32"
	"encoding/json"
	"flag"
	"fmt"
	"html/template"
	"io"
	"net/url"
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"time"

	qrcode "github.com/skip2/go-qrcode"
)

type entries []string

func (e *entries) String() string     { return strings.Join(*e, ",") }
func (e *entries) Set(s string) error { *e = append(*e, s); return nil }

type card struct {
	Label, URL, SVG string
	Image           template.HTML
	Bitmap          [][]bool
}
type page struct {
	Title, Generated string
	Cards            []card
	Expired          bool
}

const pageHTML = `<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; img-src 'self' data:;"><title>{{.Title}}</title><style>body{font:16px system-ui,sans-serif;background:#eef2f7;color:#172236;margin:0;padding:24px}main{max-width:940px;margin:auto}h1{font-size:26px}.cards{display:flex;flex-wrap:wrap;gap:24px}.card{background:white;border:1px solid #d5dce5;border-radius:16px;padding:24px;flex:1 1 300px;min-width:0}.qr{background:#fff;max-width:360px;margin:auto}.qr svg{width:100%;height:auto;display:block}a{color:#0759bd;overflow-wrap:anywhere}textarea{width:100%;box-sizing:border-box;min-height:72px;padding:12px;font:14px monospace;margin:16px 0}small{color:#48566b}.notice{border-left:4px solid #c56c00;padding:12px;background:#fff5de}</style><main><h1>{{.Title}}</h1>{{if .Expired}}<p class="notice">此页二维码已失效。请使用当前部署结果中的最新扫码页，或从仍在运行的菜单选择「打开网页二维码」。</p>{{else}}<p class="notice">扫码打开对应入口，再按页面要求登录。二维码只包含下面的访问地址。临时地址仅在本次服务与隧道运行期间有效；重新部署后请使用新码。</p><div class="cards">{{range .Cards}}<section class="card"><h2>{{.Label}}</h2><div class="qr">{{.Image}}</div><textarea readonly aria-label="{{.Label}}完整地址">{{.URL}}</textarea><a href="{{.URL}}" rel="noreferrer">打开{{.Label}}</a> · <a href="{{.SVG}}" download>保存二维码 SVG</a></section>{{end}}</div>{{end}}<p><small>生成时间：{{.Generated}}。地址与二维码生成成功不代表公网验收通过；请用手机实际验证登录、写入与刷新重读。</small></p></main></html>`

// Reject credential-bearing or wildcard addresses before displaying or encoding anything.
func parseCard(raw string) (card, error) {
	label, address, ok := strings.Cut(raw, "|")
	if !ok || strings.TrimSpace(label) == "" || strings.ContainsAny(raw, "\r\n\t\x1b") {
		return card{}, fmt.Errorf("入口必须为 标题|完整HTTP地址，不能含控制字符")
	}
	u, err := url.Parse(address)
	if err != nil || (u.Scheme != "http" && u.Scheme != "https") || u.Hostname() == "" || u.Opaque != "" {
		return card{}, fmt.Errorf("入口必须为完整HTTP或HTTPS地址")
	}
	if u.User != nil {
		return card{}, fmt.Errorf("入口不能含账户凭据")
	}
	query, err := url.ParseQuery(u.RawQuery)
	if err != nil {
		return card{}, fmt.Errorf("入口查询参数无效")
	}
	fragment, _ := url.ParseQuery(u.Fragment)
	for _, fields := range []url.Values{query, fragment} {
		for key := range fields {
			switch strings.ToLower(key) {
			case "token", "access_token", "refresh_token", "password", "passwd", "secret", "api_key", "apikey", "authorization", "credential", "session", "sessionid", "code", "signature", "sig":
				return card{}, fmt.Errorf("入口不能含认证或签名参数")
			}
		}
	}
	if u.Hostname() == "0.0.0.0" || u.Hostname() == "::" {
		return card{}, fmt.Errorf("监听通配地址不能作为访问入口")
	}
	qr, err := qrcode.New(address, qrcode.Medium)
	if err != nil {
		return card{}, fmt.Errorf("二维码内容过长或无法编码")
	}
	return card{Label: label, URL: address, Bitmap: qr.Bitmap()}, nil
}

// Only owned ordinary output files may be atomically replaced.
func writeOutput(dir, name string, data []byte) error {
	destination := filepath.Join(dir, name)
	if st, err := os.Lstat(destination); err == nil && !st.Mode().IsRegular() {
		return fmt.Errorf("拒绝替换非普通输出文件")
	} else if err != nil && !os.IsNotExist(err) {
		return err
	}
	tmp, err := os.CreateTemp(dir, ".qr-*")
	if err != nil {
		return err
	}
	defer os.Remove(tmp.Name())
	if _, err = tmp.Write(data); err != nil {
		tmp.Close()
		return err
	}
	if err = tmp.Close(); err != nil {
		return err
	}
	return os.Rename(tmp.Name(), destination)
}

func terminalCard(out io.Writer, c card, width, height int, ansi, matrixOnly bool) {
	// A deployment summary already lists all addresses when no terminal matrix can be shown.
	if matrixOnly && width == 0 {
		return
	}
	if ansi {
		fmt.Fprintf(out, "\n\x1b[1;31m%s\x1b[0m\n\x1b[32;4m%s\x1b[0m\n", c.Label, c.URL)
	} else {
		fmt.Fprintf(out, "\n%s\n%s\n", c.Label, c.URL)
	}
	if width == 0 {
		return
	}
	if err := terminalBitmap(out, c.Bitmap, width, height, ansi, terminalCardQR); err != nil {
		fmt.Fprintf(out, "%s。放大终端后可从运行菜单重新显示。\n", err)
	}
}

type terminalQRMode uint8

const (
	terminalAuthenticatorQR terminalQRMode = iota
	terminalCardQR
	terminalInlineQR
)

// Use background-filled square modules at full size or pack two module rows per character.
func terminalBitmap(out io.Writer, bitmap [][]bool, width, height int, ansi bool, mode terminalQRMode) error {
	size := len(bitmap)
	describe := mode == terminalCardQR
	inlineEntry := mode == terminalInlineQR
	compactPadding, fullPadding := 1, 1
	if mode != terminalAuthenticatorQR {
		compactPadding, fullPadding = 5, 6
	}
	if inlineEntry {
		compactPadding = 4
	}
	columns, rows := size+2, (size+1)/2+compactPadding
	fullWidth := width >= 2*size+2
	fullFits := fullWidth && (height == 0 || height >= size+fullPadding)
	compactFits := width >= columns && (height == 0 || height >= rows)
	if !compactFits && !(inlineEntry && fullWidth) {
		return fmt.Errorf("显示二维码至少需要 %d 列 × %d 行", columns, rows)
	}
	var rendered strings.Builder
	if ansi && (fullFits || (inlineEntry && !compactFits && fullWidth)) {
		if describe {
			fmt.Fprintln(&rendered, "终端二维码（黑白方格）：")
		}
		darkCell, lightCell := "\x1b[40m  ", "\x1b[47m  "
		if inlineEntry {
			// Full cells preserve finder geometry across fonts and survive scrollback whitespace trimming.
			darkCell, lightCell = "\x1b[30;40m██", "\x1b[37;47m██"
		}
		for _, row := range bitmap {
			for _, dark := range row {
				if dark {
					rendered.WriteString(darkCell)
				} else {
					rendered.WriteString(lightCell)
				}
			}
			rendered.WriteString("\x1b[0m\n")
		}
		_, err := io.WriteString(out, rendered.String())
		return err
	}
	cells := [4]string{" ", "▀", "▄", "█"}
	if ansi {
		// Use cell backgrounds for solid modules so font line spacing cannot split them.
		cells = [4]string{"\x1b[47m ", "\x1b[30;47m▀", "\x1b[30;47m▄", "\x1b[40m "}
		if inlineEntry {
			// Mix light/dark with the same lower-half glyph edge to avoid gaps on Apple Terminal.
			cells = [4]string{"\x1b[37;47m█", "\x1b[37;40m▄", "\x1b[30;47m▄", "\x1b[30;40m█"}
		}
		if describe {
			fmt.Fprintln(&rendered, "终端二维码（紧凑黑白方格）：")
		}
	} else if describe {
		fmt.Fprintln(&rendered, "终端二维码（字符显示；颜色由终端主题决定）：")
	}
	for y := 0; y < size; y += 2 {
		for x := range bitmap[y] {
			pattern := 0
			if bitmap[y][x] {
				pattern += 1
			}
			if y+1 < size && bitmap[y+1][x] {
				pattern += 2
			}
			rendered.WriteString(cells[pattern])
		}
		if ansi {
			rendered.WriteString("\x1b[0m")
		}
		rendered.WriteByte('\n')
	}
	_, err := io.WriteString(out, rendered.String())
	return err
}

var authenticatorUsername = regexp.MustCompile(`^[A-Za-z0-9_]{3,32}$`)

// Read the checked private deployment receipt from stdin. The URI stays in memory.
func renderAuthenticatorQR(input io.Reader, out io.Writer, width, height int, ansi bool) error {
	const maxReceiptBytes = 4096
	var enrollment struct {
		Username string `json:"username"`
		Secret   string `json:"totpSecret"`
	}
	raw, err := io.ReadAll(io.LimitReader(input, maxReceiptBytes+1))
	if err != nil || len(raw) > maxReceiptBytes || json.Unmarshal(raw, &enrollment) != nil || !authenticatorUsername.MatchString(enrollment.Username) {
		return fmt.Errorf("验证器绑定资料无效")
	}
	encoding := base32.StdEncoding.WithPadding(base32.NoPadding)
	seed, err := encoding.DecodeString(enrollment.Secret)
	if err != nil || len(seed) != 20 || encoding.EncodeToString(seed) != enrollment.Secret {
		return fmt.Errorf("验证器绑定密钥无效")
	}
	const issuer = "JobsIM"
	// TOTP defaults to SHA-1, six digits and 30 seconds. Omit default parameters
	// so the same enrollment fits a smaller matrix in shorter terminal windows.
	query := url.Values{
		"secret": {enrollment.Secret},
		"issuer": {issuer},
	}
	address := url.URL{Scheme: "otpauth", Host: "totp", Path: "/" + issuer + ":" + enrollment.Username, RawQuery: query.Encode()}
	qr, err := qrcode.New(address.String(), qrcode.Medium)
	if err != nil {
		return fmt.Errorf("验证器绑定二维码无法编码")
	}
	return terminalBitmap(out, qr.Bitmap(), width, height, ansi, terminalAuthenticatorQR)
}

func run(args []string, input io.Reader, out io.Writer) error {
	fs := flag.NewFlagSet("deployqr", flag.ContinueOnError)
	fs.SetOutput(io.Discard)
	var values entries
	dir := fs.String("output-dir", "", "本次运行独占的输出目录")
	title := fs.String("title", "部署访问入口", "页面标题")
	width := fs.Int("terminal-width", 0, "终端列数；0不绘制终端二维码")
	height := fs.Int("terminal-height", 0, "终端行数；0不限制高度")
	ansi := fs.Bool("ansi", false, "终端允许黑白ANSI二维码")
	expire := fs.Bool("expire", false, "将本次页面标记失效")
	authenticator := fs.Bool("authenticator", false, "从标准输入读取绑定资料，仅绘制终端二维码")
	terminalEntry := fs.String("terminal-entry", "", "仅绘制指定 HTTPS 入口的黑白方格二维码")
	matrixOnly := fs.Bool("matrix-only", false, "融入已有部署结果，在终端逐项显示用途、完整地址和二维码")
	terminalCardFiles := fs.Bool("terminal-card-files", false, "为部署入口分别保存终端二维码，不输出重复标题和地址")
	fs.Var(&values, "entry", "入口标题|完整URL，可重复")
	if err := fs.Parse(args); err != nil {
		return fmt.Errorf("二维码参数无效")
	}
	_, noColor := os.LookupEnv("NO_COLOR")
	showColor := *ansi && !noColor && os.Getenv("TERM") != "dumb"
	if *terminalEntry != "" {
		valid := fs.NArg() == 0 && showColor && *width > 0 && *height > 0 && strings.HasPrefix(*terminalEntry, "https://")
		fs.Visit(func(f *flag.Flag) {
			switch f.Name {
			case "terminal-entry", "terminal-width", "terminal-height", "ansi":
			default:
				valid = false
			}
		})
		if !valid {
			return fmt.Errorf("访问二维码需要完整 HTTPS 入口和支持颜色的终端尺寸")
		}
		entry, err := parseCard("访问入口|" + *terminalEntry)
		if err != nil {
			return err
		}
		return terminalBitmap(out, entry.Bitmap, *width, *height, showColor, terminalInlineQR)
	}
	if *authenticator {
		valid := fs.NArg() == 0 && *width > 0 && *height >= 0
		fs.Visit(func(f *flag.Flag) {
			switch f.Name {
			case "authenticator", "terminal-width", "terminal-height", "ansi":
			default:
				valid = false
			}
		})
		if !valid {
			return fmt.Errorf("验证器二维码只支持终端绘制参数")
		}
		return renderAuthenticatorQR(input, out, *width, *height, showColor)
	}
	if *dir == "" || fs.NArg() != 0 || *width < 0 || *height < 0 || (!*expire && len(values) == 0) {
		return fmt.Errorf("需要 --output-dir 和至少一个 --entry")
	}
	var cards []card
	for _, raw := range values {
		c, err := parseCard(raw)
		if err != nil {
			return err
		}
		cards = append(cards, c)
	}
	// Validate before writing; do not follow a symlink output directory.
	if st, err := os.Lstat(*dir); err == nil && (!st.IsDir() || st.Mode()&os.ModeSymlink != 0) {
		return fmt.Errorf("二维码目录不能为符号链接或文件")
	} else if err != nil && !os.IsNotExist(err) {
		return err
	}
	if err := os.MkdirAll(*dir, 0700); err != nil {
		return err
	}
	for i := range cards {
		cards[i].SVG = fmt.Sprintf("%02d.svg", i+1)
		svg, raster, err := brandedEntryImages(cards[i])
		if err != nil {
			return err
		}
		cards[i].Image = template.HTML(svg)
		if err := writeOutput(*dir, cards[i].SVG, []byte(svg)); err != nil {
			return err
		}
		if err := writeOutput(*dir, fmt.Sprintf("%02d.png", i+1), raster); err != nil {
			return err
		}
		if *terminalCardFiles {
			var matrix bytes.Buffer
			if *width > 0 {
				if err := terminalBitmap(&matrix, cards[i].Bitmap, *width, *height, showColor, terminalCardQR); err != nil {
					fmt.Fprintf(&matrix, "%s。放大终端后可从运行菜单重新显示。\n", err)
				}
			}
			if err := writeOutput(*dir, fmt.Sprintf("%02d-terminal.txt", i+1), matrix.Bytes()); err != nil {
				return err
			}
		}
	}
	t, err := template.New("page").Parse(pageHTML)
	if err != nil {
		return err
	}
	var b bytes.Buffer
	if err := t.Execute(&b, page{Title: *title, Generated: time.Now().Format(time.RFC3339), Cards: cards, Expired: *expire}); err != nil {
		return err
	}
	if err := writeOutput(*dir, "index.html", b.Bytes()); err != nil {
		return err
	}
	if !*expire {
		// Keep the primary (first) address visible above the prompt when multiple cards scroll.
		const heading = "━━━━━━━━━━ 部署结果 ━━━━━━━━━━"
		if !*matrixOnly && !*terminalCardFiles {
			if showColor {
				fmt.Fprintf(out, "\n\x1b[1;31m%s\x1b[0m\n", heading)
			} else {
				fmt.Fprintln(out, "\n"+heading)
			}
		}
		if !*terminalCardFiles {
			for i := len(cards) - 1; i >= 0; i-- {
				terminalCard(out, cards[i], *width, *height, showColor, *matrixOnly)
			}
		}
		abs, _ := filepath.Abs(filepath.Join(*dir, "index.html"))
		fmt.Fprintf(out, "\n本地二维码备份：\n%s\n", abs)
	}
	return nil
}
func main() {
	if err := run(os.Args[1:], os.Stdin, os.Stdout); err != nil {
		fmt.Fprintln(os.Stderr, "二维码未生成：", err)
		os.Exit(1)
	}
}
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/数据库数据归零/reset.sql" <<'JOBS_IM_FILE' || return 2
\set ON_ERROR_STOP on
BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';
SELECT
    set_config('jobsim_reset.role', :'reset_role', true),
    set_config('jobsim_reset.deployment', :'reset_deployment', true),
    set_config('jobsim_reset.data', :'reset_data_dir', true),
    set_config('jobsim_reset.windows', :'reset_windows', true),
    set_config('jobsim_reset.apply', :'reset_apply', true)
\gset

DO $reset$
DECLARE
    target_role text := current_setting('jobsim_reset.role');
    expected_deployment text := current_setting('jobsim_reset.deployment');
    expected_data text := current_setting('jobsim_reset.data');
    actual_data text := current_setting('data_directory');
    schemas text[];
    schema_name text;
    actual_deployment text;
    owner_schema text;
    reset_revision bigint;
    target_oids oid[];
    qualified_tables text;
BEGIN
    IF current_setting('jobsim_reset.windows') = '1' THEN
        expected_data := lower(replace(expected_data, chr(92), '/'));
        actual_data := lower(replace(actual_data, chr(92), '/'));
    END IF;
    IF actual_data <> expected_data OR
        target_role NOT IN ('identity', 'directory', 'conversation', 'message', 'media', 'control', 'sync') OR
        current_database() <> 'jobsim_' || target_role OR
        NOT EXISTS (
            SELECT 1 FROM pg_database
            WHERE datname = current_database() AND pg_get_userbyid(datdba) = current_database()
        )
    THEN
        RAISE EXCEPTION '数据库名称、物理目录或归属不符';
    END IF;

    schemas := CASE target_role WHEN 'identity' THEN ARRAY['auth', 'governance'] ELSE ARRAY[target_role] END;
    FOREACH schema_name IN ARRAY schemas LOOP
        EXECUTE format('SELECT deployment_id FROM %I.instance WHERE singleton', schema_name) INTO STRICT actual_deployment;
        IF actual_deployment <> expected_deployment THEN
            RAISE EXCEPTION '域 % 的部署身份不符', schema_name;
        END IF;
        IF schema_name IN ('auth', 'directory', 'conversation', 'message', 'sync') THEN
            owner_schema := schema_name;
            IF (SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
                WHERE n.nspname = owner_schema AND c.relkind = 'r'
                  AND c.relname IN ('sync_clock', 'sync_outbox', 'sync_publication')
                  AND pg_get_userbyid(c.relowner) = current_database()) <> 3 THEN
                RAISE EXCEPTION '域 % 的同步表缺失或归属不符', owner_schema;
            END IF;
            EXECUTE format('SELECT revision FROM %I.sync_clock WHERE singleton', owner_schema) INTO STRICT reset_revision;
        END IF;
    END LOOP;

    -- Preserve migration identity, configuration, and monotonic/recovery metadata.
    SELECT array_agg(c.oid), string_agg(format('ONLY %I.%I', n.nspname, c.relname), ', ' ORDER BY n.nspname, c.relname)
    INTO target_oids, qualified_tables
    FROM pg_class AS c JOIN pg_namespace AS n ON n.oid = c.relnamespace
    WHERE n.nspname = ANY(schemas)
      AND c.relkind IN ('r', 'p')
      AND c.relname NOT IN (
          'instance', 'capabilities', 'sync_clock', 'sync_publication', 'owner_import',
          'lifecycle_clock', 'retention_activation', 'identity_reservations',
          'account_erasure_floors', 'retention_floors', 'draft_floors'
      );
    IF target_oids IS NULL OR EXISTS (
        SELECT 1 FROM pg_class
        WHERE oid = ANY(target_oids) AND pg_get_userbyid(relowner) <> current_database()
    ) OR EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE contype = 'f' AND confrelid = ANY(target_oids) AND NOT (conrelid = ANY(target_oids))
    ) OR EXISTS (
        SELECT 1 FROM pg_inherits WHERE inhparent = ANY(target_oids) AND NOT (inhrelid = ANY(target_oids))
    ) THEN
        RAISE EXCEPTION '业务表缺失、归属不符或存在范围外依赖';
    END IF;

    IF current_setting('jobsim_reset.apply') = '1' THEN
        EXECUTE 'TRUNCATE TABLE ' || qualified_tables || ' RESTART IDENTITY RESTRICT';
        IF owner_schema IS NOT NULL THEN
            -- Reset can run before the new server has migrated a previous deployment.
            EXECUTE format('ALTER TABLE %I.sync_clock ADD COLUMN IF NOT EXISTS reset_revision bigint
                NOT NULL DEFAULT 0 CHECK (reset_revision BETWEEN 0 AND revision)', owner_schema);
            EXECUTE format('UPDATE %I.sync_clock SET reset_revision = revision WHERE singleton RETURNING revision',
                           owner_schema) INTO STRICT reset_revision;
            EXECUTE format('INSERT INTO %I.sync_publication(singleton, revision) VALUES (true, $1)
                ON CONFLICT (singleton) DO UPDATE SET revision = EXCLUDED.revision', owner_schema) USING reset_revision;
        END IF;
    END IF;
END;
$reset$;
COMMIT;
JOBS_IM_FILE
    cat > "$JOBSIM_ASSETS/移动端联调/mobile.mjs" <<'JOBS_IM_FILE' || return 2
// Created by Jobs on 2026年12月25日，星期五.
// 三个手动构建入口共享一份公开资料。真机传输不参与构建就绪判定。
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { createHash, randomBytes, X509Certificate } from 'node:crypto';
import { execFileSync } from 'node:child_process';

const address = '部署地址.json';
const certificate = '信任证书.crt';
const marker = '.jobsim-mobile-v1';
const sha = bytes => createHash('sha256').update(bytes).digest('hex');
const stat = file => fs.lstatSync(file, { throwIfNoEntry: false });
const owned = info => !process.getuid || info.uid === process.getuid();

function check(condition, message) {
    if (!condition) throw new Error(message);
}

function directory(dir) {
    const info = stat(dir);
    check(info?.isDirectory() && owned(info), '请检查目录及归属 ' + dir);
}

function read(file) {
    const info = stat(file);
    check(info?.isFile() && owned(info) && info.size > 0 && info.size <= 65535, '文件无效 ' + file);
    return fs.readFileSync(file);
}

function receipt(state) {
    const { mode, deploymentId, url } = JSON.parse(read(path.join(state, 'frontend-build.json')));
    check(['online', 'debug'].includes(mode) && /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(deploymentId),
        '构建收据模式或实例身份无效。');
    check(typeof url === 'string' && /^https:\/\/[a-zA-Z0-9.-]+:[1-9]\d{0,4}$/.test(url) &&
        new URL(url).hostname, '构建收据缺少有效 HTTPS 地址或端口。');
    return { mode, deploymentId, url };
}

// 只重新生成白名单字段，穿透模式保留已验真的局域网 origin。
function publicFiles(state, build, target) {
    const connection = JSON.parse(read(path.join(state, 'connection.json')));
    check(connection.deploymentId === build.deploymentId, '连接描述和构建收据属于不同实例。');
    const files = new Map();
    const descriptor = { ...build, name: 'JobsIM', protocolVersion: '1' };
    if (build.mode === 'debug') {
        const host = new URL(build.url).hostname;
        check(target === build.url && target.startsWith('https://' + host + ':') &&
            /^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)/.test(host) &&
            /^\d+\.\d+\.\d+\.\d+$/.test(host), '本轮局域网地址与构建收据不符。');
        const tunnel = connection.tlsTrust === 'system' && connection.originCaSha256;
        check(tunnel ? !connection.originURL || connection.originURL === target : connection.url === target,
            '局域网地址与连接描述不符。');
        directory(path.join(state, 'TLS'));
        const pem = read(path.join(state, 'TLS', 'ca.crt'));
        const ca = new X509Certificate(pem);
        const fingerprint = tunnel || connection.caSha256;
        check(ca.ca && Date.parse(ca.validFrom) <= Date.now() && Date.now() <= Date.parse(ca.validTo) &&
            ca.toString().trim() === pem.toString().replaceAll('\r\n', '\n').trim() &&
            ca.fingerprint256 === fingerprint?.toUpperCase(), '须提供有效、指纹匹配的单张公开 CA。');
        descriptor.caSha256 = ca.fingerprint256;
        files.set(certificate, pem);
    } else {
        check(target === 'online' && new URL(connection.url).origin === new URL(build.url).origin,
            '正式地址与构建收据不符。');
        descriptor.tlsTrust = 'system';
    }
    files.set(address, Buffer.from(JSON.stringify(descriptor) + '\n'));
    return files;
}

function manifest(files) {
    return JSON.stringify(Object.fromEntries([...files].map(([name, bytes]) => [name, sha(bytes)]))) + '\n';
}

// 只有完整、未被改动的既有交付目录才允许轮换或撤回。
function inspect(dir) {
    directory(dir);
    const names = fs.readdirSync(dir);
    const files = new Map();
    for (const name of [certificate, address]) {
        if (names.includes(name)) files.set(name, read(path.join(dir, name)));
    }
    check(files.has(address) && names.length === files.size + 1 &&
        read(path.join(dir, marker)).toString() === manifest(files), '移动端资料被改动，已保留原目录 ' + dir);
    return files;
}

function withdraw(dir, expected) {
    check(manifest(inspect(dir)) === manifest(expected), '资料已变化，取消清理。');
    for (const name of [...expected.keys(), marker]) fs.unlinkSync(path.join(dir, name));
    fs.rmdirSync(dir);
}

function publish(dir, files) {
    const previous = stat(dir) && inspect(dir);
    if (previous && manifest(previous) === manifest(files)) return;
    const pending = fs.mkdtempSync(dir + '.new-');
    const backup = pending + '.previous';
    try {
        for (const [name, bytes] of [...files, [marker, manifest(files)]]) {
            fs.writeFileSync(path.join(pending, name), bytes, { flag: 'wx', mode: 0o600 });
        }
        check(manifest(inspect(pending)) === manifest(files), '移动端构建资料回读失败。');
        if (previous) fs.renameSync(dir, backup);
        fs.renameSync(pending, dir);
    } catch (error) {
        if (stat(backup) && !stat(dir)) fs.renameSync(backup, dir);
        if (stat(pending)) {
            for (const name of [...files.keys(), marker]) fs.rmSync(path.join(pending, name), { force: true });
            fs.rmdirSync(pending);
        }
        throw error;
    }
    if (previous) withdraw(backup, previous);
}

function transfer(platform, files) {
    const android = platform === 'android';
    const tool = android ? 'adb' : 'hdc';
    const label = android ? 'Android' : '鸿蒙';
    const run = (...args) => execFileSync(tool, args, {
        timeout: 8000, killSignal: 'SIGKILL', windowsHide: true, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe']
    }).trim();
    const listing = android ? run('devices') : run('list', 'targets');
    const targets = listing.split(/\r?\n/).map(line => line.trim().split(/\s+/))
        .filter(([id, status]) => android ? status === 'device' : !status && id !== 'Empty' && id !== '[Empty]')
        .map(([id]) => id);
    if (targets.length !== 1 || !/^[a-z0-9][a-z0-9._:-]*$/i.test(targets[0])) {
        console.log(label + ' 直传跳过，请仅连接一台已授权设备，或手动导入。');
        return;
    }
    const device = (...args) => run(android ? '-s' : '-t', targets[0], ...args);
    const parent = android ? '/sdcard/Download' : '/storage/media/100/local/files/Docs';
    const remote = parent + '/JobsIM-' + randomBytes(6).toString('hex');
    const work = fs.mkdtempSync(path.join(os.tmpdir(), 'JobsIM-mobile-'));
    try {
        device('shell', 'mkdir', remote);
        for (const [name, bytes] of files) {
            const source = path.join(work, name);
            const copy = path.join(work, 'verified-' + name);
            fs.writeFileSync(source, bytes, { flag: 'wx', mode: 0o600 });
            const target = remote + '/' + name;
            if (android) {
                device('push', source, target);
                device('pull', target, copy);
            } else {
                device('file', 'send', source, target);
                device('file', 'recv', target, copy);
            }
            check(read(copy).equals(bytes), '设备回读不符。');
        }
        console.log(label + ' 已交付并核验 ' + [...files.keys()].reverse().join(' 和 ') + '，目录 ' + remote);
    } finally {
        fs.rmSync(work, { recursive: true, force: true });
    }
}

function main([action, repo, state, target]) {
    check(['prepare', 'send', 'clear'].includes(action) && path.isAbsolute(repo) && path.isAbsolute(state),
        '移动端联调须由本期部署入口调用。');
    directory(repo);
    directory(state);
    const local = path.join(repo, '.jobsim-local');
    const dir = path.join(local, 'mobile');
    if (action === 'clear' && !stat(local)) return;
    const build = receipt(state);
    if (action === 'prepare') {
        const files = publicFiles(state, build, target);
        if (!stat(local)) fs.mkdirSync(local, { mode: 0o700 });
        directory(local);
        // MacOS 默认调试实例另有身份引用，避免显式实例覆盖后导致三端指向不同。
        const ref = path.join(local, 'instance.ref');
        if (build.mode === 'debug' && stat(ref)) {
            const [version, key, id, uid, ...extra] = read(ref).toString().trimEnd().split(/\r?\n/);
            check(version === 'JobsIM-instance-ref-v1' && /^[0-9a-f]{16}$/.test(key) &&
                id === build.deploymentId && (!process.getuid || uid === String(process.getuid())) && !extra.length,
                '本期默认调试实例与部署收据不符，保留原有移动端资料。');
        }
        publish(dir, files);
        check(manifest(inspect(dir)) === manifest(files), '未能核实本轮移动端资料。');
        for (const name of [...files.keys()].reverse()) console.log('移动端构建文件：' + path.join(dir, name));
        return;
    }
    directory(local);
    if (action === 'clear' && !stat(dir)) return;
    const files = inspect(dir);
    const saved = JSON.parse(files.get(address));
    check(saved.deploymentId === build.deploymentId && saved.url === build.url && saved.mode === build.mode,
        '移动端资料与本轮部署不匹配，保留原件。');
    if (action === 'clear') return withdraw(dir, files);
    check(['all', 'android', 'harmony'].includes(target), '未知设备类型。');
    const current = publicFiles(state, build, build.mode === 'debug' ? build.url : 'online');
    check(manifest(files) === manifest(current), '移动端构建资料已变化，取消传送。');
    for (const platform of target === 'all' ? ['android', 'harmony'] : [target]) {
        try {
            transfer(platform, files);
        } catch (error) {
            const label = platform === 'android' ? 'Android（ADB）' : '鸿蒙（HDC）';
            const reason = error.code === 'ENOENT' ? '工具或回读文件不可用' : '未能核验全部文件';
            console.log(label + ' 直传跳过，' + reason + '。可从本机路径手动导入。');
        }
    }
}

try {
    main(process.argv.slice(2));
} catch (error) {
    console.error('移动端资料处理失败，' + (error instanceof SyntaxError ? '部署文件格式有误。' : error.message));
    process.exitCode = 2;
}
JOBS_IM_FILE
}

main() {
    show_script_intro
    case "${1:-}" in help|--help) print '用法：本平台部署脚本 [menu|check|plan|status|run|backup|stop|reset-database|undeploy] [--mode local|server] [--access lan|quick] [--state 私有绝对路径] [--yes] [--no-backup]。本地调试选择当前私网 IP 或指定 JOBS_IM_LAN_IP；公开及清理均须独立回车。'; return 0 ;; esac
    linux_platform_check || return $?
    initialize
    parse_arguments "$@"
    if [[ "$ACTION" == menu && "$YES" == 0 ]]; then
        confirm_enter 'JobsIM 将准备原生运行环境、两套 PostgreSQL 集群和 NATS，保留共享工具缓存' || return $?
    fi
    install_cleanup_hooks
    case "$ACTION" in
        check|plan|status|help) ;;
        *) jobsim_prepare_assets || return $? ;;
    esac
    dispatch_action
}
main "$@"

