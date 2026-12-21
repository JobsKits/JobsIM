import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { mkdtemp, readFile, readdir, rm, writeFile } from 'node:fs/promises'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { test } from 'node:test'
import { checksum, identify, manifest } from './artifacts.mjs'

const script = fileURLToPath(new URL('./verify.mjs', import.meta.url))
const names = ['jobs-relay', 'jobs-mesh'].map(name => name + (process.platform === 'win32' ? '.exe' : ''))

// Header fixtures exercise the parser only. They are never launched or counted
// as evidence for an OS other than the one currently running the test.
function mach() {
  const b = Buffer.alloc(256)
  b.writeUInt32LE(0xfeedfacf)
  b.writeUInt32LE(0x100000c, 4)
  b.writeUInt32LE(2, 12)
  return b
}

function pe() {
  const b = Buffer.alloc(256)
  b.writeUInt16LE(0x5a4d)
  b.writeUInt32LE(128, 60)
  b.writeUInt32LE(0x4550, 128)
  b.writeUInt16LE(0x8664, 132)
  return b
}

test('Mach-O, universal, ELF and PE headers', () => {
  assert.deepEqual(identify(mach()), { os: 'darwin', architectures: ['arm64'] })
  assert.deepEqual(identify(pe()), { os: 'win32', architectures: ['x64'] })
  const fat = Buffer.alloc(256)
  fat.writeUInt32BE(0xcafebabe)
  fat.writeUInt32BE(2, 4)
  fat.writeUInt32BE(0x1000007, 8)
  fat.writeUInt32BE(0x100000c, 28)
  assert.deepEqual(identify(fat), { os: 'darwin', architectures: ['x64', 'arm64'] })
  const elf = Buffer.alloc(256)
  elf.writeUInt32BE(0x7f454c46)
  elf[4] = 2
  elf[5] = 1
  elf.writeUInt16LE(3, 16)
  elf.writeUInt16LE(183, 18)
  assert.deepEqual(identify(elf), { os: 'linux', architectures: ['arm64'] })
  elf.writeUInt16LE(62, 18)
  assert.deepEqual(identify(elf), { os: 'linux', architectures: ['x64'] })
  assert.throws(() => identify(Buffer.alloc(8)), /truncated_header/)
  assert.throws(() => identify(Buffer.alloc(256)), /unknown_binary_format/)
  const truncated = pe()
  truncated.writeUInt32LE(65536, 60)
  assert.throws(() => identify(truncated), /invalid_pe/)
})

async function scratch(t) {
  const dir = await mkdtemp(join(tmpdir(), 'jobs-relay-tool-test-'))
  t.after(() => rm(dir, { recursive: true, force: true, maxRetries: 5 }))
  return dir
}

test('digest format, BOM, CRLF, missing and duplicate entries', async t => {
  const dir = await scratch(t)
  assert.equal(await manifest(dir, names), null)
  const path = join(dir, 'SHA256SUMS')
  const [a, b] = names
  const first = 'f'.repeat(64) + '  ' + a + '\r\n'
  const second = 'a'.repeat(64) + ' *' + b + '\r\n'
  await writeFile(path, '\uFEFF' + first + second)
  assert.equal((await manifest(dir, names)).size, 2)
  await writeFile(path, first + first + second)
  await assert.rejects(manifest(dir, names), /duplicate_checksum/)
  await writeFile(path, first)
  await assert.rejects(manifest(dir, names), /missing_checksum_entry/)
})

function reject(dir, destination) {
  const run = spawnSync(process.execPath, [script, dir, '--out', destination], {
    encoding: 'utf8', timeout: 12000, windowsHide: true,
    env: { ...process.env, TMPDIR: dir, TEMP: dir, TMP: dir, JR_KEY: 'private-test-value' }
  })
  assert.equal(run.status, 1)
  assert.equal(run.stderr, '')
  assert.ok(!run.stdout.includes('private-test-value') && !run.stdout.includes('jobs-relay-tool-test-'))
  const report = JSON.parse(run.stdout)
  assert.equal(report.ok, false)
  assert.equal(report.checks.versions.state, 'skipped')
  return report
}

test('foreign binary and digest mismatch stop before execution, reports never overwrite', async t => {
  const dir = await scratch(t)
  for (const name of names) await writeFile(join(dir, name), process.platform === 'win32' ? mach() : pe())
  const sha = await checksum(join(dir, names[0]))
  const path = join(dir, 'SHA256SUMS')
  const output = join(dir, 'result.json')
  await writeFile(path, names.map(n => '0'.repeat(64) + '  ' + n).join('\n'))
  const mismatch = reject(dir, output)
  assert.equal(mismatch.checks.artifacts.error, 'checksum_mismatch')
  assert.deepEqual(JSON.parse(await readFile(output, 'utf8')), mismatch)
  assert.equal(reject(dir, output).checks.host.error, 'output_exists')
  assert.deepEqual(JSON.parse(await readFile(output, 'utf8')), mismatch)
  await writeFile(path, names.map(n => sha + '  ' + n).join('\n'))
  assert.equal(reject(dir, join(dir, 'os.json')).checks.artifacts.error, 'wrong_os')
  assert.equal((await readdir(dir)).length, 5)
})
