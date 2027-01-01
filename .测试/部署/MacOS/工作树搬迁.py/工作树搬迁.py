#!/usr/bin/env python3
"""在临时 Git 父子仓验证分期与工作树搬迁，不连接真实服务。"""
import argparse
import hashlib
import json
import os
import pathlib
import subprocess
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[4]
SCRIPTS = []
for platform in ('MacOS', 'Ubuntu', 'Debian', 'RockyLinux', 'AlibabaCloudLinux'):
    extension = 'command' if platform == 'MacOS' else 'sh'
    for action in ('部署', '反部署'):
        name = f'【{platform}】{action}.{extension}'
        SCRIPTS.append(ROOT / '部署' / platform / name / name)

PROBE = r'''set -eu
umask 077
RUN_ACTIVE=0; LOCK_HELD=0; CLEANING=1
source "$1"
former="$2/父仓 空格/JobsIM"
REPO="$former/JobsIM@1"; STATE="$2/state"; DEFAULT_INSTANCE_STATE="$STATE"
base="$REPO"; other="$former/JobsIM@2"
mkdir -p "$base/.jobsim-local" "$other/.jobsim-local" "$STATE/Application" "$STATE/TLS" "$STATE/Secrets"
if [[ "$3" == MacOS ]]; then
    ref=instance.ref
    check_tree() { origin_verify_tree; }
else
    REFERENCE_NAME="linux-$DISTRO-local.ref"; ref="$REFERENCE_NAME"
    # 仅将 GNU stat 的格式参数适配为本机格式，其余归属、原点及锁操作使用原函数。
    if [[ "$(uname -s)" == Darwin ]]; then
        stat() {
            [[ "$1" == -c ]] || return 2
            local fmt="$2"; shift 2
            [[ "$1" != -- ]] || shift
            case "$fmt" in
                %a) fmt=%Lp ;;
                %h) fmt=%l ;;
                %d|%d:%i:%u) ;;
                *) return 2 ;;
            esac
            /usr/bin/stat -f "$fmt" "$@"
        }
    fi
    check_tree() { resource_ledger_validate; }
fi
deployment="11111111-1111-4111-8111-111111111111"
write_owner() { printf '%s\n%s\n' "$1" "$(id -u)" > "$STATE/owner"; }
write_reference() { printf 'JobsIM-instance-ref-v1\n%s\n%s\n%s\n' "$1" "$deployment" "$(id -u)" > "$base/.jobsim-local/$ref"; }
write_reference a4c6d9d2688afce6
cp -p "$base/.jobsim-local/$ref" "$other/.jobsim-local/$ref"
printf '{"deploymentId":"%s","key":"synthetic-private-stays-local"}\n' "$deployment" > "$STATE/Application/instance.json"
write_owner "$former"
acquire_lock
if [[ "$3" == MacOS ]]; then
    origin_begin 1
    origin_bind_deployment "$deployment"
else
    capture_resource_origin
    initialize_resource_ledger
    bind_resource_deployment "$deployment"
fi
release_lock
before="$(shasum -a 256 "$STATE/owner" "$STATE/.Deployment/resources.tsv")"
read_instance_reference
assert_owner
[[ "$RELOCATE_OWNER" == 1 && "$before" == "$(shasum -a 256 "$STATE/owner" "$STATE/.Deployment/resources.tsv")" ]]
if apply_owner_relocation; then exit 22; fi
REPO="$other"; read_instance_reference
if assert_owner; then exit 23; fi
REPO="$base"; read_instance_reference
mkdir "$former/部署"
if assert_owner; then exit 24; fi
rmdir "$former/部署"
git -C "$base" symbolic-ref HEAD refs/heads/standard
if assert_owner; then exit 25; fi
git -C "$base" symbolic-ref HEAD refs/heads/main
EXPLICIT_STATE=1; STATE_EXPLICIT=1
if assert_owner; then exit 26; fi
EXPLICIT_STATE=0; STATE_EXPLICIT=0
write_owner "$2/other"
mkdir "$2/other"
if assert_owner; then exit 27; fi
rmdir "$2/other"
ln -s "$2/missing" "$2/other"
if assert_owner; then exit 28; fi
write_owner "$2/moved-away"
assert_owner
[[ "$RELOCATE_OWNER" == 1 ]]
write_owner "$former"
assert_owner
acquire_lock
write_reference ffffffffffffffff
if apply_owner_relocation; then exit 29; fi
write_reference a4c6d9d2688afce6
read_instance_reference; assert_owner
mv "$STATE/Lock/pid" "$2/pid"
cp -p "$2/pid" "$STATE/Lock/pid"
if apply_owner_relocation; then exit 30; fi
mv "$2/pid" "$STATE/Lock/pid"
[[ "$before" == "$(shasum -a 256 "$STATE/owner" "$STATE/.Deployment/resources.tsv")" ]]
if [[ "$3" == MacOS ]]; then
    # 登记落盘失败时仍须保住原收据的 inode 和内容。
    mv() { if [[ "$3" == "$STATE/.Deployment/resources.tsv" ]]; then return 1; fi; command mv "$@"; }
    if apply_owner_relocation; then exit 31; fi
    unset -f mv
    check_tree
    [[ "$before" == "$(shasum -a 256 "$STATE/owner" "$STATE/.Deployment/resources.tsv")" ]]
    prepare_state
fi
apply_owner_relocation
release_lock
[[ "$(sed -n '1p' "$STATE/owner")" == "$base" ]]
[[ "$(sed -n '1p' "$STATE/Application/instance.json")" == *synthetic-private-stays-local* ]]
grep -Fxq "$former" "$STATE"/.Deployment/owner-relocation.*/owner
check_tree
assert_owner
[[ "$RELOCATE_OWNER" == 0 ]]
original_state="$STATE"
STATE="$2/missing-instance"; DEFAULT_INSTANCE_STATE="$STATE"
if assert_owner; then exit 32; fi
[[ ! -e "$STATE" ]]
STATE="$original_state"; DEFAULT_INSTANCE_STATE="$STATE"
printf '{"deploymentId":"22222222-2222-4222-8222-222222222222"}\n' > "$STATE/Application/instance.json"
if assert_owner; then exit 33; fi
chmod 644 "$base/.jobsim-local/$ref"
if read_instance_reference; then exit 34; fi
print 'PASS: readonly; grouped root; copied reference; lock; original identity; ledger; absent old root; private reference'
'''


def hashes():
    return {str(p.relative_to(ROOT)): hashlib.sha256(p.read_bytes()).hexdigest() for p in SCRIPTS}


def fixture(case, env):
    parent = case / '父仓 空格'
    parent.mkdir()
    subprocess.run(['git', 'init', '-q', '-b', 'main', str(parent)], env=env, check=True)
    for index, branch in enumerate(('main', 'standard'), start=1):
        relative = f'JobsIM/JobsIM@{index}'
        repo = parent / relative
        name = 'JobsIM' if index == 1 else 'JobsIM@2'
        subprocess.run(['git', 'init', '-q', '-b', branch, str(repo)], env=env, check=True)
        for key, value in (('path', relative), ('branch', branch)):
            subprocess.run(['git', 'config', '--file', '.gitmodules', f'submodule.{name}.{key}', value],
                           cwd=parent, check=True, env=env)
        subprocess.run(['git', 'update-index', '--add', '--cacheinfo', '160000', '1' * 40, relative],
                       cwd=parent, env=env, check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=pathlib.Path)
    args = parser.parse_args()
    if args.output is None:
        args.output = ROOT / '.项目相关报告/测试/部署/工作树搬迁' / os.urandom(6).hex()
    args.output.mkdir(parents=True, exist_ok=False)
    before = hashes()
    results = []
    with tempfile.TemporaryDirectory(prefix='jobsim-relocation-') as directory:
        base = pathlib.Path(directory).resolve()
        env = {'HOME': str(base), 'TMPDIR': str(base) + '/', 'PATH': os.environ['PATH'],
               'LANG': 'en_US.UTF-8', 'GIT_CONFIG_NOSYSTEM': '1'}
        for index, path in enumerate(SCRIPTS):
            system = path.parents[1].name
            shell = 'zsh' if system == 'MacOS' else 'bash'
            subprocess.run([shell, '-n', str(path)], env=env, check=True)
            case = base / str(index)
            case.mkdir()
            fixture(case, env)
            library = case / 'functions'
            source = path.read_text()
            if not source.rstrip().endswith('main "$@"'):
                raise RuntimeError(f'未识别入口 {path.name}')
            library.write_text(source.rsplit('main "$@"', 1)[0].replace('jobs_terminal_style_bootstrap "$0" "$@"', ''))
            probe = case / 'probe'
            probe.write_text(PROBE)
            run = subprocess.run([shell, str(probe), str(library), str(case), system], cwd=case,
                                 env=env, capture_output=True, text=True, timeout=60)
            (args.output / f'{index}.log').write_text(run.stdout + run.stderr)
            if run.returncode or 'PASS: readonly;' not in run.stdout:
                raise RuntimeError(f'{path.name} 搬迁夹具失败，见 {args.output / f"{index}.log"}')
            results.append({'path': str(path.relative_to(ROOT)), 'shell': shell, 'syntaxExit': 0, 'probeExit': 0})
    after = hashes()
    report = {'status': 'passed' if before == after else 'changed-inputs', 'host': os.uname().sysname,
              'linuxNativeExecuted': False, 'usesRealInstance': False, 'inputs': before, 'after': after, 'results': results}
    (args.output / '结果.json').write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n')
    print(json.dumps({'status': report['status'], 'syntaxScripts': len(results), 'isolatedProbes': len(results)}))
    if before != after:
        raise RuntimeError('验证期间源码改变')


if __name__ == '__main__':
    main()
