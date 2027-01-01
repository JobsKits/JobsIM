import { test } from 'node:test'
import assert from 'node:assert/strict'
import { chromium } from 'playwright-core'
import { preview } from 'vite'
import { strings } from '../Strings.mjs'

test('open, commit, cold read and replay a write', { timeout: 60000 }, async t => {
  const server = await preview({ preview: { port: 0, host: '127.0.0.1', open: false } })
  t.after(() => server.close())
  const browser = await chromium.launch(process.env.CHROME_BIN ? { executablePath: process.env.CHROME_BIN } : { channel: 'chrome' })
  t.after(() => browser.close())
  const page = await browser.newPage({ locale: 'zh-CN', viewport: { width: 390, height: 844 } })
  page.setDefaultTimeout(8000)
  const errors = []
  page.on('pageerror', error => errors.push(error.message))
  const url = 'http://127.0.0.1:' + server.httpServer.address().port
  const text = strings(['zh-CN'])
  const expectStatus = async msg => {
    await page.waitForFunction(value => document.querySelector('#status').textContent === value ||
      document.querySelector('#status').classList.contains('error'), msg)
    assert.equal(await page.locator('#status').textContent(), msg)
  }
  await page.goto(url)
  await page.waitForFunction(() => document.querySelector('#count')?.textContent === '0' ||
    document.querySelector('#status')?.classList.contains('error'))
  await expectStatus(text.empty)
  await page.fill('input', '离线记录 🌿')
  await page.click('#write')
  await expectStatus(text.saved)
  await page.reload()
  await expectStatus(text.loaded)
  await page.click('#read')
  await expectStatus(text.loaded)
  await page.click('#replay')
  await expectStatus(text.reused)
  assert.equal(await page.locator('#value').textContent(), '离线记录 🌿')
  assert.equal(await page.locator('#count').textContent(), '1')
  if (process.env.JMDB_CAPTURE) await page.screenshot({ path: process.env.JMDB_CAPTURE })
  await page.click('summary')
  assert.match(await page.locator('code').textContent(), /await db.write/)
  for (const lang of ['zh-TW', 'en', 'bo', 'ja', 'de', 'fr', 'es', 'ko', 'ru']) {
    await page.evaluate(lang => {
      Object.defineProperty(navigator, 'languages', { value: [lang], configurable: true })
      window.dispatchEvent(new Event('languagechange'))
    }, lang)
    await page.emulateMedia({ colorScheme: 'dark' })
    assert.equal(await page.locator('#write').textContent(), strings([lang]).write)
    assert.equal(await page.locator('#value').textContent(), '离线记录 🌿')
    assert.equal(await page.evaluate(() => document.body.scrollWidth <= innerWidth), true, lang)
  }
  await page.setViewportSize({ width: 1280, height: 780 })
  await page.emulateMedia({ colorScheme: 'light' })
  assert.deepEqual(errors, [])
  console.log(browser.version(), await page.locator('#engine').textContent(), '1 row after replay')
})
