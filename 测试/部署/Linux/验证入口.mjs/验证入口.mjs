// Created by Jobs on 2026年11月18日，星期三.
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import crypto from 'node:crypto';
import {fileURLToPath} from 'node:url';
import {spawnSync} from 'node:child_process';
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../../../..');
const report=process.env.JOBSIM_LINUX_REPORT||path.join(root,'.项目相关报告/测试/部署/20261118-成对部署反部署/Linux','Run-'+Date.now());fs.mkdirSync(report,{recursive:true});
const work = fs.mkdtempSync(path.join(fs.realpathSync(os.tmpdir()), 'JobsIM-Linux-'));
const platforms = ['Ubuntu', 'Debian', 'RockyLinux', 'AlibabaCloudLinux'];
const actions = ['部署', '反部署'];
const scripts = platforms.flatMap(platform => actions.map(action => {
  const name = `【${platform}】${action}.sh`;
  return path.join(root, '部署', platform, name, name);
}));
const hashes=()=>Object.fromEntries(scripts.map(f=>[path.relative(root,f),crypto.createHash('sha256').update(fs.readFileSync(f)).digest('hex')])),before=hashes(),results=[];
const runnerHash=crypto.createHash('sha256').update(fs.readFileSync(fileURLToPath(import.meta.url))).digest('hex');
const filter=process.env.JOBSIM_LINUX_CASE_FILTER?new RegExp(process.env.JOBSIM_LINUX_CASE_FILTER):null;
function run(name,args,expected=0,input=''){if(filter&&!filter.test(name))return;const r=spawnSync('/bin/bash',args,{cwd:work,encoding:'utf8',timeout:30000,input});const passed=r.status===expected;results.push({name,passed,expected,exitCode:r.status,signal:r.signal,error:r.error?.message,output:(r.stdout||'')+(r.stderr||'')});console.log((passed?'PASS ':'FAIL ')+name)}
for(const f of scripts){run(path.relative(root,f)+':syntax',['-n',f]);run(path.relative(root,f)+':help',[f,'--help']);if(process.platform!=='linux')run(path.relative(root,f)+':host-refused',[f,'check'],2)}
const source=process.env.JOBSIM_LINUX_LIBRARY||scripts[0],first=fs.readFileSync(source,'utf8'),normalize=s=>s.replace(/^DEFAULT_ACTION=.*$/m,'DEFAULT_ACTION=normalized').replace(/^DISTRO=.*$/m,'DISTRO=normalized');if(!filter)results.push({name:'eight native implementations agree except distro/default action',passed:scripts.every(f=>normalize(fs.readFileSync(f,'utf8'))===normalize(first))});
// Decode the Desktop Entry string and Exec quoting separately, then execute only fake packages.
function desktopArguments(file) {
  const value=fs.readFileSync(file,'utf8').split('\n').find(line=>line.startsWith('Exec=')).slice(5)
    .replace(/\\([sntr\\])/g,(_,character)=>({s:' ',n:'\n',t:'\t',r:'\r','\\':'\\'}[character]));
  const args=[];let quoted=false,word='';
  for(let index=0;index<value.length;index++){
    const character=value[index];
    if(character==='\\' && (!quoted || ['"','`','$','\\'].includes(value[index+1]))){word+=value[++index];continue;}
    if(character==='"'){quoted=!quoted;continue;}
    if(/\s/.test(character)&&!quoted){if(word){args.push(word);word='';}}else word+=character;
  }
  if(quoted)throw Error('Unclosed desktop Exec quote');if(word)args.push(word);return args;
}
for (const platform of platforms) {
  for (const type of actions) {
    const original = path.join(root, '部署', platform, `双击${type}（快捷入口）.desktop`);
    const args = desktopArguments(original);
    const fixture = path.join(work, `${platform}-${type} 中文 空格 ' $(literal)`);
    const local = path.join(fixture, path.basename(original));
    // Both actions coexist. A different action or distribution must never be used as a fallback.
    const wanted = `【${platform}】${type}.sh`;
    const otherPlatform = platform === 'Ubuntu' ? 'Debian' : 'Ubuntu';
    const otherAction = type === '部署' ? '反部署' : '部署';
    for (const name of [wanted, `【${platform}】${otherAction}.sh`, `【${otherPlatform}】${type}.sh`]) {
      fs.mkdirSync(path.join(fixture, name), {recursive: true});
      const code = name === wanted ? 42 : 99;
      fs.writeFileSync(path.join(fixture, name, name), `#!/bin/bash\nexit ${code}\n`, {mode: 0o700});
    }
    fs.copyFileSync(original, local);
    const call = (name, value, expected) => run(`${platform}-${type}-desktop-${name}`,
      args.slice(1).map(arg => arg === '%k' ? value : arg), expected);
    call('local', local, 42);
    call('relative', path.basename(local), 1);
    call('uri', 'file://' + local, 1);
    fs.unlinkSync(path.join(fixture, wanted, wanted));
    call('missing-target', local, 1);
  }
}
for (const platform of platforms) {
  const launcher = path.join(root, '部署', platform, '数据库数据归零.sh');
  const fixture = path.join(work, platform + '-独立归零入口 中文 空格');
  const packageName = `【${platform}】部署.sh`;
  const packageDir = path.join(fixture, packageName);
  const fakeStateDir = path.join(fixture, '指定实例 空格');
  fs.mkdirSync(packageDir, {recursive:true});
  const fakeMain = path.join(packageDir, packageName);
  fs.writeFileSync(fakeMain, "#!/bin/bash\n[[ $# == 3 && \"$1\" == reset-database && \"$2\" == --state && \"$3\" == " +
    "'" + fakeStateDir.replaceAll("'", "'\\''") + "'" + " ]]\n", {mode:0o700});
  const copied = path.join(fixture, path.basename(launcher));
  fs.copyFileSync(launcher,copied);
  run(platform+'-standalone-reset-dispatch',[copied,'--state',fakeStateDir]);
}
const library=path.join(work,'library.sh');fs.writeFileSync(library,first.slice(0,first.lastIndexOf('\nmain "$@"'))+'\n');
const dependencyFixtures='部署/公共组件/依赖版本';
const dependencyCopy=path.join(work,'repository',dependencyFixtures);
fs.mkdirSync(dependencyCopy,{recursive:true});
for(const file of ['postgres.sh','tool-table.sh'])fs.copyFileSync(path.join(root,dependencyFixtures,file),path.join(dependencyCopy,file));
const quote=s=>"'"+s.replaceAll("'","'\\''")+"'";
const shim=process.platform==='darwin'?String.raw`
stat() {
  [[ "$1" == -c ]] || return 2
  local format="$2"; shift 2; [[ "$1" != -- ]] || shift
  case "$format" in '%d:%i:%u') format='%d:%i:%u';; %d) format='%d';; %a) format='%Lp';; %u) format='%u';; %s) format='%z';; %h) format='%l';; *) return 2;; esac
  /usr/bin/stat -f "$format" "$@"
}
`:'';
const openssl=process.env.JOBSIM_TEST_OPENSSL||'/opt/homebrew/opt/openssl@3/bin/openssl';
const prelude='set -eu\numask 077\nsource '+quote(library)+'\n'+shim+'\nWORK='+quote(work)+'\nOPENSSL='+quote(openssl)+'\n'+String.raw`
REPO="$WORK/repository"; mkdir -p "$REPO"
REF_ID=''; REF_DEPLOYMENT=''; DEFAULT_INSTANCE_STATE=''; LOCK_HELD=0; STATE_EXPLICIT=1; MODE_EXPLICIT=0; YES=1
MAIN_PORT=16543; JOURNAL_PORT=16544; HTTPS_PORT=9443; ROLE_PORT=18101; ROLE_LAST=18109
STATE="$WORK/case-$CASE/instance"; BACKUPS="$WORK/case-$CASE/Backups"; RECOVERY="$WORK/case-$CASE/Recovery"
NATS_STORE="$STATE/Application/JetStream"; NATS_CONFIG="$STATE/Secrets/nats.conf"; JOBS_IM_NATS_TOKEN_FILE="$STATE/Secrets/nats.token"
ROLES=(gateway identity contact message media control sync)
mkdir -p "$WORK/case-$CASE"
fresh() {
  capture_resource_origin; prepare_state; acquire_lock; initialize_resource_ledger
  mkdir "$STATE/MainDatabase" "$STATE/JournalDatabase" "$STATE/Sessions"
  printf 'business-bytes' > "$STATE/MainDatabase/data"; printf 'journal-protected' > "$STATE/JournalDatabase/data"
  printf 'media-bytes' > "$STATE/Application/media"; printf 'instance-secret' > "$STATE/Application/instance.json"; printf 'journal-secret' > "$STATE/Secrets/journal.password"
  printf 'operator-synthetic' > "$STATE/Secrets/operator.password"
  record_resource MainDatabase; record_resource JournalDatabase; record_resource Sessions
  bind_resource_deployment 00000000-0000-4000-8000-000000000001; release_lock
}
stop_backend() { :; }; stop_nats() { :; }; stop_clusters() { :; }; stop_tunnel() { :; }
find_management_tools() { :; }
undeploy_select() { UNDEPLOY_CHOICE=cleanup; DATA_POLICY=wipe; }
undeploy_confirm() { :; }
`;
// 只替换 Go 和 SQL 命令。公共归零事务、断点文件及 JetStream 隔离走实际脚本。
const cliResetFixture='source '+quote(path.join(root,'部署/公共组件/数据库数据归零/reset.sh'))+'\n'+String.raw`
fresh
export HOME="$WORK/case-$CASE/隔离 用户"
export XDG_CONFIG_HOME="$HOME/配置 目录" JOBS_IM_GO="$HOME/模拟 go"
export TRACE="$HOME/steps" TEST_STATE="$STATE" TEST_MODULE="$REPO/代码/项目代码/项目代码/CLI"
mkdir -p "$HOME" "$TEST_MODULE" "$NATS_STORE"
printf 'queued' > "$NATS_STORE/record"
uname() { if [[ "$1" == -s ]]; then printf 'Linux\n'; else command uname "$@"; fi; }
RESET_DEPLOYMENT=00000000-0000-4000-8000-000000000001
RESET_BACKUP_ROOT=''
PENDING="$STATE/Application/database-reset.pending"
ROLES=(identity)
jobsim_reset_execute_sql() {
  if [[ "$2" == 1 ]]; then
    [[ "$(cat "$PENDING")" == "$RESET_DEPLOYMENT" ]] || return 71
    printf 'sql\n' >> "$TRACE"
    : > "$STATE/MainDatabase/data"
  fi
}
cat > "$JOBS_IM_GO" <<'MOCK_GO'
#!/bin/bash
set -eu
[[ "$PWD" == "$TEST_MODULE" && "$GOPROXY" == off && "$GOTOOLCHAIN" == local ]]
[[ "$1 $2 $3 $4 $5" == 'run -buildvcs=false -mod=readonly ./cmd/jobsim-reset --phase' ]]
phase="$6"
[[ "$#" == 10 && "$7" == --state && "$8" == "$TEST_STATE" && "$9" == --deployment ]]
shift 9
[[ "$1" == 00000000-0000-4000-8000-000000000001 ]]
if [[ "$phase" == apply ]]; then
  [[ "$(cat "$TEST_STATE/Application/database-reset.pending")" == "$1" ]]
  [[ ! -e "$TEST_STATE/Application/JetStream/record" ]]
fi
printf '%s\n' "$phase" >> "$TRACE"
[[ ! -e "$HOME/fail-$phase" ]]
MOCK_GO
chmod 700 "$JOBS_IM_GO"
`;
// 每个用例只解析临时工作树，不启动服务，也不使用宿主的实例或凭据。
const instanceFixture=String.raw`
export HOME="$WORK/case-$CASE/私有目录"
export XDG_STATE_HOME="$HOME/state"
unset JOBS_IM_DEPLOY_MODE JOBS_IM_DEPLOY_STATE JOBS_IM_BACKUP_DIR JOBS_IM_RECOVERY_DIR
unset JOBS_IM_NATS_URL JOBS_IM_NATS_TOKEN_FILE JOBS_IM_NATS_PORT JOBS_IM_PG_PORT JOBS_IM_JOURNAL_PORT
unset JOBS_IM_HTTPS_PORT JOBS_IM_INTERNAL_PORT JOBS_IM_PUBLIC_HOST
discover_roles() { REPO="$WORK/case-$CASE/JobsIM/JobsIM@1"; SERVICES=(identity journal sync); }
if [[ "$(uname -s)" == Darwin ]]; then
  # 这里仅用已经规范化的临时绝对路径，MacOS 的 realpath 不支持 -m。
  realpath() { [[ "$1" == -m && "$2" == -- && "$3" == "$WORK/"* ]] && printf '%s\n' "$3"; }
fi
initialize
mkdir -p "$REPO"
`;
const cases=[
['instance-mode-switch-recomputes-nats',instanceFixture+String.raw`
  parse_arguments
  server="$STATE"
  [[ "$server" == *-"$DISTRO"-server && "$JOBS_IM_NATS_TOKEN_FILE" == "$server/Secrets/nats.token" ]]
  DEPLOY_MODE=local
  configure_mode_state
  local_state="$STATE"
  mkdir -p "$local_state"
  printf '%s\n' format=1 main_port=17543 journal_port=17544 https_port=10443 role_port=19101 nats_port=4322 public_host=127.0.0.1 > "$STATE/restore-layout.conf"
  parse_arguments
  [[ "$STATE" == *-"$DISTRO"-local && "$JOBS_IM_NATS_URL" == nats://127.0.0.1:4322 ]]
  [[ "$JOBS_IM_NATS_TOKEN_FILE" == "$local_state/Secrets/nats.token" && "$MAIN_PORT" == 17543 ]]
  DEPLOY_MODE=server
  parse_arguments
  [[ "$STATE" == "$server" && "$JOBS_IM_NATS_TOKEN_FILE" == "$server/Secrets/nats.token" ]]
  [[ "$JOBS_IM_NATS_URL" == nats://127.0.0.1:4222 && "$MAIN_PORT,$JOURNAL_PORT,$HTTPS_PORT,$ROLE_PORT" == 16543,16544,9443,18101 ]]
  JOBS_IM_NATS_TOKEN_FILE="$server/Secrets/custom.token"
  initialize
  parse_arguments
  [[ "$JOBS_IM_NATS_TOKEN_FILE" == "$server/Secrets/custom.token" ]]
  if parse_arguments --mode local; then exit 74; fi
  unset JOBS_IM_NATS_TOKEN_FILE
  JOBS_IM_NATS_URL=nats://127.0.0.1:4222
  initialize
  if parse_arguments --mode local; then exit 75; fi
`],
['instance-explicit-state-preserves-default-reference',instanceFixture+String.raw`
  parse_arguments
  original="$REF_FILE"
  mkdir -p "$REF_DIR"
  printf 'invalid\n' > "$original"
  if parse_arguments; then exit 74; fi
  explicit="$HOME/显式 实例"
  parse_arguments --state "$explicit"
  [[ "$STATE" == "$explicit" && -z "$DEFAULT_INSTANCE_STATE$REF_ID$REF_FILE" ]]
  mkdir -p "$STATE/.Deployment"
  deployed=00000000-0000-4000-8000-000000000001
  printf 'deployment=%s\n' "$deployed" > "$STATE/.Deployment/resources.v1"
  REF_ID=0123456789abcdef
  REF_FILE="$original"
  printf 'JobsIM-instance-ref-v1\n%s\n%s\n%s\n' "$REF_ID" "$deployed" "$(id -u)" > "$original"
  remove_matching_reference
  [[ -f "$original" ]]
  JOBS_IM_DEPLOY_STATE="$explicit"
  initialize
  parse_arguments
  [[ "$STATE" == "$explicit" && -z "$DEFAULT_INSTANCE_STATE$REF_ID$REF_FILE" ]]
  if prepare_state; then exit 75; fi
  [[ ! -e "$STATE/owner" && ! -e "$STATE/Processes" && -f "$original" ]]
`],
['reset-cli-no-profile-no-go',cliResetFixture+String.raw`
  jobsim_reset_apply
  [[ "$(cat "$TRACE")" == sql && ! -e "$PENDING" ]]
`],
['reset-cli-preflight-failure-preserves-data',cliResetFixture+String.raw`
  mkdir -p "$XDG_CONFIG_HOME/JobsIM/CLI"
  : > "$HOME/fail-check"
  if jobsim_reset_apply; then exit 72; fi
  [[ "$(cat "$TRACE")" == check && ! -e "$PENDING" ]]
  [[ "$(cat "$STATE/MainDatabase/data")" == business-bytes && "$(cat "$NATS_STORE/record")" == queued ]]
`],
['reset-cli-apply-failure-retains-marker-until-retry',cliResetFixture+String.raw`
  mkdir -p "$XDG_CONFIG_HOME/JobsIM/CLI"
  : > "$HOME/fail-apply"
  if jobsim_reset_apply > "$HOME/failed.log" 2>&1; then exit 73; fi
  if grep -Fq '业务数据库归零完成' "$HOME/failed.log"; then exit 74; fi
  [[ "$(cat "$PENDING")" == "$RESET_DEPLOYMENT" && "$(cat "$TRACE")" == $'check\nsql\napply' ]]
  rm -- "$HOME/fail-apply"
  jobsim_reset_apply
  [[ ! -e "$PENDING" && "$(cat "$TRACE")" == $'check\nsql\napply\ncheck\nsql\napply' ]]
  [[ "$(cat "$STATE/JournalDatabase/data")" == journal-protected ]]
`],
['transaction-lock-live-and-malformed-preserved',String.raw`
  fresh
  mkdir "$STATE/Lock"
  printf '%s\n' "$$" > "$STATE/Lock/pid"
  identity="$(transaction_lock_identity)"
  if acquire_lock; then exit 31; fi
  [[ "$(transaction_lock_identity)" == "$identity" && "$(cat "$STATE/Lock/pid")" == "$$" ]]
  true &
  expired=$!
  wait "$expired"
  printf '%s\n' "$expired" > "$STATE/Lock/pid"
  printf '%s\n' unknown > "$STATE/Lock/.foreign"
  if acquire_lock; then exit 32; fi
  [[ "$(cat "$STATE/Lock/pid")" == "$expired" && "$(cat "$STATE/Lock/.foreign")" == unknown ]]
`],
...(process.platform === 'linux' ? [['transaction-lock-expired-recovery',String.raw`
  fresh
  true &
  expired=$!
  wait "$expired"
  mkdir "$STATE/Lock"
  printf '%s\n' "$expired" > "$STATE/Lock/pid"
  acquire_lock > "$WORK/lock-recovery-$CASE.log"
  grep -Fq "原进程 $expired 退出" "$WORK/lock-recovery-$CASE.log"
  [[ "$LOCK_HELD" == 1 && "$(cat "$STATE/Lock/pid")" == "$$" ]]
  release_lock
  [[ ! -e "$STATE/Lock" && "$(cat "$STATE/MainDatabase/data")" == business-bytes &&
     "$(cat "$STATE/JournalDatabase/data")" == journal-protected ]]
`]] : []),
['web-source-prefers-moved-layout-and-rejects-invalid-current-tree',String.raw`
  REPO="$WORK/Web 源码 $CASE"
  legacy="$REPO/代码/项目代码/前端/Web"
  current="$REPO/代码/项目代码/项目代码/Web"
  mkdir -p "$legacy"
  printf '{}\n' > "$legacy/package.json"
  [[ "$(resolve_web_source)" == "$legacy" ]]
  mkdir -p "$current"
  if resolve_web_source; then exit 76; fi
  printf '{}\n' > "$current/package.json"
  [[ "$(resolve_web_source)" == "$current" ]]
  mv "$current" "$current.original"
  ln -s "$legacy" "$current"
  if resolve_web_source; then exit 77; fi
`],
['created-origin',String.raw`fresh; resource_ledger_validate; grep -F $'created\tdirectory' "$STATE/.Deployment/resources.tsv" >/dev/null`],
['legacy-preserved',String.raw`mkdir -p "$STATE/Application"; printf old > "$STATE/Application/data"; printf '%s\n%s\n' "$REPO" "$(id -u)" > "$STATE/owner"; set +e; undeploy_instance; code=$?; set -e; [[ "$code" == 2 && -f "$STATE/Application/data" ]]`],
['wipe-protected-journal-keys-source',String.raw`fresh; set +e; undeploy_instance; code=$?; set -e; [[ "$code" == 2 && ! -e "$STATE/MainDatabase" && ! -e "$STATE/Application/media" && -f "$STATE/JournalDatabase/data" && -f "$STATE/Secrets/journal.password" && -f "$STATE/owner" && -d "$REPO" ]]`],
['repeat-partial',String.raw`fresh; set +e; undeploy_instance; a=$?; undeploy_instance; b=$?; set -e; [[ "$a" == 2 && "$b" == 2 && -f "$STATE/JournalDatabase/data" ]]`],
['reused-data-preserved',String.raw`mkdir -p "$STATE/Application"; printf prior > "$STATE/Application/prior"; printf '%s\n%s\n' "$REPO" "$(id -u)" > "$STATE/owner"; fresh; set +e; undeploy_instance; code=$?; set -e; [[ "$code" == 2 && -f "$STATE/Application/prior" && -f "$STATE/Application/media" ]]`],
['symlink-ancestor',String.raw`mkdir -p "$WORK/link-real"; ln -s "$WORK/link-real" "$WORK/link-parent"; set +e; assert_no_symlink_components "$WORK/link-parent/state"; code=$?; set -e; [[ "$code" == 2 ]]`],
['symlink-tree',String.raw`fresh; ln -s "$REPO" "$STATE/Application/foreign"; set +e; undeploy_snapshot "$STATE" "$WORK/link-plan"; code=$?; set -e; [[ "$code" == 2 && -L "$STATE/Application/foreign" && -f "$STATE/MainDatabase/data" ]]`],
['hardlink-tree',String.raw`fresh; ln "$STATE/Application/media" "$STATE/Application/alias"; set +e; undeploy_snapshot "$STATE" "$WORK/hardlink-plan"; code=$?; set -e; [[ "$code" == 2 && -f "$STATE/Application/media" ]]`],
['unknown-top',String.raw`fresh; mkdir "$STATE/ForeignProject"; set +e; undeploy_snapshot "$STATE" "$WORK/unknown-plan"; code=$?; set -e; [[ "$code" == 2 && -d "$STATE/ForeignProject" && -f "$STATE/MainDatabase/data" ]]`],
['changed-inode',String.raw`fresh; mv "$STATE/Application" "$WORK/old-app-$CASE"; mkdir "$STATE/Application"; set +e; resource_ledger_validate; code=$?; set -e; [[ "$code" == 2 && -f "$STATE/MainDatabase/data" ]]`],
['backup-failure',String.raw`fresh; undeploy_select() { UNDEPLOY_CHOICE=cleanup; DATA_POLICY=backup; }; undeploy_verify_backup() { return 47; }; set +e; undeploy_instance; code=$?; set -e; [[ "$code" == 47 && -f "$STATE/MainDatabase/data" && -f "$STATE/Application/media" ]]`],
['post-confirm-mutation',String.raw`fresh; undeploy_select() { UNDEPLOY_CHOICE=cleanup; DATA_POLICY=backup; }; undeploy_verify_backup() { printf changed > "$STATE/MainDatabase/data"; }; set +e; undeploy_instance; code=$?; set -e; [[ "$code" == 2 && -f "$STATE/MainDatabase/data" && -f "$STATE/Application/media" ]]`],
['interruption-resume',String.raw`fresh; rm() { command rm "$@"; case "$*" in *MainDatabase/data*) return 71;; esac; }; set +e; undeploy_instance; a=$?; unset -f rm; release_lock; undeploy_instance; b=$?; set -e; [[ "$a" == 71 && "$b" == 2 && ! -e "$STATE/MainDatabase" && -f "$STATE/JournalDatabase/data" ]]`],
['retain-no-removal',String.raw`fresh; undeploy_select() { UNDEPLOY_CHOICE=stop; }; undeploy_instance; [[ -f "$STATE/MainDatabase/data" && -f "$STATE/Application/media" && ! -d "$STATE/.Deployment/undeploy" ]]`],
['reset-undeploy-skipped-retains-data-and-finishes',String.raw`
  fresh
  find_management_tools() { :; }
  mkdir -p "$REPO/部署/公共组件/数据库数据归零"
  printf '%s\n' 'jobsim_reset_maybe() { [[ "$1" == undeploy ]] && :; }' > "$REPO/部署/公共组件/数据库数据归零/reset-linux.sh"
  undeploy_select() { UNDEPLOY_CHOICE=cleanup; DATA_POLICY=preserve; }
  undeploy_verify_backup() { return 79; }
  undeploy_instance
  [[ "$(cat "$STATE/MainDatabase/data")" == business-bytes && -f "$STATE/Application/media" && ! -e "$STATE/Bin" ]]
  [[ "$(cat "$STATE/.Deployment/undeploy/phase")" == complete && ! -e "$STATE/Lock" ]]
  undeploy_instance
`],
['reset-undeploy-completed-keeps-lock-and-finishes',String.raw`
  fresh
  find_management_tools() { :; }
  mkdir -p "$REPO/部署/公共组件/数据库数据归零"
  cat > "$REPO/部署/公共组件/数据库数据归零/reset-linux.sh" <<'RESET_FIXTURE'
jobsim_reset_maybe() {
  [[ "$1" == undeploy && "$RESET_KEEP_LOCK" == 1 ]] || return 78
  acquire_lock || return $?
  : > "$STATE/MainDatabase/data"
  printf 'called\n' >> "$STATE/.Deployment/reset-count"
}
RESET_FIXTURE
  undeploy_select() { UNDEPLOY_CHOICE=cleanup; DATA_POLICY=preserve; }
  undeploy_verify_backup() { return 79; }
  undeploy_instance
  undeploy_instance
  [[ -f "$STATE/MainDatabase/data" && ! -s "$STATE/MainDatabase/data" && -f "$STATE/Application/media" && ! -e "$STATE/Bin" ]]
  [[ "$(cat "$STATE/.Deployment/reset-count")" == called && ! -e "$STATE/Lock" ]]
`],
['reset-deploy-runs-before-deployment-writes',String.raw`
  TRACE="$WORK/reset-deploy-trace"
  ACTION=run; DEPLOY_MODE=server; MODE_EXPLICIT=1; JOBS_IM_PUBLIC_URL=https://fixture.example.test
  web="$REPO/代码/项目代码/项目代码/Web"
  backend="$REPO/代码/项目代码/后端/Go"
  website="$REPO/官网"
  mkdir -p "$web" "$backend/cmd/jobsimd" "$website" "$REPO/代码/项目依赖/JobsIMKits/代码/项目代码/Web"
  for leaf in "$web/package.json" "$web/package-lock.json" "$web/vite.config.ts" \
      "$backend/go.mod" "$backend/cmd/jobsimd/main.go" "$REPO/代码/项目依赖/JobsIMKits/代码/项目代码/Web/JobsIMHostChat.js" "$website/index.html"; do
    printf 'isolated test fixture\n' > "$leaf"
  done
  mkdir -p "$REPO/部署/公共组件/数据库数据归零"
  cat > "$REPO/部署/公共组件/数据库数据归零/reset-linux.sh" <<'RESET_FIXTURE'
jobsim_reset_maybe() {
  [[ "$1" == deploy && "$RESET_KEEP_LOCK" == 1 && ! -e "$STATE" ]] || return 78
  printf 'reset\n' >> "$TRACE"
  return "$RESET_FIXTURE_STATUS"
}
RESET_FIXTURE
  parse_arguments() { :; }
  confirm_action() { printf 'confirm\n' >> "$TRACE"; }
  capture_resource_origin() { printf 'capture\n' >> "$TRACE"; }
  prepare_state() { printf 'prepare\n' >> "$TRACE"; return 47; }
  RESET_FIXTURE_STATUS=0
  if run_instance; then exit 78; else [[ "$?" == 2 ]]; fi
  [[ ! -e "$TRACE" && ! -e "$STATE" ]]
  printf 'body {}' > "$website/style.css"
  if run_instance; then exit 78; else [[ "$?" == 2 ]]; fi
  [[ ! -e "$TRACE" && ! -e "$STATE" ]]
  for leaf in space.css website.js translations.js diagram-viewport.js page-jump.css page-jump.js Stars.svg Layers.svg Globe.svg earth.js; do
    printf 'isolated fixture\n' > "$website/$leaf"
  done
  if run_instance 2>"$WORK/missing-manifest"; then exit 78; else [[ "$?" == 2 ]]; fi
  grep -Fq '/component-sites.mjs' "$WORK/missing-manifest"
  printf 'isolated manifest\n' > "$website/component-sites.mjs"
  for leaf in 代码/项目依赖/JobsIMKits/官网/{index.html,kit.svg,postcard.svg,site.css,site.js,languages.js,report-help.js} \
      代码/项目依赖/JobsMobileDB/官网/Src/page.html.in \
      代码/项目依赖/JobsMobileDB/官网/public/{site.css,report-help.js,Results/latest.json} \
      代码/项目依赖/JobsMobileDB/官网/Src/{main,layers,languages,measurement}.mjs \
      代码/项目依赖/JobsMobileDB/代码/项目代码/{Tests/Example.cpp,Tests/Support.hpp,Include/jmdb.h}; do
    if [[ "$leaf" == */index.html || "$leaf" == */JobsMobileDB/官网/Src/page.html.in ]]; then
      if run_instance 2>"$WORK/missing-site"; then exit 78; else [[ "$?" == 2 ]]; fi
      grep -Fq "$leaf" "$WORK/missing-site"
      [[ ! -e "$TRACE" && ! -e "$STATE" ]]
    fi
    mkdir -p "$(dirname "$REPO/$leaf")"
    printf 'isolated fixture\n' > "$REPO/$leaf"
  done
  for platform in MacOS Windows Ubuntu RockyLinux AlibabaCloudLinux; do
    mkdir -p "$REPO/部署/$platform"
    printf 'isolated chart source\n' > "$REPO/部署/$platform/README.md"
  done
  if run_instance 2>"$WORK/missing-readme"; then exit 78; else [[ "$?" == 2 ]]; fi
  grep -Fq '/Debian/README.md' "$WORK/missing-readme"
  [[ ! -e "$TRACE" && ! -e "$STATE" ]]
  mkdir -p "$REPO/部署/Debian"
  printf 'isolated chart source\n' > "$REPO/部署/Debian/README.md"
  if run_instance 2>"$WORK/missing-mermaid"; then exit 78; else [[ "$?" == 2 ]]; fi
  grep -Fq 'package-lock.json 运行 npm ci' "$WORK/missing-mermaid"
  [[ ! -e "$TRACE" && ! -e "$STATE" ]]
  mkdir -p "$WORK/npm-cache/mermaid/dist"
  printf 'isolated browser bundle\n' > "$WORK/npm-cache/mermaid/dist/mermaid.min.js"
  ln -s "$WORK/npm-cache" "$web/node_modules"
  if run_instance 2>"$WORK/missing-three"; then exit 78; else [[ "$?" == 2 ]]; fi
  grep -Fq 'Three.js' "$WORK/missing-three"
  [[ ! -e "$TRACE" && ! -e "$STATE" ]]
  three="$REPO/代码/项目依赖/JobsMobileDB/官网/node_modules/three"
  mkdir -p "$three"
  printf 'isolated manifest\n' > "$three/package.json"
  printf 'isolated license\n' > "$three/LICENSE"
  db="$REPO/代码/项目依赖/JobsMobileDB/代码/项目代码/Packages/Web"
  mkdir -p "$db" "$web/node_modules/@jobs"
  for item in package.json index.mjs index.d.ts vite.cjs vite.d.ts; do
    printf 'fixture\n' > "$db/$item"
  done
  cp -R "$db" "$WORK/另一工作树"
  for target in "$WORK/旧目录" "$WORK/另一工作树"; do
    ln -s "$target" "$web/node_modules/@jobs/mobile-db"
    if run_instance 2>"$WORK/wrong-db"; then exit 78; else [[ "$?" == 2 ]]; fi
    grep -Fq 'JobsMobileDB' "$WORK/wrong-db"
    [[ ! -e "$TRACE" && ! -e "$STATE" ]]
    unlink "$web/node_modules/@jobs/mobile-db"
  done
  ln -s "$db" "$web/node_modules/@jobs/mobile-db"
  for item in typescript/bin/tsc vite/bin/vite.js; do
    if run_instance 2>"$WORK/missing-compiler"; then exit 78; else [[ "$?" == 2 ]]; fi
    grep -Fq "$item" "$WORK/missing-compiler"
    [[ ! -e "$TRACE" && ! -e "$STATE" ]]
    mkdir -p "$(dirname "$web/node_modules/$item")"
    printf 'fixture\n' > "$web/node_modules/$item"
  done
  check_deployment_sources
  mv "$three" "$WORK/npm-cache/three"
  if run_instance; then exit 78; else [[ "$?" == 47 ]]; fi
  [[ "$(cat "$TRACE")" == $'confirm\nreset\ncapture\nprepare' ]]
  : > "$TRACE"
  RESET_FIXTURE_STATUS=71
  if run_instance; then exit 78; else [[ "$?" == 71 ]]; fi
  [[ "$(cat "$TRACE")" == $'confirm\nreset' && ! -e "$STATE" ]]
`],
['server-reject-loopback',String.raw`DEPLOY_MODE=server; JOBS_IM_PUBLIC_URL=https://127.0.0.1:9443; set +e; configure_public_mode; code=$?; set -e; [[ "$code" == 2 ]]`],
['server-real-origin',String.raw`DEPLOY_MODE=server; JOBS_IM_PUBLIC_URL=https://chat.example.test; configure_public_mode; [[ "$PUBLIC_HOST" == chat.example.test && "$PUBLIC_URL" == https://chat.example.test ]]`],
['conditional-undeploy-manifest-fails-before-archive-delete',String.raw`fresh; undeploy_select() { UNDEPLOY_CHOICE=cleanup; DATA_POLICY=backup; }; write_nats_backup_manifest() { return 55; }; if undeploy_instance; then code=0; else code=$?; fi; [[ "$code" == 55 && -f "$STATE/MainDatabase/data" && ! -e "$BACKUPS" && ! -e "$STATE/.Deployment/undeploy/phase" ]]`],
['local-access-defaults-to-lan-and-tunnel-requires-public-confirmation',String.raw`
  ACTION=run; DEPLOY_MODE=local; MODE_EXPLICIT=1; ACCESS_REQUEST=''; CLOUDFLARED_BIN=''
  reset_dir="$REPO/部署/公共组件/数据库数据归零"
  mkdir -p "$reset_dir"
  printf 'jobsim_reset_maybe(){ return 0; }\n' > "$reset_dir/reset-linux.sh"
  parse_arguments(){ return 0; }; configure_lan_access(){ return 0; }; assert_owner(){ return 0; }; confirm_action(){ return 0; }
  select_config_item(){
    [[ "$#" == 5 && "$4" == $'lan\t局域网 IP（同网真机，默认）' && "$5" == $'quick\t局域网 IP ＋ 临时 HTTPS 域名（Cloudflare Tunnel）' ]] || return 43
    if [[ "$fixture_choice" == lan ]]; then printf '%s\n' "$4"; else printf '%s\n' "$5"; fi
  }
  fixture_choice=lan
  configure_deployment
  [[ "$LOCAL_ACCESS" == lan && "$QUICK_REQUESTED" == 0 && -z "$CLOUDFLARED_BIN" ]]
  fixture_choice=quick
  configure_deployment
  [[ "$LOCAL_ACCESS" == lan && "$QUICK_REQUESTED" == 1 && -z "$CLOUDFLARED_BIN" ]]
  local_api_json(){ return 0; }; confirm_enter(){ return 130; }; prepare_quick_tool(){ return 74; }
  attempt_quick_access
  [[ "$LOCAL_ACCESS" == lan && -z "$CLOUDFLARED_BIN" ]]
`],
['ngrok-ca-request-is-runtime-only-confirmed-and-once',String.raw`
  RUN_DIR="$WORK/ngrok-$CASE"; mkdir "$RUN_DIR"
  DEPLOY_MODE=local; LOCAL_ACCESS=lan; NGROK_SHARE_TOKEN=fixture-only
  ngrok(){ return 0; }
  show_ngrok_ca_share(){ printf 'show\n' >> "$RUN_DIR/show"; }
  confirm_enter(){ return 130; }
  request_ngrok_ca_share
  [[ ! -e "$RUN_DIR/phone-ca-ngrok-request" && ! -e "$RUN_DIR/show" ]]
  confirm_enter(){ printf 'confirm\n' >> "$RUN_DIR/confirm"; }
  LOCAL_ACCESS=quick; request_ngrok_ca_share
  [[ ! -e "$RUN_DIR/phone-ca-ngrok-request" && ! -e "$RUN_DIR/confirm" ]]
  LOCAL_ACCESS=lan; request_ngrok_ca_share
  printf 'share-ca-v1\n' | cmp -s - "$RUN_DIR/phone-ca-ngrok-request"
  [[ "$(cat "$RUN_DIR/show")" == show && "$(cat "$RUN_DIR/confirm")" == confirm ]]
  request_ngrok_ca_share
  [[ "$(cat "$RUN_DIR/show")" == show && "$(cat "$RUN_DIR/confirm")" == confirm ]]
`],
['frontend-receipt-compares-instance-and-records-atomic-repeat',String.raw`
  fresh; RUN_DIR="$STATE/Sessions/current"; mkdir "$RUN_DIR"; LOG_FILE="$RUN_DIR/build.log"
  DEPLOY_MODE=local; PUBLIC_URL=https://192.168.50.7:9443
  stored=5a0fe267-2362-413e-b85b-6b73b3ebd9fd
  printf '{"deploymentId":"%s"}\n' "$stored" > "$STATE/Application/instance.json"
  fixture=1a0fe267-2362-413e-b85b-6b73b3ebd9fd
  local_api_json(){ [[ "$1" == /api/bootstrap ]] && printf '{"deploymentId":"%s"}\n' "$fixture"; }
  if write_frontend_build_receipt 2>/dev/null; then exit 72; fi
  [[ ! -e "$STATE/frontend-build.json" && ! -s "$LOG_FILE" ]]
  fixture="$stored"; acquire_lock
  write_frontend_build_receipt
  grep -Fq '"mode":"debug","url":"https://192.168.50.7:9443"' "$STATE/frontend-build.json"
  DEPLOY_MODE=server; PUBLIC_URL=https://chat.example.test
  verify_public_origin(){ return 73; }
  if write_frontend_build_receipt; then exit 74; fi
  verify_public_origin(){ [[ "$1" == https://chat.example.test ]]; }
  write_frontend_build_receipt
  grep -Fq '"mode":"online","url":"https://chat.example.test:443"' "$STATE/frontend-build.json"
  resource_ledger_validate
  [[ "$(grep -Fc 'https://192.168.50.7:9443' "$LOG_FILE")" == 1 &&
     "$(grep -Fxc 'JobsIM HTTPS 网关：https://chat.example.test:443' "$LOG_FILE")" == 1 ]]
  ! grep -Fq $'\033' "$LOG_FILE"
  release_lock
`],
['frontend-both-sites-required-before-archive',String.raw`
  WEB_RUNTIME="$WORK/case-$CASE/web"
  RUN_DIR="$WORK/case-$CASE/session"
  candidate="$WEB_RUNTIME/.candidate"
  mkdir -p "$candidate" "$RUN_DIR"
  resolve_web_source() { printf '%s\n' "$WORK"; }
  run_deploy_stage() { :; }
  for asset in index.html frontend-build.json website/{index.html,style.css,space.css,website.js,translations.js} \
      website/{diagram-viewport.js,page-jump.css,page-jump.js,Stars.svg,Layers.svg,Globe.svg,earth.js} \
      website/{deployment-flowcharts.json,architecture-flowcharts.json,mermaid.min.js} \
      website/JobsIMKits/{index.html,kit.svg,postcard.svg,site.css,site.js,languages.js,report-help.js} \
      website/JobsMobileDB/{index.html,site.css,report-help.js,Results/latest.json} \
      website/JobsMobileDB/Dist/{main.js,layers.js,THREE-LICENSE.txt,Example.cpp.txt,Support.hpp.txt,jmdb.h.txt}; do
    mkdir -p "$(dirname "$candidate/$asset")"
    printf 'isolated asset\n' > "$candidate/$asset"
  done
  for asset in website/JobsIMKits/site.js website/JobsMobileDB/Results/latest.json website/JobsMobileDB/Dist/layers.js; do
    : > "$candidate/$asset"
    if build_web fixture fixture 2>"$WORK/missing-asset"; then exit 71; else [[ "$?" == 2 ]]; fi
    grep -Fq "$asset" "$WORK/missing-asset"
    [[ ! -e "$RUN_DIR/frontend-web.tar.gz" && ! -e "$WEB_RUNTIME/site" ]]
    printf 'restored asset\n' > "$candidate/$asset"
  done
  build_web fixture fixture
  tar -tzf "$RUN_DIR/frontend-web.tar.gz" > "$WORK/archive-list"
  grep -Fq 'website/JobsIMKits/site.js' "$WORK/archive-list"
  grep -Fq 'website/JobsMobileDB/Dist/layers.js' "$WORK/archive-list"
`],
['frontend-entry-probes-complete-before-printing',String.raw`
  PUBLIC_URL=https://example.test; LOCAL_ACCESS=lan
  output="$WORK/web-routes-$CASE"
  route_trace="$output.trace"
  local_api_json() {
    [[ "$2" == 5 && "$3" == --output && "$4" == /dev/null &&
       "$5" == --write-out ]] || return 71
    printf '%s\n' "$1" >> "$route_trace"
    if [[ "$1" == *.js ]]; then
      [[ "$6" == '%{http_code} %{content_type}' ]] || return 71
      if [[ "$1" == "$bad_route" ]]; then printf '%s' "$SCRIPT_RESPONSE"; else printf '200 application/javascript'; fi
    else
      [[ "$6" == '%{http_code}' ]] || return 71
      if [[ "$1" == "$bad_route" ]]; then printf 404; else printf 200; fi
    fi
  }
  bad_route=/website/earth.js
  SCRIPT_RESPONSE='302 text/html'
  if show_im_web_entries > "$output"; then exit 72; else [[ "$?" == 2 ]]; fi
  [[ ! -s "$output" && "$(cat "$route_trace")" == $'/\n/admin/\n/website/\n/website/earth.js' ]]
  SCRIPT_RESPONSE='200 text/html; charset=utf-8'
  for bad_route in /website/earth.js /website/JobsIMKits/ /website/JobsMobileDB/ \
      /website/JobsIMKits/site.js /website/JobsMobileDB/Dist/main.js /website/JobsMobileDB/Dist/layers.js; do
    : > "$route_trace"
    if show_im_web_entries > "$output"; then exit 73; else [[ "$?" == 2 ]]; fi
    [[ ! -s "$output" && -z "$VERIFIED_WEB_ENTRY_ORIGIN" && "$(tail -1 "$route_trace")" == "$bad_route" ]]
  done
  : > "$route_trace"
  SCRIPT_RESPONSE='200 text/javascript; charset=utf-8'
  show_im_web_entries > "$output"
  [[ "$(cat "$route_trace")" == $'/\n/admin/\n/website/\n/website/earth.js\n/website/JobsIMKits/\n/website/JobsMobileDB/\n/website/JobsIMKits/site.js\n/website/JobsMobileDB/Dist/main.js\n/website/JobsMobileDB/Dist/layers.js' ]]
  [[ "$(wc -l < "$output")" -eq 3 ]]
  grep -Fxq '前端 Web：https://example.test/' "$output"
  grep -Fxq '后端管理：https://example.test/admin/' "$output"
  grep -Fxq '项目官网：https://example.test/website/' "$output"
  jobsim_display_color(){ return 0; }
  LOG_FILE="$output.log"
  show_im_web_entries > "$output.styled"
  grep -Fq $'\033[1m前端 Web：\033[32;4mhttps://example.test/' "$output.styled"
  grep -Fq $'\033[1m后端管理：\033[32;4mhttps://example.test/admin/' "$output.styled"
  grep -Fq $'\033[1m项目官网：\033[32;4mhttps://example.test/website/' "$output.styled"
  ! grep -Fq $'\033#' "$output.styled"
  cmp -s "$output" "$LOG_FILE"
`],
['desktop-website-opens-with-trust-guidance',String.raw`
  DEPLOY_MODE=local; LOCAL_ACCESS=lan; PUBLIC_URL=https://192.168.50.7:9443; DISPLAY=:1; SSH_CONNECTION=''
  export CURL_CA_BUNDLE="$STATE/TLS/ca.crt" SSL_CERT_FILE="$STATE/TLS/ca.crt" SSL_CERT_DIR="$STATE/TLS"
  output="$WORK/website-trust-$CASE"; OPENSSL=fixture_openssl
  fixture_openssl() { printf 'sha256 Fingerprint=TEST:FINGERPRINT\n'; }
  curl() {
    if env | grep -Eq '^(CURL_CA_BUNDLE|SSL_CERT_FILE|SSL_CERT_DIR)='; then return 71; fi
    [[ "$1" == --disable && "$2" == --proto && "$3" == '=https' ]] || return 71
    [[ " $* " != *' --cacert '* && " $* " != *' --insecure '* && " $* " != *' --resolve '* && " $* " != *' --location '* ]] || return 72
    [[ "$*:" == *"--noproxy * -- $PUBLIC_URL/website/:" ]] || return 73
    [[ "$probe_status" != untrusted ]] || return 60
    printf '%s' "$probe_status"
  }
  xdg-open() { printf '%s\n' "$1" >> "$output.opened"; }
  probe_status=untrusted
  open_im_web_entry /website/ > "$output"
  grep -Fxq "$PUBLIC_URL/website/" "$output.opened"
  grep -Fq '浏览器信任检查未通过，仍打开浏览器' "$output"
  grep -Fq "公开根证书：$STATE/TLS/ca.crt" "$output"
  grep -Fq '公开 CA SHA256：TEST:FINGERPRINT' "$output"
  probe_status=302
  open_im_web_entry /website/ > "$output"
  (( $(wc -l < "$output.opened") == 2 ))
  grep -Fq '浏览器信任检查未通过' "$output"
  probe_status=200
  open_im_web_entry /website/ > "$output"
  (( $(wc -l < "$output.opened") == 3 ))
  [[ ! -s "$output" ]]
  PUBLIC_URL=http://192.168.50.7:9443
  open_im_web_entry /website/ > "$output"
  (( $(wc -l < "$output.opened") == 3 ))
`],
['local-loopback-does-not-build-or-offer-qr',String.raw`
  DEPLOY_MODE=local; LOCAL_ACCESS=local; PUBLIC_URL=https://127.0.0.1:9443
  RUN_DIR="$WORK/run-$CASE"; mkdir "$RUN_DIR"; QR_PAGE=stale; QR_DIR=''; QR_BINARY=''
  GO_TOOL=/nonexistent-go; FZF_BIN=fixture_selector
  fixture_selector() { printf '%s\n' $'stop\t停止本轮部署'; }
  prepare_access_qr > "$RUN_DIR/output"; browser_menu_loop
  [[ ! -s "$RUN_DIR/output" && -z "$QR_PAGE" && ! -e "$RUN_DIR/AccessQR" ]]
  grep -q '^open' "$RUN_DIR/menu-options"; ! grep -q '^qr' "$RUN_DIR/menu-options"
  grep -Fxq stop "$RUN_DIR/menu-request"
`],
['explicit-lan-ip-must-be-active-private',String.raw`
  DEPLOY_MODE=local; LOCAL_ACCESS=lan
  ip() { printf '2: wlan0 inet 192.168.50.7/24 scope global wlan0\n4: eth0 inet 203.0.113.9/24 scope global eth0\n'; }
  JOBS_IM_LAN_IP=192.168.50.7; configure_lan_access
  [[ "$PUBLIC_HOST" == 192.168.50.7 && "$PUBLIC_URL" == https://192.168.50.7:9443 ]]
  JOBS_IM_LAN_IP=203.0.113.9; if configure_lan_access; then exit 81; fi
  start_quick_tunnel(){ return 82; }; local_api_json(){ return 1; }; attempt_quick_access
`],
['mobile-import-shows-current-connection-file-and-keeps-lan-trust',String.raw`
  STATE="$WORK/state $CASE"; mkdir -p "$STATE"; CASE_DIR="$WORK/run-$CASE"; mkdir "$CASE_DIR"
  LOG_FILE="$CASE_DIR/deploy.log"; : > "$LOG_FILE"
  OPENSSL=fixture_openssl; fixture_openssl() { print 'sha256 Fingerprint=FIXTURE-ONLY'; }
  local_api_json() {
    case "$1" in
      /api/bootstrap) print '{"deploymentId":"fixture-id"}' ;;
      /api/deployment/connection.json|/api/deployment/ca.crt)
        [[ "$DEPLOY_MODE" == local && "$LOCAL_ACCESS" == lan && "$2" == 5 ]] &&
          cmp -s "$STATE/connection.json" "$RUN_DIR/phone-connection.json" ;;
      *) return 43 ;;
    esac
  }
  write_instance_reference() { :; }
  FZF_BIN=fixture_selector
  fixture_selector() {
    if [[ ! -e "$RUN_DIR/main-options" ]]; then
      cat > "$RUN_DIR/main-options"; printf '%s\n' other
    else
      cat > "$RUN_DIR/other-options"; printf '\n%s\n' stop
    fi
  }
  printf 'previous receipt' > "$STATE/connection.json"
  previous_id="$(resource_identity "$STATE/connection.json")"
  for route in lan quick server local; do
    RUN_DIR="$CASE_DIR/$route"; mkdir "$RUN_DIR"
    DEPLOY_MODE=local; LOCAL_ACCESS="$route"
    case "$route" in
      lan) PUBLIC_URL=https://192.168.50.77:9443 ;;
      quick) PUBLIC_URL=https://fixture.trycloudflare.com; cp "$CASE_DIR/lan/phone-connection.json" "$RUN_DIR/phone-connection.json" ;;
      server) DEPLOY_MODE=server; PUBLIC_URL=https://chat.example.test ;;
      local) PUBLIC_URL=https://127.0.0.1:9443 ;;
    esac
    write_connection > "$RUN_DIR/output"
    browser_menu_loop
    grep -Fq "\"url\":\"$PUBLIC_URL\"" "$STATE/connection.json"
    [[ "$(resource_identity "$STATE/connection.json")" == "$previous_id" ]]
    grep -Fq 'CLI 终端 / 命令行用户端' "$RUN_DIR/main-options"
    grep -Fq '重新发送移动端联调文件' "$RUN_DIR/other-options"
    if [[ "$route" == local ]]; then
      if grep -Fq '「导入部署地址」' "$RUN_DIR/output"; then exit 46; fi
    else
      grep -Fq "$STATE/connection.json" "$RUN_DIR/output"
      grep -Fq '「导入部署地址」' "$RUN_DIR/output"
      grep -Fxq "$PUBLIC_URL" "$RUN_DIR/output"
    fi
    if [[ "$route" == lan ]]; then
      cmp -s "$STATE/connection.json" "$RUN_DIR/phone-connection.json"
      grep -Fq "$STATE/TLS/ca.crt" "$RUN_DIR/output"
      grep -Fxq "$PUBLIC_URL/api/deployment/connection.json" "$RUN_DIR/output"
      grep -Fxq "$PUBLIC_URL/api/deployment/ca.crt" "$RUN_DIR/output"
    elif [[ "$route" == quick ]]; then
      cmp -s "$CASE_DIR/lan/phone-connection.json" "$RUN_DIR/phone-connection.json"
      grep -Fq "$RUN_DIR/phone-connection.json" "$RUN_DIR/output"
      if grep -Fq '/api/deployment/' "$RUN_DIR/output"; then exit 46; fi
    else
      [[ ! -e "$RUN_DIR/phone-connection.json" ]]
      if grep -Fq '/api/deployment/' "$RUN_DIR/output"; then exit 46; fi
    fi
  done
  DEPLOY_MODE=local; LOCAL_ACCESS=lan; RUN_DIR="$CASE_DIR/no-download"; mkdir "$RUN_DIR"
  PUBLIC_URL=https://192.168.50.77:9443
  local_api_json() { if [[ "$1" == /api/bootstrap ]]; then print '{"deploymentId":"fixture-id"}'; else return 60; fi; }
  write_connection > "$RUN_DIR/output"
  grep -Fq '本轮 HTTPS 文件下载未就绪' "$RUN_DIR/output"
  if grep -Fq '/api/deployment/' "$RUN_DIR/output" || grep -q "$(printf '\033')" "$LOG_FILE"; then exit 46; fi
`],
['lan-handoff-launch-environment-is-fresh-and-mode-scoped',String.raw`
  STATE="$WORK/state $CASE"; RUN_DIR="$STATE/Sessions/run-fixture"
  mkdir -p "$STATE/Bin" "$STATE/Logs" "$STATE/Processes" "$RUN_DIR"
  export FIXTURE_ENVIRONMENT="$RUN_DIR/env.txt" JOBS_IM_LAN_CONNECTION_FILE=/do/not/inherit
  JOBS_IM_JOURNAL_DATABASE_URL=synthetic; WEB_RUNTIME="$RUN_DIR"; NGROK_SHARE_TOKEN=fixture-only
  cat > "$STATE/Bin/JobsIMd" <<'FAKE'
#!/bin/bash
printf '%s\n' "$JOBS_IM_LAN_CONNECTION_FILE" "$JOBS_IM_NGROK_CA_SHARE" "$NGROK_AUTHTOKEN" > "$FIXTURE_ENVIRONMENT"
exec sleep 10
FAKE
  chmod 700 "$STATE/Bin/JobsIMd"
  local_api_json() { [[ -f "$FIXTURE_ENVIRONMENT" ]]; }
  private_lan_addresses() { printf '192.168.50.77\twi-fi\n'; }
  LAN_CERT="$RUN_DIR/certificate"; SERVER_PID=''
  trap 'if [[ -n "$SERVER_PID" ]]; then kill "$SERVER_PID" 2>/dev/null || true; wait "$SERVER_PID" 2>/dev/null || true; fi' EXIT
  for route in lan quick server local; do
    DEPLOY_MODE=local; LOCAL_ACCESS="$route"; PUBLIC_HOST=127.0.0.1
    if [[ "$route" == server ]]; then DEPLOY_MODE=server; fi
    if [[ "$route" == lan || "$route" == quick ]]; then PUBLIC_HOST=192.168.50.77; fi
    # macOS Bash 3.2 rejects empty arrays under nounset; the target Linux shell is Bash 4+.
    if (( BASH_VERSINFO[0] < 4 )); then set +u; fi
    start_backend_for_url "https://$PUBLIC_HOST:9443"
    set -u
    if [[ "$route" == lan ]]; then
      grep -Fxq "$RUN_DIR/phone-connection.json" "$FIXTURE_ENVIRONMENT"
      grep -Fxq on-demand "$FIXTURE_ENVIRONMENT"
      grep -Fxq fixture-only "$FIXTURE_ENVIRONMENT"
      [[ ! -e "$RUN_DIR/phone-connection.json" ]]
      printf 'legacy LAN descriptor\n' > "$RUN_DIR/phone-connection.json"
    elif [[ "$route" == quick ]]; then
      grep -Fxq "$RUN_DIR/phone-connection.json" "$FIXTURE_ENVIRONMENT"
      [[ "$(cat "$RUN_DIR/phone-connection.json")" == 'legacy LAN descriptor' ]]
      [[ "$(tail -n 2 "$FIXTURE_ENVIRONMENT")" == '' ]]
    else
      [[ -z "$(cat "$FIXTURE_ENVIRONMENT")" ]]
    fi
    kill "$SERVER_PID"; wait "$SERVER_PID" 2>/dev/null || true; SERVER_PID=''
    rm -- "$FIXTURE_ENVIRONMENT"
  done
`],
['compile-elapsed-keeps-failure-code',String.raw`
  LOG_FILE="$WORK/timer-$CASE.log"; STAGE_TIMER_PID=''; STAGE_FIFO_DIR=''; code=0
  fast_start=$SECONDS
  run_deploy_stage '快速构建' "$WORK" /usr/bin/true
  (( SECONDS-fast_start < 5 ))
  run_deploy_stage '隔离构建' "$WORK" /bin/sh -c 'sleep 1; printf "out\n"; printf "err\n" >&2; exit 17' > "$WORK/stage.out" 2> "$WORK/stage.err" || code=$?
  [[ "$code" == 17 && -z "$STAGE_TIMER_PID$STAGE_FIFO_DIR" ]]
  terminal_notice
  [[ "$(wc -l < "$LOG_FILE" | tr -d ' ')" == 5 ]]
  [[ "$(grep -Fc '关闭此运行终端，服务将结束' "$LOG_FILE")" == 1 ]]
  grep -Fxq 'out' "$WORK/stage.out"
  grep -Fxq 'err' "$WORK/stage.err"
  grep -Fq '退出码 17' "$LOG_FILE"
  ! grep -q -e '已用' -e "$(printf '\033')" -e "$(printf '\r')" "$LOG_FILE" "$WORK/stage.out" "$WORK/stage.err"
`],
['disk-actual-byte-boundary',String.raw`
  mkdir "$WORK/budget-$CASE"
  available="$(/bin/df -Pk "$WORK/budget-$CASE" | awk 'NR==2{print $4}')"
  room=$((available*1024-4294967296))
  # System writes can move the real filesystem budget between the three df calls.
  margin=$((64*1024*1024))
  disk_budget_bytes "$WORK/budget-$CASE" "$((room-margin))" > "$WORK/disk-budget.out"
  grep -Eq '^磁盘门禁：实际可用=[0-9]+\.[0-9]{2} GB；保留=4\.29 GB；本步预算=[0-9]+\.[0-9]{2} GB$' "$WORK/disk-budget.out"
  disk_budget_bytes "$WORK/budget-$CASE" 0 | grep -Fq '本步预算=0.00 GB'
  if disk_budget_bytes "$WORK/budget-$CASE" "$((room+margin))"; then exit 91; fi
`],
['current-tool-versions-single-plain-table',String.raw`
  tools="$WORK/工具 目录-$CASE"
  TOOLS_ROOT="$tools/cache"; MACHINE_ARCH=arm64
  mkdir -p "$tools/selected" "$STATE/.Deployment" "$REPO/代码/项目代码/后端/Go"
  printf 'go 1.27.0\n' > "$REPO/代码/项目代码/后端/Go/go.mod"
  for tool in go fzf node nats-server pg_ctl pg_dump pg_restore selected/fzf; do touch "$tools/$tool"; chmod +x "$tools/$tool"; done
  export PATH="$tools:$PATH"
  record_resource() { :; }
  resolve_web_source() { printf '%s\n' "$WORK"; }
  timeout() { [[ "$1" == 30 && "$2" == npm ]]; }
  tool_healthy() { [[ -x "$2" ]]; }
  tool_version() {
    case "$1:$2" in
      go:*) printf '1.27.4\n' ;;
      fzf:*/selected/fzf) printf '0.75.0\n' ;;
      fzf:*) printf '0.74.0\n' ;;
      node:*) printf '26.2.0\n' ;;
      nats-server:*) printf '2.12.0\n' ;;
    esac
  }
  install_tool_row() { TOOL_RESULT="$tools/selected/fzf"; }
  find_tools() { PG_BIN="$tools"; }
  cat > "$tools/pg_ctl" <<'PG_FIXTURE'
#!/bin/bash
printf 'pg_ctl (PostgreSQL) %s\n' "$PG_DISPLAY_VERSION"
PG_FIXTURE
  run_deploy_stage() {
    if [[ "$1" == '编译工具版本解析器' ]]; then
      cat > "$RUN_DIR/versions" <<'VERSION_FIXTURE'
#!/bin/bash
case "$1" in
--tool)
  case "$2" in
    go)    version=1.27.4 ;;
    fzf)   version=0.75.0 ;;
    node)  version=26.2.0 ;;
    nats-server) version=2.12.0 ;;
    postgres) version=19.0 ;;
  esac
  printf '%s\tlinux\tarm64\t%s\tfile\tdigest\turl\tbinary\n' "$2" "$version"
  ;;
--compare) [[ "$2" != 0.74.0 ]] ;;
--module-report) exit 0 ;;
esac
VERSION_FIXTURE
      chmod +x "$RUN_DIR/versions"
    else
      shift 2
      "$@"
    fi
  }
  DEPLOY_MODE=local; LOCAL_ACCESS=local
  source "$REPO/部署/公共组件/依赖版本/postgres.sh"
  export PG_DISPLAY_VERSION=19.0
  prepare_current_tools > "$WORK/tool-table.out"
  [[ "$(grep -c '当前版本.*官方稳定目标' "$WORK/tool-table.out")" == 1 ]]
  grep -Eq '^┌─.*┐$' "$WORK/tool-table.out"
  grep -Eq '^└─.*┘$' "$WORK/tool-table.out"
  grep -Eq '^│ go +│ 1\.27\.4 +│ 1\.27\.4 +│ 1\.27\.4 +│' "$WORK/tool-table.out"
  ! grep -Eq '^│ fzf +│|^可执行文件｜fzf｜' "$WORK/tool-table.out"
  [[ "$FZF_BIN" == "$tools/selected/fzf" ]]
  grep -Fxq "可执行文件｜go｜$tools/go" "$WORK/tool-table.out"
  grep -Eq '^│ PostgreSQL +│ 19\.0 +│ 19\.0 +│ 19\.0 +│' "$WORK/tool-table.out"
  grep -Fq '本实例使用 PostgreSQL 19.x' "$WORK/tool-table.out"
  ! grep -q "$(printf '\033')" "$WORK/tool-table.out" "$LOG_FILE"
  PG_DISPLAY_VERSION=18.7
  if prepare_current_tools > "$WORK/tool-table-pg18.out" 2>&1; then exit 92; fi
  grep -Eq '^│ PostgreSQL +│ 18\.7 +│ 19\.0 +│ - +│' "$WORK/tool-table-pg18.out"
  grep -Fq '需要 PostgreSQL 19.x 配套工具' "$WORK/tool-table-pg18.out"
  mkdir -p "$STATE/MainDatabase" "$STATE/JournalDatabase"
  printf '18\n' > "$STATE/MainDatabase/PG_VERSION"
  printf '18\n' > "$STATE/JournalDatabase/PG_VERSION"
  prepare_current_tools > "$WORK/tool-table-legacy.out"
  grep -Eq '^│ PostgreSQL +│ 18\.7 +│ 19\.0 +│ 18\.7 +│' "$WORK/tool-table-legacy.out"
  grep -Fq '本实例使用 PostgreSQL 18.x' "$WORK/tool-table-legacy.out"
`],
['transfer-inline-ticks-keep-diagnostics-and-ignore-old-bytes',String.raw`
  # 模拟轮询超时，旧版 Bash 宿主也能核对真实渲染函数。
  read() {
    if [[ "$2" != -t ]]; then builtin read "$@"; return; fi
    tick=$((tick+1))
    if (( tick == 9 )); then return 1; fi
    if [[ "$kind" == module && "$tick" == 1 ]]; then
      line='后端依赖｜归档已缓存 2/3，下载中 15 字节，已用 0 秒'
      return 0
    fi
    if (( tick == 6 )); then line='write '; fi
    if (( tick == 7 )); then line='warning'; return 0; fi
    return 142
  }
  stat() { if (( tick <= 2 )); then echo '50:old'; else echo '10:new'; fi; }
  stty() { echo '24 100'; }
  for kind in transfer module; do
    tick=0
    if [[ "$kind" == transfer ]]; then
      render_deploy_stage "$SECONDS" "$$" partial 100 '50:old' > "$WORK/captured" 2> "$WORK/ticks"
      grep -Fq '下载 10%' "$WORK/ticks"
      ! grep -Fq '下载 50%' "$WORK/ticks"
    else
      STAGE_LABEL='永久更新后端依赖'
      render_deploy_stage "$SECONDS" "$$" > "$WORK/captured" 2> "$WORK/ticks"
      grep -Fq '已缓存 2/3，下载中 15 字节' "$WORK/ticks"
    fi
    [[ "$(cat "$WORK/captured")" == 'write warning' ]]
    [[ "$(tr '\r' '\n' < "$WORK/ticks" | awk '/已用/{printf "%s", $NF}' | cut -c1-4)" == '|/-\' ]]
  done
`],
['archive-write-failure-does-not-retry',String.raw`
  TOOLS_ROOT="$WORK/write-$CASE"; MACHINE_ARCH=arm64
  disk_budget_bytes() { return 0; }
  curl() {
    case " $* " in *" --head "*) printf 'HTTP/2 200\r\nContent-Length: 4096\r\n'; return 0;; esac
    printf 'curl: (56) Failure writing output to destination\n' >&2
    return 56
  }
  sleep() { touch "$TOOLS_ROOT/retried"; return 87; }
  code=0
  install_tool_row "$(printf 'fzf\tlinux\tarm64\t1.2.3\tfzf\t%064d\thttps://example.invalid/fzf\tbinary' 0)" || code=$?
  [[ "$code" == 56 && ! -e "$TOOLS_ROOT/retried" ]]
`],
];

const menuToolFixture = String.raw`
  JOBS_IM_TOOLS_ROOT="$WORK/tools-$CASE"
  JOBS_IM_FZF_BIN="$WORK/fzf-$CASE"
  linux_platform_check() { :; }
  tool_healthy() { [[ -f "$2" ]]; }
  bootstrap_tool() {
    mkdir "$TOOLS_ROOT"
    TOOL_RESULT="$TOOLS_ROOT/fzf"
    : > "$TOOL_RESULT"
  }
  run_instance() { : > "$WORK/run-$CASE"; }
  undeploy_instance() { : > "$WORK/undeploy-$CASE"; }
`;
for (const action of ['run', 'undeploy']) {
  cases.push(['missing-fzf-requires-consent-' + action, menuToolFixture + '\nACTION=' + action + String.raw`
    YES=0
    code=0
    dispatch_action </dev/null || code=$?
    [[ "$code" == 2 && ! -e "$JOBS_IM_TOOLS_ROOT" && ! -e "$WORK/$ACTION-$CASE" ]]
  `]);
  cases.push(['missing-fzf-with-yes-' + action, menuToolFixture + '\nACTION=' + action + String.raw`
    dispatch_action </dev/null
    [[ -f "$JOBS_IM_TOOLS_ROOT/fzf" && -f "$WORK/$ACTION-$CASE" ]]
  `]);
  cases.push(['healthy-fzf-no-bootstrap-' + action, menuToolFixture + '\nACTION=' + action + String.raw`
    YES=0
    : > "$JOBS_IM_FZF_BIN"
    dispatch_action </dev/null
    [[ ! -e "$JOBS_IM_TOOLS_ROOT" && -f "$WORK/$ACTION-$CASE" ]]
  `]);
}
cases.push(['missing-fzf-main-menu-confirmed-once', menuToolFixture + String.raw`
  show_script_intro() { :; }
  initialize() { :; }
  parse_arguments() { YES=0; ACTION=menu; }
  install_cleanup_hooks() { :; }
  confirm_enter() {
    [[ ! -e "$WORK/confirm-$CASE" ]] || return 51
    : > "$WORK/confirm-$CASE"
  }
  main
  [[ -f "$WORK/confirm-$CASE" && -f "$JOBS_IM_TOOLS_ROOT/fzf" && -f "$WORK/run-$CASE" ]]
`]);
cases.push(['missing-fzf-main-menu-cancelled', menuToolFixture + String.raw`
  show_script_intro() { :; }
  initialize() { :; }
  parse_arguments() { YES=0; ACTION=menu; }
  install_cleanup_hooks() { :; }
  confirm_enter() { return 130; }
  code=0
  main || code=$?
  [[ "$code" == 130 && ! -e "$JOBS_IM_TOOLS_ROOT" && ! -e "$WORK/run-$CASE" ]]
`]);
const backupFixture=String.raw`
fresh
PG_BIN="$WORK/pg-$CASE"; mkdir "$PG_BIN"
printf '#!/bin/bash\nfor arg in "$@"; do case "$arg" in --file=*) dest="$(printf %%s "$arg" | cut -c8-)"; printf synthetic-dump > "$dest" ;; esac; done\n' > "$PG_BIN/pg_dump"
printf '#!/bin/bash\nprintf synthetic-list\\n\n' > "$PG_BIN/pg_restore"
chmod 700 "$PG_BIN/pg_dump" "$PG_BIN/pg_restore"
mkdir -p "$RECOVERY"; printf synthetic-key > "$RECOVERY/key.pem"; printf synthetic-cert > "$RECOVERY/cert.pem"
prepare_clusters() { :; }; find_management_tools() { :; }; assert_owner() { :; }; confirm_action() { :; }; apply_owner_relocation() { :; }
OPENSSL="$WORK/openssl-marker-$CASE"; printf '#!/bin/bash\nprintf called > "$MARKER"\nexit 90\n' > "$OPENSSL"; chmod 700 "$OPENSSL"; export MARKER="$WORK/cms-called-$CASE"
ACTION=backup; NO_BACKUP=0
`;
for(const[stage,injection,expected]of[
 ['manifest','write_nats_backup_manifest() { return 55; };',55],
 ['dump',`printf '#!/bin/bash\\nexit 61\\n' > "$PG_BIN/pg_dump";`,61],
 ['restore-list',`printf '#!/bin/bash\\nexit 62\\n' > "$PG_BIN/pg_restore";`,62],
 ['stop-go','stop_backend() { return 63; };',63],
 ['stop-broker','stop_nats() { return 64; };',64],
 ['prepare-pg','prepare_clusters() { return 65; };',65],
 ['manifest-empty','write_nats_backup_manifest() { :; };',2],
])cases.push(['conditional-dispatch-backup-'+stage,backupFixture+'\n'+injection+`\nif dispatch_action; then code=0; else code=$?; fi; [[ "$code" == ${expected} && ! -e "$MARKER" && -f "$STATE/MainDatabase/data" ]]`]);
if(fs.existsSync(openssl)){
 const actualBackup=backupFixture+'\nOPENSSL='+quote(openssl)+'\nrm -- "$RECOVERY/key.pem" "$RECOVERY/cert.pem"\n';
 cases.push(['logical-eight-dumps-cms-roundtrip',actualBackup+String.raw`
if dispatch_action; then code=0; else code=$?; fi
[[ "$code" == 0 && -f "$STATE/MainDatabase/data" ]]
file="$(find "$BACKUPS" -type f -name '*.cms' | head -1)"; [[ -n "$file" ]]
[[ "$(grep -Ec '^\./[^/]+\.dump$' "$file.manifest")" == 8 ]]
grep -Fx ./broker-manifest.txt "$file.manifest"
`]);
 for(const stage of ['tar','encrypt','decrypt','decrypted-dump']){
  let injection=stage==='tar'?'tar() { return 66; };':stage==='decrypted-dump'?String.raw`printf '#!/bin/bash\ncase "$*" in *.verify-logical-*) exit 69 ;; esac\nprintf list\n' > "$PG_BIN/pg_restore";`:String.raw`REAL_OPENSSL="$OPENSSL"; OPENSSL=openssl_injected; openssl_injected() { if [[ "$1" == cms && "$2" == -STAGE ]]; then return 67; fi; "$REAL_OPENSSL" "$@"; };`.replace('-STAGE','-'+stage);
  cases.push(['conditional-cms-'+stage,actualBackup+'\n'+injection+String.raw`
if dispatch_action; then code=0; else code=$?; fi
[[ "$code" != 0 && -f "$STATE/MainDatabase/data" && -f "$STATE/Application/media" ]]
[[ "$(find "$BACKUPS" -type f -name '*.sha256' | wc -l | tr -d ' ')" == 0 ]]
`]);
 }
}
const accessFixture=String.raw`
fresh
DEPLOY_MODE=local; LOCAL_ACCESS=quick; PUBLIC_HOST=192.168.50.7; PUBLIC_URL=https://old.trycloudflare.com
RUN_DIR="$STATE/Sessions/current"; mkdir "$RUN_DIR"; TRACE="$WORK/access-$CASE.trace"; : > "$TRACE"
printf '{"url":"https://old.trycloudflare.com"}\n' > "$STATE/connection.json"
printf '{"url":"https://192.168.50.7:9443"}\n' > "$RUN_DIR/phone-connection.json"
expire_access_qr() { printf 'expire\n' >> "$TRACE"; }; stop_tunnel() { printf 'stop-tunnel\n' >> "$TRACE"; }; stop_backend() { printf 'stop-go\n' >> "$TRACE"; }
start_backend_for_url() { [[ "$1" == https://192.168.50.7:9443 ]] || return 88; printf 'start-local\n' >> "$TRACE"; }
write_connection() { printf '{"url":"%s"}\n' "$PUBLIC_URL" > "$STATE/connection.json"; }; prepare_access_qr() { printf 'local-qr\n' >> "$TRACE"; }
stop_parent_guardian() { :; }; start_parent_guardian() { printf 'guardian\n' >> "$TRACE"; }
stop_nats() { return 89; }; stop_clusters() { return 89; }
local_api_json() {
    if [[ "$1" == /website/*.js ]]; then printf '200 application/javascript'
    elif [[ "$1" != /api/health ]]; then printf 200; fi
}
`;
cases.push(['cloudflare-accepts-the-alternate-tcp-edge',String.raw`
NC=fixture_nc
timeout(){ [[ "$*" == *'region2.v2.argotunnel.com 7844' ]]; }
curl(){ [[ "$*" == *'https://api.trycloudflare.com/' ]]; }
cloudflare_network_ready
timeout(){ return 66; }
if cloudflare_network_ready; then exit 67; fi
`]);
cases.push(['cloudflare-installs-missing-upgrades-explicit-and-preserves-healthy-fallback',String.raw`
fresh; RUN_DIR="$STATE/Sessions/tool-test"; mkdir "$RUN_DIR"
MACHINE_ARCH=amd64; TOOLS_ROOT="$WORK/tools"; VERSION_TOOL=fixture_resolver; code=0
JOBS_IM_CLOUDFLARED_BIN=''; CLOUDFLARED_BIN=''; JOBS_IM_CLOUDFLARED=''
old="$WORK/old-cloudflared"; new="$WORK/new-cloudflared"; marker="$RUN_DIR/installs"
printf '%s\n' preserved > "$old"
tool_healthy(){ [[ "$2" == "$old" || "$2" == "$new" ]]; }
tool_version(){ if [[ "$2" == "$old" ]]; then printf '2026.10.1\n'; else printf '2026.12.0\n'; fi; }
fixture_resolver(){
    if [[ "$1" == --compare ]]; then [[ "$2" == 2026.12.0 || "$2" == "$4" ]]; return; fi
    printf 'cloudflared\tlinux\tamd64\t2026.12.0\tasset\tfixture\tfixture\tbinary\n'
}
install_tool_row(){ printf 'install\n' >> "$marker"; TOOL_RESULT="$new"; }
prepare_quick_tool
[[ "$CLOUDFLARED_BIN" == "$new" && "$(wc -l < "$marker" | tr -d ' ')" == 1 ]]
prepare_quick_tool
[[ "$(wc -l < "$marker" | tr -d ' ')" == 1 ]]
JOBS_IM_CLOUDFLARED_BIN="$old"
prepare_quick_tool
[[ "$CLOUDFLARED_BIN" == "$new" && "$(wc -l < "$marker" | tr -d ' ')" == 2 && "$(cat "$old")" == preserved ]]
install_tool_row(){ return 75; }
prepare_quick_tool
[[ "$CLOUDFLARED_BIN" == "$old" && "$(cat "$old")" == preserved ]]
JOBS_IM_CLOUDFLARED_BIN=''; CLOUDFLARED_BIN=''
if prepare_quick_tool; then exit 73; fi
`]);
cases.push(['quick-waits-for-registration-and-retries-dns-and-edge',accessFixture+String.raw`
LOCAL_ACCESS=lan; PUBLIC_URL=https://192.168.50.7:9443
CLOUDFLARED_BIN="$WORK/connector-$CASE"
export FIXTURE_QUICK_BACKEND="$RUN_DIR/quick-backend"
cat > "$CLOUDFLARED_BIN" <<'CLOUDFLARED'
#!/bin/bash
printf 'https://fixture.trycloudflare.com\n'
while [[ ! -f "$FIXTURE_QUICK_BACKEND" ]]; do sleep 0.02; done
sleep 0.1
printf 'INF Registered tunnel connection connIndex=0\n'
while :; do sleep 0.1; done
CLOUDFLARED
chmod 700 "$CLOUDFLARED_BIN"
TUNNEL_PID=''
trap 'if [[ -n "$TUNNEL_PID" ]]; then kill "$TUNNEL_PID" 2>/dev/null || true; wait "$TUNNEL_PID" 2>/dev/null || true; fi' EXIT
start_backend_for_url() {
    [[ "$LOCAL_ACCESS" == quick && "$1" == https://fixture.trycloudflare.com ]] || return 81
    : > "$FIXTURE_QUICK_BACKEND"
}
local_api_json() { printf '%s\n' '{"deploymentId":"fixture"}'; }
sleep() { if [[ "$1" == 2 ]]; then SECONDS=$(( SECONDS + 2 )); else command sleep "$1"; fi; }
public_origin_curl() {
    grep -Fq 'Registered tunnel connection' "$RUN_DIR/tunnel.log" || return 82
    local response='' counter
    while (( $# > 1 )); do if [[ "$1" == --output ]]; then response="$2"; shift; fi; shift; done
    printf '%s\n' "$1" >> "$TRACE"
    case "$1" in
        */api/health)
            counter="$(grep -c '/api/health$' "$TRACE")"
            case "$counter" in
                1) printf 'could not resolve\n' >&2; return 6 ;;
                2) printf 503; return 0 ;;
            esac
            printf '{"status":"ok"}\n' > "$response" ;;
        */api/bootstrap) printf '{"deploymentId":"fixture"}\n' > "$response" ;;
        *) return 83 ;;
    esac
    printf 200
}
start_quick_tunnel
[[ "$(grep -c '/api/health$' "$TRACE")" == 3 && "$(grep -c '/api/bootstrap$' "$TRACE")" == 1 ]]
grep -Fq 'DNS 解析失败，curl 6' "$RUN_DIR/quick-probe.log"
grep -Fq 'HTTP 503' "$RUN_DIR/quick-probe.log"
`]);
cases.push(['quick-probe-bounds-retries-and-rejects-tls-errors',accessFixture+String.raw`
tunnel_matches(){ return 0; }
local_api_json() { printf '%s\n' '{"deploymentId":"fixture"}'; }
sleep(){ SECONDS=$(( SECONDS + $1 )); }
code=0; mode=dns
public_origin_curl() {
    while (( $# > 1 )); do
        if [[ "$1" == --max-time ]]; then printf '%s\n' "$2" >> "$TRACE"; shift; fi
        shift
    done
    if [[ "$mode" == tls ]]; then return 60; fi
    return 6
}
SECONDS=0
verify_public_origin "$PUBLIC_URL" 5 || code=$?
[[ "$code" == 124 && "$(cat "$TRACE")" == "$(printf '5\n3\n1')" ]]
grep -Fq 'DNS 解析失败，curl 6' "$RUN_DIR/quick-probe.log"
: > "$TRACE"; code=0; mode=tls; SECONDS=0
verify_public_origin "$PUBLIC_URL" 5 || code=$?
[[ "$code" == 60 && "$(cat "$TRACE")" == 5 ]]
`]);
cases.push(['quick-failure-keeps-local',accessFixture+String.raw`
LOCAL_ACCESS=lan; PUBLIC_URL=https://192.168.50.7:9443
confirm_enter(){ return 0; }; prepare_quick_tool(){ return 0; }
cloudflare_network_ready(){ print 'fixture network not ready'; return 72; }
start_quick_tunnel(){ printf 'unexpected launch\n' >> "$TRACE"; return 71; }
attempt_quick_access
[[ ! -s "$TRACE" && "$PUBLIC_URL" == https://192.168.50.7:9443 ]]
grep -Fxq 'fixture network not ready' "$RUN_DIR/quick-preflight.log"
cloudflare_network_ready(){ return 0; }
start_quick_tunnel() { PUBLIC_URL=https://failed.trycloudflare.com; return 71; }
attempt_quick_access
[[ "$LOCAL_ACCESS" == lan && "$PUBLIC_URL" == https://192.168.50.7:9443 && -f "$STATE/JournalDatabase/data" ]]
grep -F 'https://192.168.50.7:9443' "$STATE/connection.json"; ! grep -F trycloudflare "$STATE/connection.json"
grep -Fx start-local "$TRACE"; grep -Fx local-qr "$TRACE"
: > "$TRACE"
start_quick_tunnel(){ LOCAL_ACCESS=quick; PUBLIC_URL=https://unverified.trycloudflare.com; return 0; }
show_im_web_entries(){ [[ "$LOCAL_ACCESS" == lan ]]; }
write_connection(){ [[ "$LOCAL_ACCESS" == lan ]] || { printf 'unverified descriptor\n' >> "$TRACE"; return 74; }; printf '{"url":"%s"}\n' "$PUBLIC_URL" > "$STATE/connection.json"; }
attempt_quick_access
[[ "$LOCAL_ACCESS" == lan && "$PUBLIC_URL" == https://192.168.50.7:9443 ]]
! grep -Fq 'unverified descriptor' "$TRACE"
: > "$TRACE"
show_im_web_entries(){ return 0; }
start_quick_tunnel(){ LOCAL_ACCESS=quick; PUBLIC_URL=https://unpublished.trycloudflare.com; return 0; }
write_connection(){ [[ "$LOCAL_ACCESS" == lan ]] || return 73; printf '{"url":"%s"}\n' "$PUBLIC_URL" > "$STATE/connection.json"; }
attempt_quick_access
[[ "$LOCAL_ACCESS" == lan && "$PUBLIC_URL" == https://192.168.50.7:9443 ]]
grep -Fx start-local "$TRACE"; grep -Fx local-qr "$TRACE"
`]);
cases.push(['quick-late-exit-monitor-still-has-stop-menu',accessFixture+String.raw`
tunnel_matches() { return 1; }; process_matches() { return 0; }
printf 'share-ca-v1\n' > "$RUN_DIR/phone-ca-ngrok-request"
printf 'https://old-cert-share.example.test/ca.crt\n' > "$RUN_DIR/phone-ca-ngrok-url"
printf stop > "$RUN_DIR/menu-request"
monitor_instance
[[ "$LOCAL_ACCESS" == lan && "$PUBLIC_URL" == https://192.168.50.7:9443 && ! -e "$RUN_DIR/menu-request" ]]
grep -Fq 'https://192.168.50.7:9443' "$RUN_DIR/phone-connection.json"
[[ ! -e "$RUN_DIR/phone-ca-ngrok-request" && ! -e "$RUN_DIR/phone-ca-ngrok-url" ]]
grep -Fx guardian "$TRACE"
`]);
cases.push(['quick-timeout-wait-reuses-tunnel-and-reissue-stops-it',accessFixture+String.raw`
LOCAL_ACCESS=lan; PUBLIC_URL=https://192.168.50.7:9443
launches=0; choices="$RUN_DIR/choices"
printf 'wait\nretry\n' > "$choices"
confirm_enter(){ return 0; }; prepare_quick_tool(){ return 0; }; cloudflare_network_ready(){ return 0; }
stop_tunnel(){ printf 'stop %s\n' "$PUBLIC_URL" >> "$TRACE"; }
start_quick_tunnel(){
    launches=$(( launches + 1 ))
    PUBLIC_URL="https://fixture-$launches.trycloudflare.com"; LOCAL_ACCESS=quick
    printf 'start %s\n' "$PUBLIC_URL" >> "$TRACE"
    (( launches > 1 )) || return 124
}
select_quick_timeout_action(){
    local selected
    selected="$(head -n 1 "$choices")"; tail -n +2 "$choices" > "$choices.next"; mv "$choices.next" "$choices"
    printf '%s\n' "$selected"
}
verify_public_origin(){
    [[ "$1" == https://fixture-1.trycloudflare.com && "$2" -ge "$((SECONDS + 59))" ]] || return 2
    printf 'wait %s\n' "$1" >> "$TRACE"
    return 124
}
show_im_web_entries(){ [[ "$LOCAL_ACCESS" == quick ]]; }
attempt_quick_access
[[ "$PUBLIC_URL" == https://fixture-2.trycloudflare.com && "$LOCAL_ACCESS" == quick && "$launches" == 2 ]]
[[ "$(head -n 6 "$TRACE")" == "$(printf 'expire\nstop https://192.168.50.7:9443\nstart https://fixture-1.trycloudflare.com\nwait https://fixture-1.trycloudflare.com\nstop https://fixture-1.trycloudflare.com\nstart https://fixture-2.trycloudflare.com')" ]]
`]);
cases.push(['debug-admin-credentials-only-in-local-debug-console',accessFixture+String.raw`
DEPLOY_MODE=server
LOG_FILE="$RUN_DIR/private-deployment.log"; : > "$LOG_FILE"
deployment_admin_receipt() {
  printf invoked > "$RUN_DIR/admin-call"
  printf '%s\n' '{"status":"ready","username":"fixture-admin","password":"FiXr57"}'
}
show_debug_admin_credentials > "$RUN_DIR/operator.txt"
[[ ! -s "$LOG_FILE" && ! -s "$RUN_DIR/operator.txt" && ! -f "$RUN_DIR/admin-call" ]]
DEPLOY_MODE=local; LOCAL_ACCESS=quick
show_debug_admin_credentials > "$RUN_DIR/tunnel-output.txt"
[[ -f "$RUN_DIR/admin-call" && ! -s "$RUN_DIR/tunnel-output.txt" ]]
LOCAL_ACCESS=lan
show_debug_admin_credentials > "$RUN_DIR/redirected-output.txt"
[[ ! -s "$RUN_DIR/redirected-output.txt" ]]
debug_admin_console(){ return 0; }
LOCAL_ACCESS=quick
{
    show_debug_admin_credentials
    show_debug_admin_credentials
} > "$RUN_DIR/console-fixture.txt"
[[ "$(cat "$RUN_DIR/console-fixture.txt")" == $'管理员账户：fixture-admin\n管理员密码：FiXr57' ]]
[[ ! -s "$LOG_FILE" ]]
`]);
cases.push(['production-admin-setup-link-separated-from-debug-prefill',accessFixture+String.raw`
LOG_FILE="$RUN_DIR/private-deployment.log"; : > "$LOG_FILE"
DISPLAY=:1; SSH_CONNECTION=''; TRUSTED=1
tuple='abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQ'
xdg-open(){ printf '%s\n' "$1" >> "$RUN_DIR/opened"; }
website_passes_desktop_https(){ [[ "$TRUSTED" == 1 ]]; }
production_admin_receipt(){
  printf 'production\n' >> "$TRACE"
  printf '{"setupToken":"%s"}\n' "$tuple"
}
deployment_admin_receipt(){
  [[ "$1" == "$PUBLIC_URL" && "$2" == verify ]] || return 89
  printf 'debug-prefill\n' >> "$TRACE"
  printf '{"prefillToken":"%s"}\n' "$tuple"
}
DEPLOY_MODE=server
open_im_web_entry /admin/
open_im_web_entry /admin/
[[ "$(grep -cFx "$PUBLIC_URL/admin/#jobsim-setup=$tuple" "$RUN_DIR/opened")" == 2 ]]
[[ "$(grep -cFx production "$TRACE")" == 1 ]]
PRODUCTION_ADMIN_CACHE_UNTIL=0
open_im_web_entry /admin/
[[ "$(grep -cFx production "$TRACE")" == 2 ]]
DEPLOY_MODE=local
open_im_web_entry /admin/
grep -Fxq "$PUBLIC_URL/admin/#jobsim-admin=$tuple" "$RUN_DIR/opened"
tuple='abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPU'
open_im_web_entry /admin/
grep -Fxq "$PUBLIC_URL/admin/#jobsim-admin=$tuple" "$RUN_DIR/opened"
TRUSTED=0
open_im_web_entry /admin/
[[ "$(tail -1 "$RUN_DIR/opened")" == "$PUBLIC_URL/admin/" ]]
[[ "$(grep -cFx debug-prefill "$TRACE")" == 2 ]]
if grep -Eq 'jobsim-admin=|jobsim-setup=' "$LOG_FILE"; then exit 82; fi
`]);
cases.push(['one-final-report-before-browser-confirmation',accessFixture+String.raw`
LOG_FILE="$RUN_DIR/operation.log"; : > "$LOG_FILE"
DEPLOY_MODE=local; LOCAL_ACCESS=lan; QUICK_REQUESTED=0
PUBLIC_HOST=192.168.50.7; HTTPS_PORT=9443
PUBLIC_URL=https://192.168.50.7:9443
public_network_summary(){ printf '%s' '203.0.113.8（云南·昆明）'; }
ip(){ printf '2: eth0 inet 192.168.50.7/24 scope global eth0\n'; }
cert(){ printf 'sha256 Fingerprint=AA:BB\n'; }; OPENSSL=cert
: > "$RUN_DIR/phone-connection.json"
local_api_json(){ :; }
QR_DIR="$RUN_DIR/AccessQR"; mkdir "$QR_DIR"
prepare_access_qr() {
    QR_PAGE="$QR_DIR/index.html"
    : > "$QR_PAGE"
}
show_debug_admin_credentials(){ printf 'fixture-debug-admin\n'; }
open_im_web_entry(){ printf 'browser:%s\n' "$1"; }
print_deployment_summary 00000000-0000-4000-8000-000000000001 > "$RUN_DIR/summary"
[[ "$(grep -c '部署结果' "$RUN_DIR/summary")" == 1 ]]
grep -Fq '203.0.113.8（云南·昆明）' "$RUN_DIR/summary"
grep -Fq '部署模式：调试模式' "$RUN_DIR/summary"
grep -Fq 'CA SHA256：AA:BB' "$RUN_DIR/summary"
grep -Fq '前端构建收据：' "$RUN_DIR/summary"
grep -Fq '公开 CA 证书下载：https://192.168.50.7:9443/api/deployment/ca.crt' "$RUN_DIR/summary"
[[ "$(grep -E '^https://192\.168\.50\.7:9443(/website/|/admin/|/)$|^matrix-|^fixture-debug-admin$' "$RUN_DIR/summary")" == \
    $'https://192.168.50.7:9443/website/\nhttps://192.168.50.7:9443/admin/\nfixture-debug-admin\nhttps://192.168.50.7:9443/' ]]
[[ "$(grep -cFx "网页二维码：$QR_PAGE" "$RUN_DIR/summary")" == 1 ]]
[[ "$(grep -cFx 'https://192.168.50.7:9443/website/' "$RUN_DIR/summary")" == 1 ]]
for site in JobsIMKits JobsMobileDB; do
    [[ "$(grep -cFx "$site 官网：$PUBLIC_URL/website/$site/" "$RUN_DIR/summary")" == 1 ]]
done
[[ "$(grep -cF 'https://192.168.50.7:9443/admin/' "$RUN_DIR/summary")" == 1 ]]
! grep -Fq 'JobsIM HTTPS 网关：' "$RUN_DIR/summary"
prepare_access_qr(){ QR_PAGE=''; }
print_summary_web_entries > "$RUN_DIR/no-codes"
[[ "$(grep '^https://' "$RUN_DIR/no-codes")" == \
    $'https://192.168.50.7:9443/website/\nhttps://192.168.50.7:9443/admin/\nhttps://192.168.50.7:9443/' ]]
! grep -q '^matrix-' "$RUN_DIR/no-codes"
! grep -q browser: "$RUN_DIR/summary"
wait_to_open_deployed_pages <<< $'非空\n' > "$RUN_DIR/start"
[[ "$(grep '^browser:' "$RUN_DIR/start")" == $'browser:/website/\nbrowser:/admin/' ]]
`]);
cases.push(['access-qr-uses-the-exact-verified-page-urls',String.raw`
fresh
RUN_DIR="$STATE/Sessions/current"; mkdir "$RUN_DIR"
LOG_FILE="$RUN_DIR/operation.log"; : > "$LOG_FILE"
DEPLOY_MODE=local; LOCAL_ACCESS=lan
QR_BINARY="$RUN_DIR/fixture-qr"; QR_DIR=''; QR_PAGE=''
export QR_ARGS="$RUN_DIR/qr-arguments"
cat > "$QR_BINARY" <<'QR'
#!/bin/bash
printf '%s\n' "$@" > "$QR_ARGS"
if [[ "$1" == --expire ]]; then printf 'expired\n' > "$3/index.html"; exit; fi
mkdir -p "$2"
printf 'fixture image page\n' > "$2/index.html"
touch "$2"/{01,02,03}.{png,svg}
printf 'fixture-only diagnostics\n'
QR
chmod u+x "$QR_BINARY"
xdg-open() { printf '%s\n' "$1" >> "$RUN_DIR/opened-files"; }
unset DISPLAY WAYLAND_DISPLAY SSH_CONNECTION
previous=''
for PUBLIC_URL in 'https://192.0.2.15:19443' 'https://fixture.trycloudflare.com'; do
    prepare_access_qr > "$RUN_DIR/output"
    [[ -f "$QR_PAGE" && ! -s "$RUN_DIR/output" ]]
    grep -Fxq '用户端|'"$PUBLIC_URL/" "$QR_ARGS"
    grep -Fxq '后端管理|'"$PUBLIC_URL/admin/" "$QR_ARGS"
    grep -Fxq '项目官网|'"$PUBLIC_URL/website/" "$QR_ARGS"
    grep -Fxq -- '--matrix-only' "$QR_ARGS"
    ! grep -q '^--terminal-' "$QR_ARGS"
    [[ "$(grep -E '^(项目官网|后端管理|用户端)\|' "$QR_ARGS")" == \
        "$(printf '%s\n' "项目官网|$PUBLIC_URL/website/" "后端管理|$PUBLIC_URL/admin/" "用户端|$PUBLIC_URL/")" ]]
    if [[ -n "$previous" ]]; then [[ "$QR_PAGE" != "$previous" ]]; fi
    previous="$QR_PAGE"
    old_dir="$QR_DIR"
    open_access_qr_page > "$RUN_DIR/headless"
    grep -Fq '无桌面浏览器' "$RUN_DIR/headless"
    DISPLAY=:fixture open_access_qr_page > "$RUN_DIR/desktop"
    [[ "$(tail -n1 "$RUN_DIR/opened-files")" == "$QR_PAGE" && ! -s "$RUN_DIR/desktop" ]]
    touch "$QR_DIR/other-file"
    expire_access_qr
    [[ "$(cat "$previous")" == expired && ! -e "$old_dir/01.png" && -e "$old_dir/other-file" ]]
done
`]);
cases.push(['mobile-resend-android-harmony-selects-one-device',accessFixture+String.raw`
LOG_FILE="$RUN_DIR/operation.log"; : > "$LOG_FILE"
DEPLOY_MODE=local
mkdir -p "$STATE/TLS"; printf 'fixture-CA\n' > "$STATE/TLS/ca.crt"
printf 'fixture-connection\n' > "$RUN_DIR/phone-connection.json"
adb(){
  if [[ "$1" == devices ]]; then printf 'List of devices attached\nandroid-fixture\tdevice\nunauthorized\tunauthorized\n'; else printf 'adb %s\n' "$*" >> "$TRACE"; fi
}
hdc(){
  if [[ "$1" == list ]]; then printf 'harmony-fixture\n'; else printf 'hdc %s\n' "$*" >> "$TRACE"; fi
}
resend_mobile_debug_files
grep -Fq 'adb -s android-fixture push ' "$TRACE"
grep -Fq '/sdcard/Download/JobsIM-connection.json' "$TRACE"
grep -Fq 'hdc -t harmony-fixture file send ' "$TRACE"
grep -Fq '/storage/media/100/local/files/Docs/JobsIM-ca.crt' "$TRACE"
[[ "$(wc -l < "$TRACE" | tr -d ' ')" == 4 ]]
`]);
cases.push(['local-mode-monitor-does-not-demand-tunnel',accessFixture+String.raw`
LOCAL_ACCESS=local; tunnel_matches() { return 79; }; process_matches() { return 0; }
printf stop > "$RUN_DIR/menu-request"; monitor_instance; [[ ! -s "$TRACE" ]]
`]);
const cliWindow = String.raw`
  REPO="$WORK/CLI 中文 ' (项目) "'$(literal)'
  STATE="$REPO/实例"
  RUN_DIR="$STATE/运行-$CASE"
  GO_TOOL="$REPO/模拟 go"
  FZF_BIN="$REPO/菜单 fzf"
  LOG_FILE="$RUN_DIR/operation.log"
  source="$REPO/代码/项目代码/项目代码/CLI"
  mkdir -p "$source/cmd/jobsim" "$RUN_DIR"
  : > "$source/go.mod"
  : > "$source/cmd/jobsim/main.go"
  : > "$LOG_FILE"
  DEPLOY_MODE=local; LOCAL_ACCESS=lan; PUBLIC_URL=https://192.168.50.7:9443
  unset SSH_CONNECTION SSH_TTY WAYLAND_DISPLAY
  export DISPLAY=:fixture PATH="$REPO:$PATH" TRACE="$RUN_DIR" JOBS_IM_DATABASE_URL=private-fixture
  cat > "$GO_TOOL" <<'GO'
#!/bin/bash
[[ "$1" == build && "$4" == -o && "$6" == ./cmd/jobsim && "$GOWORK" == off && "$GOTOOLCHAIN" == local ]] || exit 31
echo 'fixture compiler'
if [[ "$SESSION" == broken ]]; then echo incomplete > "$5"; exit 47; fi
printf '%s\n' "$5" >> "$TRACE/builds"
# 两个构建都开始后才允许完成，避免依赖机器启动快慢。
for (( attempt=0; attempt<80; attempt++ )); do
    [[ "$(wc -l < "$TRACE/builds")" -ge 2 ]] && break
    sleep 0.05
done
cat > "$5" <<'CLIENT'
#!/bin/bash
[[ -t 0 && -t 1 && -t 2 ]] || exit 32
printf 'JobsIM 实例 fixture\n交互菜单 '
printf '%s\n' "$@" > "$TRACE/$SESSION.args"
CLIENT
chmod 700 "$5"
GO
  cat > "$REPO/gnome-terminal" <<'WINDOW'
#!/bin/bash
[[ $# == 4 && "$1" == --window && "$2" == -- && "$3" == /bin/bash ]] || exit 33
[[ ! -t 0 && ! -t 1 && ! -t 2 && -z "$JOBS_IM_DATABASE_URL" ]] || exit 34
printf 'launcher\n'; printf 'launcher stderr\n' >&2
echo "$4" >> "$TRACE/windows"
[[ "$SESSION" != failed ]] || exit 35
printf '\n' | python3 -c 'import os, pty, sys
sys.exit(os.waitstatus_to_exitcode(pty.spawn(sys.argv[1:])))' "$3" "$4" > "$TRACE/$SESSION.pty" 2>&1
WINDOW
  chmod 700 "$REPO/gnome-terminal" "$GO_TOOL"
  cp "$GO_TOOL" "$FZF_BIN"
`;
for (const reason of ['headless', 'ssh', 'failed']) {
  cases.push(['cli-window-' + reason, cliWindow + '\nexport SESSION=' + reason + String.raw`
    case "$SESSION" in
      headless) unset DISPLAY ;;
      ssh) export SSH_CONNECTION=fixture ;;
      failed) sleep() { /bin/sleep 0.01; } ;;
    esac
    if open_deployed_cli > "$RUN_DIR/output" 2>&1; then exit 36; fi
    [[ ! -e "$RUN_DIR/builds" && ! -s "$LOG_FILE" ]]
    if [[ "$SESSION" == failed ]]; then [[ -s "$RUN_DIR/windows" ]]; else [[ ! -e "$RUN_DIR/windows" ]]; fi
    set -- "$RUN_DIR"/cli-*
    [[ $# == 1 && -f "$1" && "$(stat -c %a -- "$1")" == 600 ]]
    grep -Fq "$(export LC_ALL=C; printf '/bin/bash %q' "$1")" "$RUN_DIR/output"
    if grep -Eq 'private-fixture|launcher|交互菜单|fixture compiler' "$RUN_DIR/output" "$1"; then exit 38; fi
    if /bin/bash "$1" </dev/null > "$RUN_DIR/rejected" 2>&1; then exit 37; fi
    [[ -f "$1" && ! -e "$RUN_DIR/builds" ]]
  `]);
}
const cliTest = 'cli-window-independent-pty';
if (spawnSync('python3', ['-c', 'import pty']).status === 0) {
  cases.push([cliTest, cliWindow + String.raw`
    export SESSION=broken
    open_deployed_cli > "$RUN_DIR/parent" 2>&1
    wait
    grep -Fq '退出码 47' "$TRACE/broken.pty"
    [[ ! -e "$TRACE/jobsim-cli" && ! -e "$TRACE/broken.args" ]]
    export SESSION=lan
    open_deployed_cli >> "$RUN_DIR/parent" 2>&1
    export SESSION=quick
    LOCAL_ACCESS=quick; PUBLIC_URL=https://example.trycloudflare.com
    open_deployed_cli >> "$RUN_DIR/parent" 2>&1
    wait
    export SESSION=production
    unset FZF_BIN
    DEPLOY_MODE=server; LOCAL_ACCESS=lan; PUBLIC_URL=https://example.org
    open_deployed_cli >> "$RUN_DIR/parent" 2>&1
    wait
    [[ ! -s "$RUN_DIR/parent" && ! -s "$LOG_FILE" ]]
    [[ "$(sort -u "$TRACE/windows" | wc -l)" -eq 4 && "$(sort -u "$TRACE/builds" | wc -l)" -eq 2 ]]
    while IFS= read -r file; do [[ ! -e "$file" && ! -e "$file.new" ]]; done < "$TRACE/windows"
    grep -Fq 'fixture compiler' "$TRACE/lan.pty"
    grep -Fq 'fixture compiler' "$TRACE/quick.pty"
    for mode in lan quick production; do grep -Fq '交互菜单' "$TRACE/$mode.pty"; done
    cmp "$TRACE/lan.args" <(printf '%s\n' --server https://192.168.50.7:9443 --ca "$STATE/TLS/ca.crt" --fzf "$REPO/菜单 fzf" interactive)
    cmp "$TRACE/quick.args" <(printf '%s\n' --server https://example.trycloudflare.com --fzf "$REPO/菜单 fzf" interactive)
    cmp "$TRACE/production.args" <(printf '%s\n' --server https://example.org interactive)
  `]);
} else if (!filter || filter.test(cliTest)) {
  results.push({name:cliTest, skipped:true, reason:'交互验证需要 Python 3 和 pty'});
}
for(let i=0;i<cases.length;i++){const[name,body]=cases[i],file=path.join(work,'case-'+i+'.sh');fs.writeFileSync(file,'CASE='+i+'\n'+prelude+'\n'+body+'\n');run(name,[file])}
const stageBash = process.env.JOBSIM_LINUX_BASH || '/bin/bash';
const returnName = 'return-to-deployment-result-from-runtime-fzf';
if (!filter || filter.test(returnName)) {
  const fzf = spawnSync('fzf', ['--version'], {encoding:'utf8'});
  const returnFixture = path.join(work, 'runtime-menu-pty.sh');
  fs.writeFileSync(returnFixture, 'CASE=return-menu\n'+prelude+accessFixture+String.raw`
PUBLIC_URL=https://fixture.trycloudflare.com
LOCAL_ACCESS=quick
FZF_BIN="$(command -v fzf)"
SSH_CONNECTION=fixture
GO_TOOL=/usr/bin/false
QR_DIR="$RUN_DIR/AccessQR"; mkdir "$QR_DIR"
QR_PAGE="$QR_DIR/index.html"; : > "$QR_PAGE"
process_matches() { :; }
tunnel_matches() { :; }
open_im_web_entry() { printf '%s\n' "$1" >> "$TRACE"; }
open_access_qr_page() { printf 'open-qr\n' >> "$TRACE"; }
# The macOS fixture can drive fzf with Bash 3, which lacks read -N.
if (( BASH_VERSINFO[0] < 4 )); then jobs_config_drain_input() { :; }; fi
printf '%s\n' '━━━━━━━━━━ 部署结果 ━━━━━━━━━━'
wait_to_open_deployed_pages
monitor_instance
printf 'monitor stopped\n'
`);
  const returnHarness = String.raw`
import errno, fcntl, os, pathlib, pty, select, signal, struct, sys, termios, time
bash, fixture, work = sys.argv[1:]
pid, master = pty.fork()
if pid == 0:
    os.execvpe(bash, [bash, fixture], dict(os.environ, TERM='xterm-256color', NO_COLOR='1'))
pending = b''
transcript = b''
exited = False
completed = False
def until(marker):
    global pending, transcript, exited
    marker = marker.encode()
    deadline = time.monotonic() + 5
    while marker not in pending:
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            raise AssertionError(repr((marker, transcript[-4000:])))
        ready, _, _ = select.select([master], [], [], remaining)
        if not ready:
            continue
        try:
            data = os.read(master, 65536)
        except OSError as error:
            if error.errno != errno.EIO:
                raise
            exited = True
            raise AssertionError(repr((marker, transcript[-4000:])))
        if not data:
            exited = True
            raise AssertionError(repr((marker, transcript[-4000:])))
        if b'\x1b[6n' in data:
            os.write(master, b'\x1b[30;1R')
        pending += data
        transcript += data
    pending = pending.split(marker, 1)[1]
def send(value):
    os.write(master, value.encode())
try:
    fcntl.ioctl(master, termios.TIOCSWINSZ, struct.pack('HHHH', 36, 120, 0, 0))
    until('按回车打开项目官网和后端管理')
    send('\r')
    until('Esc 返回部署结果')
    send('CLI')
    until('1/7')
    send('\r')
    until('另开本机终端或 SSH 会话运行 /bin/bash')
    until('服务运行中。按回车重新打开运行菜单')
    send('\r')
    until('Esc 返回部署结果')
    send('打开网页二维码')
    until('1/7')
    send('\r')
    until('Esc 返回部署结果')
    send('\r')
    until('服务运行中。按回车重新打开运行菜单')
    send('\r')
    until('Esc 返回部署结果')
    send('\x1b')
    until('服务运行中。按回车重新打开运行菜单')
    send('\r')
    until('Esc 返回部署结果')
    send('其他')
    until('1/7')
    send('\r')
    until('← 返回上一层')
    send('\x1b[D')
    until('Esc 返回部署结果')
    send('其他')
    until('1/7')
    send('\r')
    until('← 返回上一层')
    send('\r')
    until('monitor stopped')
    completed = True
finally:
    if not completed and not exited:
        try:
            os.killpg(pid, signal.SIGHUP)
        except (ProcessLookupError, PermissionError):
            pass
    os.close(master)
    _, status = os.waitpid(pid, 0)
assert os.waitstatus_to_exitcode(status) == 0
assert (pathlib.Path(work) / 'access-return-menu.trace').read_text() == '/website/\n/admin/\nopen-qr\n'
assert transcript.count('━━━━━━━━━━ 部署结果 ━━━━━━━━━━'.encode()) == 1
assert '编译 CLI 用户端'.encode() not in transcript and b'Username:' not in transcript
assert transcript.count('服务运行中。按回车重新打开运行菜单'.encode()) == 3
`;
  const result = fzf.status === 0 && spawnSync('python3', ['-c', returnHarness, stageBash, returnFixture, work], {encoding:'utf8',timeout:18000});
  if (!result || result.error?.code === 'ENOENT') {
    results.push({name:returnName, skipped:true, reason:'交互验证需要 Python 3 和 fzf'});
  } else {
    const passed = result.status === 0;
    results.push({name:returnName, passed, output:(result.stdout || '')+(result.stderr || ''), error:result.error?.message});
    console.log((passed ? 'PASS ' : 'FAIL ') + returnName);
  }
}
const inlineQrName = 'debug-web-qr-inline-under-each-verified-url-in-color-pty';
if (!filter || filter.test(inlineQrName)) {
  const inlineFixture = path.join(work, 'inline-qr-pty.sh');
  fs.writeFileSync(inlineFixture, 'CASE=inline-qr\n'+prelude+accessFixture+String.raw`
LOG_FILE="$RUN_DIR/operation.log"; : > "$LOG_FILE"
QR_BINARY="$RUN_DIR/fixture-qr"
export INLINE_QR_CALLS="$RUN_DIR/inline-calls"
cat > "$QR_BINARY" <<'QR'
#!/bin/bash
[[ $# == 7 && "$1" == --terminal-entry && "$3" == --terminal-width && "$5" == --terminal-height && "$6" == 60 && "$7" == --ansi ]] || exit 3
printf '%s %s\n' "$2" "$4" >> "$INLINE_QR_CALLS"
if [[ "$4" == 18 ]]; then printf 'partial-matrix\n'; exit 2; fi
[[ "$4" == 120 ]] || exit 4
printf 'matrix for %s\n' "$2"
QR
chmod u+x "$QR_BINARY"
prepare_access_qr() {
    QR_DIR="$RUN_DIR/AccessQR"; mkdir -p "$QR_DIR"
    QR_PAGE="$QR_DIR/index.html"; : > "$QR_PAGE"
}
# Synthetic credentials exercise the same terminal writer as a real verified receipt.
deployment_admin_receipt() { printf '%s\n' '{"status":"ready","username":"qr-fixture-admin","password":"QrF_57"}'; }
confirm_enter(){ return 0; }; prepare_quick_tool(){ return 0; }; cloudflare_network_ready(){ return 0; }
start_quick_tunnel(){ PUBLIC_URL="$fixture_origin"; LOCAL_ACCESS=quick; }
public_origin_curl(){ if [[ "$*" == */website/*.js ]]; then printf '200 application/javascript'; else printf 200; fi; }
unset NO_COLOR PLAIN_OUTPUT IS_SOURCETREE_RUNTIME
stty rows 60 cols 120
export TERM=xterm-256color
LOCAL_ACCESS=lan
fixture_origin=https://fixture.trycloudflare.com
printf 'START summary\n'
attempt_quick_access quiet
[[ ! -s "$INLINE_QR_CALLS" ]]
print_summary_web_entries
printf 'END summary\nSTART runtime\n'
LOCAL_ACCESS=lan; PUBLIC_URL=https://192.168.50.7:9443
fixture_origin=https://new-fixture.trycloudflare.com
attempt_quick_access
printf 'END runtime\nSTART recovered\n'
recover_local_access
printf 'END recovered\nSTART lan\n'
show_im_web_entries quiet
print_summary_web_entries
printf 'END lan\nSTART narrow\n'
stty cols 18
print_summary_web_entries
printf 'END narrow\nSTART plain\n'
stty cols 120
NO_COLOR='' print_summary_web_entries
printf 'END plain\nSTART redirected\n'
print_summary_web_entries > "$RUN_DIR/redirected"
cat "$RUN_DIR/redirected"
printf 'END redirected\nSTART other\n'
DEPLOY_MODE=server; print_summary_web_entries
DEPLOY_MODE=local; LOCAL_ACCESS=local; print_summary_web_entries
LOCAL_ACCESS=lan; PUBLIC_URL=https://192.168.50.5:9443; DEBUG_ADMIN_CREDENTIALS_ORIGIN="$PUBLIC_URL"; print_summary_web_entries
LOCAL_ACCESS=quick; PUBLIC_URL=https://fixture.trycloudflare.com.example; print_summary_web_entries
printf 'END other\n'
! grep -qE 'matrix|qr-fixture-admin|QrF_57' "$LOG_FILE"
[[ "$(wc -l < "$INLINE_QR_CALLS" | tr -d ' ')" == 15 ]]
`);
  const inlineHarness = String.raw`
import errno, os, pty, re, sys
bash, fixture = sys.argv[1:]
pid, master = pty.fork()
if pid == 0:
    os.execv(bash, [bash, fixture])
with os.fdopen(master, 'rb', buffering=0) as output:
    data = bytearray()
    while True:
        try:
            chunk = output.read(65536)
            if not chunk: break
            data.extend(chunk)
        except OSError as error:
            if error.errno != errno.EIO: raise
            break
_, status = os.waitpid(pid, 0)
transcript = re.sub(r'\x1b\[[0-9;]*m', '', data.decode().replace('\r\n', '\n'))
assert os.waitstatus_to_exitcode(status) == 0, transcript
def section(name):
    return transcript.split('START '+name+'\n', 1)[1].split('END '+name+'\n', 1)[0]
for mode, origin in (
    ('summary', 'https://fixture.trycloudflare.com'),
    ('runtime', 'https://new-fixture.trycloudflare.com'),
    ('recovered', 'https://192.168.50.7:9443'),
    ('lan', 'https://192.168.50.7:9443'),
):
    expected = [origin+suffix for suffix in ('/website/', '/admin/', '/')]
    displayed = section(mode).splitlines()
    assert [line for line in displayed if line.startswith('https://')] == expected, displayed
    for site in ('JobsIMKits', 'JobsMobileDB'):
        assert displayed.count(site+' 官网：'+origin+'/website/'+site+'/') == 1, displayed
    assert sum(line.startswith('网页二维码：') for line in displayed) == 1, displayed
    assert all(displayed[displayed.index(url)+1] == 'matrix for '+url for url in expected), displayed
    admin = displayed.index(expected[1])
    if mode != 'lan':
        assert displayed[admin+2:admin+4] == ['管理员账户：qr-fixture-admin', '管理员密码：QrF_57'], displayed
        assert displayed.count('管理员密码：QrF_57') == 1, displayed
    else:
        assert 'QrF_57' not in section(mode), displayed
    assert sum('健康通过' in line for line in displayed) == (mode == 'runtime'), displayed
for mode in ('narrow','plain','redirected','other'):
    assert 'matrix' not in section(mode), section(mode)
    assert '网页二维码：' in section(mode), section(mode)
    assert 'QrF_57' not in section(mode), section(mode)
`;
  const result = spawnSync('python3', ['-c', inlineHarness, stageBash, inlineFixture], {encoding:'utf8',timeout:12000});
  if (result.error?.code === 'ENOENT') {
    results.push({name:inlineQrName, skipped:true, reason:'交互验证需要 Python 3'});
  } else {
    const passed = result.status === 0;
    results.push({name:inlineQrName, passed, output:(result.stdout || '')+(result.stderr || ''), error:result.error?.message});
    console.log((passed ? 'PASS ' : 'FAIL ') + inlineQrName);
  }
}
const stageFixture = path.join(work, 'stage-pty.sh');
fs.writeFileSync(stageFixture, 'CASE=$1\n'+prelude+String.raw`
RUN_DIR="$WORK/stage-$CASE"; mkdir "$RUN_DIR"; LOG_FILE="$RUN_DIR/operation.log"
RUN_ACTIVE=0; CLEANING=0; install_cleanup_hooks
if [[ "$CASE" == interrupt ]]; then
  run_deploy_stage '终端构建' "$WORK" /bin/sh -c 'printf "%s\n" "$$" > "$1"; exec sleep 12' sh "$RUN_DIR/build.pid"
else
  run_deploy_stage '终端构建' "$WORK" /bin/sh -c 'printf "compiler stdout\n"; sleep 1.25; printf "分段"; sleep 1.25; printf " stderr\n" >&2; printf "尾行"; exit 17'
fi
`);
const stageHarness = String.raw`
import errno, fcntl, os, pathlib, pty, re, select, signal, struct, sys, termios, time
bash, fixture, work, mode = sys.argv[1:]
environment = dict(os.environ, TERM='xterm-256color')
for key in list(environment):
    if key in ('NO_COLOR', 'PLAIN_OUTPUT', 'IS_SOURCETREE_RUNTIME') or key.upper().startswith(('SOURCETREE', 'SOURCE_TREE')):
        del environment[key]
if mode == 'no-color':
    environment['NO_COLOR'] = ''
if mode == 'plain':
    environment['PLAIN_OUTPUT'] = '1'
if mode == 'dumb':
    environment['TERM'] = 'dumb'
if mode == 'sourcetree':
    environment['IS_SOURCETREE_RUNTIME'] = '1'
pid, master = pty.fork()
if pid == 0:
    os.execvpe(bash, [bash, fixture, mode], environment)
output = b''
interrupted = False
try:
    fcntl.ioctl(master, termios.TIOCSWINSZ, struct.pack('HHHH', 24, 80, 0, 0))
    deadline = time.monotonic() + 10
    while time.monotonic() < deadline:
        ready, _, _ = select.select([master], [], [], 0.1)
        if not ready:
            continue
        try:
            data = os.read(master, 65536)
        except OSError as error:
            if error.errno != errno.EIO:
                raise
            break
        if not data:
            break
        output += data
        if mode == 'interrupt' and not interrupted and re.search(r'已用 [0-9]+ 秒'.encode(), output):
            os.write(master, b'\x03')
            interrupted = True
    else:
        os.killpg(pid, signal.SIGKILL)
        raise AssertionError('PTY timeout: ' + repr(output))
finally:
    os.close(master)
    _, status = os.waitpid(pid, 0)
directory = pathlib.Path(work) / ('stage-' + mode)
log = (directory / 'operation.log').read_bytes()
expected = 130 if mode == 'interrupt' else 17
assert os.waitstatus_to_exitcode(status) == expected, output
assert len(log.splitlines()) == 2 and b'\x1b' not in log and b'\r' not in log, log
assert ('退出码 ' + str(expected)).encode() in log, log
assert not list(directory.glob('.stage-output.*')), list(directory.iterdir())
frames = re.findall(rb'\r\x1b\[K' + '已用 '.encode() + rb'([0-9]+)' + ' 秒 '.encode() + rb'([|/\\-])', output)
ticks = [int(tick) for tick, _ in frames]
if mode == 'interrupt':
    assert interrupted and frames and frames[0][1] == b'|', output
    child = int((directory / 'build.pid').read_text())
    try:
        os.kill(child, 0)
    except ProcessLookupError:
        pass
    else:
        raise AssertionError('The interrupted build is still running')
else:
    assert output.count(b'compiler stdout\r\n') == 1, output
    assert output.count('分段 stderr\r\n'.encode()) == 1, output
    assert output.count('尾行'.encode()) == 1, output
    if mode != 'live':
        assert not ticks and b'\x1b' not in output, output
    else:
        assert b''.join(turn for _, turn in frames[:4]) == b'|/-\\', output
        assert ticks == sorted(ticks) and ticks[-1] > ticks[0], output
        assert '已用 1 秒\r\n'.encode() not in output, output
print('PTY ' + mode + ': ' + repr(output))
`;
for (const mode of ['live', 'interrupt', 'no-color', 'plain', 'dumb', 'sourcetree']) {
  const name = `compile-elapsed-pty-${mode}`;
  if (filter && !filter.test(name)) continue;
  const supported = spawnSync(stageBash, ['-c', '(( BASH_VERSINFO[0] >= 4 ))']).status === 0;
  const result = supported && spawnSync('python3', ['-c', stageHarness, stageBash, stageFixture, work, mode], {encoding:'utf8', timeout:15000});
  if (!result || result.error?.code === 'ENOENT') {
    results.push({name, skipped:true, reason:'PTY fixture requires Python 3 and Bash 4+ (JOBSIM_LINUX_BASH)'});
    continue;
  }
  const passed = result.status === 0;
  results.push({name, passed, output:(result.stdout || '')+(result.stderr || ''), error:result.error?.message});
  console.log((passed ? 'PASS ' : 'FAIL ') + name);
}
for(const[name,input,expected]of[['confirmation-eof','',130],['confirmation-nonempty','cancel\n',130],['confirmation-enter','\n',0]]){const file=path.join(work,name+'.sh');fs.writeFileSync(file,'CASE='+name+'\n'+prelude.replace('undeploy_confirm() { :; }','')+'\nDATA_POLICY=wipe; undeploy_confirm\n');run(name,[file],expected,input)}
if(fs.existsSync(openssl)){const file=path.join(work,'cold-backup.sh');fs.writeFileSync(file,'CASE=cold-backup\n'+prelude+String.raw`
fresh
undeploy_select() { UNDEPLOY_CHOICE=cleanup; DATA_POLICY=backup; }
set +e; undeploy_instance; code=$?; set -e
[[ "$code" == 2 && ! -e "$STATE/MainDatabase" && -f "$STATE/JournalDatabase/data" && -f "$RECOVERY/key.pem" ]]
[[ "$(find "$BACKUPS" -type f -name '*.cms' | wc -l | tr -d ' ')" == 1 ]]
`);run('cold-cms-backup-bytes',[file])}else results.push({name:'cold-cms-backup-bytes',skipped:true,reason:'No explicit OpenSSL3; no installation attempted'});
const after=hashes();results.push({name:'source-stable',passed:JSON.stringify(before)===JSON.stringify(after)});
const summary={at:new Date().toISOString(),host:process.platform,work,sourceBefore:before,sourceAfter:after,library:{file:source,sha256:crypto.createHash('sha256').update(first).digest('hex')},runnerSHA256:runnerHash,pass:results.filter(r=>r.passed===true).length,fail:results.filter(r=>r.passed===false).length,skip:results.filter(r=>r.skipped).length,results,scope:'Bash syntax, non-Linux refusal, actual private file operations and real OpenSSL CMS encryption/decryption. Darwin stat flags adapted; lifecycle/network and pg_dump/pg_restore are explicit synthetic fixtures. No target Linux, real PG/NATS, network tunnel, package install or actual instance touched.'};fs.writeFileSync(path.join(report,'结果.json'),JSON.stringify(summary,null,2));console.log(JSON.stringify({report,pass:summary.pass,fail:summary.fail,skip:summary.skip}));process.exitCode=summary.fail?1:0;
