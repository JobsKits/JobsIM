import test from 'node:test'
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { mkdtemp, mkdir, writeFile, readFile, rm, copyFile, rename, rmdir } from 'node:fs/promises'
import { tmpdir } from 'node:os'
import { join, basename } from 'node:path'
import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { inventory, release } from './release.mjs'

const sha = '1'.repeat(40)
const repo = 'owner/example'
const tag = 'v0.1.0-rc.1'

async function fixture(t) {
  const dir = await mkdtemp(join(tmpdir(), 'draft validation '))
  t.after(() => rm(dir, { recursive: true, force: true }))
  const group = join(dir, 'incoming', 'packages-build')
  await mkdir(group, { recursive: true })
  const manifest = join(dir, 'assets.json')
  await writeFile(manifest, JSON.stringify(['kit.tar.gz', 'web.zip']))
  await writeFile(join(dir, 'example.txt'), 'offline release test')
  execFileSync('tar', ['-czf', join(group, 'kit.tar.gz'), 'example.txt'], { cwd: dir })
  execFileSync('zip', ['-q', join(group, 'web.zip'), 'example.txt'], { cwd: dir })
  const env = { GITHUB_SHA: sha, GITHUB_REPOSITORY: repo, RELEASE_TAG: tag, RUNNER_TEMP: dir }
  const state = { uploads: 0, assets: [], ref: sha }
  function gh(cmd, path, ...args) {
    if (cmd === 'release') {
      assert.equal(path, 'create')
      assert.equal(args[0], tag)
      for (const f of ['--verify-tag', '--generate-notes', '--draft']) assert.ok(args.includes(f))
      state.uploads++
      if (state.fail) throw Error('upload failed')
      for (const filename of args.slice(-3)) {
        const bytes = readFileSync(filename)
        const hash = createHash('sha256').update(bytes).digest('hex')
        state.assets.push({ name: basename(filename), size: bytes.length, digest: 'sha256:' + hash, state: 'uploaded' })
      }
      if (state.wrongDigest) state.assets[0].digest = 'invalid'
      return
    }
    assert.equal(cmd, 'api')
    const base = 'repos/' + repo + '/'
    if (path === base + 'git/ref/tags/' + tag) return JSON.stringify({ object: { type: 'tag', sha } })
    if (path === base + 'git/tags/' + sha) return JSON.stringify({ object: { type: 'commit', sha: state.ref } })
    if (path === base + 'releases?per_page=100') return state.exists || state.uploads ? '1\ttrue' : ''
    if (path === base + 'releases/1/assets?per_page=100') return JSON.stringify(state.assets)
    assert.fail('Unexpected remote call')
  }
  return { group, manifest, state, env, run: () => release('draft', env, gh, manifest) }
}

test('tracked asset names are unique and safe', async () => {
  inventory(JSON.parse(await readFile(new URL('assets.json', import.meta.url), 'utf8')))
  for (const list of [[], ['../missing.zip'], ['A.zip', 'a.zip'], ['.env']]) assert.throws(() => inventory(list))
})

test('only a verified draft with all archives and checksums can succeed', async t => {
  const f = await fixture(t)
  await f.run()
  assert.equal(f.state.uploads, 1)
  assert.deepEqual(f.state.assets.map(a => a.name), ['kit.tar.gz', 'web.zip', 'SHA256SUMS'])
  const sums = await readFile(join(f.env.RUNNER_TEMP, 'incoming', 'SHA256SUMS'), 'utf8')
  for (const a of f.state.assets.slice(0, 2)) assert.ok(sums.includes(a.digest.slice(7) + '  ' + a.name + '\n'))
})

test('single download may be flat without losing the inventory checks', async t => {
  const f = await fixture(t)
  for (const name of ['kit.tar.gz', 'web.zip']) {
    await rename(join(f.group, name), join(f.group, '..', name))
  }
  await rmdir(f.group)
  await f.run()
  assert.equal(f.state.uploads, 1)
})

for (const reason of ['unsafe tag', 'wrong commit', 'already exists', 'missing', 'extra', 'duplicate', 'invalid zip', 'empty']) {
  test('no write for ' + reason, async t => {
    const f = await fixture(t)
    const zip = join(f.group, 'web.zip')
    switch (reason) {
      case 'unsafe tag': f.env.RELEASE_TAG = 'v1.0.0;exit'; break
      case 'wrong commit': f.state.ref = '2'.repeat(40); break
      case 'already exists': f.state.exists = true; break
      case 'missing': await rm(zip); break
      case 'extra': await writeFile(join(f.group, 'secret.key'), 'fixture'); break
      case 'duplicate': {
        const other = join(f.group, '..', 'packages-2')
        await mkdir(other)
        await copyFile(zip, join(other, 'web.zip'))
        break
      }
      case 'invalid zip': await writeFile(zip, 'invalid'); break
      case 'empty': await writeFile(zip, ''); break
    }
    await assert.rejects(f.run())
    assert.equal(f.state.uploads, 0)
  })
}

test('upload error or unexpected remote digest leaves a failure', async t => {
  for (const field of ['fail', 'wrongDigest']) {
    const f = await fixture(t)
    f.state[field] = true
    await assert.rejects(f.run(), field === 'fail' ? /upload failed/ : /kit\.tar\.gz/)
    assert.equal(f.state.uploads, 1)
  }
})
