import assert from 'node:assert/strict'
import {createRequire} from 'node:module'
import {mkdtemp,readFile,writeFile,copyFile,realpath,rm} from 'node:fs/promises'
import {tmpdir} from 'node:os'
import {join,resolve} from 'node:path'
import {execFileSync,spawn} from 'node:child_process'
import {once} from 'node:events'
import {createServer} from 'node:net'
import {createSocket} from 'node:dgram'
import {setTimeout as wait} from 'node:timers/promises'

const require=createRequire(new URL('../../官网/package.json',import.meta.url))
const {chromium}=require('playwright-core')
const binary=process.argv[2]
const mode=process.argv[3]??'all'
const modes=['udp','tcp','loss','unavailable','race','cancel','four','four-tcp','jitter','timeout','expiry','stale','extend','blocked']
if(!binary||![...modes,'all'].includes(mode)){
  throw Error('node pool.mjs <jobs-relay 的路径> ['+modes.join('|')+'|all]')
}
const source=await readFile(new URL('../../代码/项目代码/relay/Web/pool.html',import.meta.url),'utf8')
const browser=await chromium.launch(process.env.CHROME_PATH?{executablePath:process.env.CHROME_PATH}:{channel:'chrome'})
const root=await mkdtemp(join(await realpath(tmpdir()),'jobs-relay-browser-pool-'))
const exe=join(root,process.platform==='win32'?'relay.exe':'relay')
const active=new Set()
const env=Object.fromEntries(Object.entries(process.env).filter(([k])=>!k.startsWith('JR_')))
const host='127.0.0.1'
async function ports(){
  const servers=[]
  try{
    for(let n=0;n<7;n++){
      const s=createServer().listen(0,host)
      await once(s,'listening')
      servers.push(s)
    }
    return servers.map(s=>s.address().port)
  }finally{
    for(const s of servers)s.close()
  }
}
async function until(sample,label,ms=12500){
  const end=Date.now()+ms
  do{
    if(await sample())return
    await wait(160)
  }while(Date.now()<end)
  throw Error('未达到条件 '+label)
}
async function stop(p){
  if(!active.has(p))return
  const done=once(p,'exit')
  p.kill('SIGKILL')
  await done
}
function launch(action,file){
  const p=spawn(exe,[action,'--config',file],{env,stdio:['ignore','ignore','inherit']})
  active.add(p)
  p.once('exit',()=>active.delete(p))
  return p
}
async function clean(){
  await Promise.all([...active].map(stop))
}
for(const signal of ['SIGINT','SIGTERM']){
  process.once(signal,async()=>{await clean();await browser.close();process.exit(1)})
}
function init(file,config,action='init',args=[]){
  execFileSync(exe,[action,'--config',file,...args],{env:{...env,...config},stdio:'ignore'})
}
// 回环故障夹具只接入本次测试的首节点，不改系统网络，不记录报文内容。
async function lossFixture(port,errors){
  const sockets=new Set()
  const clients=new Map()
  const listener=createSocket('udp4')
  sockets.add(listener)
  listener.bind(0,host)
  await once(listener,'listening')
  const fault={port:listener.address().port,blocked:false,dropped:0}
  const shouldDrop=()=>{
    if(fault.blocked)fault.dropped++
    return fault.blocked
  }
  listener.on('message',(data,peer)=>{
    if(peer.address!==host||shouldDrop())return
    if(!clients.has(peer.port)){
      if(clients.size>=8)return
      const out=createSocket('udp4')
      sockets.add(out)
      clients.set(peer.port,out)
      out.on('message',(reply,remote)=>{
        if(remote.address!==host||remote.port!==port||shouldDrop())return
        listener.send(reply,peer.port,host)
      })
      out.bind(0,host)
    }
    clients.get(peer.port).send(data,port,host)
  })
  fault.intercept=async route=>{
    try{
      const response=await route.fetch()
      const payload=await response.json()
      if(!response.ok()||payload.node!=='n1'||payload.peers.length!==2)throw Error()
      for(const peer of payload.peers){
        const urls=peer.iceServers[0].urls
        if(urls.length!==1||urls[0]!=='turn:'+host+':'+port+'?transport=udp')throw Error()
        urls[0]='turn:'+host+':'+fault.port+'?transport=udp'
      }
      await route.fulfill({response,json:payload})
    }catch{
      errors.push('首节点回环地址校验失败')
      await route.abort()
    }
  }
  fault.close=()=>sockets.forEach(s=>s.close())
  return fault
}
async function run(test){
  const prefix=await mkdtemp(join(root,'case-'))
  const [api,t1,a1,tls1,t2,a2,tls2]=await ports()
  const n1=join(prefix,'n1.json'),n2=join(prefix,'n2.json'),pool=join(prefix,'pool.json')
  for(const [file,turn,admin,tls,lo] of [[n1,t1,a1,tls1,40200],[n2,t2,a2,tls2,40800]]){
    init(file,{JR_PORT:turn,JR_API_PORT:admin,JR_TLS_PORT:tls,JR_MIN_PORT:lo,JR_MAX_PORT:lo+511,JR_RELAY_IP:host,JR_PUBLIC_IP:host})
    if(test==='expiry'){
      const settings=JSON.parse(await readFile(file,'utf8'))
      settings.ttl=30
      await writeFile(file,JSON.stringify(settings))
    }
  }
  init(pool,{},'pool-init',['--port',String(api),'--node',n1,'--node',n2])
  const context=await browser.newContext({viewport:{width:1180,height:820},serviceWorkers:'block'})
  const page=await context.newPage()
  const base='http://'+host+':'+api
  page.setDefaultTimeout(26000)
  const errs=[]
  let fault,key,started=0,switched=0,revoked=0,token,deadline,displayedEnd
  const protocol=test.endsWith('tcp')?'tcp':'udp'
  async function control(path,body,expected=200){
    const result=await context.request.fetch(base+'/v1/'+path,{
      method:body?'POST':'GET',data:body,maxRedirects:0,
      headers:token?{Authorization:'Bearer '+token}:{'X-Jobs-Debug':'local'}
    })
    assert.equal(result.status(),expected,path)
    return expected===200?result.json():null
  }
  async function status(){
    const raw=await control('status')
    return {...raw,...Object.fromEntries(raw.nodes.map(node=>[node.name,node]))}
  }
  page.on('pageerror',err=>errs.push(err.name))
  page.on('request',r=>{
    if(r.url()===base+'/v1/start'){
      const {tenant,session}=r.postDataJSON()
      key={tenant,session}
      started++
    }else if(r.url()===base+'/v1/switch'){
      const data=r.postDataJSON()
      if(!key||key.session!==data.session||key.tenant!==data.tenant||data.generation!==switched+1)errs.push('unexpected switch')
      switched++
    }else if([base+'/v1/revoke',base+'/v1/session'].includes(r.url())){
      const data=r.postDataJSON()
      if(!key||key.session!==data.session||key.tenant!==data.tenant)errs.push('session changed')
      if(r.url()===base+'/v1/revoke')revoked++
    }
  })
  // 测试探针只返回布尔判定，不导出授权、ICE 参数、会话标识或网络地址。
  await page.addInitScript(()=>{
    const peers=[],previous=[],seen=[new Set(),new Set()]
    let applied=0
    class Peer extends RTCPeerConnection{
      constructor(config){super(config);peers.push(this)}
      setConfiguration(conf){applied++;return super.setConfiguration(conf)}
    }
    window.RTCPeerConnection=Peer
    window.verify=async(port,transport,same)=>{
      if(peers.length!==2)return false
      for(const [i,p] of peers.entries()){
        const frag=p.localDescription?.sdp.match(/^a=ice-ufrag:([^\r\n]+)/m)?.[1]
        if(!frag||(same?frag!==previous[i]:seen[i].has(frag)))return false
        seen[i].add(frag)
        previous[i]=frag
        const stats=await p.getStats()
        const transportRow=[...stats.values()].find(s=>s.type==='transport'&&s.selectedCandidatePairId)
        const pair=stats.get(transportRow?.selectedCandidatePairId)
        const local=stats.get(pair?.localCandidateId)
        if(local?.candidateType!=='relay'||local.usernameFragment!==frag||local.relayProtocol!==transport||
           local.url!=='turn:127.0.0.1:'+port+'?transport='+transport)return false
      }
      return true
    }
    window.applied=()=>applied
    window.ended=count=>peers.length===count&&peers.every(p=>p.connectionState==='closed')
  })
  const snap=()=>page.evaluate(()=>Object.fromEntries(['fa','fb','ma','mb'].map(k=>[k,Number(document.getElementById(k).textContent)])))
  const nodes=[null,null,null]
  const files=[null,n1,n2]
  const index=generation=>generation%2?1:2
  const label=generation=>'n'+index(generation)
  function begin(i){
    assert.equal(nodes[i],null)
    nodes[i]=launch('serve',files[i])
  }
  async function halt(i){
    assert.ok(active.has(nodes[i]))
    await stop(nodes[i])
    nodes[i]=null
  }
  async function restored(i){
    if(!nodes[i])begin(i)
    await until(async()=>{
      const s=await status()
      const old=s['n'+i]
      return old.ready&&old.active===0&&old.grants===0&&!old.reserved&&!s.pending
    },'旧节点授权、分配和待回收项归零')
  }
  async function confirm(generation,same=false){
    await page.waitForFunction(n=>{
      const state=document.querySelector('#status').dataset.state
      return state==='failed'||(state==='passed'&&Number(document.querySelector('#generation').textContent)===n)
    },generation)
    assert.equal(await page.getAttribute('#status','data-state'),'passed',await page.innerText('#status'))
    const node=label(generation)
    assert.equal(await page.innerText('#node'),node)
    assert.equal(await page.innerText('#remaining'),String(4-generation))
    const port=index(generation)===1?(fault?.port??t1):t2
    assert.ok(await page.evaluate(args=>window.verify(...args),[port,protocol,same]))
    const s=await control('session',key)
    assert.ok(s.active&&s.available&&s.node===node&&s.generation===generation)
    assert.ok(Number.isSafeInteger(s.expires)&&s.expires*1000>Date.now())
    deadline??=s.expires
    displayedEnd??=await page.innerText('#expiry')
    assert.equal(s.expires,deadline,'原到期时间不可延长')
    assert.equal(await page.innerText('#expiry'),displayedEnd)
    assert.match(displayedEnd,/^\d{2}:\d{2}:\d{2}$/)
    const first=await snap()
    const before=(await status())[node]
    assert.ok(before.active>=2)
    await until(async()=>{
      const next=await snap()
      return Object.keys(first).every(k=>next[k]>first[k])
    },'当前代次的双向视频与消息')
    const second=await snap()
    const after=(await status())[node]
    const to=after.stats.to_peer-before.stats.to_peer,from=after.stats.from_peer-before.stats.from_peer
    assert.ok(to>0&&from>0)
    return {node,generation,first,second,to,from}
  }
  async function switchTo(generation){
    const old=index(generation-1)
    const start=Date.now()
    if(fault)fault.blocked=true
    else await halt(old)
    const next=await confirm(generation)
    next.untilSecondSampleMs=Date.now()-start
    await control('switch',{...key,generation:generation-1},409)
    next.pendingBeforeRestart=(await status()).pending
    if(fault){
      next.dropped=fault.dropped
      assert.ok(next.dropped>0)
      assert.match(await page.innerText('#events'),/媒体或消息中断/)
      assert.equal(next.pendingBeforeRestart,0)
    }else{
      assert.equal(next.pendingBeforeRestart,1)
      assert.match(await page.innerText('#notice'),/1 项待回收/)
    }
    await restored(old)
    assert.equal((await control('session',key)).generation,generation)
    return next
  }
  async function jitter(generation){
    const child=nodes[index(generation)]
    const simulated=process.platform==='win32'
    const before=switched
    const resumed=await page.locator('#events li').filter({hasText:/原路径收发正常/}).count()
    if(simulated){
      // Windows 没有 POSIX 暂停信号，只注入一次控制面不可用答复。
      await page.route(base+'/v1/session',async route=>{
        const response=await route.fetch()
        await route.fulfill({response,json:{...await response.json(),available:false}})
      },{times:1})
    }else{
      assert.ok(active.has(child))
      process.kill(child.pid,'SIGSTOP')
    }
    try{
      await page.waitForFunction(()=>document.querySelector('#status').dataset.state==='checking',null,{timeout:6500})
    }finally{
      if(!simulated&&active.has(child))process.kill(child.pid,'SIGCONT')
    }
    await page.waitForFunction(n=>document.querySelectorAll('#events li').length>0&&
      (document.querySelector('#events').textContent.match(/原路径收发正常/g)||[]).length>n,resumed,{timeout:9000})
    const result=await confirm(generation,true)
    assert.equal(switched,before)
    return {...result,simulated,unchanged:true}
  }
  let delayed=false
  async function intercept(route){
    try{
      const response=await route.fetch()
      assert.ok(response.ok())
      delayed=true
      if(test==='race')await control('revoke',key)
      if(test==='cancel')await page.click('#stop')
      if(test==='timeout'){
        // 服务实际完成换代，但客户端未能在请求期限内收到应答。
        await page.waitForFunction(()=>document.querySelector('#status').dataset.state==='failed',null,{timeout:10000})
        await route.abort().catch(()=>{})
        return
      }
      if(test==='stale'||test==='extend'){
        const json=await response.json()
        if(test==='stale')json.generation--
        else{
          json.expires+=120
          for(const p of json.peers)p.expires=json.expires
        }
        await route.fulfill({response,json})
      }else await route.fulfill({response})
    }catch{
      errs.push('切换应答夹具处理失败')
      await route.abort().catch(()=>{})
    }
  }
  try{
    begin(1)
    begin(2)
    launch('pool',pool)
    await until(async()=>{
      try{
        token??=(await control('debug')).token
        const s=await status()
        return s.n1.ready&&s.n2.ready
      }catch{return false}
    },'回环调度就绪')
    const response=await page.goto(base+'/pool-demo')
    assert.ok((await response.text()).trim()===source.trim(),'请从当前源码重新编译调试服务')
    if(test==='loss'){
      fault=await lossFixture(t1,errs)
      await page.route(base+'/v1/start',fault.intercept)
    }
    const injected=['race','cancel','timeout','stale','extend'].includes(test)
    if(injected)await page.route(base+'/v1/switch',intercept)
    let expiryStopTime
    if(test==='expiry'){
      await page.route(base+'/v1/revoke',async route=>{
        // 保留真实授权截止时间，等调度器执行到期回收后再送达撤销请求。
        expiryStopTime=Date.now()
        try{
          await until(async()=> (await status()).quota.expiredWithoutAck>0,'到期记录落盘',4500)
          await route.continue()
        }catch{
          errs.push('到期状态未记录')
          await route.abort().catch(()=>{})
        }
      })
    }
    if(test==='blocked'){
      await halt(1)
      await halt(2)
    }
    await page.selectOption('#transport',protocol)
    const issuedAt=Date.now()
    await page.click('#run')
    const first=test==='blocked'?null:await confirm(1)
    const startedAt=Date.now()
    const detail={test,first}
    const takeover=['udp','tcp','loss'].includes(test)
    const cycle=['four','four-tcp','expiry'].includes(test)
    if(takeover){
      detail.second=await switchTo(2)
      await control('revoke',key)
    }else if(cycle){
      detail.rounds=[first]
      delete detail.first
      for(const generation of [2,3,4])detail.rounds.push(await switchTo(generation))
      await control('switch',{...key,generation:4},409)
      detail.deadlineUnchanged=true
      if(test==='expiry'){
        assert.ok(deadline*1000-issuedAt>=28500&&deadline*1000-issuedAt<=31500)
      }else{
        detail.jitter=await jitter(4)
        await halt(2)
      }
    }else if(test==='jitter'){
      detail.jitter=await jitter(1)
      await page.click('#stop')
    }else if(test!=='blocked'){
      if(test==='unavailable')await halt(2)
      await halt(1)
    }
    await page.waitForFunction(()=>!document.querySelector('#run').disabled,null,{timeout:35000})
    detail.untilStoppedMs=Date.now()-startedAt
    const expectedState=['cancel','jitter'].includes(test)?'closed':'failed'
    assert.equal(await page.getAttribute('#status','data-state'),expectedState)
    const state=test==='blocked'?'blocked':test==='expiry'?'expired':takeover||test==='jitter'?'confirmed':'pending'
    detail.receipt=await page.getAttribute('#close','data-state')
    assert.equal(detail.receipt,state,await page.innerText('#close'))
    assert.equal(await page.getAttribute('#close','data-revoked'),String(state==='confirmed'))
    assert.equal(await page.getAttribute('#close','data-pending'),state==='pending'?'1':'0')
    assert.equal(await page.evaluate(()=>window.applied()),cycle?6:takeover?2:0)
    const final=await page.innerText('#status')
    if(test==='expiry'){
      detail.stoppedFromExpiryMs=expiryStopTime-deadline*1000
      assert.ok(Math.abs(detail.stoppedFromExpiryMs)<3000)
      assert.match(final,/授权失效/)
    }else if(cycle){
      assert.match(final,/已用完 3 次接管机会/)
      assert.match(await page.innerText('#close'),/待清理/)
    }else if(!takeover){
      assert.doesNotMatch(await page.innerText('#events'),/已接管原会话/)
      if(injected)assert.ok(delayed)
      if(test==='timeout')assert.match(final,/超时/)
      if(test==='stale'||test==='extend')assert.match(final,/授权失效/)
      assert.ok(detail.untilStoppedMs<26000)
    }
    for(const i of [1,2])if(!nodes[i])begin(i)
    assert.ok(await page.evaluate(count=>window.ended(count),test==='blocked'?0:2))
    await until(async()=>{
      const s=await status()
      return !s.sessions&&!s.pending&&s.quota.chargedSeats===0&&s.quota.unsettledSessions===0&&s.nodes.every(n=>n.ready&&n.active===0&&n.grants===0&&!n.reserved)
    },'授权、分配与待清理项全部归零',24000)
    const receipt=await control('revoke',key)
    const finalReceipt=state==='pending'?'confirmed':state
    assert.equal(receipt.state,finalReceipt)
    assert.equal(receipt.confirmed,finalReceipt==='confirmed')
    assert.equal(receipt.pending,0)
    assert.equal(receipt.expiredWithoutAck,test==='expiry'?1:0)
    if(cycle)assert.equal(receipt.acknowledged,test==='expiry'?3:4)
    if(test==='blocked')await control('start',{...key,transport:protocol},409)
    detail.finalReceipt=finalReceipt
    detail.acknowledged=receipt.acknowledged
    detail.expiredWithoutAck=receipt.expiredWithoutAck
    assert.equal(started,1)
    assert.equal(switched,cycle?3:['jitter','blocked'].includes(test)?0:1)
    assert.equal(revoked,1)
    assert.deepEqual(errs,[])
    assert.doesNotMatch(await page.innerText('body'),/candidate:|a=ice-|Bearer |127\.0\.0\.1|usernameFragment/)
    for(const width of [320,390,768,1180]){
      await page.setViewportSize({width,height:850})
      assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth),width)
    }
    console.log(JSON.stringify({...detail,started,switched,revokeRequests:revoked,clean:true}))
  }catch(e){
    if(!page.isClosed()&&await page.locator('#events').count())console.error(await page.innerText('#events'))
    throw e
  }finally{
    fault?.close()
    await context.close()
    await clean()
  }
}
try{
  await copyFile(resolve(binary),exe)
  for(const test of mode==='all'?modes:[mode])await run(test)
  console.log('Chrome',browser.version(),'双节点回环测试通过')
}finally{
  await clean()
  await browser.close()
  await rm(root,{recursive:true,force:false})
}
