import { pathToFileURL } from 'node:url'
import { chromium } from 'playwright-core'
import { execFileSync } from 'node:child_process'
import { readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { createServer } from 'node:https'
import { extname, join } from 'node:path'
import assert from 'node:assert/strict'
import test from 'node:test'
import { publish } from '../report.mjs'
import { dictionary, languages } from '../Src/languages.mjs'
import { fixture } from './fixtures.mjs'

test('local HTTPS preview, live reports, preferences, WebGL and mobile', {timeout: 100000}, async t => {
  const {root, web, results, input} = fixture(t)
  // 在官网源目录内只保留根入口，依赖包内的示例和缓存不参与检查。
  const tree = readdirSync(new URL('../', import.meta.url), {recursive: true})
    .map(file => file.replaceAll('\\', '/')).filter(file => !file.startsWith('node_modules/'))
  assert.deepEqual(tree.filter(file => /(^|\/)index\.html$/i.test(file)), ['index.html'])
  assert.deepEqual(tree.filter(file => /(^|\/)dist$/i.test(file)), [])
  assert.deepEqual(readFileSync(join(web, 'index.html')), readFileSync(new URL('../Src/page.html.in', import.meta.url)))
  assert.deepEqual(readdirSync(web).sort(), ['Dist', 'Results', 'index.html', 'report-help.js', 'site.css'])
  const assets = ['Example.cpp.txt', 'Support.hpp.txt', 'THREE-LICENSE.txt', 'jmdb.h.txt', 'layers.js', 'main.js']
  assert.deepEqual(readdirSync(join(web, 'Dist')).sort(), assets)
  for (const file of assets) {
    const local = readFileSync(new URL('../../Build/WebsiteAssets/' + file, import.meta.url))
    assert.deepEqual(readFileSync(join(web, 'Dist', file)), local)
  }
  const keyFile = join(root, 'test.key')
  const certFile = join(root, 'test.crt')
  execFileSync('openssl', ['req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-subj', '/CN=localhost',
    '-keyout', keyFile, '-out', certFile, '-days', '1'], {stdio: 'ignore'})
  const server = createServer({key: readFileSync(keyFile), cert: readFileSync(certFile)}, (request, response) => {
    const file = request.url === '/' ? '/index.html' : request.url
    if (!/^\/(?:Dist\/|Results\/)?[A-Za-z0-9-]+(?:\.[A-Za-z]+)+$/.test(file)) return response.writeHead(404).end()
    const types = {'.js': 'text/javascript', '.css': 'text/css', '.html': 'text/html', '.json': 'application/json'}
    try {
      const bytes = readFileSync(join(web, file))
      response.writeHead(200, {'content-type': (types[extname(file)] || 'text/plain') + ';charset=utf-8'})
      response.end(bytes)
    } catch {
      response.writeHead(404).end()
    }
  })
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve))
  t.after(() => server.close())
  const browser = await chromium.launch({
    ...(process.env.CHROME_BIN ? {executablePath: process.env.CHROME_BIN} : {channel: 'chrome'}),
    args: ['--enable-unsafe-swiftshader']
  })
  t.after(() => browser.close())
  console.log('Chromium', browser.version())
  const url = 'https://127.0.0.1:' + server.address().port + '/'
  const context = await browser.newContext({ignoreHTTPSErrors: true, locale: 'zh-CN', viewport: {width: 1360, height: 820}})
  const page = await context.newPage()
  const errors = []
  page.on('pageerror', e => errors.push(e.message))
  page.setDefaultTimeout(4500)
  const zh = dictionary('zh-Hans')
  const capture = async (name, target = page) => {
    if (process.env.SITE_CAPTURE_DIR) await target.screenshot({path: join(process.env.SITE_CAPTURE_DIR, name + '.png'), fullPage: name === 'desktop'})
  }
  const fit = async (p = page) => assert.ok(await p.evaluate(() => document.body.scrollWidth <= innerWidth), 'page exceeds viewport')
  const signal = () => page.evaluate(() => window.dispatchEvent(new Event('online')))
  async function verifyNavigation(target, follow = false) {
    const links = target.locator('header nav a[href^="#"]:visible')
    const groups = await target.locator('main > section:not(.hero)').evaluateAll(items =>
      items.map(item => ['#' + item.id, item.querySelector('h2').innerText]))
    assert.ok(groups.length)
    assert.deepEqual(await links.evaluateAll(items => items.map(link => [link.hash, link.innerText])), groups)
    if (!follow) return

    for (const [index, [hash]] of groups.entries()) {
      assert.equal(await target.locator(hash).count(), 1)
      await links.nth(index).click()
      await target.waitForFunction(anchor => {
        const box = document.querySelector(anchor + ' h2').getBoundingClientRect()
        const header = document.querySelector('header').getBoundingClientRect()
        return location.hash === anchor && Math.abs(header.top) < 1 &&
          box.top >= header.bottom - 1 && box.bottom <= innerHeight
      }, hash)
    }
    await target.locator('header .wordmark').click()
    await target.waitForFunction(() => window.scrollY === 0)
  }
  async function verifyEngineeringScore(target, words) {
    const section = target.locator('#engineering-score')
    assert.equal(await section.locator('h2').innerText(), words.engineering)
    const points = await section.locator('.score-points:visible').evaluateAll(items =>
      items.map(item => item.firstChild.textContent.split('/').map(Number)))
    assert.deepEqual(points, [[30,30],[25,25],[18,20],[13.5,15],[10,10]])
    const total = i => points.reduce((sum, pair) => sum + pair[i], 0)
    assert.equal(await section.locator('.earnings:visible').innerText(), total(0) + ' / ' + total(1) + ' ?')
    assert.equal(await section.locator('.score-rows dd:last-child:visible').count(), 5)
    const gaps = section.locator('mark.score-gap:visible')
    assert.deepEqual(await gaps.allTextContents(),
      [words.deadlineGap, words.latencyGap, words.toolchainGap, words.powerGap])
    assert.ok(await gaps.evaluateAll(items => items.every(item => {
      const style = getComputedStyle(item)
      return style.fontWeight === '700' && style.color === 'rgb(155, 23, 23)' &&
        style.backgroundColor === 'rgb(255, 235, 131)' && style.boxDecorationBreak === 'clone'
    })))
    const tips = section.locator('[data-help]')
    assert.equal(await tips.count(), 6)
    for (const tip of await tips.all()) {
      const id = await tip.getAttribute('aria-describedby')
      assert.equal(await target.locator('#' + id).textContent(), words[await tip.getAttribute('data-help')])
    }
  }
  const wait = text => page.getByText(text, {exact: false}).first().waitFor()
  await page.goto(url)
  await wait(zh.empty)
  await page.waitForSelector("#choices", {state: "hidden"})
  await page.waitForSelector('.stack[hidden]', {state: 'attached'})
  await wait(zh.tabs)
  await wait(zh.compile)
  assert.equal(await page.getByText(zh.sim).count(), 2)
  await capture('desktop')
  await verifyNavigation(page, true)
  await verifyEngineeringScore(page, zh)
  const totalHelp = page.locator('[data-help="totalHelp"]')
  await totalHelp.hover()
  assert.equal(await page.locator('[role="tooltip"]:visible').innerText(), zh.totalHelp)
  await page.keyboard.press('Escape')
  await page.evaluate(() => window.scrollTo(0, 0))
  for (const file of ['Tests/Example.cpp', 'Tests/Support.hpp', 'Include/jmdb.h']) {
    const response = await context.request.get(url + 'Dist/' + file.split('/').pop() + '.txt')
    assert.equal(await response.text(), readFileSync(new URL('../../代码/项目代码/' + file, import.meta.url), 'utf8'))
  }
  for (const link of await page.locator('.sources a, footer a[href$=".txt"]').all()) {
    const response = await context.request.get(new URL(await link.getAttribute('href'), url).href)
    assert.equal(response.status(), 200)
  }
  await page.setViewportSize({width: 390, height: 950})
  await fit()
  await capture('mobile')
  await page.setViewportSize({width: 1360, height: 820})
  await fit()
  assert.equal(await page.getByRole('button', {name: zh.theme}).count(), 1)
  const model = page.locator('.model')
  await model.click()
  assert.equal(await page.locator('[aria-pressed=true][data-layer]').innerText(), zh.job)
  await model.press('ArrowLeft')
  const rect = await model.boundingBox()
  await page.mouse.move(rect.x + 50, rect.y + 50)
  await page.mouse.down()
  await page.mouse.move(rect.x + 165, rect.y + 80)
  await page.mouse.up()
  assert.equal(await page.locator('[aria-pressed=true][data-layer]').innerText(), zh.job)
  await page.evaluate(() => {
    window.testGL = document.querySelector('canvas').getContext('webgl2').getExtension('WEBGL_lose_context')
    window.testGL.loseContext()
  })
  await page.waitForSelector('.stack')
  await page.evaluate(() => window.testGL.restoreContext())
  await page.waitForSelector('.stack[hidden]', {state: 'attached'})
  await page.locator('a[href="#bottom"]').click()
  assert.ok(await page.evaluate(() => Math.abs(scrollY + innerHeight - document.scrollingElement.scrollHeight) <= 1))
  assert.equal(await page.locator('.jumps a[href="#bottom"]').isVisible(), false)
  await page.locator('.jumps a[href="#top"]').click()
  assert.equal(await page.evaluate(() => scrollY), 0)
  assert.equal(await page.locator('.jumps a[href="#top"]').isVisible(), false)
  // Fit the entire report even when new measurements add rows.
  const fullHeight = await page.evaluate(() => document.documentElement.scrollHeight)
  await page.setViewportSize({width: 1360, height: fullHeight})
  await page.waitForSelector('.jumps', {state: 'hidden'})
  await page.setViewportSize({width: 1360, height: 820})
  await page.waitForSelector('.jumps')
  await page.locator('#language').click()
  await page.keyboard.press('Escape')
  await page.waitForSelector('#choices', {state: 'hidden'})
  assert.ok(await page.locator('#language').evaluate(e => document.activeElement === e))
  const choose = async (button, text) => {
    await page.locator(button).click()
    await page.locator('#choices').getByText(text, {exact: true}).click()
  }
  await choose('#theme', zh.dark)
  await choose('#language', languages.en)
  await page.reload()
  const en = dictionary('en')
  await wait(en.empty)
  assert.ok(await page.evaluate(() => document.documentElement.hasAttribute('data-dark')))
  await page.emulateMedia({colorScheme: 'dark'})
  await choose('#theme', en.light)
  await page.waitForSelector('html[data-theme=light]:not([data-dark])')
  await choose('#theme', en.system)
  await page.waitForSelector('html[data-theme=system][data-dark]')
  await page.emulateMedia({colorScheme: 'light'})
  await page.waitForSelector('html:not([data-dark])')
  await page.evaluate(() => localStorage.setItem('JobsMobileDB.site', JSON.stringify({theme: 'glass', language: 'en'})))
  await page.reload()
  await wait(en.empty)
  assert.deepEqual(await page.evaluate(() => JSON.parse(localStorage.getItem('JobsMobileDB.site'))),
    {theme: 'system', language: 'en'})
  await page.emulateMedia({colorScheme: 'dark'})
  await page.waitForSelector('html[data-theme=system][data-dark]')
  await page.setViewportSize({width: 320, height: 650})
  for (const [locale, text] of Object.entries(languages)) {
    await choose('#language', text)
    const words = dictionary(locale)
    await wait(words.empty)
    await page.locator('#theme').click()
    assert.deepEqual(await page.locator('#choices button').allTextContents(), [words.system, words.light, words.dark])
    assert.equal(await page.locator('#choices [aria-pressed=true]').textContent(), words.system)
    await page.keyboard.press('Escape')
    await verifyEngineeringScore(page, words)
    await verifyNavigation(page, locale === 'en')
    await fit()
  }
  await choose('#language', '🌐 ' + dictionary('ko').system)
  await wait(zh.empty)
  await page.waitForSelector("#choices", {state: "hidden"})
  await page.setViewportSize({width: 880, height: 720})
  await fit()
  await capture('system-dark')

  // Advance the page timer, not the machine clock.
  await page.clock.install()
  await page.reload()
  await wait(zh.empty)
  publish('publish', input(1), results)
  await page.clock.fastForward(30000)
  await wait(zh.current + ' #1')
  await wait('20 ms')
  await wait(zh.short)
  await wait(zh.failure)
  await capture('fixture-report')
  const link = page.getByRole('link', {name: zh.report})
  assert.equal(await link.getAttribute('href'), 'Results/1.json')
  assert.equal((await (await context.request.get(new URL('Results/1.json', url).href)).json()).batch, 1)
  await context.setOffline(true)
  await signal()
  await wait(zh.offline)
  await wait('20 ms')
  await context.setOffline(false)
  await wait(zh.current + ' #1')
  publish('publish', input(3, r => { r.series[0].firstPageMs.fill(34) }), results)
  const path = join(results, '3.json')
  const intact = readFileSync(path)
  writeFileSync(path, '{}')
  await signal()
  await wait(zh.offline)
  await wait('20 ms')
  writeFileSync(path, intact)
  await page.locator('.refresh').click()
  await page.waitForFunction(() => !document.querySelector(".refresh").disabled)
  await wait('34 ms')
  const stale = readFileSync(join(results, 'latest.json'))
  publish('rollback', 1, results)
  await signal()
  await wait(zh.current + ' #1')
  writeFileSync(join(results, 'latest.json'), stale)
  await signal()
  await wait(zh.offline)
  await wait('20 ms')
  assert.deepEqual(errors, [])

  const phone = await browser.newPage({ignoreHTTPSErrors: true, viewport: {width: 390, height: 844}, hasTouch: true,
    isMobile: true, locale: 'zh-CN', reducedMotion: 'reduce'})
  await phone.addInitScript(() => { HTMLCanvasElement.prototype.getContext = () => null })
  await phone.goto(url + '#databases')
  await phone.locator('.stack').waitFor()
  await phone.locator('.model').tap()
  assert.equal(await phone.locator('[aria-pressed=true][data-layer]').innerText(), zh.job)
  const hint = phone.locator('[data-help="millionHelp"]')
  const explanation = phone.locator('[role="tooltip"]:visible')
  await hint.tap()
  assert.equal(await explanation.innerText(), zh.millionHelp)
  await hint.tap()
  assert.equal(await explanation.count(), 0)
  await hint.tap()
  await phone.locator('#local-title').tap()
  assert.equal(await explanation.count(), 0)
  const device = phone.locator('dl[aria-labelledby="device-title"]')
  const timing = device.locator('[data-help="phoneP50Help"]')
  await timing.tap()
  assert.equal(await explanation.innerText(), zh.phoneP50Help)
  await timing.tap()
  const samples = [
    [44032, ['phoneSmall', 'phoneSmallTimeout', 'phoneSmallLate']],
    [16, ['phoneOnTime', 'phoneTimeout', 'phoneLate']]
  ]
  for (const [expected, keys] of samples) {
    let total = 0
    for (const key of keys) {
      const cell = device.locator('div', {has: phone.locator('[data-i="' + key + '"]')})
      const [count, attempts] = await cell.locator('dd').evaluate(node =>
        node.firstChild.textContent.replaceAll(',', '').split('/').map(Number))
      assert.equal(attempts, expected)
      total += count
      const topic = cell.locator('button')
      await topic.tap()
      assert.equal(await explanation.innerText(), zh[key + 'Help'])
      await topic.tap()
      assert.equal(await explanation.count(), 0)
    }
    assert.equal(total, expected)
  }
  const diagnostic = phone.locator('#phone-diagnostic')
  const attempts = await diagnostic.locator('tbody tr').evaluateAll(rows =>
    rows.map(row => Array.from(row.cells, cell => Number(cell.textContent))))
  assert.deepEqual(attempts.map(([tasks]) => tasks), [1, 2, 4, 8])
  for (const [, onTime, late, timeout] of attempts) {
    assert.equal(onTime + late + timeout, 64)
  }
  for (const key of ['probeTasksHelp', 'probeOnTimeHelp', 'probeLateHelp', 'probeTimeoutHelp']) {
    const topic = diagnostic.locator('[data-help="' + key + '"]')
    await topic.tap()
    assert.equal(await explanation.innerText(), zh[key])
    await topic.tap()
    assert.equal(await explanation.count(), 0)
  }
  const overload = phone.locator('[data-help="overloadHelp"]')
  await overload.evaluate(node => node.scrollIntoView({block:'center'}))
  await phone.locator('.jumps a:visible').first().waitFor()
  const bar = await phone.locator('.jumps').boundingBox()
  const lastValue = await overload.boundingBox()
  const viewport = phone.viewportSize()
  assert.ok(bar.x + bar.width > viewport.width - 16 && bar.y + bar.height > viewport.height - 24)
  assert.ok(bar.x > lastValue.x + lastValue.width || bar.y > lastValue.y + lastValue.height)
  await overload.tap()
  assert.equal(await explanation.innerText(), zh.overloadHelp)
  await overload.tap()
  await phone.locator('[data-help="performanceHelp"]').tap()
  assert.equal(await explanation.innerText(), zh.performanceHelp)
  await phone.locator('[data-help="performanceHelp"]').tap()
  assert.equal(await explanation.count(), 0)
  await phone.locator('.jumps a[href="#top"]').tap()
  await fit(phone)
  await capture('mobile-fallback', phone)
  await page.goto(pathToFileURL(join(web, 'index.html')).href)
  await wait(zh.preview)
  assert.equal(await page.locator('.refresh').isVisible(), false)
  // 单独拷走的根入口不依赖 public 目录，也不应丢失模型和样例。
  const standalone = join(root, '独立预览.html')
  writeFileSync(standalone, readFileSync(new URL('../index.html', import.meta.url)))
  await context.setOffline(true)
  await page.emulateMedia({reducedMotion: 'no-preference'})
  await page.addInitScript(() => {
    window.__THREE_DEVTOOLS__ = new EventTarget()
    window.__THREE_DEVTOOLS__.addEventListener('observe', ({detail}) => {
      if (detail.isScene) window.testScene = detail
    })
  })
  await page.goto(pathToFileURL(standalone).href)
  await wait(zh.preview)
  await verifyEngineeringScore(page, zh)
  await page.waitForSelector('.stack[hidden]', {state: 'attached'})
  const links = await page.evaluate(async () => {
    const scene = window.testScene
    const meshes = type => scene.getObjectsByProperty('isMesh', true).filter(m => m.geometry.type === type)
    const cylinders = meshes('CylinderGeometry')
    const worldY = m => m.getWorldPosition(m.position.clone()).y
    const topDown = (a, b) => worldY(b) - worldY(a)
    const disks = cylinders.filter(m => m.geometry.parameters.height === .39).sort(topDown)
    const sockets = cylinders.filter(m => m.geometry.parameters.radiusTop === .128).sort(topDown)
    // 从实际绘制的管口顶点求中心，避免曲线已更新、几何体仍停在原地时误判。
    function connection(tube, targets, end) {
      const {position} = tube.geometry.attributes
      const n = tube.geometry.parameters.radialSegments
      const center = tube.position.clone().setScalar(0)
      const offset = end ? position.count - n - 1 : 0
      for (let i = 0; i < n; i++) center.add(tube.position.clone().fromBufferAttribute(position, offset + i))
      tube.localToWorld(center.divideScalar(n))
      return targets.findIndex(target => {
        const {x, y, z} = target.worldToLocal(center.clone())
        const {height, radiusTop} = target.geometry.parameters
        return Math.abs(y) <= height / 2 && Math.hypot(x, z) <= radiusTop
      })
    }
    const states = []
    for (const tab of document.querySelectorAll('[data-layer]')) {
      const pairs = new Set()
      let frames = 0
      scene.onAfterRender = () => {
        frames++
        pairs.add(meshes('TubeGeometry').map(tube =>
          connection(tube, disks, false) + '→' + connection(tube, sockets, true)).sort().join(', '))
      }
      tab.click()
      for (let last = -1; last !== frames && frames < 240; ) {
        last = frames
        await new Promise(requestAnimationFrame)
      }
      if (frames < 3 || frames === 240) throw Error('Expected a complete layer transition')
      states.push([...pairs])
    }
    return states
  })
  assert.deepEqual(links, Array(3).fill(['0→0, 1→1, 2→2']))
  assert.equal(await page.locator('[aria-pressed=true][data-layer]').innerText(), zh.receipt)
  assert.equal(await page.locator('.sources a[href^="blob:"]').count(), 3)
  assert.deepEqual(errors, [])
})
