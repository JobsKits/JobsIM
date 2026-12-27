// Created by Jobs on 2026年12月25日，星期五.
// 三个手动构建入口共享一份公开资料。真机传输不参与构建就绪判定。
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { createHash, randomBytes, X509Certificate } from 'node:crypto';
import { execFileSync } from 'node:child_process';

const address = '部署地址.json';
const certificate = '信任证书.crt';
const marker = '.jobsim-mobile-v1';
const sha = bytes => createHash('sha256').update(bytes).digest('hex');
const stat = file => fs.lstatSync(file, { throwIfNoEntry: false });
const owned = info => !process.getuid || info.uid === process.getuid();

function check(condition, message) {
    if (!condition) throw new Error(message);
}

function directory(dir) {
    const info = stat(dir);
    check(info?.isDirectory() && owned(info), '请检查目录及归属 ' + dir);
}

function read(file) {
    const info = stat(file);
    check(info?.isFile() && owned(info) && info.size > 0 && info.size <= 65535, '文件无效 ' + file);
    return fs.readFileSync(file);
}

function receipt(state) {
    const { mode, deploymentId, url } = JSON.parse(read(path.join(state, 'frontend-build.json')));
    check(['online', 'debug'].includes(mode) && /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(deploymentId),
        '构建收据模式或实例身份无效。');
    check(typeof url === 'string' && /^https:\/\/[a-zA-Z0-9.-]+:[1-9]\d{0,4}$/.test(url) &&
        new URL(url).hostname, '构建收据缺少有效 HTTPS 地址或端口。');
    return { mode, deploymentId, url };
}

// 只重新生成白名单字段，穿透模式保留已验真的局域网 origin。
function publicFiles(state, build, target) {
    const connection = JSON.parse(read(path.join(state, 'connection.json')));
    check(connection.deploymentId === build.deploymentId, '连接描述和构建收据属于不同实例。');
    const files = new Map();
    const descriptor = { ...build, name: 'JobsIM', protocolVersion: '1' };
    if (build.mode === 'debug') {
        const host = new URL(build.url).hostname;
        check(target === build.url && target.startsWith('https://' + host + ':') &&
            /^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)/.test(host) &&
            /^\d+\.\d+\.\d+\.\d+$/.test(host), '本轮局域网地址与构建收据不符。');
        const tunnel = connection.tlsTrust === 'system' && connection.originCaSha256;
        check(tunnel ? !connection.originURL || connection.originURL === target : connection.url === target,
            '局域网地址与连接描述不符。');
        directory(path.join(state, 'TLS'));
        const pem = read(path.join(state, 'TLS', 'ca.crt'));
        const ca = new X509Certificate(pem);
        const fingerprint = tunnel || connection.caSha256;
        check(ca.ca && Date.parse(ca.validFrom) <= Date.now() && Date.now() <= Date.parse(ca.validTo) &&
            ca.toString().trim() === pem.toString().replaceAll('\r\n', '\n').trim() &&
            ca.fingerprint256 === fingerprint?.toUpperCase(), '须提供有效、指纹匹配的单张公开 CA。');
        descriptor.caSha256 = ca.fingerprint256;
        files.set(certificate, pem);
    } else {
        check(target === 'online' && new URL(connection.url).origin === new URL(build.url).origin,
            '正式地址与构建收据不符。');
        descriptor.tlsTrust = 'system';
    }
    files.set(address, Buffer.from(JSON.stringify(descriptor) + '\n'));
    return files;
}

function manifest(files) {
    return JSON.stringify(Object.fromEntries([...files].map(([name, bytes]) => [name, sha(bytes)]))) + '\n';
}

// 只有完整、未被改动的既有交付目录才允许轮换或撤回。
function inspect(dir) {
    directory(dir);
    const names = fs.readdirSync(dir);
    const files = new Map();
    for (const name of [certificate, address]) {
        if (names.includes(name)) files.set(name, read(path.join(dir, name)));
    }
    check(files.has(address) && names.length === files.size + 1 &&
        read(path.join(dir, marker)).toString() === manifest(files), '移动端资料被改动，已保留原目录 ' + dir);
    return files;
}

function withdraw(dir, expected) {
    check(manifest(inspect(dir)) === manifest(expected), '资料已变化，取消清理。');
    for (const name of [...expected.keys(), marker]) fs.unlinkSync(path.join(dir, name));
    fs.rmdirSync(dir);
}

function publish(dir, files) {
    const previous = stat(dir) && inspect(dir);
    if (previous && manifest(previous) === manifest(files)) return;
    const pending = fs.mkdtempSync(dir + '.new-');
    const backup = pending + '.previous';
    try {
        for (const [name, bytes] of [...files, [marker, manifest(files)]]) {
            fs.writeFileSync(path.join(pending, name), bytes, { flag: 'wx', mode: 0o600 });
        }
        check(manifest(inspect(pending)) === manifest(files), '移动端构建资料回读失败。');
        if (previous) fs.renameSync(dir, backup);
        fs.renameSync(pending, dir);
    } catch (error) {
        if (stat(backup) && !stat(dir)) fs.renameSync(backup, dir);
        if (stat(pending)) {
            for (const name of [...files.keys(), marker]) fs.rmSync(path.join(pending, name), { force: true });
            fs.rmdirSync(pending);
        }
        throw error;
    }
    if (previous) withdraw(backup, previous);
}

function transfer(platform, files) {
    const android = platform === 'android';
    const tool = android ? 'adb' : 'hdc';
    const label = android ? 'Android' : '鸿蒙';
    const run = (...args) => execFileSync(tool, args, {
        timeout: 8000, killSignal: 'SIGKILL', windowsHide: true, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe']
    }).trim();
    const listing = android ? run('devices') : run('list', 'targets');
    const targets = listing.split(/\r?\n/).map(line => line.trim().split(/\s+/))
        .filter(([id, status]) => android ? status === 'device' : !status && id !== 'Empty' && id !== '[Empty]')
        .map(([id]) => id);
    if (targets.length !== 1 || !/^[a-z0-9][a-z0-9._:-]*$/i.test(targets[0])) {
        console.log(label + ' 直传跳过，请仅连接一台已授权设备，或手动导入。');
        return;
    }
    const device = (...args) => run(android ? '-s' : '-t', targets[0], ...args);
    const parent = android ? '/sdcard/Download' : '/storage/media/100/local/files/Docs';
    const remote = parent + '/JobsIM-' + randomBytes(6).toString('hex');
    const work = fs.mkdtempSync(path.join(os.tmpdir(), 'JobsIM-mobile-'));
    try {
        device('shell', 'mkdir', remote);
        for (const [name, bytes] of files) {
            const source = path.join(work, name);
            const copy = path.join(work, 'verified-' + name);
            fs.writeFileSync(source, bytes, { flag: 'wx', mode: 0o600 });
            const target = remote + '/' + name;
            if (android) {
                device('push', source, target);
                device('pull', target, copy);
            } else {
                device('file', 'send', source, target);
                device('file', 'recv', target, copy);
            }
            check(read(copy).equals(bytes), '设备回读不符。');
        }
        console.log(label + ' 已交付并核验 ' + [...files.keys()].reverse().join(' 和 ') + '，目录 ' + remote);
    } finally {
        fs.rmSync(work, { recursive: true, force: true });
    }
}

function main([action, repo, state, target]) {
    check(['prepare', 'send', 'clear'].includes(action) && path.isAbsolute(repo) && path.isAbsolute(state),
        '移动端联调须由本期部署入口调用。');
    directory(repo);
    directory(state);
    const local = path.join(repo, '.jobsim-local');
    const dir = path.join(local, 'mobile');
    if (action === 'clear' && !stat(local)) return;
    const build = receipt(state);
    if (action === 'prepare') {
        const files = publicFiles(state, build, target);
        if (!stat(local)) fs.mkdirSync(local, { mode: 0o700 });
        directory(local);
        // MacOS 默认调试实例另有身份引用，避免显式实例覆盖后导致三端指向不同。
        const ref = path.join(local, 'instance.ref');
        if (build.mode === 'debug' && stat(ref)) {
            const [version, key, id, uid, ...extra] = read(ref).toString().trimEnd().split(/\r?\n/);
            check(version === 'JobsIM-instance-ref-v1' && /^[0-9a-f]{16}$/.test(key) &&
                id === build.deploymentId && (!process.getuid || uid === String(process.getuid())) && !extra.length,
                '本期默认调试实例与部署收据不符，保留原有移动端资料。');
        }
        publish(dir, files);
        check(manifest(inspect(dir)) === manifest(files), '未能核实本轮移动端资料。');
        for (const name of [...files.keys()].reverse()) console.log('移动端构建文件：' + path.join(dir, name));
        return;
    }
    directory(local);
    if (action === 'clear' && !stat(dir)) return;
    const files = inspect(dir);
    const saved = JSON.parse(files.get(address));
    check(saved.deploymentId === build.deploymentId && saved.url === build.url && saved.mode === build.mode,
        '移动端资料与本轮部署不匹配，保留原件。');
    if (action === 'clear') return withdraw(dir, files);
    check(['all', 'android', 'harmony'].includes(target), '未知设备类型。');
    const current = publicFiles(state, build, build.mode === 'debug' ? build.url : 'online');
    check(manifest(files) === manifest(current), '移动端构建资料已变化，取消传送。');
    for (const platform of target === 'all' ? ['android', 'harmony'] : [target]) {
        try {
            transfer(platform, files);
        } catch (error) {
            const label = platform === 'android' ? 'Android（ADB）' : '鸿蒙（HDC）';
            const reason = error.code === 'ENOENT' ? '工具或回读文件不可用' : '未能核验全部文件';
            console.log(label + ' 直传跳过，' + reason + '。可从本机路径手动导入。');
        }
    }
}

try {
    main(process.argv.slice(2));
} catch (error) {
    console.error('移动端资料处理失败，' + (error instanceof SyntaxError ? '部署文件格式有误。' : error.message));
    process.exitCode = 2;
}
