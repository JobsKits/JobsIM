# MacOS 部署与反部署共用。工具按用户、版本和架构保存，运行参数仍只属于本轮会话。
source "${${(%):-%x}:A:h}/go-cache-macos.sh" || return $?

# 只接受当前架构的原生程序，不能用转译后可执行代替架构匹配。
jobsim_native_arch_ok() {
    local info
    info="$(/usr/bin/file -bL -- "$1")" || return 1
    case "$PLATFORM_ARCH:$info" in
        arm64:*Mach-O*arm64*|amd64:*Mach-O*x86_64*) return 0 ;;
        *) return 1 ;;
    esac
}

# 保留各工具发行包的目录关系，尤其是 npm 与 node 的相对位置。
jobsim_payload_executable() {
    case "$1" in
        node) print -r -- "$2/payload/bin/node" ;;
        nats-server|fzf|cloudflared) print -r -- "$2/payload/$1" ;;
        *) return 1 ;;
    esac
}

# npm 通常是包内相对链接，校验它的实际入口和 node 本身。
jobsim_native_signature() {
    local tool="$1" cache="$2" candidate npm
    candidate="$(jobsim_payload_executable "$tool" "$cache")" || return 1
    [[ -f "$candidate" && -x "$candidate" && -O "$candidate" && "${candidate:A}" == "$candidate" ]] || return 1
    hash_file "$candidate" || return 1
    if [[ "$tool" == node ]]; then
        npm="$cache/payload/bin/npm"
        [[ -f "$npm" && -x "$npm" && -O "$npm" && "${npm:A}" == "$cache/payload/"* ]] || return 1
        hash_file "$npm" || return 1
    fi
}

# 执行缓存中的任何程序前，先核对安装收据和文件摘要。
jobsim_native_receipt() {
    local tool="$1" cache="$2" expected="$3" file artifact signature
    jobsim_private_go_cache_dir "$cache" || return 1
    for file in "$cache/artifact.sha256" "$cache/executable.sha256"; do
        [[ -f "$file" && ! -L "$file" && -O "$file" && "$(/usr/bin/stat -f %z "$file")" -le 130 ]] || return 1
    done
    artifact="$(<"$cache/artifact.sha256")"
    [[ "$artifact" =~ '^[a-f0-9]{64}$' && ( -z "$expected" || "$artifact" == "$expected" ) ]] || return 1
    signature="$(jobsim_native_signature "$tool" "$cache")" || return 1
    [[ -n "$signature" && "$signature" == "$(<"$cache/executable.sha256")" ]]
}

# 目录名不作为版本凭据，复核程序报告的实际版本与配套工具能力。
jobsim_native_probe() {
    local tool="$1" candidate="$2" version="$3" actual
    jobsim_native_arch_ok "$candidate" || return 1
    case "$tool" in
        node) actual="$(native_node_version "$candidate")" || return 1 ;;
        nats-server) actual="$(tool_version "$tool" "$candidate")" || return 1 ;;
        fzf|cloudflared)
            tool_healthy "$tool" "$candidate" || return 1
            actual="$(tool_version "$tool" "$candidate")" || return 1 ;;
        *) return 1 ;;
    esac
    [[ "$actual" == "$version" ]]
}

# 只读入口也可使用，不要求网络、当前会话目录或 Go 版本解析器。
jobsim_cached_native_tool() {
    local best="" tool="$1" target="${2:-0.0.0}" expected="${3:-}" root platform cache version digest candidate
    local PLATFORM_ARCH="${PLATFORM_ARCH:-$(uname -m)}"
    [[ "$PLATFORM_ARCH" != x86_64 ]] || PLATFORM_ARCH=amd64
    root="${ENV_ROOT:-$HOME/Library/Application Support/JobsIM/Toolchains}/Tools/$tool"
    platform="MacOS-$PLATFORM_ARCH"
    CACHED_TOOL=''
    for cache in "$root"/*/"$platform"(N/) "$root"/*/"$platform".*(N/); do
        version="${cache:h:t}"
        version_meets_numeric_floor "$version" "$target" || continue
        [[ -z "$best" ]] || version_meets_numeric_floor "$version" "$best" || continue
        digest=''
        if [[ "$version" == "$target" ]]; then digest="${(L)expected}"; fi
        jobsim_native_receipt "$tool" "$cache" "$digest" || continue
        candidate="$(jobsim_payload_executable "$tool" "$cache")" || continue
        jobsim_native_probe "$tool" "$candidate" "$version" || continue
        CACHED_TOOL="$candidate"
        best="$version"
    done
    [[ -n "$CACHED_TOOL" ]]
}

# 旧版只把校验过的包留在临时会话。只迁移本用户的归档，永不执行临时目录中的程序。
jobsim_native_archive() {
    local archives="$1" tool="$2" filename="$3" expected="$4" url="$5" single="$6"
    local candidate session downloads incoming selected=""
    local -a sources
    for candidate in "$archives/$expected" "$archives/$expected".*(N); do
        if [[ -f "$candidate" && -O "$candidate" && "${candidate:A}" == "$candidate" &&
              "$(hash_file "$candidate")" == "$expected" ]]; then
            NATIVE_ARCHIVE="$candidate"
            return 0
        fi
    done
    sources=("$ENV_ROOT/Downloads/$filename" "$ENV_ROOT"/NATS-v*/"$filename"(N))
    for session in "${RUN_DIR:h}"/JobsIM-deploy-session.*(N/om); do
        [[ -O "$session" && ! -L "$session" ]] || continue
        if [[ "$tool" == node || "$tool" == nats-server ]]; then
            [[ -f "$session/dependency-latest-$tool.tsv" && ! -L "$session/dependency-latest-$tool.tsv" ]] || continue
            grep -Fq -- "$expected" "$session/dependency-latest-$tool.tsv" || continue
            sources+=("$session"/native-tool.*/archive(N))
        else
            sources+=("$session/bootstrap-environment/Downloads"/"$tool"-*/"$filename"(N))
        fi
    done
    for candidate in "${sources[@]}"; do
        [[ -f "$candidate" && -O "$candidate" && "${candidate:A}" == "$candidate" ]] || continue
        if [[ "$(hash_file "$candidate")" == "$expected" ]]; then selected="$candidate"; break; fi
    done
    if [[ -z "$selected" ]]; then
        downloads="$(mktemp -d "$RUN_DIR/native-tool.XXXXXXXX")" || return $?
        candidate="$downloads/archive"
        download_verified "$url" "$candidate" "$expected" "$single" || return $?
    else
        candidate="$selected"
        log_message '0;32' "复用本机安装包｜$filename"
    fi
    [[ -f "$candidate" && ! -L "$candidate" ]] || return 2
    require_host_space "$(/usr/bin/stat -f %z "$candidate")" "$archives" || return $?
    incoming="$(mktemp "$archives/.incoming.XXXXXXXX")" || return $?
    /bin/cp -- "$candidate" "$incoming" && [[ "$(hash_file "$incoming")" == "$expected" ]] || {
        /bin/rm -f -- "$incoming"
        return 2
    }
    NATIVE_ARCHIVE="$archives/$expected"
    if [[ -e "$NATIVE_ARCHIVE" || -L "$NATIVE_ARCHIVE" ]]; then NATIVE_ARCHIVE+=".${incoming:t:e}"; fi
    /bin/mv -n -- "$incoming" "$NATIVE_ARCHIVE" && [[ ! -e "$incoming" ]]
}

# 在同一文件系统准备完整载荷与收据，最后一次改名发布，异常旧版本保留原位。
jobsim_publish_native_tool() {
    local root="$1" platform="$2" tool="$3" version="$4" filename="$5" expected="$6" url="$7" kind="$8" single="$9"
    local cache="$root/$platform" NATIVE_ARCHIVE expanded pending candidate
    if jobsim_cached_native_tool "$tool" "$version" "$expected"; then
        TOOL_RESULT="$CACHED_TOOL"
        return 0
    fi
    jobsim_native_archive "$root/Archives" "$tool" "$filename" "$expected" "$url" "$single" || return $?
    case "$kind" in
        tar.gz|tgz) expanded="$(/usr/bin/gzip -dc "$NATIVE_ARCHIVE" | wc -c | tr -d ' ')" || return $? ;;
        tar.xz) expanded="$(/usr/bin/tar -xOf "$NATIVE_ARCHIVE" | wc -c | tr -d ' ')" || return $? ;;
        binary) expanded="$(/usr/bin/stat -f %z "$NATIVE_ARCHIVE")" || return $? ;;
        *) return 2 ;;
    esac
    require_host_space "$expanded" "$root" || return $?
    pending="$(mktemp -d "$root/.install-$platform.XXXXXXXX")" || return $?
    mkdir -m 700 -- "$pending/payload" || return $?
    if [[ "$kind" == binary ]]; then
        /bin/cp -- "$NATIVE_ARCHIVE" "$pending/payload/$tool" || return $?
    elif [[ "$tool" == node || "$tool" == nats-server ]]; then
        /usr/bin/tar -xf "$NATIVE_ARCHIVE" --strip-components 1 -C "$pending/payload" || return $?
    else
        /usr/bin/tar -xf "$NATIVE_ARCHIVE" -C "$pending/payload" || return $?
    fi
    candidate="$(jobsim_payload_executable "$tool" "$pending")" || return $?
    [[ -f "$candidate" && -O "$candidate" && "${candidate:A}" == "$candidate" ]] || return 2
    chmod u+x "$candidate" || return $?
    printf '%s\n' "$expected" > "$pending/artifact.sha256" || return $?
    jobsim_native_signature "$tool" "$pending" > "$pending/executable.sha256" || return $?
    jobsim_native_probe "$tool" "$candidate" "$version" || return 2
    if [[ -e "$cache" || -L "$cache" ]]; then cache+=".${pending:t:e}"; fi
    /bin/mv -n -- "$pending" "$cache" && [[ ! -e "$pending" ]] || return 2
    TOOL_RESULT="$(jobsim_payload_executable "$tool" "$cache")" || return $?
    log_message '0;34' "已准备｜$tool $version｜$TOOL_RESULT"
}

# 同版本并发时只允许一个发布者。拿到锁后再查一次，避免等待者重复下载。
jobsim_install_native_tool() {
    local tool="$1" version="$2" filename="$3" expected="${(L)4}" url="$5" kind="$6" single="$7"
    local root="$ENV_ROOT/Tools/$tool/$version" platform="MacOS-$PLATFORM_ARCH" directory lock lock_fd result=0
    [[ "$tool" == (node|nats-server|fzf|cloudflared) && "$version" =~ '^[0-9]+\.[0-9]+\.[0-9]+$' &&
       "$expected" =~ '^[a-f0-9]{64}$' && "$filename" != */* && "$filename" != (.|..) &&
       "$url" == https://*/"$filename" && "$PLATFORM_ARCH" == (arm64|amd64) ]] || return 2
    for directory in "${ENV_ROOT:h}" "$ENV_ROOT" "$ENV_ROOT/Tools" "$ENV_ROOT/Tools/$tool" "$root" "$root/Archives"; do
        if [[ ! -e "$directory" && ! -L "$directory" ]]; then
            mkdir -m 700 -- "$directory" 2>/dev/null || [[ -d "$directory" ]] || return 2
        fi
        jobsim_private_go_cache_dir "$directory" || fail "工具缓存目录归属或权限不符，保留：$directory"
    done
    lock="$root/.$platform.lock"
    if [[ ! -e "$lock" && ! -L "$lock" ]]; then
        (setopt NO_CLOBBER; umask 077; : > "$lock") 2>/dev/null || [[ -f "$lock" ]] || return 2
    fi
    [[ -f "$lock" && ! -L "$lock" && -O "$lock" && "$(/usr/bin/stat -f '%l:%Lp' "$lock")" == 1:600 ]] || return 2
    zmodload zsh/system && zsystem flock -t 120 -f lock_fd "$lock" || fail "另一部署会话正在准备 $tool $version。"
    jobsim_publish_native_tool "$root" "$platform" "$tool" "$version" "$filename" "$expected" "$url" "$kind" "$single" || result=$?
    zsystem flock -u "$lock_fd" || return $?
    return "$result"
}
