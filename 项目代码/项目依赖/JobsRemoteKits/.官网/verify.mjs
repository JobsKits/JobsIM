import { dirname, resolve } from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'
import { createRequire } from 'node:module'
import assert from 'node:assert/strict'
import { createServer } from 'node:http'
import { mkdtempSync,readFileSync } from 'node:fs'
import { tmpdir } from 'node:os'

const base = dirname(fileURLToPath(import.meta.url))
const product = process.env.JOBS_REMOTE_SITE && resolve(base,process.env.JOBS_REMOTE_SITE)
const require = createRequire(resolve(process.env.JOBS_WEB_DEPS||base,'package.json'))
const { chromium } = require('playwright-core')
const server=createServer((req,res)=>{
  const relative=req.url.replace(/^\/kits/,'')
  const file=relative==='/'?'/index.html':relative
  if (!/^\/(index.html|Mark.svg|App.js|Style.css|THREE.txt|Results.json)$/.test(file)) {
    res.writeHead(404).end()
    return
  }
  const ext=file.split('.').pop()
  res.setHeader('Content-Type',({js:'text/javascript',html:'text/html',css:'text/css',svg:'image/svg+xml',json:'application/json'})[ext]||'text/plain')
  const root=req.url.startsWith('/kits/')?base:product
  if (!root) return res.writeHead(404).end()
  res.end(readFileSync(root+file))
})
if(!process.argv[2])await new Promise(ok=>server.listen(0,'127.0.0.1',ok))
const origin=process.argv[2]||'http://127.0.0.1:'+server.address().port
const out=mkdtempSync(resolve(tmpdir(),'JobsRemoteSites-'))
console.log(out)
async function verifyLocalDemo(page) {
  const target = pathToFileURL(resolve(base, '../.测试/接入验证/Web/Embedded/index.html')).href
  const actions = page.getByRole('link', {name:/运行独立 Demo/})
  assert.deepEqual(await actions.evaluateAll(links => links.map(a => a.href)), Array(3).fill(target))
  await actions.first().tap()
  await page.waitForURL(target)
  const button = page.locator('#primary')
  for (const text of ['开始共享', '申请控制', '允许 30 秒', '收回控制']) {
    await page.waitForFunction(label => document.querySelector('#primary')?.textContent === label, text, {timeout:4000})
    await button.tap()
  }
  await page.locator('canvas').tap()
  assert.match(await page.locator('#result').innerText(), /输入已拦截/)
  await page.locator('#stop').tap()
}

async function verifyPreferences(page) {
  const languages = ['zh-CN','zh-TW','bo','en','ja','fr','es','de','ru','ko']
  const language = page.locator('#language-choice')
  const theme = page.locator('#theme')
  const root = page.locator('html')
  const text = new Set()
  const initial = await page.locator('.picker [aria-pressed=true]').innerText()
  assert.deepEqual(await language.locator('option').evaluateAll(items => items.map(item => item.value)),['system',...languages])
  assert.equal(await language.inputValue(),'system')
  assert.equal(await theme.inputValue(),'system')
  await page.emulateMedia({colorScheme:'dark'})
  await page.waitForSelector('html[data-theme="dark"]')
  await theme.selectOption('light')
  assert.equal(await root.getAttribute('data-theme'),'light')
  for (const lang of languages) {
    await language.selectOption(lang)
    assert.equal(await root.getAttribute('lang'),lang)
    await verifyNavigation(page)
    text.add(await page.locator('h1').innerText())
    assert(await page.evaluate(() => {
      const [a,b] = [...document.querySelectorAll('.site-preferences select')].map(node => node.getBoundingClientRect())
      return a.top === b.top && a.right <= b.left && b.right <= innerWidth && document.documentElement.scrollWidth <= innerWidth
    }), lang + ' 同排显示两个入口并适配当前视口')
  }
  assert.equal(text.size,languages.length)
  await language.selectOption('en')
  await page.locator('.picker button').last().click()
  assert.match(await page.locator('#status').innerText(),/C\+\+ maps canvas coordinates/)
  await page.reload()
  assert.equal(await language.inputValue(),'en')
  assert.equal(await theme.inputValue(),'light')
  assert.equal(await root.getAttribute('data-theme'),'light')
  await language.selectOption('system')
  await theme.selectOption('system')
  assert.equal(await root.getAttribute('data-theme'),'dark')
  assert.equal(await page.locator('.picker [aria-pressed=true]').innerText(),initial)
  await page.evaluate(() => {
    Object.defineProperty(navigator,'languages',{configurable:true,value:['xx','zh-Hant-HK']})
    dispatchEvent(new Event('languagechange'))
  })
  assert.equal(await root.getAttribute('lang'),'zh-TW')
  await page.evaluate(() => {
    delete navigator.languages
    dispatchEvent(new Event('languagechange'))
  })
  assert.equal(await root.getAttribute('lang'),'zh-CN')
  await page.emulateMedia({colorScheme:'light'})
  await page.waitForSelector('html[data-theme="light"]')
  await page.evaluate(() => scrollTo({top:0,behavior:'instant'}))
}

async function verifyNavigation(page) {
  const {sections, links} = await page.evaluate(() => {
    const sections = [...document.querySelectorAll('main > section:not(.hero)')].map(section => ({
      id: section.id,
      title: section.querySelector('h2')?.textContent.trim() || section.getAttribute('aria-label')
    }))
    const links = [...document.querySelectorAll('header nav a[href^="#"]:not([href="#top"])')].map(a => ({
      id: a.hash.slice(1),
      title: a.innerText.trim(),
      visible: a.getClientRects().length > 0,
      targets: document.querySelectorAll(a.hash).length
    }))
    return {sections, links}
  })
  assert(sections.length && sections.every(({id, title}) => id && title))
  assert.deepEqual(links, sections.map(section => ({...section, visible: true, targets: 1})))
}
async function verifyScroll(page) {
  const result = await page.evaluate(async () => {
    const header = document.querySelector('header')
    const columns = document.querySelector('#quick .columns')
    const title = columns.querySelector('h2')
    const [up, down] = document.querySelectorAll('aside a')
    const rect = node => node.getBoundingClientRect()
    const move = async y => {
      scrollBy({top:y, behavior:'instant'})
      await new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)))
    }
    // 在右栏仍有内容时检查左栏标题，随后跨过本组末尾。
    await move(rect(columns).top + columns.offsetHeight / 2 - header.offsetHeight)
    const bar = rect(header)
    const buttons = rect(up.parentElement)
    const pinned = Math.abs(bar.top) < 1 && Math.abs(rect(title).top - bar.bottom) <= 1
    const middle = up.offsetWidth > 0 && down.offsetWidth > 0 &&
      buttons.right >= innerWidth - 40 && buttons.bottom >= innerHeight - 40
    await move(rect(columns).bottom - bar.bottom)
    const released = rect(title).bottom <= bar.bottom + 1
    down.click()
    const atEnd = Math.abs(scrollY + innerHeight - document.scrollingElement.scrollHeight) <= 1 &&
      down.hidden && !up.hidden
    up.click()
    return { pinned, middle, released, atEnd, atStart: scrollY === 0 && up.hidden && !down.hidden }
  })
  assert.deepEqual(result, {pinned:true, middle:true, released:true, atEnd:true, atStart:true})
}

async function verifySteps(page) {
  const section = page.locator('#architecture')
  assert.equal(await section.locator('.view, .tools, button, [tabindex]').count(), 0)
  const diagrams = await section.locator('.flow').evaluateAll(items => items.map(item => ({
    labels: [...item.querySelectorAll('[role="listitem"]')].map(el => el.innerText),
    fits: item.scrollWidth <= item.clientWidth,
    static: getComputedStyle(item).transform === 'none' && getComputedStyle(item).touchAction === 'auto'
      && !getComputedStyle(item).cursor.includes('grab')
  })))
  assert.deepEqual(diagrams, [
    { labels:['宿主应用', '会话授权 · Rust', '坐标映射 · C++'], fits:true, static:true },
    { labels:['启动服务', '打开官网', '独立 Demo'], fits:true, static:true }
  ])
}
async function verifyInteractiveDiagrams(page) {
  const view=page.locator('.view').first()
  await view.press('+')
  await view.press('ArrowRight')
  assert.match(await page.locator('.flow').first().evaluate(el=>el.style.transform),/scale\(1.25\)/)
  await view.press('Home')
  await view.hover()
  await page.mouse.wheel(0,-100)
  await page.waitForFunction(()=>!document.querySelector('.flow').style.transform.includes('scale(1)'))
  await view.press('Home')
  const box=await view.boundingBox()
  const x=box.x+box.width/2, y=box.y+box.height/2
  await page.mouse.move(x,y)
  await page.mouse.down({button:'middle'})
  await page.mouse.move(x,y-35)
  await page.mouse.up({button:'middle'})
  assert(!/scale\(1\)/.test(await page.locator('.flow').first().evaluate(el=>el.style.transform)))
  await view.press('Home')
  const session=await page.context().newCDPSession(page)
  for (const [type,r] of [['touchStart',25],['touchMove',48],['touchEnd',0]]){
    const touchPoints=r?[-1,1].map((d,id)=>({x:x+d*r,y,id})):[]
    await session.send('Input.dispatchTouchEvent',{type,touchPoints})
  }
  assert(!/scale\(1\)/.test(await page.locator('.flow').first().evaluate(el=>el.style.transform)))
}
async function verifyLateReport(page, url) {
  let release
  const ready = new Promise(resolve => { release = resolve })
  await page.route('**/Results.json', async route => {
    await ready
    await route.continue()
  })
  try {
    await page.emulateMedia({reducedMotion:'no-preference'})
    await page.goto(url + '#databases')
    const title = page.locator('#databases h2')
    const visible = () => title.evaluate(h => {
      const box = h.getBoundingClientRect()
      return box.top >= 0 && box.bottom <= innerHeight
    })
    assert(await visible())
    release()
    await page.locator('#report strong').first().waitFor({ timeout:3500 })
    assert(await visible(), '测试报告加载后应保持数据库标题可见')
  } finally {
    release()
    await page.unroute('**/Results.json')
  }
}
async function verifyScore(page, site, offline = false) {
  await verifyNavigation(page)
  const kit = site === 'kit'
  const expected = kit ? [20,20,15,15,10] : [20,15,15,10,5]
  const score = page.locator('#engineering-score')
  await page.locator('nav a[href="#engineering-score"]').click()
  assert.equal(new URL(page.url()).hash, '#engineering-score')
  assert.equal(await score.locator('h2').innerText(), '工程评分')
  assert.equal(await score.locator('time').getAttribute('datetime'), '2026-12-22')
  const rows = await score.locator('details').evaluateAll(items => items.map(item => ({
    states: [...item.querySelectorAll('li b')].map(b => b.textContent),
    points: item.querySelector('.score-points').innerText,
    markedScore: !!item.querySelector('.score-points mark.score-gap'),
    markedGaps: [...item.querySelectorAll('li')].map(li => ({
      label: li.querySelector('b mark.score-gap')?.textContent,
      reason: li.querySelector('div mark.score-gap')?.textContent
    })),
    bars: item.querySelectorAll('.score-bar .met').length,
    evidence: item.querySelector('small').textContent,
    collapsed: !item.open
  })))
  assert.equal(rows.length, expected.length)
  let total = 0
  rows.forEach(({states, points, markedScore, markedGaps, bars, evidence, collapsed}, i) => {
    assert(collapsed && states.length === 4)
    assert(states.every(state => state === '通过' || state === '待验'))
    const count = states.filter(state => state === '通过').length
    assert.equal(markedScore, count < 4)
    states.forEach((state, index) => {
      const gap = state === '待验'
      assert.equal(markedGaps[index].label, gap ? state : undefined)
      assert.equal(!!markedGaps[index].reason, gap)
    })
    assert.equal(bars, count)
    assert.equal(count * 5, expected[i])
    assert.equal(points, expected[i] + '/20')
    assert.match(evidence, /^依据 · .+README\.md/)
    total += count * 5
  })
  assert.equal(await score.locator('.score-total').textContent(), total + '/100')
  assert.equal(await score.locator('strong').innerText(), '通过 ' + total/5 + ' 项 · 待验 ' + (20-total/5) + ' 项')
  if (kit && offline) await page.locator('#report strong').first().waitFor({state:'visible'})
  await score.screenshot({path:resolve(out,site+(offline?'-score-phone.png':'-score.png'))})
  if (!kit) {
    const client = score.locator('details').filter({ hasText: '客户端覆盖' })
    const summary = client.locator('summary')
    if (offline) await summary.tap()
    else await summary.press('Enter')
    const note = client.locator('p')
    assert(await note.isVisible())
    assert.match(await note.innerText(), /iPhone 13.*Safari.*20 项.*探针.*24 项.*VMware.*Windows 11/)
    assert.match(await client.locator('li').filter({ hasText: '真机会话' }).innerText(), /^待验/)
    assert(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth))
    await summary.press('Space')
    assert(!await note.isVisible())
  }
  const detail = score.locator('details').last()
  const toggle = detail.locator('summary')
  if (offline) await toggle.tap()
  else await toggle.press('Enter')
  assert(await detail.locator('ul').isVisible())
  assert(await detail.locator('small').isVisible())
  const marks = score.locator('mark.score-gap')
  assert(await score.locator('strong mark.score-gap').isVisible())
  assert(await marks.evaluateAll(nodes => nodes.every(node => {
    const css = getComputedStyle(node)
    return css.fontWeight === '700' && css.backgroundColor === 'rgb(255, 235, 131)'
      && css.color === 'rgb(155, 23, 23)' && css.boxDecorationBreak === 'clone'
  })))
  await score.screenshot({path:resolve(out,site+(offline?'-gaps-phone.png':'-gaps.png'))})
  assert(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth))
  await toggle.press('Space')
  assert(!await detail.locator('ul').isVisible())
}

const browser=await chromium.launch({channel:process.env.CHROME_CHANNEL||'chrome',args:['--enable-unsafe-swiftshader']})
try {
  for (const site of (product || process.argv[2] ? ['product','kit'] : ['kit'])) {
    const url=new URL(site==='kit'?'/kits/':'/',origin).href
    const page=await browser.newPage({viewport:{width:1440,height:910},locale:"zh-CN",hasTouch:true,reducedMotion:'reduce'})
    const errors=[]
    page.on('pageerror',e=>errors.push(e.message))
    await page.goto(url)
    await page.waitForSelector('.stage.active canvas',{timeout:3500})
    if (site === 'kit') await verifyPreferences(page)
    await page.waitForTimeout(200)
    const stage=page.locator('.stage')
    const first=await stage.screenshot()
    await page.screenshot({path:resolve(out,site+'.png')})
    await stage.tap()
    assert.equal(await page.locator('.picker button').nth(1).getAttribute('aria-pressed'),'true')
    await page.locator('.picker button').first().tap()
    await stage.press('ArrowRight')
    assert(!first.equals(await stage.screenshot()))
    await stage.press('Home')
    await stage.press('Space')
    assert.equal(await page.locator('.picker button').nth(1).getAttribute('aria-pressed'),'true')
    await page.locator('.picker button').last().click()
    await page.locator('summary').nth(1).click()
    assert(await page.locator('details').nth(1).evaluate(el=>el.open))
    if (site === 'kit') await verifySteps(page)
    else await verifyInteractiveDiagrams(page)
    await verifyScore(page,site)
    await verifyScroll(page)
    await page.locator('aside a').last().click()
    await page.waitForFunction(()=>window.innerHeight+window.scrollY>=document.body.scrollHeight-2)
    await page.locator('aside a').first().click()
    for(const width of [320,390,768,900,1100]){
      await page.setViewportSize({width,height:860})
      await verifyNavigation(page)
      await verifyScroll(page)
      if (site === 'kit') await verifySteps(page)
      const scroll=await page.evaluate(()=>document.documentElement.scrollWidth)
      assert(scroll<=width,site+' width '+width+' overflow '+scroll)
      if(width===390) {
        await page.reload()
        await page.waitForTimeout(300)
        await page.screenshot({path:resolve(out,site+'-phone.png')})
        await page.screenshot({path:resolve(out,site+'-full.png'),fullPage:true})
      }
    }
    if (site === 'kit') {
      await page.setViewportSize({width:320,height:860})
      await page.goto('about:blank')
      await verifyLateReport(page, url)
      await page.waitForSelector('.stage.active canvas',{timeout:3500})
    }
    await page.locator('canvas').evaluate(c=>c.getContext('webgl2').getExtension('WEBGL_lose_context').loseContext())
    await page.waitForSelector('.stage:not(.active) .fallback',{state:'visible'})
    assert.deepEqual(errors,[])
    await page.close()
    const local = site === 'kit' ? base : product
    if (local) {
      const file = await browser.newPage({viewport:{width:320,height:860},locale:"zh-CN",hasTouch:true,
        colorScheme:'dark',reducedMotion:'reduce'})
      file.on('pageerror',e=>errors.push(e.message))
      await file.context().setOffline(true)
      await file.goto(pathToFileURL(resolve(local,'index.html')).href)
      if (site === 'kit') await verifyPreferences(file)
      await verifyScore(file,site,true)
      if (site === 'kit') await verifyLocalDemo(file)
      await file.close()
      assert.deepEqual(errors,[])
    }
    console.log(site,'OK')
  }
} finally { await browser.close(); server.close() }
