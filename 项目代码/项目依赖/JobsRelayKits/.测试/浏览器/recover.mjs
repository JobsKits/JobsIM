import {createRequire} from 'node:module'
import assert from 'node:assert/strict'
import {createSocket} from 'node:dgram'
import {once} from 'node:events'
import {setTimeout as wait} from 'node:timers/promises'

const require=createRequire(new URL('../../.官网/package.json',import.meta.url))
const {chromium}=require('playwright-core')
const [url,mode='base']=process.argv.slice(2)
assert.match(url,/^http:\/\/(127\.0\.0\.1|localhost):[0-9]+\/demo$/)
assert.ok(['base','expiry','loss','timeout'].includes(mode))
const base=new URL(url).origin
const browser=await chromium.launch(process.env.CHROME_PATH?{executablePath:process.env.CHROME_PATH}:{channel:'chrome'})
const context=await browser.newContext({viewport:{width:1120,height:800}})
const page=await context.newPage()
page.setDefaultTimeout(26000)
let token,issued,session,revoked
const errors=[]
page.on('pageerror',e=>errors.push(e.name))

// 仅在测试页持有端点引用，读取代次变化的布尔结果。不得输出 SDP、授权、地址或会话标识。
await page.addInitScript(()=>{
  const peers=[],before=[]
  class Observed extends RTCPeerConnection {
    constructor(config){super(config);peers.push(this)}
  }
  window.RTCPeerConnection=Observed
  const identity=p=>p.localDescription?.sdp.match(/^a=ice-ufrag:([^\r\n]+)/m)?.[1]
  window.snapshot=(save=false)=>{
    if(save)peers.forEach((p,i)=>before[i]=identity(p))
    const n=id=>Number(document.getElementById(id).textContent)
    return {
      peers:peers.length,changed:peers.length===2&&peers.every((p,i)=>before[i]&&identity(p)&&before[i]!==identity(p)),
      closed:peers.every(p=>p.connectionState==='closed'),
      frames:n('frames'),out:n('ab'),back:n('ba'),
      left:document.getElementById('left').textContent,right:document.getElementById('right').textContent,
      state:document.getElementById('status').dataset.state
    }
  }
})
page.on('request',r=>{
  if(r.url()===base+'/v1/ice'){
    const body=r.postDataJSON()
    if(session&&session!==body.session)errors.push('unexpected session renewal')
    session=body.session
    issued++
  }
  if(r.url()===base+'/v1/revoke')revoked++
})
async function api(path,data){
  const result=await context.request.fetch(base+'/v1/'+path,{
    method:data?'POST':'GET',data,
    headers:token?{Authorization:'Bearer '+token}:{'X-Jobs-Debug':'local'},maxRedirects:0
  })
  assert.equal(result.status(),200,path)
  return result.json()
}
async function clean(){
  for(let i=0;i<30;i++){
    const {active,grants}=await api('status')
    if(!active&&!grants)return
    await wait(100)
  }
  assert.fail('隔离节点仍有分配或授权')
}
async function open(policy='relay',transport='udp'){
  await clean()
  session=null
  issued=revoked=0
  await page.goto(url)
  await page.selectOption('#transport',transport)
  await page.selectOption('#policy',policy)
}
async function connected(round){
  await page.waitForFunction(n=>{
    const status=document.querySelector('#status').dataset.state
    return status==='failed'||(status==='passed'&&document.querySelector('#recovery').dataset.completed===String(n))
  },round)
  const value=await page.evaluate(save=>window.snapshot(save),!round)
  assert.equal(value.state,'passed',await page.innerText('#status'))
  assert.equal(value.peers,2)
  assert.equal(issued,2)
  return value
}
async function stopChecks(failed=true){
  await page.waitForFunction(()=>!document.querySelector('#run').disabled)
  const current=await page.evaluate(()=>window.snapshot())
  assert.equal(current.closed,true)
  assert.equal(current.state,failed?'failed':'closed')
  assert.equal(await page.getAttribute('#close','data-revoked'),'true')
  assert.equal(revoked,1)
  assert.equal(issued,2)
  assert.deepEqual(errors,[])
  assert.doesNotMatch(await page.innerText('body'),/a=ice-|a=candidate|Bearer |127\.0\.0\.1|usernameFragment/)
  await clean()
}
// 故障注入仅转发本次本机节点的 UDP 测试数据，不改网络配置，不记录载荷。
const sockets=new Set()
const host='127.0.0.1'
let drop=false,discarded=0
async function fixture(route){
  const response=await route.fetch()
  const payload=await response.json()
  const [target]=payload.iceServers[0].urls
  const match=target.match(/^turn:127\.0\.0\.1:(\d+)\?transport=udp$/)
  if(!match||payload.provider!=='native'||payload.iceTransportPolicy!=='relay'){
    errors.push('测试只允许本机自有 UDP 中继')
    await route.abort()
    return
  }
  const port=Number(match[1])
  const listener=createSocket('udp4')
  sockets.add(listener)
  const clients=new Map()
  listener.bind(0,host)
  await once(listener,'listening')
  listener.on('message',(data,peer)=>{
    if(peer.address!==host)return
    if(drop){discarded++;return}
    if(!clients.has(peer.port)){
      if(clients.size>=8)return
      const relay=createSocket('udp4')
      sockets.add(relay)
      clients.set(peer.port,relay)
      relay.on('message',(reply,from)=>{
        if(from.address!==host||from.port!==port)return
        if(drop){discarded++;return}
        listener.send(reply,peer.port,host)
      })
      relay.bind(0,host)
    }
    clients.get(peer.port).send(data,port,host)
  })
  payload.iceServers[0].urls=['turn:'+host+':'+listener.address().port+'?transport=udp']
  await route.fulfill({response,json:payload})
}

async function exercise(policy,transport,loss=false){
  if(loss)await page.route('**/v1/ice',fixture)
  await open(policy,transport)
  await page.click('#run')
  const first=await connected(0)
  if(loss){
    drop=true
    const start=Date.now()
    try{
      await page.waitForFunction(()=>document.querySelector('#status').dataset.state==='recovering',null,{timeout:9500})
      assert.ok(discarded>0)
      if(mode==='timeout'){
        await stopChecks()
        assert.match(await page.innerText('#status'),/重启超时/)
        console.log('持续丢包，恢复超时后回收，丢弃测试数据报',discarded)
        return
      }
      console.log('UDP 数据面中断至检测',Date.now()-start,'ms，丢弃测试数据报',discarded)
    }finally{
      drop=false
    }
  }else{
    await page.click('#restart')
  }
  const next=await connected(1)
  assert.ok(next.changed&&next.frames>first.frames&&next.out>first.out&&next.back>first.back)
  if(policy==='relay')assert.ok([next.left,next.right].every(s=>s.startsWith('relay')))
  if(policy==='direct')assert.ok([next.left,next.right].every(s=>!s.startsWith('relay')))
  const {grants}=await api('status')
  assert.equal(grants,2)
  const at=Date.now()
  await api('revoke',{session,tenant:'lab'})
  await stopChecks()
  assert.match(await page.innerText('#status'),/撤销|过期/)
  console.log(JSON.stringify({policy,transport,loss,first,next,closureMs:Date.now()-at,issued,revoked}))
}

async function abortChecks(){
  await open()
  await page.click('#run')
  await connected(0)
  await page.route('**/v1/session',r=>r.fulfill({status:503,body:''}))
  await page.click('#restart')
  await stopChecks()
  assert.match(await page.innerText('#status'),/无法核实/)
  await page.unroute('**/v1/session')

  await open()
  await page.route('**/v1/ice',async r=>{
    if(r.request().postDataJSON().subject==='A')return r.continue()
    await wait(350)
    return r.fulfill({status:403,body:''})
  })
  await page.click('#run')
  await stopChecks()
  await page.unroute('**/v1/ice')

  await open()
  await page.click('#run')
  await connected(0)
  await page.evaluate(()=>{document.querySelector('#restart').click();document.querySelector('#stop').click()})
  await stopChecks(false)
  await open()
  await page.click('#run')
  await connected(0)
  await page.goto('about:blank')
  await clean()
  assert.deepEqual(errors,[])
  console.log('会话状态不可用、单端签发失败、重启时停止及离页回收均通过。')
}
try{
  token=(await api('debug')).token
  assert.ok(token)
  if(mode==='base'){
    for(const policy of ['relay','direct','auto'])await exercise(policy,'udp')
    await exercise('relay','tcp')
    await abortChecks()
  }else if(mode==='loss'||mode==='timeout'){
    await exercise('relay','udp',true)
  }else{
    await open('direct')
    await page.click('#run')
    await connected(0)
    await page.waitForFunction(()=>document.getElementById('status').dataset.state==='failed',null,{timeout:40000})
    await stopChecks()
    assert.match(await page.innerText('#status'),/过期/)
    console.log('真实授权到期，直连停止且分配和授权均已清空。')
  }
  console.log('PASS',mode,browser.version())
}finally{
  if(session&&token)await api('revoke',{session,tenant:'lab'}).catch(()=>{})
  await browser.close()
  for(const socket of sockets)socket.close()
}
