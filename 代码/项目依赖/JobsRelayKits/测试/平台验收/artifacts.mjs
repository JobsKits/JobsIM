// Only platform metadata and binary headers are read here. Never infer a host from a bundle name.
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { createReadStream } from 'node:fs'
import { chmod, copyFile, lstat, open, readFile } from 'node:fs/promises'
import { machine, release } from 'node:os'
import { join } from 'node:path'

export class Rejected extends Error {}
export function requireThat(condition, reason) {
  if (!condition) throw new Rejected(reason)
}

function field(text) {
  return typeof text === 'string' && /^[a-zA-Z0-9._+-]{1,80}$/.test(text) ? text : 'unknown'
}

function normalize(name) {
  return ({
    arm64: 'arm64', aarch64: 'arm64', x86_64: 'x64', amd64: 'x64', x64: 'x64',
    x86: 'ia32', i686: 'ia32', i386: 'ia32', armv7l: 'arm'
  })[name.toLowerCase()] ?? 'unknown'
}

function macValue(file, args) {
  try {
    return execFileSync(file, args, { encoding: 'utf8', timeout: 2500, stdio: ['ignore', 'pipe', 'ignore'] }).trim()
  } catch { return '' }
}

async function distribution() {
  if (process.platform === 'darwin') {
    return { id: 'macos', version: field(macValue('/usr/bin/sw_vers', ['-productVersion'])) }
  }
  if (process.platform === 'win32') return { id: 'windows', version: field(release()) }
  for (const path of ['/etc/os-release', '/usr/lib/os-release']) {
    try {
      const source = await readFile(path, 'utf8')
      return {
        id: field(source.match(/^ID=["']?([a-zA-Z0-9._+-]+)["']?$/m)?.[1]),
        version: field(source.match(/^VERSION_ID=["']?([a-zA-Z0-9._+-]+)["']?$/m)?.[1])
      }
    } catch { /* The second location is the standard fallback on Linux. */ }
  }
  return { id: 'unknown', version: 'unknown' }
}

export async function platformIdentity() {
  let hardware = normalize(machine())
  let translated = false
  if (process.platform === 'darwin') {
    translated = macValue('/usr/sbin/sysctl', ['-n', 'sysctl.proc_translated']) === '1'
    if (translated || macValue('/usr/sbin/sysctl', ['-n', 'hw.optional.arm64']) === '1') hardware = 'arm64'
  } else if (process.platform === 'win32') {
    const physical = normalize(process.env.PROCESSOR_ARCHITEW6432 ?? process.env.PROCESSOR_ARCHITECTURE ?? '')
    if (physical !== 'unknown') hardware = physical
  }
  return {
    os: process.platform, kernel: field(release()), distribution: await distribution(),
    cpu: hardware, runtimeArch: process.arch, node: process.versions.node,
    translationDetected: translated || hardware !== process.arch
  }
}

const machCpus = { 7: 'ia32', 12: 'arm', 0x1000007: 'x64', 0x100000c: 'arm64' }

export function identify(bytes) {
  const result = (os, cpus) => ({ os, architectures: [...new Set(cpus.filter(Boolean))] })
  requireThat(bytes.length >= 64, 'truncated_header')
  if (bytes.readUInt32BE(0) === 0x7f454c46) {
    requireThat([1, 2].includes(bytes[4]) && bytes[5] === 1 && [0, 3].includes(bytes[7])
      && [2, 3].includes(bytes.readUInt16LE(16)), 'invalid_elf')
    const cpu = bytes[4] === 2
      ? ({ 62: 'x64', 183: 'arm64' })[bytes.readUInt16LE(18)]
      : ({ 3: 'ia32', 40: 'arm' })[bytes.readUInt16LE(18)]
    return result('linux', [cpu])
  }
  if (bytes.readUInt16LE(0) === 0x5a4d) {
    const offset = bytes.readUInt32LE(60)
    requireThat(offset + 24 <= bytes.length && bytes.readUInt32LE(offset) === 0x4550, 'invalid_pe')
    return result('win32', [({ 0x8664: 'x64', 0xaa64: 'arm64', 0x14c: 'ia32' })[bytes.readUInt16LE(offset + 4)]])
  }
  if (bytes.readUInt32LE(0) === 0xfeedfacf) {
    requireThat(bytes.readUInt32LE(12) === 2, 'invalid_mach_executable')
    return result('darwin', [machCpus[bytes.readUInt32LE(4)]])
  }
  const fat = bytes.readUInt32BE(0)
  if (fat === 0xcafebabe || fat === 0xcafebabf) {
    const count = bytes.readUInt32BE(4)
    const stride = fat === 0xcafebabe ? 20 : 32
    requireThat(count > 0 && count <= 32 && count * stride + 8 <= bytes.length, 'invalid_universal_header')
    return result('darwin', Array.from({ length: count }, (_, i) => machCpus[bytes.readUInt32BE(8 + i * stride)]))
  }
  throw new Rejected('unknown_binary_format')
}

export async function checksum(path) {
  const sha = createHash('sha256')
  for await (const bytes of createReadStream(path)) sha.update(bytes)
  return sha.digest('hex')
}

export async function manifest(dir, files) {
  const path = join(dir, 'SHA256SUMS')
  let stat
  try { stat = await lstat(path) } catch (error) {
    if (error.code === 'ENOENT') return null
    throw error
  }
  requireThat(stat.isFile() && stat.size < 1024 * 1024, 'invalid_checksum_file')
  const entries = new Map()
  for (const line of (await readFile(path, 'utf8')).replace(/^\uFEFF/, '').split(/\r?\n/)) {
    const match = line.match(/^([0-9a-f]{64})[ \t]+\*?(?:\.\/)?([^/\\]+)$/i)
    if (!match || !files.includes(match[2])) continue
    requireThat(!entries.has(match[2]), 'duplicate_checksum')
    entries.set(match[2], match[1].toLowerCase())
  }
  requireThat(entries.size === files.length, 'missing_checksum_entry')
  return entries
}

export async function copyAndInspect(dir, temp, file) {
  const source = join(dir, file)
  const target = join(temp, file)
  requireThat((await lstat(source)).isFile(), 'not_regular_binary')
  await copyFile(source, target)
  if (process.platform !== 'win32') await chmod(target, 0o700)
  const handle = await open(target, 'r')
  const header = Buffer.alloc(65536)
  try {
    const { bytesRead } = await handle.read(header, 0, header.length, 0)
    return { file, sha256: await checksum(target), ...identify(header.subarray(0, bytesRead)) }
  } finally { await handle.close() }
}
