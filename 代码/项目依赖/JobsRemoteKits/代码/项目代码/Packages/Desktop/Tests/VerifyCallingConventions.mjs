/**
 * Supplementary ABI rehearsal. The final executable is always a MacOS Mach-O.
 * This does not load a target archive, test a target OS or replace VerifyTargets/VerifyHost.
 */
import { execFileSync } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import assert from 'node:assert/strict';

if (process.platform !== 'darwin') throw Error('This supplementary rehearsal requires MacOS.');
const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const core = resolve(root,'../../Core');
const llvm = process.env.LLVM_HOME || ['/opt/homebrew/opt/llvm','/usr/local/opt/llvm'].find(
  prefix => existsSync(join(prefix,'bin/llvm-link')));
const tool = file => llvm ? join(llvm, 'bin', file) : file;
const api = [...readFileSync(join(core,'Include/JobsRemoteKits.h'),'utf8').matchAll(/\b(jr_[a-z_]+)\(/g)].map(m => m[1]);
const jobs = [
  ['x86_64-pc-windows-gnu', 'win64cc', 'ms_abi'],
  ['x86_64-unknown-linux-gnu', 'x86_64_sysvcc', 'sysv_abi'],
];
for (const [target, cc, abi] of jobs) {
  const dir = mkdtempSync(join(tmpdir(), 'jr-abi-'));
  const run = (file, ...args) => execFileSync(file, args, {cwd:dir, stdio:'inherit', timeout:120000});
  try {
    run('rustc', '--target', target, '--crate-type', 'lib', '--edition=2024', '--emit=llvm-ir',
      '-C','panic=abort','-O',join(core,'Sources/Session.rs'),'-o','session.ll');
    for (const [file, name] of [[join(core,'Sources/Mapping.cpp'),'mapping'],[join(root,'Tests/Contract.cpp'),'contract']]) {
      run(tool('clang++'),'--no-default-config','--target='+target,'-ffreestanding','-fno-exceptions',
        '-fno-rtti','-fno-stack-protector','-fPIC','-O2','-std=c++17','-I'+join(root,'Include'),
        '-I'+join(core,'Include'),'-S','-emit-llvm',file,'-o',name+'.ll');
    }
    run(tool('llvm-link'),'session.ll','mapping.ll','contract.ll','-S','-o','target.ll');
    const ir = readFileSync(join(dir,'target.ll'),'utf8');
    assert(ir.includes('target triple = "' + target + '"'));
    // C calling conventions would otherwise silently change when lowered as Mach-O.
    // llvm-link already coalesced the C++ inline functions. Mach-O does not use COMDAT groups.
    const definitions = new Set();
    const calls = new Set();
    const result = ir.split('\n').map(line => {
      if (/^\$[^ ]+ = comdat any$/.test(line)) return '';
      const symbol = line.match(/@((?:jr_|_ZN4jobs)[^( ]+)\(/)?.[1];
      if (!symbol) return line;
      if (line.startsWith('define ')) {
        definitions.add(symbol);
        return line.replace(/^(define (?:(?:linkonce_odr|dso_local) )*)/, '$1'+cc+' ').replace(' comdat ',' ');
      }
      if (line.includes(' call ')) {
        calls.add(symbol);
        return line.replace(' call ', ' call '+cc+' ');
      }
      throw Error('Review changed LLVM IR for '+symbol);
    }).join('\n');
    for (const symbol of [...api,...calls,'jr_desktop_contract']) assert(definitions.has(symbol), symbol);
    for (const symbol of api) assert(calls.has(symbol), 'Contract no longer exercises '+symbol);
    writeFileSync(join(dir,'check.ll'),result);
    run(tool('llvm-as'),'check.ll','-o','check.bc');
    run(tool('llc'),'-filetype=obj','-mtriple=x86_64-apple-macos11.0.0','check.bc','-o','check.o');
    writeFileSync(join(dir,'main.cpp'),
      'extern "C" __attribute__(('+abi+')) int jr_desktop_contract();\nint main() { return jr_desktop_contract(); }\n');
    run('/usr/bin/clang++','-arch','x86_64','-mmacosx-version-min=11','-O2','main.cpp','check.o','-o','check');
    run('/usr/bin/arch','-x86_64',join(dir,'check'));
    console.log(target, cc, 'MacOS Mach-O x86_64, contract 0, C API calls', api.length);
  } finally {
    rmSync(dir,{recursive:true, force:true});
  }
}
