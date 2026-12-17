import { cpSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

// Generated only in the test worker. No synthetic readings go into public/Results.
export function fixture(t) {
  const root = mkdtempSync(join(tmpdir(), 'JobsMobileDB site '))
  const web = join(root, 'public')
  cpSync(new URL('../public/', import.meta.url), web, {recursive: true})
  const results = join(web, 'Results')
  rmSync(results, {recursive: true})
  mkdirSync(results)
  writeFileSync(join(results, 'latest.json'), JSON.stringify({revision: 0, batch: 0, high: 0, through: '', sha256: ''}))
  t.after(() => rmSync(root, {recursive: true}))
  function input(batch, change = () => {}) {
    const report = sample(batch)
    change(report)
    const file = join(root, 'sample.json')
    writeFileSync(file, JSON.stringify(report))
    return file
  }
  return {root, web, results, input}
}

export function sample(batch) {
  const values = Array.from({length: 21}, (_, i) => i + 1)
  const checks = {order: true, isolation: true, recovery: true, atomicity: true}
  const row = {
    name: 'JobsMobileDB', version: '0.1.0-dev', checks,
    firstPageMs: [...values], enqueueMs: [...values], writesPerSecond: [...values]
  }
  return {
    schema: 1, batch, measuredAt: '2026-01-01T00:00:00.000Z', commit: 'a'.repeat(40),
    setup: {
      device: 'iPhone16,2', platform: 'iOS', os: '18.0', rows: 10000, seed: 42, writeBatch: 50,
      journal: 'WAL', encryption: 'none', durability: 'FULL', attempts: 21, timeoutMs: 500,
      workload: 'a'.repeat(64), start: 'warm'
    },
    series: [
      row,
      {...row, name: 'SQLite', version: '3.53.0', firstPageMs: [null, null, ...values.slice(2)]},
      {...row, version: '0.0.1', checks: {...checks, atomicity: false}}
    ]
  }
}
