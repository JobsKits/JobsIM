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
