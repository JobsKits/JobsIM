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
prepare() {
  mkdir -p "$CACHE_DIR" "$NPM_CACHE" || return 1
  cp "$APP_DIR/package.json" "$CACHE_DIR/package.json" || return 1
  cp "$APP_DIR/package-lock.json" "$CACHE_DIR/package-lock.json" || return 1
  npm ci --prefix "$CACHE_DIR" --cache "$NPM_CACHE" --no-audit --no-fund || return 1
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
main() {
  init_paths
  print 'JobsIM Web环境准备：依赖写入用户缓存，工程只保留链接，不升级全局工具。'
  [[ "${1:-}" == '--check' ]] && { check_tools; return $?; }
  if [[ "${1:-}" != '--yes' ]]; then
    jobs_prompt_print '按回车继续；输入空格后回车取消。
'
    local answer
    IFS= read -r answer || return 130
    [[ -z "$answer" ]] || return 130
  fi
  check_tools && prepare
}
main "$@"
