import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { chmodSync, constants, copyFileSync, lstatSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, realpathSync, renameSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { basename, dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { distFiles } from './files.mjs'
import { checkIndex, checkArtifact } from '../../项目代码/项目依赖/JobsMobileDB/.官网/Src/measurement.mjs'

export const root = resolve(dirname(fileURLToPath(import.meta.url)), '../..')
export const web = join(root, '项目代码/大前端代码/PC／Web端代码/Web')
export const backend = join(root, '项目代码/服务端代码/Go')
const manifest = JSON.parse(readFileSync(new URL('assets.json', import.meta.url)))
const sha = file => createHash('sha256').update(readFileSync(file)).digest('hex')
const location = file => join(root, file)

function run(command, args, cwd = root, extra = {}) {
  return execFileSync(command, args, {
    cwd, encoding: 'utf8', maxBuffer: 32 * 1024 * 1024, env: { ...process.env, ...extra }
  })
}

export function sources(base, files, stage) {
  assert.equal(files.length, new Set(files).size)
  for (const name of files) {
    assert.ok(!name.split('/').some(x => !x || x.startsWith('.')) && !/[\\\r\n]/.test(name), name)
    const input = join(base, name)
    const attrs = lstatSync(input)
    assert.ok(attrs.isFile() && attrs.size > 0 && realpathSync(input) === join(realpathSync(base), name), name)
    if (!/\.(wasm|ttf)$/.test(name)) {
      const text = readFileSync(input, 'utf8')
      assert.ok(!/-----BEGIN [A-Z ]*PRIVATE KEY-----|(?:^|\s)\/Users\/[^/\s]+\//m.test(text), 'Private data in ' + name)
    }
    const dest = join(stage, name)
    mkdirSync(dirname(dest), {recursive: true})
    copyFileSync(input, dest, constants.COPYFILE_EXCL)
    chmodSync(dest, 0o644)
  }
}

function list(base) {
  return readdirSync(base, {recursive:true}).filter(file => {
    const s = lstatSync(join(base, file))
    assert.ok(s.isDirectory() || (s.isFile() && s.size > 0), file)
    return s.isFile()
  }).sort()
}

function archive(stage, output, name) {
  assert.ok(manifest.includes(name), name)
  const file = join(output, name)
  const top = basename(stage)
  const zip = name.endsWith('.zip')
  const opts = {COPYFILE_DISABLE:'1'}
  const children = list(stage)
  assert.ok(children.length)
  if (zip) run('zip', ['-qXr', file, top], dirname(stage), opts)
  else run('tar', ['-czf', file, top], dirname(stage), opts)
  const names = (zip ? run('unzip', ['-Z1', file]) : run('tar', ['-tzf', file]))
    .trimEnd().split('\n').filter(n => !n.endsWith('/')).sort()
  assert.deepEqual(names, children.map(n => top + '/' + n))
  console.log(name, children.length + ' files', sha(file))
}

const targets = [
  ['linux', 'amd64', 'Linux-x86_64'], ['linux', 'arm64', 'Linux-arm64'],
  ['darwin', 'amd64', 'macOS-x86_64'], ['darwin', 'arm64', 'macOS-arm64'],
  ['windows', 'amd64', 'Windows-x86_64']
]

// An empty index publishes no report. A nonempty index may publish exactly one verified batch.
export function publishedReports(results) {
  const files = list(results)
  const index = checkIndex(JSON.parse(readFileSync(join(results, 'latest.json'))))
  const reports = index.batch ? [index.batch + '.json'] : []
  assert.deepEqual(files, [...reports, 'latest.json'].sort(), 'Unexpected or missing benchmark files')
  if (reports.length) {
    const data = readFileSync(join(results, reports[0]))
    assert.equal(createHash('sha256').update(data).digest('hex'), index.sha256, 'Report digest mismatch')
    const report = checkArtifact(JSON.parse(data))
    assert.equal(report.batch, index.batch, 'Report batch mismatch')
    assert.ok(report.measuredAt <= index.through, 'Report newer than index')
  }
  return reports
}

function publicWeb(stage) {
  const dist = join(web, 'Dist')
  const entries = list(dist)
  const assets = entries.filter(n => /^assets\/[a-zA-Z0-9_.-]+\.(css|js)$/.test(n))
  const help = ['JobsIMKits', 'JobsMobileDB'].map(p => 'website/' + p + '/report-help.js')
  const results = 'website/JobsMobileDB/Results'
  const reports = publishedReports(join(dist, results)).map(file => results + '/' + file)
  const expected = [...distFiles, ...assets, ...help, ...reports]
  assert.deepEqual(entries, [...expected].sort(), 'Unexpected or missing public files')
  assert.equal(sha(join(dist,'JobsIMHostChat.js')), sha(location('项目代码/项目依赖/JobsIMKits/项目代码/Web/JobsIMHostChat.js')))
  const html = readFileSync(join(dist, 'index.html'), 'utf8')
  for (const ext of ['.css', '.js']) assert.ok(assets.some(n => n.endsWith(ext) && html.includes(n)))
  sources(dist, expected, join(stage, 'Web'))
}

function licenses(stage, env) {
  const dir = join(stage, 'Licenses')
  mkdirSync(dir)
  copyFileSync(join(run('go', ['env','GOROOT'], backend).trim(), 'LICENSE'), join(dir,'Go.txt'))
  const modules = run('go', ['list', '-mod=readonly', '-deps', '-f',
    '{{if and .Module (not .Module.Main)}}{{.Module.Dir}}|{{.Module.Path}}{{end}}',
    './cmd/jobsimd', './cmd/jobsimops'], backend, env).trim()
  assert.ok(modules.length)
  for (const line of new Set(modules.split('\n'))) {
    const [folder, module] = line.split('|')
    const name = readdirSync(folder).find(file => /^LICENSE(?:\.txt)?$/i.test(file))
    assert.ok(name && /^[A-Za-z0-9./_-]+$/.test(module), module)
    const dest = join(dir, module.replaceAll('/', '_')+'.txt')
    assert.ok(lstatSync(join(folder, name)).isFile())
    copyFileSync(join(folder, name), dest, constants.COPYFILE_EXCL)
  }
}

function application(dir, output) {
  for (const [GOOS, GOARCH, label] of targets) {
    const env = {CGO_ENABLED:'0', GOOS, GOARCH}
    const stage = join(dir, 'JobsIM-' + label)
    const windows = GOOS === 'windows'
    const bin = join(stage, 'bin')
    mkdirSync(bin, {recursive:true})
    run('go', ['build', '-mod=readonly', '-trimpath', '-buildvcs=false', '-o', bin + '/',
      './cmd/jobsimd', './cmd/jobsimops'], backend, env)
    const files = ['jobsimd','jobsimops'].map(n => n + (windows ? '.exe' : ''))
    assert.deepEqual(list(bin), files)
    for (const file of files) {
      const binary = join(bin,file)
      const meta = run('go', ['version','-m',binary])
      for (const [key, value] of Object.entries(env)) assert.ok(meta.includes(key+'='+value), label+' '+key)
      assert.ok(meta.includes('jobsim/backend/cmd/'+file.replace('.exe','')))
      chmodSync(binary, 0o755)
    }
    sources(root, ['LICENSE'], stage)
    publicWeb(stage)
    // Keep ZIP entry names independent of the recipient's legacy codepage.
    if (windows) renameSync(join(stage, 'Web/资源出处.md'), join(stage, 'Web/Sources.md'))
    licenses(stage, env)
    writeFileSync(join(stage, 'Usage.txt'), [
      'JobsIM ' + label + ' · 预编译服务与同源 Web 资源',
      'bin/jobsimd 提供服务，bin/jobsimops 用于运维。Windows 的两个命令带 .exe 后缀。',
      '请先按照同一版本的部署说明准备两个数据库、消息服务、证书及独立的实例目录。',
      '启动网关时用 --web-dir 指定解压后的 Web 目录。部署回执和密钥须在部署环境产生。',
      '该包不含运行中的数据、账号配置、TLS 私钥或移动客户端。交叉编译未覆盖全部目标系统实机运行。',
      'https://github.com/JobsKits/JobsIM'
    ].join('\n')+'\n')
    archive(stage, output, basename(stage) + (windows ? '.zip' : '.tar.gz'))
  }
}

export function build(product, destination) {
  assert.equal(product, 'JobsIM')
  const output = resolve(destination)
  const dir = mkdtempSync(join(tmpdir(), 'jobsim-pack-'))
  try {
    mkdirSync(output, {recursive:true})
    assert.equal(readdirSync(output).length, 0, 'Use an empty output directory')
    const ready = join(dir, 'complete')
    mkdirSync(ready)
    application(dir, ready)
    const expected = manifest.filter(n => n.startsWith(product + '-')).sort()
    assert.deepEqual(list(ready), expected)
    for (const file of expected) copyFileSync(join(ready,file), join(output,file), constants.COPYFILE_EXCL)
  } finally {
    rmSync(dir, {recursive:true, force:true})
  }
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  assert.equal(process.argv.length, 4)
  build(process.argv[2], process.argv[3])
}
