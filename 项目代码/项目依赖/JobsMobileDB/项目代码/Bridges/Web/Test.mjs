import {createRequire} from 'node:module'
import {createServer} from 'node:https'
import {execFileSync} from 'node:child_process'
import {readFileSync, mkdtempSync, rmSync} from 'node:fs'
import {join} from 'node:path'
import {tmpdir} from 'node:os'
import {runInNewContext} from 'node:vm'
import assert from 'node:assert/strict'
import test from 'node:test'
import {setTimeout as delay} from 'node:timers/promises'
const {chromium} = createRequire(new URL('../../../../.官网/package.json', import.meta.url))('playwright-core')

test('OPFS sequential reads respect short reads, writes, truncation and I/O errors', async () => {
  let factory
  runInNewContext(readFileSync(new URL('./OPFS.js', import.meta.url),'utf8'), {
    LibraryManager:{library:{$wasmfsOPFSCreateAsyncAccessHandle(){}}},
    addToLibrary(library) { factory = library.$wasmfsOPFSCreateAsyncAccessHandle }
  })
  const page = new Uint8Array(4096)
  const data = new Uint8Array(4096 * 8 + 17).fill(5)
  let length = data.length, reads = 0, fail = false
  const file = await factory({createSyncAccessHandle: async () => ({
    read(target,{at}) {
      ++reads
      if (fail) throw new Error('unreadable')
      const bytes = data.subarray(at,Math.min(length,at + target.length))
      target.set(bytes)
      return bytes.length
    },
    write(bytes,{at}) { data.set(bytes,at); return bytes.length },
    truncate(size) { length = size }
  })})
  for (let n = 0; n < 8; ++n) assert.equal(file.read(page,{at:n*4096}),4096)
  assert.equal(reads,2)
  assert.equal(file.read(page,{at:8*4096}),17)
  assert.equal(file.write(Uint8Array.of(9),{at:4096}),1)
  file.read(page,{at:4096})
  assert.equal(page[0],9)
  file.read(page,{at:8192})
  file.truncate(12289)
  assert.equal(file.read(page,{at:12288}),1)
  assert.equal(file.read(page,{at:12289}),0)
  fail = true
  assert.throws(() => file.read(page,{at:16384}),/unreadable/)
})

// Page closure can finish before Chrome releases the old worker's Web Lock.
// Only retry the read-only admission failure after tearing down a known owner.
async function reopenAfterExit(client, schema, wait = delay) {
  for (let attempt = 1; attempt <= 30; ++attempt) {
    const result = await client.call(schema)
    if (result.error !== 'busy') return result
    if (attempt === 30) assert.fail('Web Lock still held after 30 opens: ' + schema.path)
    await wait(50)
  }
}

test('post-exit reopen retries only transient busy and fails on persistent contention', async () => {
  const schema = {op:'open',path:'restart.db'}
  const busy = {ok:false,error:'busy'}
  const denied = {ok:false,error:'permission'}
  const ready = {ok:true,handle:'new'}
  let calls = 0
  const responses = [busy,busy,ready,denied]
  const client = {call: async input => {
    assert.equal(input,schema)
    ++calls
    return responses.shift() ?? busy
  }}
  const tick = async ms => assert.equal(ms,50)
  assert.deepEqual(await reopenAfterExit(client,schema,tick),ready)
  assert.equal(calls,3)
  assert.deepEqual(await reopenAfterExit(client,schema,tick),denied)
  assert.equal(calls,4)
  await assert.rejects(reopenAfterExit(client,schema,tick),/Web Lock still held.*restart\.db/)
  assert.equal(calls,34)
})

// Test doubles run only in their own dedicated worker, before installing the bridge.
const fixtures = new Map([
  ['/legacy.mjs', () => {
    Object.defineProperty(FileSystemFileHandle.prototype,'createSyncAccessHandle',{value:undefined})
  }],
  ['/denied.mjs', () => {
    FileSystemFileHandle.prototype.createSyncAccessHandle = async () => {
      throw new DOMException('held by another writer','NoModificationAllowedError')
    }
  }],
  ['/first-open.mjs', () => {
    const acquire = FileSystemFileHandle.prototype.createSyncAccessHandle
    let deny = true
    FileSystemFileHandle.prototype.createSyncAccessHandle = async function () {
      if (deny && this.name === 'target.db') {
        deny = false
        throw new DOMException('target locked','NoModificationAllowedError')
      }
      return acquire.call(this)
    }
  }],
  ['/root-only.mjs', () => {
    const acquire = FileSystemFileHandle.prototype.createSyncAccessHandle
    FileSystemFileHandle.prototype.createSyncAccessHandle = async function () {
      const root = await navigator.storage.getDirectory()
      if (this.name === 'root-only.db' && (await root.resolve(this))?.length === 1)
        throw new DOMException('live path locked','NoModificationAllowedError')
      return acquire.call(this)
    }
  }],
  ['/race.mjs', () => {
    const acquire = FileSystemFileHandle.prototype.createSyncAccessHandle
    FileSystemFileHandle.prototype.createSyncAccessHandle = async function () {
      const access = await acquire.call(this)
      // An unrelated OPFS user can create the target without taking Web Locks.
      const root = await navigator.storage.getDirectory()
      const file = await root.getFileHandle(this.name,{create:true})
      if (this.name === 'raced.db') {
        const writer = await file.createWritable()
        await writer.write('other writer')
        await writer.close()
      }
      return access
    }
  }],
  ['/flush.mjs', () => {
    let fail = false
    addEventListener('message', ({data}) => { fail = data.request?.id === 'failed-sync' })
    const flush = FileSystemSyncAccessHandle.prototype.flush
    FileSystemSyncAccessHandle.prototype.flush = function () {
      if (fail) {
        fail = false
        throw new DOMException('injected flush failure','UnknownError')
      }
      return flush.call(this)
    }
  }]
])

test('JobsMobileDB OPFS owner, restart, exact IDs and replay', {timeout: 90000}, async t => {
  const dir = process.argv[2]
  assert.ok(dir, 'Pass the CMake Web output directory')
  const tmp = mkdtempSync(join(tmpdir(), 'jmdb-browser-'))
  t.after(() => rmSync(tmp, {recursive: true}))
  const key = join(tmp,'local.key'), cert = join(tmp,'local.crt')
  execFileSync('openssl',['req','-x509','-newkey','rsa:2048','-nodes','-subj','/CN=localhost','-days','1','-keyout',key,'-out',cert],{stdio:'ignore'})
  const server = createServer({key: readFileSync(key), cert: readFileSync(cert)}, (req,res) => {
    if (req.url === '/favicon.ico') return res.writeHead(204).end()
    if (req.url === '/') return res.end('<!doctype html><title>JMDB</title>')
    if (req.url === '/index.mjs') {
      res.writeHead(200, {'content-type':'text/javascript'})
      return res.end(readFileSync(new URL('../../Packages/Web/index.mjs', import.meta.url)))
    }
    if (fixtures.has(req.url)) {
      res.writeHead(200, {'content-type':'text/javascript'})
      res.write('(' + fixtures.get(req.url).toString() + ')();\n')
      return res.end(readFileSync(join(dir,'Worker.mjs')))
    }
    const file = req.url.replace(/^\/JobsMobileDB\//, '/')
    if (!/^\/(Worker\.mjs|Mobile\.(mjs|wasm))$/.test(file)) return res.writeHead(404).end()
    res.writeHead(200, {'content-type':req.url.endsWith('wasm') ? 'application/wasm' : 'text/javascript'})
    res.end(readFileSync(join(dir,file)))
  })
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve))
  t.after(() => server.close())
  const browser = await chromium.launch(process.env.CHROME_BIN ? {executablePath: process.env.CHROME_BIN} : {channel:'chrome'})
  t.after(() => browser.close())
  const context = await browser.newContext({ignoreHTTPSErrors:true})
  const client = async (script = './Worker.mjs') => {
    const page = await context.newPage()
    page.on('console', m => console.log(m.text()))
    page.on('pageerror', e => console.error(e))
    await page.goto('https://127.0.0.1:' + server.address().port)
    await page.evaluate(url => {
      window.worker = new Worker(url, {type:'module'})
    }, script)
    return {page, call: request => page.evaluate(input => new Promise((resolve,reject) => {
      worker.onmessage = ({data}) => resolve(data.result)
      worker.onerror = e => reject(new Error(e.message))
      worker.postMessage({id:1,request:input})
    }), request)}
  }
  const a = await client(), b = await client()
  const open = {op:'open',path:'worker.db',scope:'one',migrations:[['CREATE TABLE item(id INTEGER PRIMARY KEY,body TEXT)']],
    statements:{put:{sql:'INSERT INTO item VALUES(?,?)',args:'it',cols:''},get:{sql:'SELECT * FROM item ORDER BY id DESC',args:'',cols:'it'}}}
  const info = await a.call(open)
  assert.equal(info.ok, true, JSON.stringify(info))
  assert.equal((await b.call(open)).error, 'busy')
  const row = [{i:'9007199254740993'},'存储🍎']
  const step = {stmt:'put',values:row,changes:1}
  const write = {op:'write',id:'save',steps:[step]}
  assert.equal((await a.call({...write,steps:[step,step],handle:info.handle})).error,'constraint')
  assert.equal((await a.call({...write,handle:info.handle})).replay,false)
  await a.page.close()
  const second = await reopenAfterExit(b,open)
  assert.equal(second.ok,true,JSON.stringify(second))
  const handle = second.handle
  assert.notEqual(handle, info.handle)
  assert.equal((await b.call({op:'resolve',handle:info.handle,id:'save'})).error,'stale')
  assert.equal((await b.call({...write,handle})).replay,true)
  assert.deepEqual((await b.call({op:'read',stmt:'get',values:[],handle})).rows,[row])
  assert.equal((await b.call({op:'close',handle})).ok,true)
  assert.equal((await b.call({...open,scope:'two'})).error, 'scope')
  const session = await context.newCDPSession(b.page)
  const origin = new URL(b.page.url()).origin
  await session.send('Storage.overrideQuotaForOrigin',{origin,quotaSize:65536})
  const limited = await b.call(open)
  assert.equal(limited.ok, true, JSON.stringify(limited))
  const huge = {...step, values:[{i:'1'},'x'.repeat(524288)]}
  const result = await b.call({op:'write',id:'quota',handle:limited.handle,steps:[huge]})
  console.log('quota result', result)
  assert.equal(result.ok,false)
  await session.send('Storage.overrideQuotaForOrigin',{origin})
  await b.page.close()
  const c = await client()
  const recovered = await reopenAfterExit(c,open)
  assert.equal(recovered.ok,true, JSON.stringify(recovered))
  assert.equal((await c.call({op:'resolve',id:'quota',handle:recovered.handle})).found, false)
  assert.deepEqual((await c.call({op:'read',stmt:'get',values:[],handle:recovered.handle})).rows,[row])
  assert.equal((await c.call({op:'close',handle:recovered.handle})).ok,true)
  await t.test('queued writes isolate failures, replay, deadlines, reads and close', async () => {
    const schema = {...open,path:'group.db'}
    const {handle} = await c.call(schema)
    const results = await c.page.evaluate(handle => {
      const put = (i,body = String(i)) => ({op:'write',handle,id:String(i),
        steps:[{stmt:'put',values:[{i:String(i)},body],changes:1}]})
      const requests = [
        ...Array.from({length:24},(_,i)=>put(i)),
        put(9), put(9,'conflict'), {...put(25),steps:[...put(25).steps,...put(26).steps]},
        {...put(26),id:'already'}, {op:'read',handle,stmt:'get',values:[]},
        {...put(27),timeoutMs:0}, put(28), {op:'close',handle}
      ]
      return new Promise(resolve => {
        const results = []
        worker.onmessage = ({data}) => {
          results.push(data)
          if (results.length === requests.length) resolve(results)
        }
        requests.forEach((request,id) => worker.postMessage({id,request}))
      })
    },handle)
    const replies = results.map(({id,result},index) => {
      assert.equal(id,index)
      return result
    })
    assert(replies.slice(0,24).every(r=>r.ok && !r.replay))
    assert(replies.some(r=>r.groupSize > 1 && r.groupSize <= 16))
    assert.equal(replies[24].replay,true)
    assert.equal(replies[25].error,'conflict')
    assert.equal(replies[26].ok,true)
    assert.equal(replies[27].error,'constraint')
    assert.equal(replies[28].rows.length,26)
    assert.equal(replies[29].error,'timeout')
    assert(replies[30].ok && replies[31].ok)
    const again = await c.call(schema)
    for (const id of ['already','27','28']) {
      const receipt = await c.call({op:'resolve',handle:again.handle,id})
      assert.equal(receipt.found,id === '28')
    }
    assert.equal((await c.call({op:'close',handle:again.handle})).ok,true)
  })
  await t.test('closing a full queue drains admitted writes and rejects late ones', async () => {
    for (const count of [63, 64]) {
      const result = await c.page.evaluate(async ({open,count}) => {
        const {openDatabase} = await import('/index.mjs')
        const schema = {...open,path:'close-' + count + '.db'}
        const db = await openDatabase(schema)
        const writes = Array.from({length:count}, (_,i) => db.write(String(i), [
          {stmt:'put',values:[{i:String(i)},'queued'],changes:1}
        ]))
        const overflow = count === 64 ? db.read('get').catch(e => e.message) : null
        const closing = db.close()
        const repeated = closing === db.close()
        const late = db.read('get').catch(e => e.message)
        const results = await Promise.allSettled(writes)
        await closing
        const next = await openDatabase(schema)
        const rows = (await next.read('get',[],100)).rows
        await next.close()
        const errors = results.filter(r => r.status === 'rejected').map(r => r.reason.message)
        const saved = results.flatMap((r,i) => r.status === 'fulfilled' ? [String(i)] : [])
        return {repeated,overflow:await overflow,late:await late,errors,saved,ids:rows.map(row => row[0].i).reverse()}
      }, {open,count})
      assert.equal(result.repeated,true)
      assert.equal(result.overflow,count === 64 ? 'queue_full' : null)
      assert.equal(result.late,'closed')
      assert.deepEqual(result.ids,result.saved)
      assert.deepEqual(result.errors,[],`queued=${count} saved=${result.saved.length} errors=${result.errors}`)
      assert.equal(result.saved.length,count)
    }
  })
  async function checkQueuedBytes(schema, {storedBytes, batch = 0, cold = false} = {}) {
    const offset = batch * 8
    schema = {...schema,statements:{...schema.statements,
      // Verify each new body once. Re-reading all prior megabyte rows would grow quadratically.
      sizes:{sql:'SELECT id,length(body),substr(body,-1) FROM item WHERE id >= ? ORDER BY id',args:'i',cols:'iit'},
      total:{sql:'SELECT count(*) FROM item',args:'',cols:'i'}
    }}
    const writer = cold ? await client() : c
    const active = await writer.call(schema)
    assert.equal(active.ok,true)
    assert.equal(active.journal,'delete')
    assert.equal(active.synchronous,'FULL')
    const {replies,ms} = await writer.page.evaluate(({handle,offset}) => {
      // Size includes the handle and JSON envelope, exactly 1 MiB per call.
      const requests = Array.from({length:8}, (_,i) => {
        const id = String(offset + i)
        const request = {op:'write',handle,id,steps:[{stmt:'put',values:[{i:id},''],changes:1}]}
        const marker = String.fromCharCode(65 + (offset+i) % 26)
        request.steps[0].values[1] = marker.repeat(1048576 - JSON.stringify(request).length)
        return request
      })
      requests.push({op:'close',handle})
      return new Promise(resolve => {
        const replies = []
        worker.onmessage = ({data}) => {
          const length = requests[data.id].steps?.[0].values[1].length
          replies.push([data.id,data.result.ok || data.result.error,length])
          if (replies.length === requests.length) resolve({replies,ms:performance.now()-start})
        }
        const start = performance.now()
        requests.forEach((request,id) => worker.postMessage({id,request}))
      })
    }, {handle:active.handle,offset})
    assert.deepEqual(replies.pop().slice(0,2),[8,true])
    for (let i = 0; i < replies.length; ++i) assert.deepEqual(replies[i].slice(0,2),[i,true])
    if (cold) await writer.page.close()
    const reader = cold ? await client() : c
    const reopened = await reader.call(schema)
    assert.equal(reopened.ok,true)
    const total = await reader.call({op:'read',handle:reopened.handle,stmt:'total',values:[]})
    assert.deepEqual(total.rows,[[{i:String(offset + 8)}]])
    const sizes = await reader.call({op:'read',handle:reopened.handle,stmt:'sizes',values:[{i:String(offset)}]})
    assert.equal(sizes.ok,true,JSON.stringify(sizes))
    assert.equal(sizes.rows.length,8)
    for (let i = 0; i < 8; ++i) {
      const id = String(offset + i)
      const length = storedBytes ?? replies[i][2]
      const marker = String.fromCharCode(65 + (offset+i) % 26)
      assert.deepEqual(sizes.rows[i],[{i:id},{i:String(length)},marker])
      const receipt = await reader.call({op:'resolve',handle:reopened.handle,id})
      assert.equal(receipt.found,true)
    }
    assert.equal((await reader.call({op:'close',handle:reopened.handle})).ok,true)
    if (cold) await reader.page.close()
    return {batch:batch+1,rows:Number(total.rows[0][0].i),writeCloseMs:Math.round(ms)}
  }
  await t.test('direct worker closes behind 8 MiB of input and permits reopening', async () => {
    // Isolate the queue budget from the cost of persisting megabyte-sized rows.
    await checkQueuedBytes({...open,path:'bytes.db',statements:{
      ...open.statements,
      put:{...open.statements.put,sql:'INSERT INTO item VALUES(?,substr(?,1,8))'}
    }},{storedBytes:8})
  })
  await t.test('eight full-sized writes retain every row length and receipt within the queue deadline', async () => {
    await checkQueuedBytes({...open,path:'large.db'})
  })
  if (process.argv.includes('--pressure')) {
    let complete = false
    await t.test('64 MiB of input in eight batches, cold reopen and verify each receipt', async () => {
      for (let batch = 0; batch < 8; ++batch) {
        const result = await checkQueuedBytes({...open,path:'append.db'},{batch,cold:true})
        console.log(JSON.stringify(result))
      }
      complete = true
    })
    await t.test('full scan of all 64 large bodies and read after replacement', async scanTest => {
      if (!complete) return scanTest.skip('64-row setup failed')
      const reader = await client()
      scanTest.after(() => reader.page.close())
      const schema = {...open,path:'append.db',statements:{
        ...open.statements,
        scan:{sql:'SELECT id,length(body),substr(body,-1) FROM item ORDER BY id',args:'',cols:'iit'},
        replace:{sql:'UPDATE item SET body=? WHERE id=?',args:'ti',cols:''}
      }}
      const db = await reader.call(schema)
      assert.equal(db.ok,true)
      const scan = {op:'read',handle:db.handle,stmt:'scan',values:[],limit:64}
      const before = await reader.call(scan)
      assert.equal(before.ok,true,before.error)
      assert.equal(before.more,false)
      assert.equal(before.rows.length,64)
      for (const [i,[id,size,marker]] of before.rows.entries()) {
        assert.equal(id.i,String(i))
        assert(Number(size.i) > 1048000)
        assert.equal(marker,String.fromCharCode(65+i%26))
      }
      const update = await reader.call({op:'write',id:'edit',handle:db.handle,
        steps:[{stmt:'replace',values:['updated',{i:'31'}],changes:1}]})
      assert.equal(update.ok,true,update.error)
      const after = await reader.call(scan)
      before.rows[31] = [{i:'31'},{i:'7'},'d']
      assert.deepEqual(after.rows,before.rows)
      assert.equal((await reader.call({op:'close',handle:db.handle})).ok,true)
    })
  }
  await t.test('legacy OPFS databases reopen with exclusive native access and release on close', async () => {
    const schema = {...open,path:'compatible.db'}
    const legacy = await client('./legacy.mjs')
    const first = await legacy.call(schema)
    assert.equal(first.ok,true)
    assert.equal((await legacy.call({...write,handle:first.handle})).ok,true)
    assert.equal((await legacy.call({op:'close',handle:first.handle})).ok,true)
    const native = await c.call(schema)
    assert.equal(native.ok,true)
    assert.equal((await c.call({...write,handle:native.handle})).replay,true)
    const tryLock = () => c.page.evaluate(async path => {
      const source = `
        onmessage = async ({data}) => {
          try {
            const root = await navigator.storage.getDirectory()
            const file = await root.getFileHandle(data)
            const access = await file.createSyncAccessHandle()
            await access.close()
            postMessage('acquired')
          } catch (error) {
            postMessage(error.name)
          }
        }`
      const url = URL.createObjectURL(new Blob([source],{type:'text/javascript'}))
      const probe = new Worker(url)
      try {
        return await new Promise((resolve,reject) => {
          probe.onmessage = ({data}) => resolve(data)
          probe.onerror = error => reject(new Error(error.message))
          probe.postMessage(path)
        })
      } finally {
        probe.terminate()
        URL.revokeObjectURL(url)
      }
    },schema.path)
    assert.match(await tryLock(),/^(NoModificationAllowedError|InvalidStateError)$/)
    assert.deepEqual((await c.call({op:'read',stmt:'get',values:[],handle:native.handle})).rows,[row])
    assert.equal((await c.call({op:'close',handle:native.handle})).ok,true)
    assert.equal(await tryLock(),'acquired')
    await legacy.page.close()
  })
  await t.test('a denied native lock never falls back to whole-file access', async () => {
    const schema = {...open,path:'locked.db'}
    const saved = await c.call(schema)
    assert.equal(saved.ok,true)
    assert.equal((await c.call({...write,handle:saved.handle})).ok,true)
    assert.equal((await c.call({op:'close',handle:saved.handle})).ok,true)
    const denied = await client('./denied.mjs')
    const rejected = await denied.call(schema)
    assert.equal(rejected.ok,false,JSON.stringify(rejected))
    const unlocked = await c.call(schema)
    assert.equal(unlocked.ok,true,JSON.stringify(unlocked))
    assert.deepEqual((await c.call({op:'read',stmt:'get',values:[],handle:unlocked.handle})).rows,[row])
    assert.equal((await c.call({op:'close',handle:unlocked.handle})).ok,true)
    await denied.page.close()
  })
  await t.test('denied first open leaves no target and retries without touching unknown files', async () => {
    const contents = path => c.page.evaluate(async path => {
      const root = await navigator.storage.getDirectory()
      try {
        const file = await root.getFileHandle(path)
        return await (await file.getFile()).text()
      } catch (error) {
        if (error.name === 'NotFoundError') return null
        throw error
      }
    },path)
    const first = await client('./first-open.mjs')
    const schema = {...open,path:'target.db'}
    assert.equal((await first.call(schema)).error,'permission')
    assert.equal(await contents(schema.path),null)
    const retry = await first.call(schema)
    assert.equal(retry.ok,true,JSON.stringify(retry))
    assert.equal((await first.call({...write,handle:retry.handle})).ok,true)
    assert.equal((await first.call({op:'close',handle:retry.handle})).ok,true)
    await first.page.close()
    const next = await c.call(schema)
    assert.equal((await c.call({op:'resolve',handle:next.handle,id:'save'})).found,true)
    assert.equal((await c.call({op:'close',handle:next.handle})).ok,true)
    await c.page.evaluate(async () => {
      const root = await navigator.storage.getDirectory()
      await root.getFileHandle('empty.db',{create:true})
      const file = await root.getFileHandle('foreign.db',{create:true})
      const writer = await file.createWritable()
      await writer.write('foreign bytes')
      await writer.close()
    })
    for (const [path,text] of [['empty.db',''],['foreign.db','foreign bytes']]) {
      assert.equal((await c.call({...open,path})).ok,false)
      assert.equal(await contents(path),text)
    }
    const race = await client('./race.mjs')
    for (const [path,text] of [['raced-empty.db',''],['raced.db','other writer']]) {
      assert.equal((await race.call({...open,path})).error,'busy')
      assert.equal(await contents(path),text)
    }
    await race.page.close()
  })
  await t.test('a lock denied only on the live path can be retried after worker restart', async () => {
    const schema = {...open,path:'root-only.db'}
    const locked = await client('./root-only.mjs')
    const rejected = await locked.call(schema)
    assert.equal(rejected.error,'permission')
    await locked.page.close()
    const size = await c.page.evaluate(async path => {
      const root = await navigator.storage.getDirectory()
      return (await (await root.getFileHandle(path)).getFile()).size
    },schema.path)
    assert.ok(size > 0)
    assert.equal((await c.call({...schema,scope:'other'})).error,'scope')
    const retry = await c.call(schema)
    assert.equal(retry.ok,true)
    assert.equal((await c.call({...write,handle:retry.handle})).replay,false)
    assert.ok((await c.call({op:'close',handle:retry.handle})).ok)
    const again = await c.call(schema)
    assert.equal((await c.call({...write,handle:again.handle})).replay,true)
    assert.deepEqual((await c.call({op:'read',stmt:'get',values:[],handle:again.handle})).rows,[row])
    assert.ok((await c.call({op:'close',handle:again.handle})).ok)
  })
  await t.test('failed migrations and orphan journals never publish a fresh database', async () => {
    const schema = {...open,path:'migration.db'}
    const bad = {...schema,migrations:[[...open.migrations[0], 'CREATE TABLE item(id)']]}
    assert.equal((await c.call(bad)).ok,false)
    await c.page.evaluate(async path => {
      const root = await navigator.storage.getDirectory()
      try {
        await root.getFileHandle(path)
        throw new Error('published a failed migration')
      } catch (e) {
        if (e.name !== 'NotFoundError') throw e
      }
      await root.getFileHandle('uncertain.db-journal',{create:true})
    },schema.path)
    assert.equal((await c.call({...open,path:'uncertain.db'})).error,'unverified')
    const retry = await c.call(schema)
    assert.equal(retry.ok,true)
    assert.ok((await c.call({op:'close',handle:retry.handle})).ok)
    const debris = await c.page.evaluate(async () => {
      const root = await navigator.storage.getDirectory()
      const privateDir = await root.getDirectoryHandle('.JobsMobileDB.access')
      const names = []
      for await (const name of privateDir.keys()) if (name.startsWith('.init-')) names.push(name)
      return names
    })
    assert.deepEqual(debris,[])
  })
  await t.test('failed journal flush reports failure and preserves prior rows after restart', async () => {
    const schema = {...open,path:'sync.db'}
    const faulty = await client('./flush.mjs')
    const initial = await faulty.call(schema)
    assert.equal(initial.ok,true)
    assert.equal((await faulty.call({...write,handle:initial.handle})).ok,true)
    const failed = await faulty.call({op:'write',id:'failed-sync',handle:initial.handle,
      steps:[{...step,values:[{i:'2'},'not durable']}]})
    assert.equal(failed.ok,false,JSON.stringify(failed))
    assert.equal(failed.sqlite,1034) // SQLITE_IOERR_FSYNC
    console.log('flush failure',failed)
    await faulty.page.close()
    const restored = await reopenAfterExit(c,schema)
    assert.equal(restored.ok,true,JSON.stringify(restored))
    assert.equal((await c.call({op:'resolve',id:'failed-sync',handle:restored.handle})).found,false)
    assert.deepEqual((await c.call({op:'read',stmt:'get',values:[],handle:restored.handle})).rows,[row])
    assert.equal((await c.call({op:'close',handle:restored.handle})).ok,true)
  })
  await t.test('worker failure rejects pending work and close, terminating once', async () => {
    const status = await c.page.evaluate(async open => {
      const {openDatabase} = await import('/index.mjs')
      const NativeWorker = window.Worker
      let terminated = 0
      window.Worker = class {
        postMessage({id,request}) {
          if (request.op === 'open') {
            queueMicrotask(() => this.onmessage({data:{id,result:{ok:true,abi:1,handle:'test'}}}))
          } else {
            queueMicrotask(() => this.onmessageerror())
          }
        }
        terminate() { ++terminated }
      }
      try {
        const db = await openDatabase(open)
        const results = await Promise.allSettled([db.read('get'),db.close(),db.close()])
        return [terminated,...results.map(r => r.reason?.message)]
      } finally {
        window.Worker = NativeWorker
      }
    }, open)
    assert.deepEqual(status,[1,'worker','worker','worker'])
  })
  console.log(browser.version(), 'engine', info.engine, info.journal)
})
