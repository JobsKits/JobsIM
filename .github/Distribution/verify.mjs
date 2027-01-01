import assert from 'node:assert/strict'
import { execFileSync, spawnSync } from 'node:child_process'
import { createRequire } from 'node:module'
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join, resolve } from 'node:path'
import { createHash } from 'node:crypto'
import { root } from './package.mjs'

const temp = mkdtempSync(join(tmpdir(), 'jobsim-check-'))
const [part, archive] = process.argv.slice(2)
function run(cmd, args, cwd = root, env = {}) {
  return execFileSync(cmd, args, {cwd, env:{...process.env, ...env}, stdio:'inherit'})
}

function regression() {
  const { BUSINESS_PORT: business, JOURNAL_PORT: journal } = process.env
  for (const port of [business, journal]) assert.ok(/^[1-9]\d{0,4}$/.test(port) && Number(port)<=65535)
  assert.notEqual(business, journal)
  const url = port => 'postgresql://jobsim_ci:jobsim_ci_fixture@127.0.0.1:'+port+'/postgres?sslmode=disable'
  const file = join(temp, 'migration.json')
  writeFileSync(file, JSON.stringify({businessURL:url(business), journalURL:url(journal), pgPassFile:''}),
    {flag:'wx', mode:0o600})
  function check(test, count, filter = '') {
    const result = spawnSync('python3', ['.测试/后端/运行测试.py', '--backend-only', '--go', 'go'], {
      cwd:root, encoding:'utf8', maxBuffer:32*1024*1024, stdio:['ignore','pipe','inherit'],
      env:{...process.env, JOBS_IM_MIGRATION_TEST_ENV:file, GOFLAGS:'-mod=readonly -count='+count+' -v'+filter}
    })
    if (result.error) throw result.error
    const lines = result.stdout.split('\n')
    if (result.status !== 0) {
      for (const line of lines.filter(l => /^(--- FAIL: |FAIL\s)/.test(l))) console.error(line)
      throw new Error('Backend test runner failed: ' + (result.signal || result.status))
    }
    const passed = lines.filter(l => l.startsWith('--- PASS: '))
    console.log('Go regression', {passed:passed.length, skipped:lines.filter(l=>l.startsWith('--- SKIP: ')).length})
    assert.equal(passed.filter(l => l.startsWith('--- PASS: '+test+' ')).length, count, test)
  }
  check('TestFreshPostgresDomainsMigrateFromEmptyDatabases', 1)
  const concurrent = 'TestRTCCallMessageConcurrentPublicationAndRecovery'
  check(concurrent, 20, ' -run=^'+concurrent+'$')
}

function application() {
  const system = {linux:'Linux', darwin:'macOS'}[process.platform]
  const arch = {x64:'x86_64', arm64:'arm64'}[process.arch]
  assert.ok(system && arch)
  const dir = join(temp, 'JobsIM-'+system+'-'+arch)
  const html = readFileSync(join(dir,'Web/index.html'),'utf8')
  assert.match(html, /assets\/[a-zA-Z0-9_.-]+\.js/)
  for (const [file, flag] of [['jobsimd','-web-dir'], ['jobsimops','-mode']]) {
    const result = spawnSync(join(dir,'bin',file), ['-help'], {
      cwd:dir, env:{}, encoding:'utf8', timeout:10000
    })
    if (result.error) throw result.error
    assert.equal(result.status,0,file)
    assert.ok(result.stderr.includes(flag),file)
  }
  console.log(system, arch, 'both packaged command-line tools returned help')
}

async function kits(dir) {
  const host = join(root, '项目代码/项目依赖/JobsMobileDB/.测试/接入验证/Web/package.json')
  const {chromium} = createRequire(host)('playwright-core')
  run(process.execPath, ['--experimental-transform-types','--test','HarmonyOS/ArkTS/tests/ChatSession.test.mjs'], dir)
  const browser = await chromium.launch(process.env.CHROME_BIN ? {executablePath:process.env.CHROME_BIN} : {channel:'chrome'})
  try {
    const page = await browser.newPage()
    page.setDefaultTimeout(8000)
    const errors = []
    page.on('pageerror', err => errors.push(err.message))
    // Only the three files extracted from this archive can serve requests.
    const origin = 'https://example.invalid/'
    await page.route('**/*', route => {
      const url = route.request().url()
      if (url === origin) return route.fulfill({contentType:'text/html',body:'<!doctype html><main></main>'})
      const file = url.slice(origin.length)
      if (!url.startsWith(origin) || !['JobsIMHostChat.js','DirectChat.js','ChatRoom.js'].includes(file)) return route.abort()
      return route.fulfill({path:join(dir,'Web',file),contentType:'text/javascript'})
    })
    await page.goto(origin)
    for (const [entry, kind] of [['DirectChat','direct'], ['ChatRoom','group']]) {
      await page.evaluate(async ({entry,kind}) => {
        const chat = await import('/'+entry+'.js')
        const root = document.querySelector('main')
        const messages = Array.from({length:100}, (_,i) => ({id:String(i), text:kind+'-'+i, own:false}))
        window.chatTest = chat.mountPanel(root, {textOnly:true, resolveTarget:async () => ({
          kind, conversationId:'fixture-'+kind, title:kind, listMessages:async()=>messages,
          sendText:async ({text,clientId})=>{
            if (!clientId) throw new Error('Missing client id')
            const result = {id:'reply',text,clientId,own:true}
            messages.push(result)
            window.sent = text
            return result
          }
        })})
      }, {entry, kind})
      await page.getByText(kind+'-99',{exact:true}).waitFor()
      await page.locator('textarea').fill('send-'+kind)
      await page.locator('button[type=submit]').click()
      await page.waitForFunction(value => window.sent===value, 'send-'+kind)
      await page.getByText('send-'+kind,{exact:true}).waitFor()
      await page.evaluate(()=>window.chatTest.dispose())
      assert.equal(await page.locator('main > *').count(),0)
    }
    assert.deepEqual(errors,[])
    console.log('Web SDK open, 100-message history, send and dispose passed on both targets')
  } finally { await browser.close() }
}

function database(dir) {
  const build = join(temp,'cmake')
  run('cmake',['-S',dir,'-B',build,'-DCMAKE_BUILD_TYPE=Release','-DJMDB_TESTS=ON'])
  run('cmake',['--build',build,'--parallel','3'])
  const tests = JSON.parse(execFileSync('ctest',['--test-dir',build,'--show-only=json-v1'])).tests.map(t=>t.name)
  for (const name of ['Example','Contract']) assert.ok(tests.includes(name), name)
  run('ctest',['--test-dir',build,'--output-on-failure','--no-tests=error'])
  const report = JSON.parse(execFileSync(join(build,'Workload'),['10000'],{maxBuffer:16*1024*1024}))
  assert.equal(report.passed,true)
  assert.equal(report.initialRows,10000)
  assert.equal(report.rounds,100)
  const example = join(dir,'../../.测试/接入验证/Web')
  run('npm',['ci','--no-audit','--no-fund'],example)
  run('npm',['run','build'],example)
  run(process.execPath,['--test','Tests/Browser.test.mjs'],example)
}

function check(path, expected) {
  assert.equal(createHash('sha256').update(readFileSync(path)).digest('hex'), expected, path)
}

try {
  if (part==='backend') regression()
  else if (part==='JobsIM') {
    run('tar',['-xzf',resolve(archive),'-C',temp])
    application()
  } else {
    assert.ok(['JobsIMKits','JobsMobileDB'].includes(part))
    const dir = join(root,'项目代码/项目依赖/',part,'项目代码')
    if (part === 'JobsIMKits') {
      const receipt = JSON.parse(readFileSync(join(dir,'jobsim-kits.json')))
      assert.equal(receipt.schema,'jobsim-kits-v1')
      check(join(dir,'Web/JobsIMHostChat.js'),receipt.webSHA256)
      await kits(dir)
    } else {
      const lock = JSON.parse(readFileSync(join(dir,'Packages/Checksums.json')))
      for (const file of ['Web/index.mjs','Web/vite.cjs','Web/Assets/Mobile.wasm','Web/Assets/Worker.mjs']) {
        check(join(dir,'Packages',file),lock.hashes[file])
      }
      database(dir)
    }
  }
} finally {
  rmSync(temp, {recursive:true,force:true})
}
