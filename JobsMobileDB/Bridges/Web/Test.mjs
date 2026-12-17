import {createRequire} from 'node:module'
import {createServer} from 'node:https'
import {execFileSync} from 'node:child_process'
import {readFileSync, mkdtempSync, rmSync} from 'node:fs'
import {join} from 'node:path'
import {tmpdir} from 'node:os'
import assert from 'node:assert/strict'
import test from 'node:test'
const {chromium} = createRequire(new URL('../../Site/package.json', import.meta.url))('playwright-core')

test('JobsMobileDB OPFS owner, restart, exact IDs and replay', {timeout: 30000}, async t => {
  const dir = process.argv[2]
  assert.ok(dir, 'Pass the CMake Web output directory')
  const tmp = mkdtempSync(join(tmpdir(), 'jmdb-browser-'))
  t.after(() => rmSync(tmp, {recursive: true}))
  const key = join(tmp,'local.key'), cert = join(tmp,'local.crt')
  execFileSync('openssl',['req','-x509','-newkey','rsa:2048','-nodes','-subj','/CN=localhost','-days','1','-keyout',key,'-out',cert],{stdio:'ignore'})
  const server = createServer({key: readFileSync(key), cert: readFileSync(cert)}, (req,res) => {
    if (req.url === '/favicon.ico') return res.writeHead(204).end()
    if (req.url === '/') return res.end('<!doctype html><title>JMDB</title>')
    if (!/^\/(Worker\.mjs|Mobile\.(mjs|wasm))$/.test(req.url)) return res.writeHead(404).end()
    res.writeHead(200, {'content-type':req.url.endsWith('wasm') ? 'application/wasm' : 'text/javascript'})
    res.end(readFileSync(join(dir,req.url)))
  })
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve))
  t.after(() => server.close())
  const browser = await chromium.launch(process.env.CHROME_BIN ? {executablePath: process.env.CHROME_BIN} : {channel:'chrome'})
  t.after(() => browser.close())
  const context = await browser.newContext({ignoreHTTPSErrors:true})
  const client = async () => {
    const page = await context.newPage()
    page.on('console', m => console.log(m.text()))
    page.on('pageerror', e => console.error(e))
    await page.goto('https://127.0.0.1:' + server.address().port)
    await page.evaluate(() => {
      window.worker = new Worker('./Worker.mjs', {type:'module'})
    })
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
  let second
  for (let i=0; i<30; ++i) {
    second = await b.call(open)
    if (second.error !== 'busy') break
    await new Promise(r => setTimeout(r, 50))
  }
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
  const recovered = await c.call(open)
  assert.equal(recovered.ok,true, JSON.stringify(recovered))
  assert.equal((await c.call({op:'resolve',id:'quota',handle:recovered.handle})).found, false)
  assert.deepEqual((await c.call({op:'read',stmt:'get',values:[],handle:recovered.handle})).rows,[row])
  assert.equal((await c.call({op:'close',handle:recovered.handle})).ok,true)
  console.log(browser.version(), 'engine', info.engine, info.journal)
})
