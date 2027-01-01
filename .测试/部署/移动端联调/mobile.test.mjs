// Created by Jobs on 2026年12月25日，星期五.
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { X509Certificate } from 'node:crypto';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../../../', import.meta.url));
import { extractAssets } from '../内嵌资源.mjs';
import { after } from 'node:test';
const assets = fs.mkdtempSync(path.join(os.tmpdir(), 'JobsIM-Mobile-'));
after(() => fs.rmSync(assets, {recursive:true, force:true}));
extractAssets(root,assets);
const tool = path.join(assets, '移动端联调/mobile.mjs');
const url = 'https://192.168.50.11:9443';
const deploymentId = '11111111-1111-4111-8111-111111111111';
const address = '部署地址.json';
const certificate = '信任证书.crt';
const debug = { mode: 'debug', url, deploymentId };

// 使用真实测试 CA 和独立目录，只对替身执行设备命令。
function fixture(t) {
    const work = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'JobsIM 三端-')));
    t.after(() => fs.rmSync(work, { recursive: true, force: true }));
    const repo = path.join(work, '工程 @1');
    const state = path.join(work, '实例');
    const dir = path.join(repo, '.jobsim-local/mobile');
    const ca = path.join(state, 'TLS/ca.crt');
    const write = (name, data) => fs.writeFileSync(path.join(state, name), JSON.stringify(data));
    fs.mkdirSync(repo);
    fs.mkdirSync(path.dirname(ca), { recursive: true });
    execFileSync(process.env.JOBSIM_TEST_OPENSSL || 'openssl', ['req', '-x509', '-newkey', 'rsa:2048',
        '-nodes', '-keyout', path.join(state, 'TLS/ca.key'), '-days', '1', '-subj', '/CN=JobsIM-test',
        '-addext', 'basicConstraints=critical,CA:TRUE', '-out', ca], { stdio: 'pipe' });
    const caSha256 = new X509Certificate(fs.readFileSync(ca)).fingerprint256;
    write('frontend-build.json', { ...debug, secret: 'ignored' });
    write('connection.json', { url, deploymentId, caSha256, secret: 'ignored' });
    const run = (action, arg = '', ok = true, extra = {}) => {
        const result = spawnSync(process.execPath, [tool, action, repo, state, arg], {
            cwd: work, encoding: 'utf8', timeout: 30000,
            env: { ...process.env, PATH: work, FIXTURE: work, ...extra }
        });
        assert.equal(result.status, ok ? 0 : 2, result.stderr + result.stdout);
        return result.stdout + result.stderr;
    };
    return { work, repo, dir, state, ca, caSha256, write, run };
}

test('无设备也准备本期构建资料，穿透保留局域网，线上不带调试 CA', t => {
    const { dir, ca, caSha256, write, run } = fixture(t);
    assert.match(run('prepare', url), /部署地址.json[\s\S]+信任证书.crt/);
    const read = () => JSON.parse(fs.readFileSync(path.join(dir, address)));
    assert.deepEqual(read(), { ...debug, name: 'JobsIM', protocolVersion: '1', caSha256 });
    assert.deepEqual(fs.readFileSync(path.join(dir, certificate)), fs.readFileSync(ca));
    assert.match(run('send', 'all'), /Android.*直传跳过[\s\S]*鸿蒙.*直传跳过/);
    write('connection.json', { deploymentId, tlsTrust: 'system', originCaSha256: caSha256, url: 'https://tunnel.example' });
    run('prepare', url);
    assert.equal(read().url, url);
    const online = { mode: 'online', url: 'https://chat.example:443', deploymentId };
    write('frontend-build.json', online);
    write('connection.json', { url: 'https://chat.example', deploymentId });
    run('prepare', 'online');
    assert.deepEqual(read(), { ...online, name: 'JobsIM', protocolVersion: '1', tlsTrust: 'system' });
    assert.ok(!fs.existsSync(path.join(dir, certificate)));
    run('clear');
    run('clear');
    assert.ok(!fs.existsSync(dir));
});

test('错址、错误实例、私钥混入、错指纹及目录变动均拒绝发布或清除', t => {
    const { dir, state, ca, caSha256, write, run } = fixture(t);
    run('prepare', url);
    const saved = fs.readFileSync(path.join(dir, address));
    run('prepare', url + '0', false);
    write('connection.json', { deploymentId: 'other', url, caSha256 });
    run('prepare', url, false);
    write('connection.json', { deploymentId, url, caSha256: '00' });
    run('send', 'all', false);
    write('connection.json', { deploymentId, url, caSha256 });
    const pem = fs.readFileSync(ca);
    fs.appendFileSync(ca, fs.readFileSync(path.join(state, 'TLS/ca.key')));
    run('prepare', url, false);
    fs.writeFileSync(ca, pem);
    assert.deepEqual(fs.readFileSync(path.join(dir, address)), saved);
    write('frontend-build.json', { ...debug, deploymentId: '22222222-2222-4222-8222-222222222222' });
    run('clear', '', false);
    write('frontend-build.json', debug);
    fs.appendFileSync(path.join(dir, address), ' ');
    run('clear', '', false);
    run('prepare', url, false);
    assert.equal(fs.readFileSync(path.join(dir, address), 'utf8'), saved + ' ');
    fs.renameSync(dir, dir + '-old');
    fs.symlinkSync(dir + '-old', dir, 'junction');
    run('prepare', url, false);
    run('clear', '', false);
    assert.ok(fs.existsSync(path.join(dir + '-old', address)));
});

test('同一套交付进入 iOS 与鸿蒙调试构建，拒绝覆盖其他实例', { skip: process.platform !== 'darwin' }, async t => {
    const { work, repo, dir, ca, run } = fixture(t);
    run('prepare', url);
    const ref = path.join(repo, '.jobsim-local/instance.ref');
    const reference = id => fs.writeFileSync(ref, ['JobsIM-instance-ref-v1', '1111111111111111', id, process.getuid(), ''].join('\n'));
    reference('22222222-2222-4222-8222-222222222222');
    assert.match(run('prepare', url, false), /默认调试实例/);
    assert.equal(JSON.parse(fs.readFileSync(path.join(dir, address))).deploymentId, deploymentId);
    reference(deploymentId);
    run('prepare', url);
    const code = '项目代码/大前端代码/移动端代码';
    const src = path.join(repo, code, 'iOS');
    fs.mkdirSync(src, { recursive: true });
    execFileSync('/usr/bin/ruby', [path.join(root, code, 'iOS/Scripts/EmbedDeployment.rb')], {
        env: {
            PATH: '/usr/bin:/bin', LANG: 'en_US.UTF-8', SRCROOT: src, CONFIGURATION: 'Debug',
            PLATFORM_NAME: 'iphoneos', TARGET_BUILD_DIR: work, UNLOCALIZED_RESOURCES_FOLDER_PATH: 'App'
        }
    });
    assert.deepEqual(JSON.parse(fs.readFileSync(path.join(work, 'App', address))), debug);
    assert.deepEqual(fs.readFileSync(path.join(work, 'App', certificate)), fs.readFileSync(ca));
    const { default: harmony } = await import('../../../项目代码/大前端代码/移动端代码/HarmonyOS/entry/Deployment.cjs');
    assert.deepEqual(harmony(path.join(repo, code, 'HarmonyOS/entry'), 'debug', {}), {
        ...debug, caPem: fs.readFileSync(ca, 'utf8')
    });
});

test('独立核对 ADB 与 HDC 两份文件，跳过多设备，回读失败不影响另一端', { skip: process.platform === 'win32' }, t => {
    const { work, run } = fixture(t);
    run('prepare', url);
    for (const tool of ['adb', 'hdc']) {
        fs.writeFileSync(path.join(work, tool), '#!/bin/sh\n' + `
echo "$0 $*" >> "$FIXTURE/log"
case "$1" in
    devices) echo "List of devices attached"; echo "device1 device"; echo "other unauthorized"
             if [ -n "$MULTI" ]; then echo "device2 device"; fi; exit 0 ;;
    list) echo "harmony1"; exit 0 ;;
    -s) [ "$2" = device1 ] || exit 50; folder=android ;;
    -t) [ "$2" = harmony1 ] || exit 50; folder=harmony ;;
    *) exit 51 ;;
esac
shift 2
if [ "$1" = file ]; then shift; fi
remote="$FIXTURE/$folder"
case "$1" in
    shell) [ "$2" = mkdir ] || exit 52; /bin/mkdir -p "$remote$3" ;;
    push|send) /bin/cp "$2" "$remote$3" ;;
    pull|recv) /bin/cp "$remote$2" "$3" || exit 53
               if [ "$folder" = android ] && [ -n "$CORRUPT" ]; then echo broken >> "$3"; fi ;;
    *) exit 54 ;;
esac
`, { mode: 0o700 });
    }
    const good = run('send', 'all');
    for (const label of ['Android', '鸿蒙']) {
        assert.ok(good.includes(label + ' 已交付并核验 部署地址.json 和 信任证书.crt'));
    }
    const bad = run('send', 'all', true, { CORRUPT: '1' });
    assert.match(bad, /Android.*未能核验/);
    assert.match(bad, /鸿蒙 已交付并核验/);
    fs.writeFileSync(path.join(work, 'log'), '');
    assert.match(run('send', 'android', true, { MULTI: '1' }), /仅连接一台/);
    assert.doesNotMatch(fs.readFileSync(path.join(work, 'log'), 'utf8'), /push|send|mkdir/);
});

test('六系统成对入口只准备资料，无唤起、安装或等待 App 回执', () => {
    for (const platform of ['MacOS', 'Ubuntu', 'Debian', 'RockyLinux', 'AlibabaCloudLinux', 'Windows']) {
        const ext = platform === 'Windows' ? 'ps1' : platform === 'MacOS' ? 'command' : 'sh';
        for (const action of ['部署', '反部署']) {
            const file = '【' + platform + '】' + action + '.' + ext;
            const body = fs.readFileSync(path.join(root, '部署', platform, file, file), 'utf8');
            assert.match(body, /移动端联调\/mobile\.mjs/);
            assert.match(body, /可手动运行 iOS、Android 或鸿蒙任一端/);
            assert.match(body, /(?:mobile_files|Invoke-MobileDeploymentTool) clear/);
            assert.doesNotMatch(body, /device process launch|--activate\b|simctl (boot|launch|install)|JobsIMCapture\.app|Debug-Deployment-Applied|am start|aa start/);
        }
    }
});
