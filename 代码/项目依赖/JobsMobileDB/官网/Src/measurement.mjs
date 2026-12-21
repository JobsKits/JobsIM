// Only public, synthetic benchmark data may cross this boundary. Both the
// publisher and the browser use this schema and recompute every statistic.
export const metrics = ['firstPageMs', 'enqueueMs', 'writesPerSecond']
export const engines = ['JobsMobileDB', 'SQLite', 'Room', 'GRDB', 'WCDB', 'ObjectBox', 'SQLCipher']
export const minimumSamples = 20
const version = /^\d{1,5}(?:\.\d{1,5}){1,3}(?:-(?:dev|beta|rc)\d*)?$/
const digest = /^[a-f0-9]{64}$/
const number = value => Number.isSafeInteger(value) && value > 0
const matches = (value, regex) => typeof value === 'string' && regex.test(value)
function requireValid(condition, name) {
  if (!condition) throw new Error('Invalid benchmark ' + name)
}
function fields(value, names) {
  requireValid(value && typeof value === 'object' && !Array.isArray(value) &&
    Object.keys(value).length === names.length && names.every(k => Object.hasOwn(value, k)), 'fields')
}
function timestamp(value) {
  return typeof value === 'string' && Number.isFinite(Date.parse(value)) &&
    new Date(value).toISOString() === value && Date.parse(value) <= Date.now()
}

export function checkIndex(index) {
  fields(index, ['revision', 'batch', 'high', 'through', 'sha256'])
  const {revision, batch, high, through, sha256} = index
  if (revision === 0) {
    requireValid(batch === 0 && high === 0 && through === '' && sha256 === '', 'empty index')
  } else {
    requireValid(number(revision) && number(batch) && number(high) &&
      high >= batch && timestamp(through) && matches(sha256, digest), 'index')
  }
  return index
}

export function checkReport(report) {
  fields(report, ['schema', 'batch', 'commit', 'measuredAt', 'setup', 'series'])
  const {schema, batch, commit, measuredAt, setup: s, series} = report
  requireValid(schema === 1 && number(batch) && timestamp(measuredAt) &&
    matches(commit, /^[a-f0-9]{40}$/), 'identity')
  fields(s, ['platform', 'device', 'os', 'rows', 'seed', 'writeBatch', 'timeoutMs',
    'attempts', 'encryption', 'durability', 'journal', 'workload', 'start'])
  // Model names only. Serial numbers, paths, comments and account IDs are never part of a report.
  const models = {
    iOS: /^(?:iPhone|iPad)\d{1,2},\d{1,2}$/,
    Android: /^(?:Pixel [0-9]{1,2}(?:a| Pro| Fold)?|SM-[A-Z]\d{3}[A-Z]{1,2})$/,
    HarmonyOS: /^[A-Z]{3}-[A-Z]{1,3}\d{2}$/,
    Web: /^(?:iPhone\d{1,2},\d{1,2}|Mac\d{1,2},\d{1,2}|Pixel [0-9]{1,2}(?:a| Pro)?)$/
  }
  requireValid(typeof s.platform === 'string' && Object.hasOwn(models, s.platform) &&
    matches(s.device, models[s.platform]) && matches(s.os, version), 'environment')
  requireValid([10000, 100000, 1000000].includes(s.rows) &&
    [s.seed, s.writeBatch, s.timeoutMs, s.attempts].every(number) && s.attempts <= 1000 &&
    ['none', 'SQLCipher'].includes(s.encryption) && s.durability === 'FULL' &&
    ['WAL', 'DELETE'].includes(s.journal) && matches(s.workload, digest) &&
    ['cold', 'warm'].includes(s.start), 'configuration')
  requireValid(Array.isArray(series) && series.length > 0 && series.length <= 12, 'series')
  const seen = new Set()
  for (const row of series) {
    fields(row, ['name', 'version', 'checks', ...metrics])
    const label = row.name + '@' + row.version
    requireValid(engines.includes(row.name) && matches(row.version, version) &&
      !seen.has(label), 'implementation')
    seen.add(label)
    fields(row.checks, ['order', 'isolation', 'atomicity', 'recovery'])
    requireValid(Object.values(row.checks).every(v => typeof v === 'boolean'), 'checks')
    for (const field of metrics) {
      const samples = row[field]
      requireValid(Array.isArray(samples) && samples.length === s.attempts &&
        samples.every(v => v === null || (Number.isFinite(v) && v > 0 &&
          v <= (field === 'writesPerSecond' ? 1e9 : s.timeoutMs))), field)
    }
  }
  requireValid(series.some(row => row.name === 'JobsMobileDB'), 'missing candidate')
  return report
}

export function summarize(samples, field) {
  const sorted = samples.filter(v => v !== null).sort((a,b) => a - b)
  const errors = samples.length - sorted.length
  const count = sorted.length
  const rank = Math.ceil(count * 0.95)
  const median = (sorted[Math.floor((count - 1) / 2)] + sorted[Math.floor(count / 2)]) / 2
  return {
    errors,
    value: count < minimumSamples ? null : field === 'writesPerSecond' ? median : sorted[rank - 1]
  }
}

// Publish raw samples and their derived values together. A failed correctness
// check remains visible but never contributes a performance number.
export function artifact(report) {
  const summary = report.series.map(row => {
    const valid = Object.values(row.checks).every(Boolean)
    const results = metrics.map(key => {
      const {value, errors} = summarize(row[key], key)
      const throughput = key === 'writesPerSecond'
      return {
        metric: key, statistic: throughput ? 'median' : 'P95',
        unit: throughput ? 'rows/s' : 'ms', samples: row[key].length,
        errors, value: valid ? value : null
      }
    })
    return {name: row.name, version: row.version, valid, results}
  })
  return {...report, summary, url: 'Results/' + report.batch + '.json'}
}

export function checkArtifact(data) {
  const {summary, url, ...report} = data
  const expected = artifact(checkReport(report))
  requireValid(url === expected.url && JSON.stringify(summary) === JSON.stringify(expected.summary), 'summary')
  return expected
}
