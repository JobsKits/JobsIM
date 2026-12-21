/** Cross-link only the desktop wrapper contract, with no target runtime or system libraries. */
import { execFileSync } from 'node:child_process';
import { existsSync, mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = dirname(dirname(fileURLToPath(import.meta.url)));
const llvm = process.env.LLVM_HOME || ['/opt/homebrew/opt/llvm', '/usr/local/opt/llvm'].find(p => existsSync(join(p, 'bin/llvm-readobj')));
const tool = n => llvm ? join(llvm, 'bin', n) : n;
const exec = (program, args) => execFileSync(program, args, { cwd: root, encoding: 'utf8' }).trim();
const host = exec('rustc', ['-vV']).match(/^host: (.+)$/m)[1];
const sysroot = exec('rustc', ['--print', 'sysroot']);
const lld = join(sysroot, 'lib', 'rustlib', host, 'bin', process.platform === 'win32' ? 'rust-lld.exe' : 'rust-lld');
const temp = mkdtempSync(join(tmpdir(), 'jr-desktop-'));
try {
  for (const target of ['x86_64-unknown-linux-gnu', 'x86_64-pc-windows-gnu']) {
    const windows = target.endsWith('windows-gnu');
    const lib = join(root, '../../Core/Dist', target, 'libJobsRemoteKits.a');
    const object = join(temp, 'contract.o');
    const output = join(temp, windows ? 'contract.dll' : 'contract.so');
    exec(tool('clang++'), ['--no-default-config', '--target=' + target, '-std=c++17', '-O2',
      '-Wall', '-Wextra', '-Werror', '-ffreestanding', '-fno-exceptions', '-fno-rtti', '-fno-stack-protector',
      '-fPIC', '-IInclude', '-I../../Core/Include', '-c', 'Tests/Contract.cpp', '-o', object]);
    exec(lld, windows
      ? ['-flavor', 'link', '/dll', '/noentry', '/nodefaultlib', '/machine:x64', '/export:jr_desktop_contract', object, lib, '/out:' + output]
      : ['-flavor', 'gnu', '-shared', '--no-undefined', object, lib, '-o', output]);
    const symbols = exec(tool('llvm-readobj'), [windows ? '--coff-exports' : '--dyn-symbols', output]);
    if (!symbols.includes('Name: jr_desktop_contract') || !symbols.includes('Arch: x86_64')) {
      throw Error('导出函数或目标架构不匹配 ' + target);
    }
    console.log(target, 'linked jr_desktop_contract');
  }
} finally {
  rmSync(temp, { recursive: true, force: true });
}
