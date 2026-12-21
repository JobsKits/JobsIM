import test from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { publish } from '../report.mjs'
import { artifact, checkArtifact, checkReport, summarize } from '../Src/measurement.mjs'
import { dictionary, languages, preferred } from '../Src/languages.mjs'
import { fixture, sample } from './fixtures.mjs'

test('a batch is immutable and late arrivals remain stale after a rollback', t => {
  const {results, input} = fixture(t)
  const first = publish('publish', input(1), results)
  assert.equal(first.revision, 1)
  assert.throws(() => publish('publish', input(1), results), /stale/)
  publish('publish', input(3, data => { data.measuredAt = '2026-01-05T00:00:00.000Z' }), results)
  const back = publish('rollback', 1, results)
  assert.deepEqual(back, {...first, high: 3, revision: 3, through: '2026-01-05T00:00:00.000Z'})
  assert.throws(() => publish('publish', input(2), results), /stale/)
  assert.throws(() => publish('publish', input(4), results), /stale/)
  writeFileSync(join(results, '3.json'), '{}')
  assert.throws(() => publish('rollback', 3, results), /damaged/)
  assert.deepEqual(JSON.parse(readFileSync(join(results, 'latest.json'))), back)
})

test('invalid reports leave the latest pointer untouched', t => {
  const {results, input} = fixture(t)
  const first = publish('publish', input(1), results)
  for (const invalid of [
    r => r.setup.device = '/private/data', r => r.setup.serial = 'extra', r => r.setup.rows = 0,
    r => r.series[0].firstPageMs.pop(), r => r.series.push(r.series[0]),
    r => r.setup.attempts = 1.5, r => r.series[1].checks.order = 1, r => r.setup.os = 'release',
    r => r.series[0].enqueueMs[0] = -5, r => r.series[0].name = 'untested',
    r => r.setup.durability = 'OFF', r => r.commit = 'head', r => r.setup.workload = 'a'
  ]) {
    assert.throws(() => publish('publish', input(2, invalid), results))
  }
  assert.deepEqual(JSON.parse(readFileSync(join(results, 'latest.json'))), first)
})

test('nearest-rank P95, median throughput, errors and insufficient samples', () => {
  const [row] = checkReport(sample(1)).series
  assert.deepEqual(summarize(row.firstPageMs, 'firstPageMs'), {value: 20, errors: 0})
  row.firstPageMs[20] = null
  assert.deepEqual(summarize(row.firstPageMs, 'firstPageMs'), {value: 19, errors: 1})
  assert.deepEqual(summarize(row.firstPageMs, 'writesPerSecond'), {value: 10.5, errors: 1})
  row.firstPageMs[0] = null
  assert.deepEqual(summarize(row.firstPageMs, 'firstPageMs'), {value: null, errors: 2})
})

test('language fallback and complete labels', () => {
  assert.equal(preferred(['it', 'zh-HK']), 'zh-Hant')
  assert.equal(preferred(['zh-Hans-TW']), 'zh-Hans')
  assert.equal(preferred(['it']), 'en')
  for (const language of Object.keys(languages)) {
    const words = dictionary(language)
    assert.ok(words.summary && words.localTest && words.localScope && words.samples)
  }
  assert.match(dictionary('en').localTest, /regression/i)
  assert.match(dictionary('bo').localTest, /\p{Script=Tibetan}/u)
})

test('the published summary is checked against the samples and cannot rank a failed row', () => {
  const data = artifact(checkReport(sample(1)))
  assert.equal(checkArtifact(data).url, 'Results/1.json')
  assert.deepEqual(data.summary[0].results[0], {
    metric: 'firstPageMs', statistic: 'P95', unit: 'ms', samples: 21, errors: 0, value: 20
  })
  assert.ok(data.summary[2].results.every(item => item.value === null))
  data.summary[0].results[0].value = 19
  assert.throws(() => checkArtifact(data), /summary/)
})
