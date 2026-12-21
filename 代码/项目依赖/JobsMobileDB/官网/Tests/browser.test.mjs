import { pathToFileURL } from 'node:url'
import { chromium } from 'playwright-core'
import { execFileSync } from 'node:child_process'
import { readFileSync, writeFileSync } from 'node:fs'
import { createServer } from 'node:https'
import { extname, join } from 'node:path'
import assert from 'node:assert/strict'
import test from 'node:test'
import { publish } from '../report.mjs'
import { dictionary, languages } from '../Src/languages.mjs'
import { fixture } from './fixtures.mjs'

test('local HTTPS preview, live reports, preferences, WebGL and mobile', {timeout: 100000}, async t => {
  const {root, web, results, input} = fixture(t)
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
  const wait = text => page.getByText(text, {exact: false}).first().waitFor()
  await page.goto(url)
  await wait(zh.empty)
  await page.waitForSelector("#choices", {state: "hidden"})
  await page.waitForSelector('.stack[hidden]', {state: 'attached'})
  await wait(zh.tabs)
  await wait(zh.compile)
  assert.equal(await page.getByText(zh.sim).count(), 2)
  await capture('desktop')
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
  await page.waitForFunction(() => window.scrollY > 500)
  await page.locator('.jumps a[href="#top"]').click()
  await page.waitForFunction(() => window.scrollY === 0)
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
  await wait(dictionary('en').empty)
  assert.ok(await page.evaluate(() => document.documentElement.hasAttribute('data-dark')))
  await choose('#theme', dictionary('en').glass)
  await page.emulateMedia({colorScheme: 'light'})
  await page.waitForSelector('html:not([data-dark])')
  await page.emulateMedia({colorScheme: 'dark'})
  await page.waitForSelector('html[data-dark]')
  await page.setViewportSize({width: 320, height: 650})
  for (const [locale, text] of Object.entries(languages)) {
    await choose('#language', text)
    await wait(dictionary(locale).empty)
    await fit()
  }
  await choose('#language', '🌐 ' + dictionary('ko').system)
  await wait(zh.empty)
  await page.waitForSelector("#choices", {state: "hidden"})
  await page.setViewportSize({width: 880, height: 720})
  await fit()
  await capture('glass')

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
  await phone.locator('.jumps.at-report-end').waitFor()
  const bar = await phone.locator('.jumps').boundingBox()
  const lastValue = await overload.boundingBox()
  assert.ok(bar.y > lastValue.y + lastValue.height)
  await overload.tap()
  assert.equal(await explanation.innerText(), zh.overloadHelp)
  await overload.tap()
  await phone.locator('.jumps a[href="#top"]').tap()
  await fit(phone)
  await capture('mobile-fallback', phone)
  await page.goto(pathToFileURL(join(web, 'index.html')).href)
  await wait(zh.preview)
  assert.equal(await page.locator('.refresh').isVisible(), false)
})
