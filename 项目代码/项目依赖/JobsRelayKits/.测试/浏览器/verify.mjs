import {createRequire} from 'node:module'
import assert from 'node:assert/strict'
import {tmpdir} from 'node:os'
import {join} from 'node:path'

const require=createRequire(new URL('../../.官网/package.json',import.meta.url))
const {chromium}=require('playwright-core')
const [url='http://127.0.0.1:7080/demo',provider='native',transport='udp',policy='relay']=process.argv.slice(2)
assert.match(url,/^http:\/\/(127\.0\.0\.1|localhost):[0-9]+\/demo$/)
assert.ok(['native','coturn'].includes(provider))
assert.ok(['udp','tcp','tls','all'].includes(transport))
assert.ok(['direct','auto','relay'].includes(policy))
const browser=await chromium.launch(process.env.CHROME_PATH?{executablePath:process.env.CHROME_PATH}:{channel:'chrome'})
const page=await browser.newPage()
const errors=[]
page.on('pageerror',e=>errors.push(e.name))
const requests=[]
page.on('response',r=>{
  const path=new URL(r.url()).pathname
  if(path.startsWith('/v1/'))requests.push([path,r.status()])
})
async function sample(){
  return page.evaluate(()=>Object.fromEntries(['status','left','right','frames','ab','ba'].map(k=>[k,document.getElementById(k).textContent])))
}
try{
  await page.goto(url)
  await page.selectOption('#provider',provider)
  await page.selectOption('#transport',transport)
  await page.selectOption('#policy',policy)
  // Measure presentation and the first echo in the test tab, before the UI refreshes its counters.
  const clock=await page.evaluateHandle(()=>{
    const sample={firstFrameMs:null,firstEchoMs:null}
    document.querySelector('#run').addEventListener('click',()=>{
      const start=performance.now()
      const elapsed=()=>Math.round(performance.now()-start)
      document.querySelector('video').requestVideoFrameCallback(()=>{
        sample.firstFrameMs=elapsed()
      })
      const prototype=RTCPeerConnection.prototype
      const create=prototype.createDataChannel
      prototype.createDataChannel=function(...args){
        const channel=Reflect.apply(create,this,args)
        if(channel.label==='test'){
          prototype.createDataChannel=create
          channel.addEventListener('message',event=>{
            if(event.isTrusted&&event.data==='0-1')sample.firstEchoMs=elapsed()
          },{once:true})
        }
        return channel
      }
    },{capture:true,once:true})
    return sample
  })
  await page.click('#run')
  await page.waitForFunction(()=>['passed','failed'].includes(document.querySelector('#status').dataset.state),null,{timeout:35000})
  const first=await sample()
  const success=await page.locator('#status').getAttribute('data-state')==='passed'
  if(success)await page.waitForFunction(start=>['frames','ab','ba'].every(id=>Number(document.getElementById(id).textContent)>Number(start[id])),first,{timeout:5000})
  const second=await sample()
  const timing=await clock.jsonValue()
  await clock.dispose()
  if(process.env.DEMO_SCREENSHOTS)await page.screenshot({path:join(tmpdir(),'jr-site-demo.png'),fullPage:true})
  if(success)await page.click('#stop')
  await page.waitForFunction(()=>!document.getElementById('run').disabled)
  const revoked=await page.getAttribute('#close','data-revoked')
  console.log(JSON.stringify({browser:browser.version(),provider,transport,policy,timing,first,second,requests,revoked,errors}))
  assert.equal(success,true,second.status)
  for(const [name,value] of Object.entries(timing)){
    assert.ok(Number.isSafeInteger(value)&&value>=0,'Missing browser measurement '+name)
  }
  assert.equal(revoked,'true')
  assert.equal(requests.filter(([path,status])=>path==='/v1/ice'&&status===200).length,2)
  assert.equal(requests.filter(([path,status])=>path==='/v1/revoke'&&status===200).length,1)
  if(policy==='relay')for(const side of ['left','right']){
    assert.match(second[side],/^relay/)
    if(transport==='udp'||transport==='tcp')assert.equal(second[side],'relay / '+transport)
  }
  if(policy==='direct')for(const side of ['left','right'])assert.doesNotMatch(second[side],/^relay|等待/)
  assert.deepEqual(errors,[])
  for(const width of [320,390,768,1140]){
    await page.setViewportSize({width,height:800})
    assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth),width)
  }
}finally{
  if(await page.locator('#stop').count()&&await page.locator('#stop').isEnabled()){
    await page.click('#stop')
    await page.waitForFunction(()=>!document.getElementById('run').disabled,null,{timeout:11000}).catch(()=>{})
  }
  await browser.close()
}
