// Exercise the shared worker and wrapper on MacOS. HarmonyOS still needs its own device run.
import assert from 'node:assert/strict'
import { mkdtemp, readFile, readdir, rmdir, unlink } from 'node:fs/promises'
import { registerHooks, stripTypeScriptTypes } from 'node:module'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

const wrapper = new URL('../JobsMobileDB.ets', import.meta.url)
const source = stripTypeScriptTypes(await readFile(wrapper, 'utf8'))
const loader = registerHooks({
  resolve(name, ctx, next) {
    if (name === 'libjmdb.so' && ctx.parentURL === wrapper.href) {
      return { url: 'file:///jmdb-test-module.mjs', shortCircuit: true }
    }
    return next(name, ctx)
  },
  load(url, ctx, next) {
    if (url === wrapper.href) {
      return { format: 'module', source, shortCircuit: true }
    }
    if (url === 'file:///jmdb-test-module.mjs') {
      return {
        format: 'module',
        source: "import {createRequire} from 'node:module'; export default createRequire(import.meta.url)(process.argv[2])",
        shortCircuit: true
      }
    }
    return next(url, ctx)
  }
})
const { JobsMobileDB } = await import(wrapper)
loader.deregister()

const dir = await mkdtemp(join(tmpdir(), 'jmdb-napi-'))
const config = {
  op: 'open', scope: 'A', path: join(dir, 'demo.db'),
  migrations: [['CREATE TABLE items(id INTEGER PRIMARY KEY,body TEXT)']],
  statements: {
    put: { sql: 'INSERT INTO items VALUES(?,?)', args: 'it', cols: '' },
    long: { sql: 'WITH RECURSIVE n(i) AS (VALUES(0) UNION ALL SELECT i+1 FROM n WHERE i<999999999) SELECT sum(i) FROM n', args: '', cols: 'i' },
    page: { sql: 'SELECT id,body FROM items WHERE id<? ORDER BY id DESC', args: 'i', cols: 'it' }
  }
}
const checked = async pending => {
  const result = JSON.parse(await pending)
  assert.equal(result.ok, true, result.error)
  return result
}
const open = () => new JobsMobileDB(JSON.stringify(config))
const int = n => ({ i: (2n ** 53n + BigInt(n)).toString() })
const steps = Array.from({ length: 101 }, (_, n) => ({
  stmt: 'put', changes: 1, values: [int(n), '测试\x00📨 #' + n]
}))
const save = JSON.stringify({ op: 'write', id: 'save', steps })
const first = open()
const info = await checked(first.ready())
assert.equal(info.abi, 1)
const read = first.execute(JSON.stringify({ op: 'read', stmt: 'long', values: [], request: 'busy' }))
let requested = false
for (let attempt = 0; attempt < 30; attempt++) {
  const reply = await checked(first.execute(JSON.stringify({ op: 'cancel', request: 'busy' })))
  if (reply.requested) {
    requested = true
    break
  }
}
assert.equal(requested, true)
assert.equal(JSON.parse(await read).error, 'cancelled')
const failed = JSON.stringify({ op: 'write', id: 'bad', steps: [steps[0], steps[0]] })
assert.equal(JSON.parse(await first.execute(failed)).ok, false)
assert.equal((await checked(first.execute(save))).replay, false)
await checked(first.close())
await assert.rejects(first.execute(save), /closed/i)
const wrong = new JobsMobileDB(JSON.stringify({ ...config, scope: 'B' }))
assert.equal(JSON.parse(await wrong.ready()).ok, false)
await checked(open().close())
const reopened = open()
assert.equal((await checked(reopened.execute(save))).replay, true)
for (const [id, expected] of [['save', true], ['bad', false]]) {
  const receipt = await checked(reopened.execute(JSON.stringify({ op: 'resolve', id })))
  assert.equal(receipt.found, expected)
}
let cursor = steps.length
for (const size of [50, 50, 1]) {
  const result = await checked(reopened.execute(JSON.stringify({
    op: 'read', stmt: 'page', limit: 50, values: [int(cursor)]
  })))
  assert.equal(result.rows.length, size)
  for (const row of result.rows) assert.deepEqual(row, steps[--cursor].values)
}
assert.equal(cursor, 0)
const pending = assert.rejects(reopened.execute(save), /closed/i)
await checked(reopened.close())
await pending
for (const file of await readdir(dir)) await unlink(join(dir, file))
await rmdir(dir)
console.log('NODE_API_OK', info.version, info.engine, 'cancel=ok rollback=0 committed=101 replay=1 scope=isolated page=50+50+1 data=int64,emoji,nul')
