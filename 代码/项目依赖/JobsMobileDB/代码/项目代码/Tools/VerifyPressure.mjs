// Run the archived MacOS probes in their original layout without modifying the reports or their manifests.
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { copyFileSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { parseArgs } from 'node:util'

const { values, positionals } = parseArgs({ allowPositionals: true, options: { site: { type: 'boolean' }, apple: { type: 'string' } } })
const [batch] = positionals
assert.ok(positionals.length === 1 && /^20261220-0[2-8]$/.test(batch),
  'node VerifyPressure.mjs 20261220-08 [--site] [--apple JobsMobileDB.xcframework]')
const product = fileURLToPath(new URL('../../../', import.meta.url))
const report = join('.项目相关报告', '压测', '0.1.0-dev', 'MacOS', batch)
const temp = mkdtempSync(join(tmpdir(), 'jmdb-verify-'))
const digest = file => createHash('sha256').update(readFileSync(file)).digest('hex')

function copy(name, target) {
  const input = join(product, name)
  assert.equal(realpathSync(input), resolve(input), name)
  const output = join(temp, target)
  mkdirSync(dirname(output), { recursive: true })
  copyFileSync(input, output)
}

try {
  const manifest = readFileSync(join(product, report, 'SHA256SUMS'), 'utf8')
  let external = 0
  let files = 0
  for (const line of manifest.trimEnd().split('\n')) {
    const [, expected, name] = /^([a-f0-9]{64})  (.+)$/.exec(line)
    // External source references belong to the version checked out on the original measurement date.
    if (name.startsWith('../')) {
      external++
      continue
    }
    assert.ok(!name.includes('\\') && name.split('/').every(part => part && part !== '.' && part !== '..'), name)
    const path = join(report, name)
    if (name === 'README.md') {
      if (digest(join(product, path)) !== expected) console.warn('README.md 已更新，原始摘要未更改。')
      continue
    }
    copy(path, path)
    assert.equal(digest(join(temp, path)), expected, name)
    files++
  }
  console.log(batch, '批内样本和程序已核对', files, '项，未核对历史外部源码', external, '项。')
  if (batch >= '20261220-06') {
    const framework = values.apple ? realpathSync(values.apple) : join(product, '代码/项目代码/Packages/Apple/JobsMobileDB.xcframework')
    for (const abi of ['ios-arm64', 'ios-arm64_x86_64-simulator']) {
      const path = 'Packages/Apple/JobsMobileDB.xcframework/' + abi + '/libJobsMobileDB.a'
      const binary = join(framework, abi, 'libJobsMobileDB.a')
      const device = abi === 'ios-arm64' ? 'Phone1' : 'Simulator'
      const receipt = readFileSync(join(temp, report, 'iOS', device, 'Metrics.txt'), 'utf8')
      assert.ok(receipt.includes(digest(binary)), batch + ' ' + abi + ' 版本不符，请用 --apple 指定原批次的 JobsMobileDB.xcframework。')
      mkdirSync(dirname(join(temp, path)), { recursive: true })
      copyFileSync(binary, join(temp, path))
    }
  }
  if (values.site) {
    assert.equal(batch, '20261220-08', '当前官网使用 20261220-08 批次。')
    copy('官网/Src/page.html.in', 'Site/public/index.html')
  }
  execFileSync(process.execPath, ['Verify.mjs', ...(values.site ? ['--site'] : [])],
    { cwd: join(temp, report), stdio: 'inherit' })
} finally {
  rmSync(temp, { recursive: true, force: true })
}
