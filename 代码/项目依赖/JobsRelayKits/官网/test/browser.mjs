import { chromium } from 'playwright-core'
import assert from 'node:assert/strict'
import { readFile,readdir } from 'node:fs/promises'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath,pathToFileURL } from 'node:url'

const root=fileURLToPath(new URL('../dist/',import.meta.url))
const browser=await chromium.launch({
  ...(process.env.CHROME_PATH ? {executablePath:process.env.CHROME_PATH}:{channel:'chrome'}),
  args:['--enable-unsafe-swiftshader','--use-angle=swiftshader','--disable-background-networking']
})
const mime={css:'text/css',js:'text/javascript',svg:'image/svg+xml',html:'text/html',json:'application/json'}
const base='https://localhost/site/'
const errors=[]
try{
  const context=await browser.newContext({viewport:{width:1350,height:900},hasTouch:true,serviceWorkers:'block',colorScheme:'light'})
  const page=await context.newPage()
  // 与被测快照日期对齐，避免回放旧版本时把测试主机日期当作实测日期。
  const reports=await Promise.all((await readdir(root)).filter(f=>f.endsWith('.json')).map(async f=>JSON.parse(await readFile(join(root,f),'utf8'))))
  const latest=reports.sort((a,b)=>b.date.localeCompare(a.date))[0]
  await page.addInitScript(({date,expires})=>{
    const t=Date.parse(new URL(location.href).searchParams.has('qaExpired')?expires:date)
    Date.now=()=>t
  },latest)
  page.setDefaultTimeout(45000)
  page.on('pageerror',e=>{console.error(e);errors.push(e.message)})
  page.on('console',msg=>{if(msg.type()==='error') console.error(msg.text().slice(0,140))})
  let bad=false
  await context.route('**/*',async route=>{
    const url=route.request().url()
    if(!url.startsWith(base))return route.abort()
    const path=new URL(url).pathname.slice('/site/'.length)||'index.html'
    if(!/^[\w.-]+$/.test(path))return route.abort()
    try{
      const body=await readFile(join(root,path))
      const ext=path.split('.').pop()
      await route.fulfill({body:bad&&ext==='json'?Buffer.from('{}'):body,contentType:mime[ext]||'text/plain'})
    }catch{await route.fulfill({status:404,body:'missing'})}
  })
  await page.goto(base)
  await page.waitForFunction(()=>!document.querySelector("#report").textContent.includes("正在读取"))
  await page.locator('article').first().waitFor()
  assert.equal(await page.locator('article').count(),3)
  assert.ok(await page.locator('#chart option').count()>=3)
  for(const index of await page.locator('#chart option').evaluateAll(items=>items.map(item=>item.value))){
    await page.selectOption('#chart',index)
    assert.ok(await page.locator('.diagram:visible g').count()>1)
    assert.equal(await page.locator('#source').getAttribute('href'),'./diagram-'+index+'.mmd')
  }
  await page.selectOption('#chart','0')
  await page.locator('#motion').waitFor()
  await page.click('#motion')
  const save=async name=>{if(process.env.SITE_SCREENSHOTS)await page.screenshot({path:join(tmpdir(),'jr-site-'+name+'.png')})}
  await save('full')
  assert.equal(await page.locator('.score-row details').count(),12)
  await page.click('[data-scene="1"]')
  assert.match(await page.locator('#headline').innerText(),/设备入网/)
  await page.tap('[data-route="3"]')
  assert.match(await page.locator('.caption').innerText(),/拒绝/)
  await page.locator('canvas').press('ArrowLeft')
  assert.match(await page.locator('.caption').innerText(),/恢复/)
  await page.click('[data-scene="0"]')
  await page.click('.primary')
  await page.waitForTimeout(250)
  await save('reports')
  await page.locator('.score-row summary').first().press('Enter')
  assert.equal(await page.locator('.score-row details[open] .point').count(),5)
  await page.emulateMedia({colorScheme:'dark'})
  await page.waitForFunction(()=>document.documentElement.dataset.theme==='dark')
  await save('dark')
  await page.emulateMedia({colorScheme:'light'})
  assert.match(await page.innerText('#readiness'),/生产成熟度另按/)
  const pool=page.locator('#pool-evidence')
  await pool.locator('summary').click()
  assert.match(await pool.innerText(),/备用入口/)
  assert.match(await pool.innerText(),/单机回环/)
  assert.match(await pool.innerText(),/80 份旧授权/)
  assert.match(await page.innerText('#versions'),/多节点调度/)
  await pool.locator('summary').click()
  assert.match(await pool.textContent(),/连续接管 3 次/)
  const loadEvidence=page.locator('#load-evidence')
  await loadEvidence.locator('summary').click()
  assert.match(await loadEvidence.innerText(),/288,000 次/)
  assert.match(await loadEvidence.innerText(),/过载连接出现丢弃/)
  assert.match(await loadEvidence.innerText(),/400 次往返/)
  assert.match(await page.innerText('#readiness'),/内部工程估分为 78／100/)
  await loadEvidence.locator('summary').click()
  const graph=page.locator('.graphs')
  await graph.scrollIntoViewIfNeeded()
  await graph.press('+')
  assert.equal(await page.locator('#reset').innerText(),'125%')
  await graph.hover()
  await page.mouse.wheel(0,-80)
  await page.waitForFunction(()=>parseInt(document.querySelector('#reset').innerText)>125)
  const b=await graph.boundingBox()
  const start=[b.x+b.width/2,b.y+b.height/2]
  await page.mouse.move(...start)
  await page.mouse.down({button:'middle'})
  await page.mouse.move(start[0],start[1]-80)
  await page.mouse.up({button:'middle'})
  assert.ok(parseInt(await page.innerText('#reset'))>200)
  await page.mouse.down()
  await page.mouse.move(start[0]-42,start[1])
  await page.mouse.up()
  assert.match(await page.locator('.diagram').first().evaluate(el=>el.style.transform),/translate\(-/)
  await page.selectOption('#chart','1')
  assert.equal(await page.innerText('#reset'),'100%')
  await page.selectOption('#chart','0')
  await graph.press('0')
  assert.equal(await page.innerText('#reset'),'100%')
  await save('graph')
  const cdp=await context.newCDPSession(page)
  const touch=(type,span)=>cdp.send('Input.dispatchTouchEvent',{type,touchPoints:span?[-1,1].map((s,i)=>({id:i,x:start[0]+s*span,y:start[1]})):[]})
  await touch('touchStart',50)
  await touch('touchMove',106)
  await touch('touchEnd')
  await page.waitForFunction(()=>parseInt(document.querySelector('#reset').innerText)>175)
  for(const width of [320,375,390,768,860,930,1024,1280]){
    await page.setViewportSize({width,height:840})
    assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth),width)
    if(width===390){
      await page.evaluate(()=>window.scrollTo(0,0))
      await save('mobile')
    }
  }
  await page.locator('canvas').evaluate(c=>c.getContext('webgl2').getExtension('WEBGL_lose_context').loseContext())
  await page.locator('.fallback').waitFor()
  await page.addInitScript(()=>{HTMLCanvasElement.prototype.getContext=()=>null})
  await page.emulateMedia({reducedMotion:'reduce'})
  await page.goto(base+'?qaExpired=1')
  await page.getByText(/报告已过复核期/).waitFor()
  assert.equal(await page.locator('article').count(),0)
  await page.goto(base+'?report=missing#reports')
  await page.getByText(/没有对应版本/).waitFor()
  await page.click('#report button')
  await page.locator('article').first().waitFor()
  bad=true
  await page.reload()
  await page.getByText(/文件摘要不匹配/).waitFor()
  assert.equal(await page.locator('article').count(),0)
  bad=false
  await page.reload()
  await page.locator('article').first().waitFor()
  await page.locator('canvas').waitFor({state:'hidden'})
  await page.click('[data-route="3"]')
  assert.match(await page.innerText('#route-icon'),/×/)
  const offline=await browser.newPage({offline:true,reducedMotion:'reduce'})
  offline.on('pageerror',error=>errors.push(error.message))
  await offline.addInitScript(date=>{Date.now=()=>Date.parse(date)},latest.date)
  await offline.goto(pathToFileURL(join(root,'本机预览.html')).href)
  await offline.locator('article').first().waitFor()
  assert.equal(await offline.locator('article').count(),3)
  assert.ok(await offline.locator('#copy').isDisabled())
  assert.match(await offline.innerText('#readiness'),/移动换网/)
  await offline.click('#load-evidence summary')
  assert.match(await offline.innerText('#load-evidence'),/未触发队列溢出，未通过/)
  assert.match(await offline.innerText('#load-evidence'),/跨平台 7／15/)
  await offline.click('#pool-evidence summary')
  assert.match(await offline.innerText('#pool-evidence'),/接管应答迟到/)
  await offline.click('[data-route="3"]')
  assert.match(await offline.innerText('.caption'),/拒绝/)
  assert.ok(await offline.locator('.diagram:visible g').count()>1)
  await offline.close()
  assert.deepEqual(errors,[])
  console.log('浏览器通过',browser.version(),'布局、三维、主题、交互、图表、报告校验、回退及离线预览')
}finally{
  await browser.close()
}
