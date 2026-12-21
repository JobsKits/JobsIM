// Kill only the dedicated coordinator. Both TURN nodes must stay running for this check.
import assert from 'node:assert/strict'
import { execFileSync, spawn, spawnSync } from 'node:child_process'
import { once } from 'node:events'
import { lstat, mkdtemp, readFile, rm } from 'node:fs/promises'
import { createServer } from 'node:net'
import { tmpdir } from 'node:os'
import { join, resolve } from 'node:path'
import { setTimeout as wait } from 'node:timers/promises'

if (!process.argv[2]) throw Error('node control.mjs <jobs-relay 的路径>')
const binary = resolve(process.argv[2])
const local = '127.0.0.1'
const root = await mkdtemp(join(tmpdir(), 'jobs-relay-recovery-'))
const workers = new Set()
const env = Object.fromEntries(Object.entries(process.env).filter(([key]) => !key.startsWith('JR_')))
const count = 40

async function ports() {
  const servers = []
  try {
    for (let i = 0; i < 7; i++) {
      const server = createServer().listen(0, local)
      servers.push(server)
      await once(server, 'listening')
    }
    return servers.map(server => server.address().port)
  } finally {
    for (const server of servers) server.close()
  }
}

async function configure(name, command, extra, vars = {}) {
  const path = join(root, name + '.json')
  execFileSync(binary, [command, '--config', path, ...extra], {
    env: { ...env, ...vars }, stdio: ['ignore', 'ignore', 'inherit']
  })
  const settings = JSON.parse(await readFile(path, 'utf8'))
  assert.equal(settings.production, false)
  const port = settings.api_port ?? settings.port
  const authorization = 'Bearer ' + (settings.service_token ?? settings.admin_token)
  async function call(endpoint, data, expected = 200, bearer = authorization) {
    const response = await fetch('http://' + local + ':' + port + '/v1/' + endpoint, {
      method: data ? 'POST' : 'GET',
      headers: { authorization: bearer, 'content-type': 'application/json', connection: 'close' },
      body: data ? JSON.stringify(data) : undefined,
      signal: AbortSignal.timeout(9500),
      redirect: 'error'
    })
    assert.equal(response.status, expected, endpoint + ' 状态码 ' + response.status)
    if (expected === 200) return response.json()
    await response.body?.cancel()
  }
  return { path, port, call, status: () => call('status') }
}

async function start(instance, action = 'serve') {
  const child = spawn(binary, [action, '--config', instance.path], {
    env, stdio: ['ignore', 'ignore', 'inherit']
  })
  workers.add(child)
  child.once('exit', () => workers.delete(child))
  await once(child, 'spawn')
  for (let round = 0; round < 80 && workers.has(child); round++) {
    try {
      await instance.status()
      if (workers.has(child)) return child
    } catch (err) {
      if (err.cause?.code !== 'ECONNREFUSED') throw err
    }
    await wait(40)
  }
  throw Error('本次回归的独立进程未就绪')
}

async function stop(child, signal) {
  if (!workers.has(child)) return
  const ending = once(child, 'exit')
  child.kill(signal)
  const timer = setTimeout(() => {
    if (workers.has(child)) child.kill('SIGKILL')
  }, 12000)
  try {
    const [code, by] = await ending
    if (signal === 'SIGINT') assert.equal(code, 0)
    else if (process.platform !== 'win32') assert.equal(by, signal)
  } finally {
    clearTimeout(timer)
  }
}

async function cleanup() {
  await Promise.all([...workers].map(child => stop(child, 'SIGKILL')))
  await rm(root, { recursive: true, force: true })
}
for (const signal of ['SIGINT', 'SIGTERM']) {
  process.once(signal, async () => { await cleanup(); process.exit(1) })
}

const wave = fn => Promise.all(Array.from({ length: count }, (_, i) => fn(i)))
const key = (epoch, i) => ({ tenant: 'lab', session: epoch + '-' + i })
const issue = (epoch, i) => ({
  ...key(epoch, i), transport: 'udp', subjects: ['host-' + i, 'viewer-' + i]
})

// Optional CLI regression uses the same three disposable processes as the recovery test.
function tenantCommand(pool, action, tenant, extra = []) {
  const child = spawnSync(binary, [action, '--config', pool.path, '--tenant', tenant, ...extra], {
    env, stdio: ['ignore', 'pipe', 'pipe'], encoding: 'utf8', windowsHide: true, timeout: 15000
  })
  assert.ok(child.status === 0 && child.stderr.trim() === '')
  // Compare an allowlist of exact fields. Never forward captured terminal text on failure.
  const value = JSON.parse(child.stdout)
  assert.ok(JSON.stringify(value) === child.stdout.trim())
  const keys = action === 'tenant-grant' ? ['expires', 'granted'] : ['keyRemoved', 'pending', 'retiredSessions']
  assert.ok(JSON.stringify(Object.keys(value).sort()) === JSON.stringify(keys))
  return value
}

async function privateGrant(path) {
  const file = await lstat(path)
  assert.ok(file.isFile() && file.nlink === 1)
  if (process.platform !== 'win32') {
    assert.ok(file.uid === process.getuid() && (file.mode & 0o777) === 0o600)
    return
  }
  // Windows mode bits do not describe NTFS access. Only inspect the DACL of this temporary file.
  const verify = String.raw`
    $ErrorActionPreference = 'Stop'
    $owner = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $acl = Get-Acl -LiteralPath $env:JOBS_TEST_FILE
    if ($acl.GetOwner([Security.Principal.SecurityIdentifier]).Value -ne $owner) { exit 1 }
    $readers = @($acl.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier]) |
      Where-Object { $_.AccessControlType -eq 'Allow' -and ([int]$_.FileSystemRights -band 1) })
    if (!$readers.Count) { exit 1 }
    foreach ($entry in $readers) {
      if ($entry.IdentityReference.Value -notin @($owner,'S-1-5-18','S-1-5-32-544')) { exit 1 }
    }
  `
  const exe = join(process.env.SystemRoot, 'System32', 'WindowsPowerShell', 'v1.0', 'powershell.exe')
  const inspect = spawnSync(exe, ['-NoProfile', '-NonInteractive', '-Command', verify], {
    env: { ...env, JOBS_TEST_FILE: path }, windowsHide: true, timeout: 10000, stdio: 'ignore'
  })
  assert.equal(inspect.status, 0)
}

async function verifyTenants(pool, first, second, clean) {
  const scope = 'loopback-tenant-control'
  let grants = 0
  let retired = 0
  const grant = async tenant => {
    const out = join(root, 'tenant-' + grants + '.json')
    const log = tenantCommand(pool, 'tenant-grant', tenant, ['--out', out, '--seconds', '120'])
    await privateGrant(out)
    const record = JSON.parse(await readFile(out, 'utf8'))
    await rm(out)
    assert.ok(Object.keys(record).sort().join(',') === 'api_port,expires,production,tenant,token')
    assert.ok(record.tenant === tenant && record.production === false && record.api_port === pool.port)
    assert.ok(typeof record.token === 'string' && /^[A-Za-z0-9_-]{43}$/.test(record.token))
    assert.ok(log.granted === true && Number.isSafeInteger(log.expires)
      && log.expires === record.expires && log.expires > Date.now() / 1000)
    grants++
    return (op, data, expected) => pool.call(op, data, expected, 'Bearer ' + record.token)
  }
  const disable = (tenant, expected) => {
    const log = tenantCommand(pool, 'tenant-stop', tenant)
    assert.ok(log.keyRemoved === true && log.pending === 0 && log.retiredSessions === expected)
    retired += expected
  }
  const a = await grant('alpha')
  const b = await grant('beta')
  const keyA = { tenant: 'alpha', session: 'shared' }
  const keyB = { tenant: 'beta', session: 'shared' }
  const open = key => ({ ...key, subjects: ['left', 'right'], transport: 'udp' })
  assert.equal((await a('start', open(keyA))).node, 'n1')
  const original = await b('start', open(keyB))
  assert.equal(original.node, 'n2')
  for (const [op, data] of [
    ['start', open({ ...keyB, session: 'wrong' })], ['session', keyB], ['revoke', keyB],
    ['switch', { ...keyB, generation: 1 }], ['status', undefined],
    ['tenant-grant', { tenant: 'other', seconds: 120 }], ['tenant-stop', { tenant: 'beta' }]
  ]) await a(op, data, 403)
  disable('alpha', 1)
  await a('session', keyA, 403)
  await a('start', open({ ...keyA, session: 'after' }), 403)
  const unaffected = await b('session', keyB)
  assert.ok(unaffected.active && unaffected.available && unaffected.node === original.node)
  assert.equal((await first.status()).reserved, 0)
  assert.equal((await second.status()).reserved, 2)
  assert.equal((await b('start', open({ ...keyB, session: 'after' }))).node, 'n1')
  const renewed = await grant('alpha')
  const next = open({ ...keyA, session: 'renewed' })
  await a('start', next, 403)
  assert.equal((await renewed('start', next)).active, true)
  disable('alpha', 1)
  disable('beta', 2)
  await clean()
  const status = await pool.status()
  assert.ok(status.quota.chargedSeats === 0 && status.quota.chargedSessions === 0)
  return {
    scope, state: 'pass', grants, retired, denied: 7, staleDenied: 3,
    privateFiles: grants, privateCheck: process.platform === 'win32' ? 'NTFS-DACL' : '0600',
    terminalRedacted: true, otherTenantPreserved: true, sessions: 0, pending: 0, chargedSeats: 0
  }
}

async function verify() {
  if (process.argv[3] === '--tenants') {
    const usage = spawnSync(binary, ['--help'], { env, timeout: 8000, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] })
    assert.equal(usage.status, 0)
    if (!usage.stdout.includes('tenant-grant') || !usage.stdout.includes('tenant-stop')) {
      return { scope: 'loopback-tenant-control', state: 'skipped', reason: 'tenant_cli_unavailable' }
    }
  }
  const [a, ap, at, b, bp, bt, control] = await ports()
  const node = (name, port, api, tls) => configure(name, 'init', [], {
    JR_PORT: String(port), JR_API_PORT: String(api), JR_TLS_PORT: String(tls)
  })
  const first = await node('first', a, ap, at)
  const second = await node('second', b, bp, bt)
  const pool = await configure('pool', 'pool-init', [
    '--port', String(control), '--node', first.path, '--node', second.path
  ])
  await start(first)
  await start(second)
  let supervisor = await start(pool, 'pool')
  const seats = async (instance, expected) => {
    const s = await instance.status()
    assert.equal(s.active, 0)
    assert.equal(s.reserved, expected)
    assert.equal(s.grants, expected)
  }
  const clean = async () => {
    const status = await pool.status()
    assert.equal(status.sessions, 0)
    assert.equal(status.pending, 0)
    await seats(first, 0)
    await seats(second, 0)
  }
  if (process.argv[3] === '--tenants') {
    try { return await verifyTenants(pool, first, second, clean) }
    catch { throw Error('租户授权、隔离或回收检查失败，已隐藏终端内容') }
  }
  const begin = async epoch => {
    await second.call('drain', {})
    const responses = await wave(i => pool.call('start', issue(epoch, i)))
    assert(responses.every(r => r.node === 'n1' && r.generation === 1 && r.peers.length === 2))
    await seats(first, count * 2)
    await second.call('resume', {})
    return responses.map(r => r.expires)
  }
  await begin('lost')
  await stop(supervisor, 'SIGKILL')
  await seats(first, count * 2)
  const stamp = performance.now()
  supervisor = await start(pool, 'pool')
  await clean()
  const recoveryMs = Math.round(performance.now() - stamp)
  await wave(i => pool.call('start', issue('lost', i), 409))
  await clean()
  const deadlines = await begin('live')
  await first.call('drain', {})
  const switched = await wave(i => pool.call('switch', { ...key('live', i), generation: 1 }))
  assert(switched.every((r, i) => r.node === 'n2' && r.generation === 2 && r.expires === deadlines[i]))
  await seats(first, 0)
  await seats(second, count * 2)
  await wave(i => pool.call('switch', { ...key('live', i), generation: 1 }, 409))
  const graceful = process.platform !== 'win32'
  if (graceful) await stop(supervisor, 'SIGINT')
  else await wave(i => pool.call('revoke', key('live', i)))
  await seats(first, 0)
  await seats(second, 0)
  if (graceful) await start(pool, 'pool')
  await clean()
  return {
    scope: 'loopback-control-only', ok: true, concurrency: count, crashOrphans: count * 2,
    recoveryMs, blockedReplays: count, switches: count, blockedStaleSwitches: count,
    shutdown: graceful ? 'SIGINT' : 'explicit-revoke', sessions: 0, grants: 0, pending: 0
  }
}

try {
  console.log(JSON.stringify(await verify()))
} finally {
  await cleanup()
}
