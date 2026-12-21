import { dirname, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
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
const browser=await chromium.launch({channel:process.env.CHROME_CHANNEL||'chrome',args:['--enable-unsafe-swiftshader']})
try {
  for (const site of (product || process.argv[2] ? ['product','kit'] : ['kit'])) {
    const url=new URL(site==='kit'?'/kits/':'/',origin).href
    const page=await browser.newPage({viewport:{width:1440,height:910},hasTouch:true,reducedMotion:'reduce'})
    const errors=[]
    page.on('pageerror',e=>errors.push(e.message))
    await page.goto(url)
    await page.waitForSelector('.stage.active canvas',{timeout:3500})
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
    await page.locator('aside a').last().click()
    await page.waitForFunction(()=>window.innerHeight+window.scrollY>=document.body.scrollHeight-2)
    await page.locator('aside a').first().click()
    for(const width of [320,390,768,900,1100]){
      await page.setViewportSize({width,height:860})
      const scroll=await page.evaluate(()=>document.documentElement.scrollWidth)
      assert(scroll<=width,site+' width '+width+' overflow '+scroll)
      if(width===390) {
        await page.reload()
        await page.waitForTimeout(300)
        await page.screenshot({path:resolve(out,site+'-phone.png')})
        await page.screenshot({path:resolve(out,site+'-full.png'),fullPage:true})
      }
    }
    await page.locator('canvas').evaluate(c=>c.getContext('webgl2').getExtension('WEBGL_lose_context').loseContext())
    await page.waitForSelector('.stage:not(.active) .fallback',{state:'visible'})
    assert.deepEqual(errors,[])
    await page.close()
    console.log(site,'OK')
  }
} finally { await browser.close(); server.close() }
