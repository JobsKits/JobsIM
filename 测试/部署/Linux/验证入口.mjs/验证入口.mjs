// Created by Jobs on 2026年11月18日，星期三.
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import crypto from 'node:crypto';
import {fileURLToPath} from 'node:url';
import {spawnSync} from 'node:child_process';
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../../../..');
const report=process.env.JOBSIM_LINUX_REPORT||path.join(root,'项目相关报告/测试/部署/20261118-成对部署反部署/Linux','Run-'+Date.now());fs.mkdirSync(report,{recursive:true});
const work=fs.mkdtempSync(path.join(fs.realpathSync(os.tmpdir()),'JobsIM-Linux-')),scripts=['Ubuntu','Debian','RockyLinux','AlibabaCloudLinux'].flatMap(p=>['Deployment','Undeployment'].map(b=>{const n=b==='Deployment'?'【Linux】部署JobsIM.sh':'【Linux】反部署JobsIM.sh';return path.join(root,'部署',p,b,n,n)}));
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
for(const platform of ['Ubuntu','Debian','RockyLinux','AlibabaCloudLinux'])for(const type of ['部署','反部署']){
  const original=path.join(root,'部署',platform,`双击${type}（快捷入口）.desktop`),args=desktopArguments(original);
  const fixture=path.join(work,`${platform}-${type} 中文 空格 ' $(literal)`),bucket=type==='部署'?'Deployment':'Undeployment';fs.mkdirSync(path.join(fixture,bucket,'fixture.sh'),{recursive:true});
  fs.writeFileSync(path.join(fixture,bucket,'fixture.sh','fixture.sh'),'#!/bin/bash\nprintf "FAKE_PACKAGE_ONLY\\n"\n',{mode:0o700});
  const local=path.join(fixture,path.basename(original));fs.copyFileSync(original,local);
  const call=(name,value,expected)=>run(platform+'-'+type+'-desktop-'+name,args.slice(1).map(arg=>arg==='%k'?value:arg),expected);
  call('local',local,0);call('relative',path.basename(local),1);call('uri','file://'+local,1);
  fs.mkdirSync(path.join(fixture,bucket,'second.sh'));fs.writeFileSync(path.join(fixture,bucket,'second.sh','second.sh'),'#!/bin/bash\nexit 99\n');call('multiple-candidates',local,1);
}
const library=path.join(work,'library.sh');fs.writeFileSync(library,first.slice(0,first.lastIndexOf('\nmain "$@"'))+'\n');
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
REF_ID=''; REF_DEPLOYMENT=''; DEFAULT_INSTANCE_STATE=''; LOCK_HELD=0; STATE_EXPLICIT=1; YES=1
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
undeploy_select() { UNDEPLOY_CHOICE=cleanup; DATA_POLICY=wipe; }
undeploy_confirm() { :; }
`;
const cases=[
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
  web="$REPO/代码/项目代码/项目代码/Web"
  backend="$REPO/代码/项目代码/后端/Go"
  website="$REPO/代码/项目官网"
  mkdir -p "$web" "$backend/cmd/jobsimd" "$website"
  for leaf in "$web/package.json" "$web/package-lock.json" "$backend/go.mod" "$backend/cmd/jobsimd/main.go" "$website/index.html"; do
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
  confirm_action() { printf 'confirm\n' >> "$TRACE"; }
  capture_resource_origin() { printf 'capture\n' >> "$TRACE"; }
  prepare_state() { printf 'prepare\n' >> "$TRACE"; return 47; }
  RESET_FIXTURE_STATUS=0
  if run_instance; then exit 78; else [[ "$?" == 2 ]]; fi
  [[ "$(cat "$TRACE")" == confirm && ! -e "$STATE" ]]
  : > "$TRACE"
  printf 'body {}' > "$website/style.css"
  if run_instance; then exit 78; else [[ "$?" == 2 ]]; fi
  [[ "$(cat "$TRACE")" == confirm && ! -e "$STATE" ]]
  : > "$TRACE"
  printf 'isolated test image\n' > "$website/signal-valley.webp"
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
['local-default-does-not-require-cloudflare',String.raw`
  DEPLOY_MODE=local; LOCAL_ACCESS=quick; configure_public_mode
  FZF_BIN="$WORK/first-choice-$CASE"; printf '#!/bin/bash\nhead -1\n' > "$FZF_BIN"; chmod 700 "$FZF_BIN"
  select_lan_delivery
  [[ "$LOCAL_ACCESS" == lan && -z "$NGROK_CA_SHARE" ]]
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
  grep -Fxq 'JobsIM HTTPS 网关：https://chat.example.test:443' "$LOG_FILE"
  ! grep -Fq $'\033' "$LOG_FILE"
  release_lock
`],
['frontend-entry-probes-complete-before-printing',String.raw`
  PUBLIC_URL=https://example.test; LOCAL_ACCESS=lan
  output="$WORK/web-routes-$CASE"
  route_trace="$output.trace"
  local_api_json() {
    [[ "$2" == 5 && "$3" == --output && "$4" == /dev/null &&
       "$5" == --write-out && "$6" == '%{http_code}' ]] || return 71
    printf '%s\n' "$1" >> "$route_trace"
    if [[ "$1" == /website/signal-valley.webp && "$FAIL_WEB" == 1 ]]; then printf 302; else printf 200; fi
  }
  FAIL_WEB=1
  if show_im_web_entries > "$output"; then exit 72; else [[ "$?" == 2 ]]; fi
  [[ ! -s "$output" && "$(cat "$route_trace")" == $'/\n/admin/\n/website/\n/website/signal-valley.webp' ]]
  : > "$route_trace"
  FAIL_WEB=0
  show_im_web_entries > "$output"
  [[ "$(cat "$route_trace")" == $'/\n/admin/\n/website/\n/website/signal-valley.webp' ]]
  grep -Fxq '前端 Web：https://example.test/' "$output"
  grep -Fxq '后端管理：https://example.test/admin/' "$output"
  grep -Fxq '项目官网：https://example.test/website/' "$output"
`],
['desktop-website-requires-default-https-trust',String.raw`
  DEPLOY_MODE=local; LOCAL_ACCESS=lan; PUBLIC_URL=https://192.168.50.7:9443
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
  [[ ! -e "$output.opened" ]]
  grep -Fq '官网尚未通过本机 HTTPS 信任检查' "$output"
  grep -Fq "公开根证书：$STATE/TLS/ca.crt" "$output"
  grep -Fq '公开 CA SHA256：TEST:FINGERPRINT' "$output"
  probe_status=302
  open_im_web_entry /website/ > "$output"
  [[ ! -e "$output.opened" ]]
  probe_status=200
  open_im_web_entry /website/
  [[ "$(cat "$output.opened")" == "$PUBLIC_URL/website/" ]]
  PUBLIC_URL=http://192.168.50.7:9443
  open_im_web_entry /website/ > "$output"
  (( $(wc -l < "$output.opened") == 1 ))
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
  FZF_BIN=fixture_selector; fixture_selector() { printf '%s\n' "$@" > "$RUN_DIR/menu-arguments"; printf '%s\n' stop; }
  printf 'previous receipt' > "$STATE/connection.json"
  previous_id="$(resource_identity "$STATE/connection.json")"
  for route in lan quick server local; do
    RUN_DIR="$CASE_DIR/$route"; mkdir "$RUN_DIR"
    DEPLOY_MODE=local; LOCAL_ACCESS="$route"
    case "$route" in
      lan) PUBLIC_URL=https://192.168.50.77:9443 ;;
      quick) PUBLIC_URL=https://fixture.trycloudflare.com ;;
      server) DEPLOY_MODE=server; PUBLIC_URL=https://chat.example.test ;;
      local) PUBLIC_URL=https://127.0.0.1:9443 ;;
    esac
    write_connection > "$RUN_DIR/output"
    browser_menu_loop
    grep -Fq "\"url\":\"$PUBLIC_URL\"" "$STATE/connection.json"
    [[ "$(resource_identity "$STATE/connection.json")" == "$previous_id" ]]
    if [[ "$route" == local ]]; then
      if grep -Fq '「导入部署地址」' "$RUN_DIR/output" || grep -Fq '手机导入地址' "$RUN_DIR/menu-arguments"; then exit 46; fi
    else
      grep -Fq "$STATE/connection.json" "$RUN_DIR/output"
      grep -Fq '「导入部署地址」' "$RUN_DIR/output"
      grep -Fxq "$PUBLIC_URL" "$RUN_DIR/output"
      grep -Fq '手机导入地址' "$RUN_DIR/menu-arguments"
    fi
    if [[ "$route" == lan ]]; then
      cmp -s "$STATE/connection.json" "$RUN_DIR/phone-connection.json"
      grep -Fq "$STATE/TLS/ca.crt" "$RUN_DIR/output"
      grep -Fxq "$PUBLIC_URL/api/deployment/connection.json" "$RUN_DIR/output"
      grep -Fxq "$PUBLIC_URL/api/deployment/ca.crt" "$RUN_DIR/output"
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
  JOBS_IM_JOURNAL_DATABASE_URL=synthetic; WEB_RUNTIME="$RUN_DIR"
  cat > "$STATE/Bin/JobsIMd" <<'FAKE'
#!/bin/bash
printf '%s\n' "$JOBS_IM_LAN_CONNECTION_FILE" > "$FIXTURE_ENVIRONMENT"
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
      [[ ! -e "$RUN_DIR/phone-connection.json" ]]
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
  [[ "$(wc -l < "$LOG_FILE" | tr -d ' ')" == 4 ]]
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
  disk_budget_bytes "$WORK/budget-$CASE" "$((room-margin))"
  if disk_budget_bytes "$WORK/budget-$CASE" "$((room+margin))"; then exit 91; fi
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
expire_access_qr() { printf 'expire\n' >> "$TRACE"; }; stop_tunnel() { printf 'stop-tunnel\n' >> "$TRACE"; }; stop_backend() { printf 'stop-go\n' >> "$TRACE"; }
start_backend_for_url() { [[ "$1" == https://192.168.50.7:9443 ]] || return 88; printf 'start-local\n' >> "$TRACE"; }
write_connection() { printf '{"url":"%s"}\n' "$PUBLIC_URL" > "$STATE/connection.json"; }; prepare_access_qr() { printf 'local-qr\n' >> "$TRACE"; }
stop_parent_guardian() { :; }; start_parent_guardian() { printf 'guardian\n' >> "$TRACE"; }
stop_nats() { return 89; }; stop_clusters() { return 89; }
local_api_json() { if [[ "$1" != /api/health ]]; then printf 200; fi; }
`;
cases.push(['cloudflare-accepts-the-alternate-tcp-edge',String.raw`
NC=fixture_nc
timeout(){ [[ "$*" == *'region2.v2.argotunnel.com 7844' ]]; }
curl(){ [[ "$*" == *'https://api.trycloudflare.com/' ]]; }
cloudflare_network_ready
timeout(){ return 66; }
if cloudflare_network_ready; then exit 67; fi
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
start_quick_tunnel(){ LOCAL_ACCESS=quick; PUBLIC_URL=https://unpublished.trycloudflare.com; return 0; }
write_connection(){ [[ "$LOCAL_ACCESS" == lan ]] || return 73; printf '{"url":"%s"}\n' "$PUBLIC_URL" > "$STATE/connection.json"; }
attempt_quick_access
[[ "$LOCAL_ACCESS" == lan && "$PUBLIC_URL" == https://192.168.50.7:9443 ]]
grep -Fx start-local "$TRACE"; grep -Fx local-qr "$TRACE"
`]);
cases.push(['quick-late-exit-monitor-still-has-stop-menu',accessFixture+String.raw`
tunnel_matches() { return 1; }; process_matches() { return 0; }
printf stop > "$RUN_DIR/menu-request"
monitor_instance
[[ "$LOCAL_ACCESS" == lan && "$PUBLIC_URL" == https://192.168.50.7:9443 && ! -e "$RUN_DIR/menu-request" ]]
grep -Fx guardian "$TRACE"
`]);
cases.push(['local-mode-monitor-does-not-demand-tunnel',accessFixture+String.raw`
LOCAL_ACCESS=local; tunnel_matches() { return 79; }; process_matches() { return 0; }
printf stop > "$RUN_DIR/menu-request"; monitor_instance; [[ ! -s "$TRACE" ]]
`]);
for(let i=0;i<cases.length;i++){const[name,body]=cases[i],file=path.join(work,'case-'+i+'.sh');fs.writeFileSync(file,'CASE='+i+'\n'+prelude+'\n'+body+'\n');run(name,[file])}
const stageBash = process.env.JOBSIM_LINUX_BASH || '/bin/bash';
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
ticks = re.findall(rb'\r\x1b\[K' + '已用 '.encode() + rb'([0-9]+)', output)
if mode == 'interrupt':
    assert interrupted and ticks == [b'1'], output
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
        assert ticks[:2] == [b'1', b'2'], output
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
