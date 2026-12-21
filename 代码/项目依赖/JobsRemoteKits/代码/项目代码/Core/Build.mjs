/** Build JobsRemoteKits without Cargo dependencies or a JavaScript package install. */
import { execFileSync } from 'node:child_process';
import { chmodSync, copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = dirname(fileURLToPath(import.meta.url));
const output = join(root, 'Dist');
const { LLVM_HOME, WASM_SYSROOT } = process.env;
const llvm = LLVM_HOME || ['/opt/homebrew/opt/llvm', '/usr/local/opt/llvm'].find(p => existsSync(join(p, 'bin/llvm-ar')));
const tool = name => llvm ? join(llvm, 'bin', name) : name;
const exec = (program, args) => execFileSync(program, args, { cwd: root, encoding: 'utf8', stdio: ['ignore', 'pipe', 'inherit'] }).trim();
const host = exec('rustc', ['-vV']).match(/^host: (.+)$/m)[1];
const sysroot = exec('rustc', ['--print', 'sysroot']);
const wasm = 'wasm32-unknown-unknown';
const targets = new Map([
  ['aarch64-apple-darwin', 'arm64-apple-macos11.0'],
  ['x86_64-apple-darwin', 'x86_64-apple-macos11.0'],
  ['aarch64-apple-ios', 'arm64-apple-ios14.0'],
  ['aarch64-apple-ios-sim', 'arm64-apple-ios14.0-simulator'],
  ['x86_64-apple-ios', 'x86_64-apple-ios14.0-simulator'],
  ['aarch64-linux-android', 'aarch64-linux-android24'],
  ['aarch64-unknown-linux-ohos', 'aarch64-linux-ohos'],
  ['x86_64-unknown-linux-gnu', 'x86_64-linux-gnu'],
  ['x86_64-pc-windows-gnu', 'x86_64-w64-windows-gnu'],
  [wasm, wasm],
]);
const requested = process.argv.slice(2);
const selected = requested.length === 0 ? [host] : requested[0] === 'all' ? [...targets.keys()] : requested;
const api = [...readFileSync(join(root, 'Include/JobsRemoteKits.h'), 'utf8').matchAll(/\b(jr_[a-z_]+)\(/g)].map(m => m[1]);

function build(target) {
  const triple = targets.get(target);
  if (!triple) throw Error('未知目标 ' + target);
  const web = target === wasm;
  const sdk = web && WASM_SYSROOT ? WASM_SYSROOT : sysroot;
  if (!existsSync(join(sdk, 'lib', 'rustlib', target, 'lib'))) {
    throw Error('缺少目标标准库，请先准备 rustup target add ' + target);
  }
  const folder = web ? output : join(output, target);
  mkdirSync(folder, { recursive: true });
  const temp = mkdtempSync(join(tmpdir(), 'jr-compile-'));
  try {
    const session = join(temp, 'Session.o');
    const mapping = join(temp, 'Mapping.o');
    const name = web ? 'remote.wasm' : 'libJobsRemoteKits.a';
    const result = join(temp, name);
    exec('rustc', ['--sysroot', sdk, '--target', target, '--crate-type', 'lib',
      '--edition=2024', '--emit=obj', '-C', 'panic=abort', '-O', 'Sources/Session.rs', '-o', session]);
    exec(tool('clang++'), ['--no-default-config', '--target=' + triple, '-ffreestanding', '-fno-exceptions',
      '-fno-rtti', '-fno-stack-protector', '-fPIC', '-O2', '-std=c++17', '-IInclude', '-c', 'Sources/Mapping.cpp', '-o', mapping]);
    if (web) {
      const lld = join(sysroot, 'lib', 'rustlib', host, 'bin', process.platform === 'win32' ? 'rust-lld.exe' : 'rust-lld');
      exec(lld, ['-flavor', 'wasm', '--no-entry', '--strip-all', ...api.map(n => '--export=' + n), session, mapping, '-o', result]);
      const module = new WebAssembly.Module(readFileSync(result));
      const symbols = new WebAssembly.Instance(module).exports;
      if (WebAssembly.Module.imports(module).length || api.some(n => typeof symbols[n] !== 'function')) {
        throw Error('WASM 导出与 C 头文件不一致');
      }
    } else {
      exec(tool('llvm-ar'), ['rcsD', result, session, mapping]);
    }
    const dest = join(folder, name);
    copyFileSync(result, dest);
    chmodSync(dest, 0o644);
    console.log(target, name);
  } finally {
    rmSync(temp, { recursive: true, force: true });
  }
}

for (const target of selected) build(target);
