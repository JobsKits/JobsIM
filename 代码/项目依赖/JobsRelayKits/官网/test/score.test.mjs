import {test} from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {score,readReport,groups} from '../src/score.mjs'
const fixture=JSON.parse(readFileSync(new URL('../review/2026-12-20.json',import.meta.url)))
const now=Date.parse(fixture.date)
const list=(n,state)=>Array.from({length:n},()=>({state}))

test('四类状态全部计数分布',()=>{
  let runs=0
  for(let pass=0;pass<=20;pass++)
    for(let fail=0;fail<=20-pass;fail++)
      for(let out=0;out<=20-pass-fail;out++){
        const u=20-pass-fail-out
        const s=score([...list(pass,'pass'),...list(fail,'fail'),...list(out,'outside'),...list(u,'unknown')])
        assert.equal(s.lower,u===20?null:pass*5)
        assert.equal(s.upper,u===20?null:100-(fail+out)*5)
        assert.equal(s.coverage,(20-u)/20)
        assert.equal(s.rate,pass+fail?pass/(pass+fail):null)
        assert.equal(s.complete,!u)
        runs++
      }
  assert.equal(runs,1771)
})

test('不以受限、冲突、无数据代表失败',()=>{
  const s=score([...list(12,'pass'),...list(3,'fail'),...list(2,'outside'),...list(1,'unknown'),...list(1,'limited'),...list(1,'conflict')])
  assert.deepEqual([s.lower,s.upper,s.coverage,s.rate],[60,75,.85,.8])
  assert.equal(score([]).coverage,null)
  assert.ok(score([{state:'fail',critical:true}]).risk)
})

test('报告拒绝混版、失效、伪证、重复和危险链接',()=>{
  assert.throws(()=>readReport(fixture,Date.parse(fixture.expires)))
  for(const edit of [d=>d.rules='old',d=>d.products.pop(),d=>d.products[0].results.find(x=>x.id==="B1").level='官方说明',
      d=>d.products[0].results.find(x=>x.id==="B1").evidence='',d=>d.products[0].results.push(d.products[0].results.find(x=>x.id==="B1")),
      d=>d.products[0].sources[0].url='javascript:alert(1)']){
    const doc=structuredClone(fixture)
    edit(doc)
    assert.throws(()=>readReport(doc,now))
  }
})
test('三方明细与总计同源',()=>{
  for(const p of readReport(fixture,now)){
    assert.equal(p.rows.length,20)
    const all=groups.map(([k])=>score(p.rows.filter(x=>x.id.startsWith(k))))
    for(const x of ['rated','max','pass','unknown','outside','fail']){
      assert.equal(p.summaryScore[x],all.reduce((n,s)=>n+s[x],0))
    }
  }
})
