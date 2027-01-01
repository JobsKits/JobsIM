/** Verify the packaged libraries instead of compiling a test-only variant. */
import { execFileSync } from 'node:child_process';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = dirname(fileURLToPath(import.meta.url));
const host = execFileSync('rustc', ['-vV'], { encoding: 'utf8' }).match(/^host: (.+)$/m)[1];
const temp = mkdtempSync(join(tmpdir(), 'jr-verify-'));
const binary = join(temp, process.platform === 'win32' ? 'jr_tests.exe' : 'jr_tests');
const run = (program, args) => execFileSync(program, args, { cwd: root, stdio: 'inherit' });
try {
  run(process.execPath, ['Tests/Wasm.mjs']);
  run(process.env.CXX || 'c++', ['-std=c++17', '-O2', '-Wall', '-Wextra', '-Werror', '-pthread',
    '-IInclude', 'Tests/Native.cpp', join('Dist', host, 'libJobsRemoteKits.a'), '-o', binary]);
  run(binary, []);
} finally {
  rmSync(temp, { recursive: true, force: true });
}
