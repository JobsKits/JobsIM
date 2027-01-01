import assert from 'node:assert/strict'
import {spawn, spawnSync} from 'node:child_process'
import {once} from 'node:events'
import {
  chmodSync, copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync,
  rmSync, statSync, symlinkSync, unlinkSync, writeFileSync
} from 'node:fs'
import {tmpdir} from 'node:os'
import {dirname, join} from 'node:path'
import {test} from 'node:test'
import {setTimeout as delay} from 'node:timers/promises'

function fixture(t) {
  const root = mkdtempSync(join(tmpdir(), '四份 副本-'))
  const dirs = [join(root, 'JobsRelayKits'), ...['JobsRemote', 'JobsIM/JobsIM@1', 'JobsIM/JobsIM@2']
    .map(host => join(root, host, '项目代码', '项目依赖', 'JobsRelayKits'))]
  const script = '.测试/副本同步/Sync.mjs'
  for (const dir of dirs) {
    mkdirSync(dirname(join(dir, script)), {recursive: true})
    copyFileSync(new URL('./Sync.mjs', import.meta.url), join(dir, script))
    mkdirSync(join(dir, '项目代码'), {recursive: true})
    writeFileSync(join(dir, '项目代码/README.md'), '测试工程')
    writeFileSync(join(dir, 'README.md'), '相同')
  }
  const run = (i, ...args) => spawnSync(process.execPath, [join(dirs[i], script), ...args], {cwd: root, encoding: 'utf8', timeout:10000})
  const ok = (i, ...args) => {
    const result = run(i, ...args)
    assert.equal(result.status, 0, result.stderr)
    return result.stdout.trim()
  }
  const base = ok(3, '--snapshot')
  t.after(() => {
    rmSync(root, {recursive:true, force:true})
    if (base.endsWith('baseline.json')) rmSync(dirname(base), {recursive:true, force:true})
  })
  return {dirs, run, ok, base}
}

test('任一处改动、不同文件合并、演练只读、跳过私有配置和缓存', t => {
  const {dirs, run, ok, base} = fixture(t)
  dirs.forEach((dir, i) => writeFileSync(join(dir, '例 ' + i), String(i)))
  writeFileSync(join(dirs[0], 'config.json'), '{}')
  mkdirSync(join(dirs[1], 'target'))
  writeFileSync(join(dirs[1], 'target/build'), 'skip')
  chmodSync(join(dirs[2], '例 2'), 0o755)
  writeFileSync(join(dirs[3], 'README.md'), '已修改')
  assert.notEqual(run(0).status, 0)
  assert.match(ok(1, '--plan', base), /15 项/)
  assert(!existsSync(join(dirs[2], '例 1')))
  ok(2, '--apply', base)
  for (const dir of dirs) {
    assert.equal(readFileSync(join(dir, 'README.md'), 'utf8'), '已修改')
    dirs.forEach((_, i) => assert.equal(readFileSync(join(dir, '例 ' + i), 'utf8'), String(i)))
    if (process.platform !== 'win32') assert(statSync(join(dir, '例 2')).mode & 0o111)
  }
  assert(!existsSync(join(dirs[3], 'config.json')))
  assert(!existsSync(join(dirs[3], 'target')))
  ok(0)
})

test('同名不同修改拒写，删除需要复核', t => {
  const {dirs, run, ok, base} = fixture(t)
  writeFileSync(join(dirs[0], 'a'), 'keep')
  writeFileSync(join(dirs[1], 'README.md'), 'A')
  writeFileSync(join(dirs[2], 'README.md'), 'B')
  assert.match(run(0, '--apply', base).stderr, /冲突/)
  assert(!existsSync(join(dirs[1], 'a')))
  writeFileSync(join(dirs[2], 'README.md'), 'A')
  ok(3, '--apply', base)
  const beforeDelete = ok(0, '--snapshot')
  t.after(() => rmSync(dirname(beforeDelete), {recursive:true, force:true}))
  unlinkSync(join(dirs[2], 'a'))
  assert.match(run(3, '--apply', beforeDelete).stderr, /allow-delete/)
  assert(existsSync(join(dirs[1], 'a')))
  ok(3, '--apply', beforeDelete, '--allow-delete')
  assert(dirs.every(dir => !existsSync(join(dir, 'a'))))
})

test('缺少宿主或文件链接时停止，不借链接跨目录写入', t => {
  const {dirs, run, base} = fixture(t)
  if (process.platform !== 'win32') {
    symlinkSync(join(dirs[0], 'README.md'), join(dirs[1], 'outside'))
    assert.match(run(2, '--apply', base).stderr, /链接/)
    unlinkSync(join(dirs[1], 'outside'))
  }
  rmSync(dirs[2], {recursive:true})
  assert.notEqual(run(1, '--apply', base).status, 0)
  assert(!existsSync(dirs[2]))
})

test('前台监听连续接收各目录修改，遇到改名或删除保留上次一致的基线', async t => {
  const {dirs, ok, run} = fixture(t)
  const child = spawn(process.execPath, [join(dirs[1], '.测试/副本同步/Sync.mjs'), '--watch'])
  const exited = once(child, 'close')
  t.after(() => child.kill())
  let output = '', errors = ''
  child.stdout.setEncoding('utf8').on('data', chunk => { output += chunk })
  child.stderr.setEncoding('utf8').on('data', chunk => { errors += chunk })
  async function waitFor(check) {
    for (let i = 0; i < 200; i++) {
      if (check()) return
      if (child.exitCode !== null) break
      await delay(50)
    }
    assert.fail(output + errors)
  }
  await waitFor(() => output.includes('正在监听'))
  const name = '新增 测试.md'
  for (const [i, dir] of dirs.entries()) {
    writeFileSync(join(dir, name), String(i))
    // 文件落盘后监听器仍在复核共同基线，等本轮确认再触发下一次修改。
    await waitFor(() => (output.match(/份副本一致/g) ?? []).length >= i + 1 &&
      dirs.every(d => existsSync(join(d, name)) && readFileSync(join(d, name), 'utf8') === String(i)))
  }
  unlinkSync(join(dirs[2], name))
  await waitFor(() => child.exitCode !== null)
  assert.equal((await exited)[0], 1)
  assert.match(errors, /allow-delete/)
  const saved = errors.match(/上次共同基线 (.+)/)[1]
  t.after(() => rmSync(dirname(saved), {recursive:true, force:true}))
  assert(dirs.filter((_, i) => i !== 2).every(dir => existsSync(join(dir, name))))
  assert.equal(run(0, '--watch').status, 1)
  assert.match(ok(0, '--plan', saved), /删除/)
  ok(3, '--apply', saved, '--allow-delete')
  ok(1)
})
