import { createHash, randomUUID } from 'node:crypto'
import { closeSync, existsSync, fsyncSync, mkdirSync, openSync, readFileSync, renameSync,
  rmdirSync, unlinkSync, writeFileSync } from 'node:fs'
import { join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { artifact, checkArtifact, checkIndex, checkReport } from './Src/measurement.mjs'

const results = fileURLToPath(new URL('./public/Results/', import.meta.url))
const hash = bytes => createHash('sha256').update(bytes).digest('hex')

function atomic(path, bytes) {
  const tmp = path + '.' + randomUUID() + '.tmp'
  const fd = openSync(tmp, 'wx')
  try {
    try {
      writeFileSync(fd, bytes)
      fsyncSync(fd)
    } finally {
      closeSync(fd)
    }
    renameSync(tmp, path)
  } finally {
    if (existsSync(tmp)) unlinkSync(tmp)
  }
}

// Run as the last step of the formal benchmark job, on one local filesystem.
export function publish(action, input, folder = results) {
  const lock = join(folder, '.updating')
  const latest = join(folder, 'latest.json')
  mkdirSync(lock)
  try {
    const index = checkIndex(JSON.parse(readFileSync(latest, 'utf8')))
    let report
    if (action === 'publish') {
      report = artifact(checkReport(JSON.parse(readFileSync(input, 'utf8'))))
      if (report.batch <= index.high || report.measuredAt < index.through) {
        throw new Error('Duplicate or stale benchmark')
      }
    } else if (action === 'rollback') {
      const batch = Number(input)
      if (!Number.isSafeInteger(batch) || batch < 1 || batch > index.high || batch === index.batch) {
        throw new Error('Invalid rollback batch')
      }
      const bytes = readFileSync(join(folder, batch + '.json'))
      if (hash(bytes) !== readFileSync(join(folder, batch + '.sha256'), 'utf8')) {
        throw new Error('Archived report damaged')
      }
      report = checkArtifact(JSON.parse(bytes))
      if (batch !== report.batch || report.measuredAt > index.through) throw new Error('Invalid archive')
    } else {
      throw new Error('Use publish <file.json> or rollback <batch>')
    }
    const bytes = JSON.stringify(report) + '\n'
    const sha256 = hash(bytes)
    const batch = report.batch
    const next = checkIndex({
      revision: index.revision + 1, batch, sha256,
      high: Math.max(index.high, batch),
      through: action === 'publish' ? report.measuredAt : index.through
    })
    // A failed publication can be retried with the same bytes. Never replace an archive.
    for (const [suffix, data] of [['.json', bytes], ['.sha256', sha256]]) {
      const artifact = join(folder, batch + suffix)
      if (!existsSync(artifact)) atomic(artifact, data)
      if (readFileSync(artifact, 'utf8') !== data) throw new Error('Archive conflict')
    }
    atomic(latest, JSON.stringify(next) + '\n')
    return next
  } finally {
    rmdirSync(lock)
  }
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  console.log(publish(process.argv[2], process.argv[3]))
}
