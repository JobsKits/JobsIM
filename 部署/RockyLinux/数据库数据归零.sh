#!/usr/bin/env bash
# Created by Jobs on 2026年11月28日，星期六.
main() {
    local script_dir
    script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)" || return $?
    exec "$script_dir/【RockyLinux】部署.sh/【RockyLinux】部署.sh" reset-database "$@"
}
main "$@"
