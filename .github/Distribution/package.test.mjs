import assert from 'node:assert/strict'
import test from 'node:test'
import { spawnSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { join } from 'node:path'
import { tmpdir } from 'node:os'
import { mkdtempSync, mkdirSync, writeFileSync, symlinkSync, readFileSync, readdirSync, rmSync } from 'node:fs'
import { build, publishedReports, root, sources } from './package.mjs'
import { artifact } from '../../项目代码/项目依赖/JobsMobileDB/.官网/Src/measurement.mjs'
import { sample } from '../../项目代码/项目依赖/JobsMobileDB/.官网/Tests/fixtures.mjs'

function scratch(t) {
  const dir = mkdtempSync(join(tmpdir(),'jobsim-contract-'))
  t.after(()=>rmSync(dir,{recursive:true,force:true}))
  return dir
}

test('only publish the indexed benchmark after verifying its digest, batch, date and public fields', t => {
  const dir = scratch(t)
  const index = value => writeFileSync(join(dir,'latest.json'), JSON.stringify(value))
  index({revision:0, batch:0, high:0, through:'', sha256:''})
  assert.deepEqual(publishedReports(dir), [])
  const report = artifact(sample(7))
  const digest = value => createHash('sha256').update(JSON.stringify(value)).digest('hex')
  const write = value => writeFileSync(join(dir,'7.json'), JSON.stringify(value))
  const valid = {revision:1, batch:7, high:7, through:report.measuredAt, sha256:digest(report)}
  index(valid)
  assert.throws(() => publishedReports(dir), /missing benchmark files/)
  write(report)
  assert.deepEqual(publishedReports(dir), ['7.json'])
  index({...valid, sha256:'0'.repeat(64)})
  assert.throws(() => publishedReports(dir), /digest mismatch/)
  index({...valid, through:'2025-12-31T00:00:00.000Z'})
  assert.throws(() => publishedReports(dir), /newer than index/)
  for (const bad of [artifact(sample(8)), {...report, privateNote:'local'}]) {
    index({...valid, sha256:digest(bad)})
    write(bad)
    assert.throws(() => publishedReports(dir), /batch mismatch|Invalid benchmark/)
  }
  index(valid)
  write(report)
  writeFileSync(join(dir,'6.json'), '{}')
  assert.throws(() => publishedReports(dir), /Unexpected or missing benchmark files/)
})

test('copy only selected files, reject missing, empty, linked, private or escaping inputs', t => {
  const dir = scratch(t)
  const out = join(dir,'out')
  writeFileSync(join(dir,'public.txt'),'fixture')
  writeFileSync(join(dir,'secret.key'),'local')
  writeFileSync(join(dir,'empty'),'')
  writeFileSync(join(dir,'bad.txt'),'-----BEGIN PRIVATE KEY-----')
  symlinkSync('public.txt',join(dir,'link'))
  mkdirSync(join(dir,'folder'))
  symlinkSync('folder',join(dir,'alias'))
  writeFileSync(join(dir,'folder/data'),'fixture')
  for (const name of ['missing','empty','link','alias/data','bad.txt','../public.txt','/absolute','.env']) {
    assert.throws(()=>sources(dir,[name],out))
  }
  sources(dir,['public.txt'],out)
  assert.deepEqual(readdirSync(out),['public.txt'])
  assert.equal(readFileSync(join(out,'public.txt'),'utf8'),'fixture')
  assert.throws(()=>build('JobsIM',out),/empty output/)
})

test('if a compiler cannot start, no archive can be published', t => {
  const dir = scratch(t)
  const dest = join(dir,'out')
  const result = spawnSync(process.execPath, [join(root,'.github/Distribution/package.mjs'),'JobsIM',dest],
    {encoding:'utf8',env:{...process.env,PATH:dir}})
  assert.equal(result.status,1)
  assert.match(result.stderr,/go ENOENT/)
  assert.deepEqual(readdirSync(dest),[])
})

test('identical database service ports fail before backend tests', () => {
  const result = spawnSync(process.execPath, [join(root,'.github/Distribution/verify.mjs'),'backend'],
    {encoding:'utf8',env:{...process.env,BUSINESS_PORT:'5432',JOURNAL_PORT:'5432'}})
  assert.equal(result.status,1)
  assert.match(result.stderr,/AssertionError/)
})
