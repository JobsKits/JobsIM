import { createRequire } from 'node:module'
import assert from 'node:assert/strict'
const {chromium}=createRequire(new URL('../../.官网/package.json',import.meta.url))('playwright-core')
const base = new URL(process.argv[2] || 'http://127.0.0.1:7080/')
assert.equal(base.hostname,'127.0.0.1','This test may only run against an isolated local debug instance.')
const browser=await chromium.launch({channel:'chrome'})
try {
  for(const [width,colorScheme] of [[1280,'light'],[390,'dark']]){
    const page=await browser.newPage({viewport:{width,height:860},colorScheme})
    page.setDefaultTimeout(6000)
    const errors=[]
    page.on('pageerror',e=>errors.push(e.name))
    await page.goto(base.href)
    await page.waitForFunction(()=>document.querySelector('input[type=password]').value.length>0)
    await page.click('form button')
    await page.waitForSelector('#traffic dd')
    assert.equal(await page.locator('#state').innerText(),'接收新连接')
    assert.equal(await page.locator('#queue dd').count(),8)
    assert.match(await page.locator('#limits').innerText(),/50,000/)
    assert.match(await page.locator('#capacity').innerText(),/已预留/)
    assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth))
    const colors=await page.locator('body').evaluate(e=>getComputedStyle(e).backgroundColor)
    await page.emulateMedia({colorScheme:colorScheme==='light'?'dark':'light'})
    assert.notEqual(await page.locator('body').evaluate(e=>getComputedStyle(e).backgroundColor),colors)
    await page.emulateMedia({colorScheme})
    if(process.env.JR_QA_IMAGE) await page.screenshot({path:process.env.JR_QA_IMAGE+width+'.png',fullPage:true})
    page.on('dialog',d=>d.accept())
    try {
      await page.click('#switch')
      await page.getByText('正在排空',{exact:true}).waitFor()
    }finally{
      if(await page.locator('#switch').innerText()==='恢复接入') await page.click('#switch')
    }
    await page.getByText('接收新连接',{exact:true}).waitFor()
    // Intercept status only. The actual test node remains active and never receives mock data.
    let sample='full'
    await page.route('**/v1/status',async route=>{
      const reply=await route.fetch()
      const json=await reply.json()
      if(sample==='full'){
        json.reserved=json.capacity-json.active
        json.stats.drops+=3
      }else if(sample==='stale')json.sampleAt-=60
      await route.fulfill({response:reply,json})
    })
    await page.getByText('容量已满',{exact:true}).waitFor()
    assert.match(await page.locator('#pressure').innerText(),/新增 3/)
    assert.equal(await page.evaluate(()=>document.querySelector('#fill').value===document.querySelector('#fill').max),true)
    sample='stale'
    await page.getByText('未知',{exact:true}).waitFor()
    assert.equal(await page.locator('#queue dd').count(),0)
    assert.equal(await page.locator('#stamp').innerText(),'')
    assert.equal(await page.locator('#ops').isVisible(),false)
    sample='live'
    await page.getByText('接收新连接',{exact:true}).waitFor()
    assert.equal(await page.locator('#queue dd').count(),8)
    await page.click('#logout')
    await page.waitForSelector('#login')
    assert.equal(errors.length,0)
    console.log(JSON.stringify({width,colorScheme,login:true,drain:true,resume:true,logout:true,capacity:true,staleAndRecovered:true,queue:true,themeChanged:true}))
    await page.close()
  }
}finally{await browser.close()}
