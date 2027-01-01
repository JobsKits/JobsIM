/** Build and run the actual C++ demo on the current desktop. No network or UI required. */
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { arch, platform, release, tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import assert from 'node:assert/strict';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const windows = platform() === 'win32';
const mac = platform() === 'darwin';
const targets = new Map([
  ['darwin', 'MacOS'], ['win32', 'WindowsOS'], ['debian', 'Debian'],
  ['ubuntu', 'Ubuntu'], ['rocky', 'RockyLinux'], ['alinux', 'AlibabaCloudLinux'],
]);
function identify() {
  if (platform() !== 'linux') return {id: platform(), version: release()};
  const file = ['/etc/os-release', '/usr/lib/os-release'].find(existsSync);
  if (!file) throw Error('Missing os-release. Unable to identify this distribution.');
  const fields = readFileSync(file, 'utf8');
  const field = name => fields.match(new RegExp('^'+name+'=["\x27]?([a-zA-Z0-9._-]+)["\x27]?$', 'm'))?.[1];
  const id = field('ID'), version = field('VERSION_ID');
  if (!id || !version) throw Error('Expected ID and VERSION_ID in os-release');
  return {id, version};
}
const info = identify();
const system = targets.get(info.id);
const requested = process.argv.slice(2);
if (!system || requested.length > 1 || (requested.length && requested[0] !== system)) {
  throw Error('Detected '+info.id+'. Expected one matching system name: '+[...targets.values()].join(', '));
}
if (arch() !== 'x64' && !(mac && arch() === 'arm64')) throw Error('Missing archive for '+arch());

const binaryDir = mkdtempSync(join(tmpdir(), 'JobsRemoteKits Desktop '));
const command = (file, args, input = '') => execFileSync(file, args, {
  cwd: binaryDir, input, encoding: 'utf8', windowsHide: true, timeout: 120000,
}).replaceAll('\r\n', '\n');
const digest = path => createHash('sha256').update(readFileSync(path)).digest('hex');

try {
  // Pin the native generator and require a matching core archive in the produced link command.
  const cmake = process.env.CMAKE || 'cmake';
  const ctest = process.env.CTEST || 'ctest';
  const expected = mac ? (arch() === 'arm64' ? 'aarch64' : 'x86_64') + '-apple-darwin'
    : windows ? 'x86_64-pc-windows-gnu' : 'x86_64-unknown-linux-gnu';
  const archived = resolve(root, '../../Core/Dist', expected, 'libJobsRemoteKits.a');
  const archiveHash = digest(archived);
  command(cmake, ['-S', root, '-B', binaryDir, '-G', windows ? 'Ninja' : 'Unix Makefiles',
    '-DCMAKE_BUILD_TYPE=Release', ...(mac ? ['-DCMAKE_OSX_ARCHITECTURES='+(arch()==='x64'?'x86_64':'arm64')] : [])]);
  const output = command(cmake, ['--build',binaryDir,'--verbose']);
  assert(output.includes(expected), 'Build did not use expected target archive '+expected);
  const tests = command(ctest, ['--output-on-failure','-R','^DesktopSession$']);
  assert.match(tests, /DesktopSession\s+\.+\s*Passed/);
  const program = join(binaryDir, windows ? 'jobs_remote_demo.exe' : 'jobs_remote_demo');
  assert.equal(command(program,['--verify']).trim(),'JobsRemoteKits Desktop contract 0');

  // Check actual interactive output line-by-line, including both kinds of session termination.
  const cases = [
    ['未共享','request','blocked'], ['未共享','share'], ['仅观看','click 0 0','blocked'],
    ['仅观看','request'], ['待授权','deny'], ['仅观看','allow','blocked'],
    ['仅观看','request'], ['待授权','allow'], ['控制中','click 300 120','(600, 240)'],
    ['控制中','click 401 120','blocked'], ['控制中','click 400 240','(799, 479)'],
    ['控制中','revoke'], ['仅观看','click 300 120','blocked'], ['仅观看','stop'],
    ['未共享','click 300 120','blocked'], ['未共享','quit'],
  ];
  const transcript = command(program, [], cases.map(([,key]) => key+'\n').join(''));
  const expectedOutput = cases.map(([phase, , result]) => {
    const action = result === 'blocked' ? '已拦截，请检查命令、坐标或控制权限。\n'
      : result ? '已接受 '+result+'\n' : '';
    return phase+' > '+action;
  }).join('');
  assert(transcript.endsWith(expectedOutput), 'Unexpected terminal interaction:\n'+transcript);
  assert(command(program, [], 'share\nrequest\nallow\n').endsWith('控制中 > '), 'EOF did not exit cleanly');
  console.log(JSON.stringify({
    system, ...info, kernel:release(), processArch:arch(), target:expected, archiveSHA256:archiveHash,
    programSHA256:digest(program), contract:0, scriptedInputs:cases.length, eof:true,
  }, null, 2));
} finally {
  rmSync(binaryDir, {recursive:true, force:true});
}
