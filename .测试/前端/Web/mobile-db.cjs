const assert = require('node:assert/strict')
const { readFile } = require('node:fs/promises')
const { resolve } = require('node:path')
const { chromium } = require(process.env.JOBSIM_PLAYWRIGHT_MODULE || 'playwright')
const { test } = require('node:test')

test('JobsIM Web keeps a single local outbox entry after replay and reload', async t => {
  const dist = resolve(__dirname, '../../../项目代码/大前端代码/PC／Web端代码/Web/Build/MobileDB')
  const browser = await chromium.launch(process.env.CHROME_BIN ? { executablePath: process.env.CHROME_BIN } : { channel: 'chrome' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  await page.route('**/*', async route => {
    const url = new URL(route.request().url())
    if (url.origin !== 'https://jobsim.test') return route.abort()
    if (url.pathname === '/') return route.fulfill({ contentType: 'text/html', body: '<!doctype html><title>JobsIM</title>' })
    if (!/^\/(MobileDBProbe\.js|JobsMobileDB\/(Mobile\.wasm|Mobile\.mjs|Worker\.mjs))$/.test(url.pathname)) return route.abort()
    const contentType = url.pathname.endsWith('wasm') ? 'application/wasm' : 'text/javascript'
    await route.fulfill({ contentType, body: await readFile(dist + url.pathname) })
  })
  for (let run = 0; run < 2; ++run) {
    await page.goto('https://jobsim.test/')
    const result = await page.evaluate(async () => (await import('/MobileDBProbe.js')).checkLocalReceipt())
    assert.deepEqual(result, { version: '0.1.0-dev', count: 1, replay: true })
    console.log(browser.version(), result)
  }
})
