export const groups = [
  ['A', '路径管理', ['探测直连与中继', '直连受阻仍可达', '活动路径故障后恢复', '恢复优质路径且避免抖动', '可解释实际路径和原因']],
  ['B', '标准中继', ['标准地址发现', '浏览器免私网接入', '分配与两种转发机制', 'UDP、TCP、TLS/TCP 入口互通', '凭据失效与分配回收']],
  ['C', '设备组网', ['设备审批与吊销', '稳定虚拟地址', '路由审批及撤回', '最小访问权限与租户隔离', '换网后身份延续及旧权限失效']],
  ['D', '独立与替换', ['独立启动', '接口公开且有版本边界', '可单独替换中继', '与业务无关的健康诊断', '可回滚和清理']]
]
export const products = ['JobsRelayKits', 'Tailscale', 'coturn']
export const points = groups.flatMap(([k,,checks])=>checks.map((title,i)=>({id:k+(i+1),title})))
export const states = {pass:'通过',fail:'失败',outside:'范围外',unknown:'未测',limited:'受限',conflict:'证据冲突'}
export const rules = '1.0'
export function score(rows) {
  let pass=0, fail=0, outside=0, unknown=0
  for (const row of rows) {
    if (row.state==='pass') pass++
    else if(row.state==='fail') fail++
    else if(row.state==='outside') outside++
    else unknown++
  }
  const rated = pass+fail+outside
  return {
    rated, pass, fail, outside, unknown,
    total:rows.length, max:rows.length*5,
    coverage:rows.length?rated/rows.length:null,
    rate:pass+fail?pass/(pass+fail):null,
    lower:rated?5*pass:null, upper:rated?5*(pass+unknown):null,
    complete: rated>0&&!unknown,
    risk:rows.some(row=>row.critical===true)
  }
}

function assert(ok) {
  if(!ok) throw new Error('报告结构或证据校验失败')
}

function field(v) {
  return typeof v==='string'&&v.trim().length>0
}

export function readReport(doc, now=Date.now()) {
  assert(doc?.rules===rules&&/^[a-z0-9][a-z0-9._-]*$/i.test(doc.id))
  const start=Date.parse(doc.date), end=Date.parse(doc.expires)
  assert(start<end&&start<=now)
  if(now>=end) throw new Error('报告已过复核期')
  assert(Array.isArray(doc.products)&&doc.products.length===products.length)
  return doc.products.map((p,i)=>{
    assert(p.name===products[i]&&[p.version,p.summary,p.reason,p.environment].every(field))
    assert(['unknown','limited'].includes(p.default))
    assert(Array.isArray(p.sources)&&p.sources.length>0&&p.sources.every(s=>
      field(s.title)&&/^https:\/\//.test(s.url)&&['tailscale.com','github.com','www.rfc-editor.org'].includes(new URL(s.url).hostname)))
    const map = new Map()
    for(const row of p.results) {
      assert(points.some(x=>x.id===row.id)&&!map.has(row.id))
      assert(Object.hasOwn(states,row.state)&&field(row.note))
      if(row.critical!==undefined) assert(typeof row.critical==='boolean'&&row.state==='fail')
      if(['pass','fail','outside'].includes(row.state)) {
        assert(field(row.owner)&&field(row.reviewer)&&field(row.evidence))
        assert(['官方说明','源码核对','隔离实测','异地实测'].includes(row.level))
        if(row.id!=='D2'&&row.state!=='outside') assert(['隔离实测','异地实测'].includes(row.level))
        if(row.state==='outside'||row.level==='官方说明') assert(Number.isInteger(row.source)&&p.sources[row.source])
        if(row.state==='fail') assert(field(row.retest))
      }
      map.set(row.id,row)
    }
    const rows=points.map(pt=>({...pt,...(map.get(pt.id)??{state:p.default,note:p.reason})}))
    return {...p,rows,summaryScore:score(rows)}
  })
}
