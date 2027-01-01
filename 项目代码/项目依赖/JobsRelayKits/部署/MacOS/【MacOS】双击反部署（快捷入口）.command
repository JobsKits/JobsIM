#!/bin/zsh
# shell: zsh
# 快捷入口仅校验相对位置并转交唯一实施脚本。
main() {
    setopt NO_NOMATCH
    local launch=${(%):-%x}
    local dir="${launch:A:h}/【MacOS】反部署.command"
    local target="$dir/【MacOS】反部署.command"
    if [[ ! -d "$dir" || -L "$dir" || ! -f "$target" || -L "$target" ]]; then
        print -ru2 -- "入口不可用 $target"
        return 1
    fi
    exec /bin/zsh "$target" "$@"
}
main "$@"
