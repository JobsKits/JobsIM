#!/bin/zsh
# shell: zsh
# 依赖只写用户级缓存，不修改系统Node/npm或其它项目。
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

init_paths() {
  setopt NO_NOMATCH
  SCRIPT_DIR="${${(%):-%x}:A:h}"
  APP_DIR="${SCRIPT_DIR:h:h}"
  CACHE_DIR="${JOBSIM_WEB_CACHE:-${HOME}/.cache/JobsIM/Web}"
  NPM_CACHE="${HOME}/.cache/JobsIM/Npm"
}
check_tools() {
  local candidate bin
  local -a candidates
  if [[ -n "${JOBS_IM_NODE:-}" ]]; then
    candidates=("$JOBS_IM_NODE")
  else
    candidates=(
      "$(command -v node 2>/dev/null || true)"
      /opt/homebrew/opt/node/bin/node /usr/local/opt/node/bin/node
      "$HOME/Library/Application Support/JobsIM/Toolchains"/node-*/bin/node(N)
    )
  fi
  for candidate in "${candidates[@]}"; do
    [[ -x "$candidate" ]] || continue
    candidate="${candidate:a}"
    bin="${candidate:h}"
    [[ -x "$bin/npm" ]] || continue
    "$candidate" - "$APP_DIR/package.json" <<'NODE_FOR_ENGINE' || continue
const { engines } = require(process.argv[2]);
const minimum = /^\s*>=\s*(\d+)\.(\d+)\.(\d+)\s*$/.exec(engines?.node ?? '');
const actual = /^(\d+)\.(\d+)\.(\d+)$/.exec(process.versions.node);
if (!minimum || !actual) process.exit(1);
for (let part = 1; part <= 3; part++) {
  const difference = Number(actual[part]) - Number(minimum[part]);
  if (difference !== 0) process.exit(difference > 0 ? 0 : 1);
}
NODE_FOR_ENGINE
    PATH="$bin:$PATH" "$bin/npm" --version >/dev/null 2>&1 || continue
    export PATH="$bin:$PATH"
    return 0
  done
  print -u2 '缺少满足 Web package.json 要求的 Node 与可执行的配套 npm。'
  return 1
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
  if [ -n "$JOBS_PACKAGE_SOURCE" ] && [ -t 2 ] && [ -z "${NO_COLOR+x}" ] && [ "${TERM:-dumb}" != dumb ] &&
     [ "${PLAIN_OUTPUT:-0}" != 1 ] && [ "${IS_SOURCETREE_RUNTIME:-0}" != 1 ] &&
     ! env | LC_ALL=C grep -iE '^(SOURCETREE|SOURCE_TREE)' >/dev/null; then
    printf '下载出口 %s · \033[34;4m%s\033[0m\n' "$region" "$JOBS_PACKAGE_SOURCE" >&2
  else
    printf '下载出口 %s · %s\n' "$region" "${JOBS_PACKAGE_SOURCE:-未取得有效样本，沿用原配置}" >&2
  fi
}
# 显式源、认证和离线设置留给包管理器处理。当前进程只传递已验证的公开源。
jobs_npm_source() {
  local package="$1" npm_cli="${2:-npm}" settings
  JOBS_PACKAGE_SOURCE=''
  [ -z "${npm_config_registry+x}${NPM_CONFIG_REGISTRY+x}${YARN_NPM_REGISTRY_SERVER+x}${COREPACK_NPM_REGISTRY+x}${NPM_TOKEN+x}${NODE_AUTH_TOKEN+x}" ] || return 0
  [ ! -f .yarnrc.yml ] && [ ! -f .yarnrc ] || return 0
  settings="$("$npm_cli" config list 2>/dev/null)" || return 0
  if printf '%s\n' "$settings" | LC_ALL=C grep -Ei '^[^;]*(registry|_auth|token|offline|proxy)[[:space:]]*=' >/dev/null; then return 0; fi
  jobs_package_source https://registry.npmjs.org https://registry.npmmirror.com "$package/latest"
}
jobs_npm_run() (
  local package="$1" npm_cli="${2:-npm}"
  shift
  case "$npm_cli" in sudo|*pnpm|*corepack|*npx) npm_cli=npm ;; esac
  jobs_npm_source "$package" "$npm_cli" || return $?
  if [ -n "$JOBS_PACKAGE_SOURCE" ]; then
    if [ "$1" = sudo ]; then "$@" --registry="$JOBS_PACKAGE_SOURCE/"; return $?; fi
    export npm_config_registry="$JOBS_PACKAGE_SOURCE/"
    case "$1" in *corepack) export COREPACK_NPM_REGISTRY="$JOBS_PACKAGE_SOURCE" ;; esac
  fi
  "$@"
)

prepare() {
  mkdir -p "$CACHE_DIR" "$NPM_CACHE" || return 1
  cp "$APP_DIR/package.json" "$CACHE_DIR/package.json" || return 1
  cp "$APP_DIR/package-lock.json" "$CACHE_DIR/package-lock.json" || return 1
  (cd "$CACHE_DIR" && jobs_npm_run mermaid npm ci --cache "$NPM_CACHE" --no-audit --no-fund) || return 1
  # npm resolves file: dependencies relative to the copied lockfile in the cache.
  local package="$APP_DIR/../../../项目依赖/JobsMobileDB/代码/项目代码/Packages/Web"
  local link="$CACHE_DIR/node_modules/@jobs/mobile-db"
  [[ -f "$package/package.json" && -L "$link" ]] || { print -u2 '缺少 JobsMobileDB 本地包或依赖链接。'; return 1; }
  ln -sfn "${package:A}" "$link" || return 1
  if [[ -e "$APP_DIR/node_modules" && ! -L "$APP_DIR/node_modules" ]]; then
    print -u2 '工程已有实体node_modules，保留现场，请先确认归属。'
    return 1
  fi
  if [[ -L "$APP_DIR/node_modules" ]]; then
    [[ "$(readlink "$APP_DIR/node_modules")" == "$CACHE_DIR/node_modules" ]] || { print -u2 '已有不同依赖链接，保留并停止。'; return 1; }
  else
    ln -s "$CACHE_DIR/node_modules" "$APP_DIR/node_modules" || return 1
  fi
}
jobs_intro_text() {
  if [[ -t 1 && -n "${TERM:-}" && "$TERM" != dumb && -z "${NO_COLOR+x}" &&
        "${PLAIN_OUTPUT:-0}" != 1 && "${IS_SOURCETREE_RUNTIME:-0}" != 1 ]]; then
    printf '\033[0;32m%s\033[0m\n' "$@"
  else
    printf '%s\n' "$@"
  fi
}
main() {
  init_paths
  jobs_intro_text 'JobsIM Web环境准备：依赖写入用户缓存，工程只保留链接，不升级全局工具。'
  [[ "${1:-}" == '--check' ]] && { check_tools; return $?; }
  if [[ "${1:-}" != '--yes' ]]; then
    local intro_input
    while true; do
      jobs_prompt_print '按回车继续，Ctrl+C 取消。' >&2
      IFS= read -r intro_input || return 130
      [[ -z "$intro_input" ]] && break
    done
  fi
  check_tools && prepare
}
main "$@"
