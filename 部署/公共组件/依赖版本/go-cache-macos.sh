# MacOS 成对入口共用：只发布已验真的当前架构 Go 工具链。

jobsim_go_cache_receipt() {
    local candidate="$1" expected="${2:-}" cache="${1%/go/bin/go}" file artifact executable
    [[ "$candidate" == "$cache/go/bin/go" && "${candidate:A}" == "$candidate" && -f "$candidate" && -O "$candidate" && ! -L "$candidate" ]] || return 1
    for file in "$cache/artifact.sha256" "$cache/executable.sha256"; do
        [[ -f "$file" && ! -L "$file" && -O "$file" && "$(/usr/bin/stat -f '%l:%z' "$file")" == 1:65 ]] || return 1
    done
    artifact="$(cat "$cache/artifact.sha256")" && executable="$(cat "$cache/executable.sha256")" || return 1
    [[ "$artifact" =~ '^[a-f0-9]{64}$' && "$executable" =~ '^[a-f0-9]{64}$' &&
       ( -z "$expected" || "$artifact" == "${(L)expected}" ) && "$(hash_file "$candidate")" == "$executable" ]]
}

jobsim_private_go_cache_dir() {
    local directory="$1" permissions
    [[ -d "$directory" && ! -L "$directory" && -O "$directory" && "${directory:A}" == "$directory" ]] || return 1
    permissions="$(/usr/bin/stat -f %Lp "$directory")" || return $?
    [[ "$permissions" =~ '^[0-7]+$' ]] && (( (8#$permissions & 8#77) == 0 ))
}

# 同版本和架构只由一个入口安装。已有校验异常的对象保留在原处。
jobsim_install_go_cache() {
    local version="$1" filename="$2" expected="${(L)3}" source_url="$4" single_attempt="$5"
    local root="$ENV_ROOT/Go/go$version" platform="$PLATFORM_LABEL-$PLATFORM_ARCH" directory lock lock_fd result=0
    [[ "$version" =~ '^[0-9]+\.[0-9]+(\.[0-9]+)?$' && "$expected" =~ '^[a-f0-9]{64}$' &&
       "$filename" == "go$version.darwin-$PLATFORM_ARCH.tar.gz" && "$source_url" == "https://go.dev/dl/$filename" ]] || return 2
    for directory in "${ENV_ROOT:h}" "$ENV_ROOT" "$ENV_ROOT/Go" "$root"; do
        if [[ ! -e "$directory" && ! -L "$directory" ]]; then
            mkdir -m 700 -- "$directory" 2>/dev/null || [[ -d "$directory" ]] || return 2
        fi
        jobsim_private_go_cache_dir "$directory" || fail "Go 工具缓存目录归属或权限不符，保留：$directory"
    done
    lock="$root/.$platform.lock"
    if [[ ! -e "$lock" && ! -L "$lock" ]]; then
        (setopt NO_CLOBBER; umask 077; : > "$lock") 2>/dev/null || [[ -f "$lock" ]] || return 2
    fi
    [[ -f "$lock" && ! -L "$lock" && -O "$lock" && "$(/usr/bin/stat -f '%l:%Lp' "$lock")" == 1:600 ]] || return 2
    zmodload zsh/system && zsystem flock -t 120 -f lock_fd "$lock" || fail '同版本 Go 工具仍在由另一部署会话准备。'
    jobsim_publish_go_cache "$root" "$platform" "$version" "$filename" "$expected" "$source_url" "$single_attempt" || result=$?
    zsystem flock -u "$lock_fd" || return $?
    return "$result"
}

jobsim_publish_go_cache() {
    local root="$1" platform="$2" version="$3" filename="$4" expected="$5" source_url="$6" single_attempt="$7"
    local cache candidate downloads archive pending staging expanded_bytes version_info
    for cache in "$root/$platform" "$root/$platform".*(N); do
        candidate="$cache/go/bin/go"
        if jobsim_go_cache_receipt "$candidate" "$expected" && tool_healthy go "$candidate"; then
            TOOL_RESULT="$candidate"
            return 0
        fi
    done
    [[ ! -L "$PROJECT_ENV_DIR/Downloads" ]] || return 2
    mkdir -p -- "$PROJECT_ENV_DIR/Downloads" || return $?
    downloads="$(mktemp -d "$PROJECT_ENV_DIR/Downloads/go-$version-$platform.XXXXXXXX")" || return $?
    archive="$downloads/$filename"
    download_verified "$source_url" "$archive" "$expected" "$single_attempt" || return $?
    [[ -f "$archive" && ! -L "$archive" && "$(hash_file "$archive")" == "$expected" ]] || return 2
    expanded_bytes="$(/usr/bin/gzip -dc "$archive" | wc -c | tr -d ' ')" || return $?
    require_host_space "$expanded_bytes" "$root" || return $?
    pending="$(mktemp -d "$root/.install-$platform.XXXXXXXX")" || return $?
    staging="$pending/toolchain"
    mkdir -m 700 -- "$staging" && /usr/bin/tar -xzf "$archive" -C "$staging" >> "$LOG_FILE" 2>&1 || return $?
    candidate="$staging/go/bin/go"
    [[ -f "$candidate" && ! -L "$candidate" && -O "$candidate" && "${candidate:A}" == "$candidate" ]] || return 2
    version_info="$(GOROOT= GOTOOLCHAIN=local GOTELEMETRY=off "$candidate" version)" || return $?
    [[ "$version_info" == "go version go$version darwin/$PLATFORM_ARCH" ]] || return 2
    [[ "$(GOROOT= GOTOOLCHAIN=local GOTELEMETRY=off "$candidate" tool compile -V)" == "compile version go$version" ]] || return 2
    printf '%s\n' "$expected" > "$staging/artifact.sha256" && hash_file "$candidate" > "$staging/executable.sha256" || return $?
    cache="$root/$platform"
    if [[ -e "$cache" || -L "$cache" ]]; then cache="$root/$platform.${pending:t:e}"; fi
    [[ ! -e "$cache" && ! -L "$cache" ]] || return 2
    /bin/mv -n -- "$staging" "$cache" && [[ ! -e "$staging" ]] || return 2
    /bin/rmdir -- "$pending" || return $?
    TOOL_RESULT="$cache/go/bin/go"
    log_message '0;34' "已准备｜go $version｜来源 $source_url"
}
