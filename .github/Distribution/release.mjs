// JobsProds release contract. Keep this file self-contained for independent repositories.
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { createReadStream } from 'node:fs'
import { lstat, readdir, readFile, writeFile } from 'node:fs/promises'
import { join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import assert from 'node:assert/strict'

const versionTag = /^v(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:-[a-zA-Z0-9]+(?:[.-][a-zA-Z0-9]+)*)?$/
const assetName = /^[A-Za-z0-9][A-Za-z0-9_.-]*\.(?:zip|tar\.gz)$/

export async function digest(path) {
  const hash = createHash('sha256')
  for await (const block of createReadStream(path)) hash.update(block)
  return hash.digest('hex')
}

export function inventory(names) {
  assert.ok(Array.isArray(names) && names.length > 0, 'Empty asset list')
  assert.ok(names.every(n => typeof n === 'string' && assetName.test(n)), 'Invalid archive name')
  assert.equal(new Set(names.map(n => n.toLowerCase())).size, names.length, 'Duplicate asset')
  return [...names].sort()
}

export async function collect(input, expected) {
  const names = inventory(expected)
  const found = new Map()
  // download-artifact flattens a single matching artifact, even with merge-multiple disabled.
  const top = await readdir(input, { withFileTypes: true })
  const dirs = top.every(item => item.isFile()) ? [input] : top.map(group => {
    assert.ok(group.isDirectory() && /^packages-[A-Za-z0-9_.-]+$/.test(group.name), 'Invalid artifact directory')
    return join(input, group.name)
  })
  for (const dir of dirs) {
    const files = await readdir(dir, { withFileTypes: true })
    assert.ok(files.length > 0, 'Empty artifact')
    for (const file of files) {
      const path = join(dir, file.name)
      assert.ok(file.isFile() && names.includes(file.name), 'Unexpected artifact entry')
      assert.ok(!found.has(file.name), 'Duplicate artifact entry')
      const { size } = await lstat(path)
      assert.ok(size > 0 && size < 2 ** 31, 'Invalid archive size')
      found.set(file.name, { name: file.name, path, size })
    }
  }
  assert.deepEqual([...found.keys()].sort(), names, 'Incomplete release')
  const files = []
  for (const name of names) {
    const file = found.get(name)
    const zip = name.endsWith('.zip')
    const opts = { encoding: 'utf8', timeout: 120000, maxBuffer: 32 * 1024 * 1024 }
    if (zip) execFileSync('unzip', ['-tq', file.path], opts)
    const listing = zip ? execFileSync('unzip', ['-Z1', file.path], opts)
      : execFileSync('tar', ['-tzf', file.path], opts)
    const entries = listing.trimEnd().split('\n')
    assert.ok(entries.some(e => e && !e.endsWith('/')), 'Empty archive')
    for (const entry of entries) {
      assert.ok(!/^(?:[\\/]|[A-Za-z]:)/.test(entry) && !entry.split(/[\\/]/).includes('..'), 'Invalid member path')
    }
    files.push({ ...file, sha: await digest(file.path) })
  }
  const checksums = files.map(f => f.sha + '  ' + f.name + '\n').join('')
  const path = join(input, 'SHA256SUMS')
  await writeFile(path, checksums, { flag: 'wx' })
  return [...files, { name: 'SHA256SUMS', path, size: Buffer.byteLength(checksums), sha: await digest(path) }]
}

function github(...args) {
  return execFileSync('gh', args, { encoding: 'utf8', timeout: 600000, maxBuffer: 16 * 1024 * 1024 }).trim()
}

export async function release(mode, env, gh = github, manifest = new URL('assets.json', import.meta.url)) {
  const { GITHUB_REPOSITORY: repo, RELEASE_TAG: tag, GITHUB_SHA: sha } = env
  assert.ok(['check', 'draft'].includes(mode))
  assert.match(repo, /^[\w.-]+\/[\w.-]+$/)
  assert.match(sha, /^[a-f0-9]{40}$/)
  assert.match(tag, versionTag, 'Expected an existing vMAJOR.MINOR.PATCH tag')
  if (env.GITHUB_REF_TYPE === 'tag') assert.equal(env.GITHUB_REF_NAME, tag)
  const expected = inventory(JSON.parse(await readFile(manifest, 'utf8')))
  const api = (path, ...args) => gh('api', 'repos/' + repo + '/' + path, ...args)
  function checkCommit() {
    let obj = JSON.parse(api('git/ref/tags/' + tag)).object
    for (let n = 0; obj.type === 'tag' && n < 5; n++) {
      assert.match(obj.sha, /^[a-f0-9]{40}$/)
      obj = JSON.parse(api('git/tags/' + obj.sha)).object
    }
    assert.equal(obj.type, 'commit')
    assert.equal(obj.sha, sha, 'Refusing a tag on another commit')
  }
  checkCommit()
  if (mode === 'check') return
  assert.ok(env.RUNNER_TEMP)
  const files = await collect(join(env.RUNNER_TEMP, 'incoming'), expected)
  // The tag lookup endpoint alone can miss a draft. Authenticated listing includes drafts.
  function matching() {
    const out = api('releases?per_page=100', '--paginate', '--jq',
      '.[] | select(.tag_name == "' + tag + '") | [.id,.draft] | @tsv')
    return out ? out.split('\n') : []
  }
  assert.equal(matching().length, 0, 'Release or draft already exists. Refusing to overwrite it.')
  checkCommit()
  gh('release', 'create', tag, '--repo', repo, '--verify-tag', '--draft', '--generate-notes',
    '--notes', '构建提交 ' + sha + '\n\n下载后请使用 SHA256SUMS 校验对应文件。', ...files.map(f => f.path))
  const matches = matching()
  assert.equal(matches.length, 1, 'Check the draft manually before retrying')
  assert.match(matches[0], /^\d+\ttrue$/, 'Expected one unpublished draft')
  const id = matches[0].split('\t')[0]
  const remote = JSON.parse(api('releases/' + id + '/assets?per_page=100'))
  assert.equal(remote.length, files.length)
  for (const file of files) {
    const asset = remote.find(item => item.name === file.name)
    assert.equal(asset?.state, 'uploaded', file.name)
    assert.equal(asset.size, file.size, file.name)
    assert.equal(asset.digest, 'sha256:' + file.sha, file.name)
  }
  checkCommit()
  console.log('Verified unpublished draft', tag, sha, files.length, 'files')
}

if (process.argv[1] && fileURLToPath(import.meta.url) === resolve(process.argv[1])) {
  await release(process.argv[2], process.env)
}
