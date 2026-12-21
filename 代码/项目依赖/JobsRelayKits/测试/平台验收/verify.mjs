import { lstat, mkdtemp, readFile, rm, writeFile } from 'node:fs/promises'
import { tmpdir } from 'node:os'
import { join, resolve } from 'node:path'
import { laboratory, ports, loopback } from './runtime.mjs'
import { Rejected, requireThat, platformIdentity, manifest, copyAndInspect } from './artifacts.mjs'

const report = {
  schema: 1, started: new Date().toISOString(), scope: 'host-loopback-only',
  ok: false, publicNetworkTested: false, artifacts: {}, checks: {}
}
const suffix = process.platform === 'win32' ? '.exe' : ''
const names = ['jobs-relay', 'jobs-mesh'].map(name => name + suffix)
const versionPattern = /^\d+\.\d+\.\d+(?:[-+][a-zA-Z0-9.-]{1,32})?$/

function errorCode(err) {
  if (err instanceof Rejected) return err.message
  if (err instanceof SyntaxError) return 'invalid_json'
  return ['ENOENT', 'EACCES', 'EPERM', 'ENOSPC', 'EADDRINUSE', 'EEXIST', 'ENOTDIR', 'ETIMEDOUT']
    .includes(err?.code) ? err.code : 'check_error'
}

async function check(name, action) {
  const started = performance.now()
  try {
    const metrics = await action()
    report.checks[name] = { state: 'pass', ...metrics }
    return true
  } catch (error) {
    report.checks[name] = { state: 'fail', error: errorCode(error) }
    return false
  } finally {
    report.checks[name].elapsedMs = Math.round(performance.now() - started)
  }
}

async function expectedVersion(crate) {
  const url = new URL('../../代码/项目代码/' + crate + '/Cargo.toml', import.meta.url)
  try {
    const value = (await readFile(url, 'utf8')).match(/^version\s*=\s*"([^"]+)"/m)?.[1]
    requireThat(versionPattern.test(value), 'invalid_project_version')
    return { version: value, source: 'Cargo.toml' }
  } catch (error) {
    if (error.code !== 'ENOENT') throw error
    return { version: '0.1.0', source: 'suite-default' }
  }
}

async function inspect(dir, temp) {
  const expected = await manifest(dir, names)
  report.checksumSource = expected ? 'SHA256SUMS' : 'computed-only'
  for (const file of names) {
    const item = await copyAndInspect(dir, temp, file)
    report.artifacts[file] = item
    item.matchesManifest = expected ? expected.get(file) === item.sha256 : null
  }
  for (const item of Object.values(report.artifacts)) {
    requireThat(item.matchesManifest !== false, 'checksum_mismatch')
    requireThat(item.os === report.host.os, 'wrong_os')
    requireThat(item.architectures.includes(report.host.cpu), 'wrong_architecture')
  }
}

async function versions(lab, relay, mesh) {
  const relayInfo = (await lab.run(relay, ['--version'])).match(/^jobs-relay ([A-Za-z0-9.+-]{1,55})$/)
  const meshInfo = JSON.parse(await lab.run(mesh, ['--version']))
  for (const [i, value] of [relayInfo?.[1], meshInfo.version].entries()) {
    const item = report.artifacts[names[i]]
    const expected = await expectedVersion(i ? 'mesh' : 'relay')
    requireThat(typeof value === 'string' && versionPattern.test(value), 'invalid_version')
    item.version = value
    item.expected = expected
    requireThat(value === expected.version, 'version_mismatch')
  }
}

async function meshDemo(lab, mesh) {
  const result = JSON.parse(await lab.run(mesh, ['demo']))
  requireThat(result.ok === true && result.transport === 'wireguard-udp-loopback'
    && result.echoes === 9 && result.direct_echoes === 6 && result.relay_echoes === 3
    && result.revoked === true && result.replay_rejected === true, 'mesh_regression')
  return { directEchoes: 6, fixtureEchoes: 3, replayRejected: true, revoked: true }
}

async function turn(lab, relay, config) {
  const result = await lab.run(relay, ['check', '--config', config])
  const data = result.split(/\r?\n/).map(line => JSON.parse(line))
  const modes = {}
  for (const mode of ['udp', 'tcp']) {
    const sample = data.find(row => row.mode === mode)
    requireThat(sample?.acceptance === 'local-only' && sample.scope === 'loopback' && sample.external === false
      && sample.failed === 0 && sample.completed === 1 && sample.pairs === 1
      && sample.channelRoundTripsPerPair === 1 && Number.isFinite(sample.elapsedMs), 'failed_' + mode)
    modes[mode] = { pairs: 1, roundTrips: 1, elapsedMs: sample.elapsedMs }
  }
  return modes
}

async function sustain(lab, relay, config) {
  const value = JSON.parse(await lab.run(relay, ['sustain', '--config', config, '--seconds', '2']))
  requireThat(value.scope === 'loopback-same-allocations' && value.ok === true
    && value.requestedSeconds === 2 && value.allocated === 4 && value.released === 4
    && value.refreshes === 4 && ['drops', 'ioErrors', 'active', 'grants', 'reserved'].every(k => value[k] === 0),
    'unbalanced_continuity')
  const rounds = {}
  for (const mode of ['tcp', 'udp']) {
    const sample = value.samples?.find(row => row.transport === mode)
    requireThat(Number.isSafeInteger(sample?.channelRoundTrips) && sample.channelRoundTrips > 1
      && Number.isFinite(sample.elapsedMs) && sample.elapsedMs >= 2000, 'continuity_' + mode)
    rounds[mode] = sample.channelRoundTrips
  }
  return { seconds: 2, rounds, allocated: 4, released: 4, drops: 0, ioErrors: 0, active: 0, grants: 0, reserved: 0 }
}

async function control(lab, relay) {
  const data = JSON.parse(await lab.run(relay, [], {}, true))
  const shutdown = process.platform === 'win32' ? 'explicit-revoke' : 'SIGINT'
  requireThat(data.scope === 'loopback-control-only' && data.ok === true && data.concurrency === 40
    && data.crashOrphans === 80 && Number.isSafeInteger(data.recoveryMs) && data.recoveryMs >= 0
    && data.blockedReplays === 40 && data.switches === 40 && data.blockedStaleSwitches === 40
    && data.shutdown === shutdown && data.sessions === 0 && data.grants === 0 && data.pending === 0,
    'incomplete_control_regression')
  return { shutdown, concurrency: 40, crashOrphans: 80, recoveryMs: data.recoveryMs,
    blockedReplays: 40, switches: 40, blockedStaleSwitches: 40, sessions: 0, grants: 0, pending: 0 }
}

async function tenants(lab, relay) {
  const data = JSON.parse(await lab.run(relay, [], {}, 'tenants'))
  requireThat(data.scope === 'loopback-tenant-control', 'invalid_tenant_report')
  if (data.state === 'skipped' && data.reason === 'tenant_cli_unavailable') {
    return { state: 'skipped', reason: 'tenant_cli_unavailable' }
  }
  const method = process.platform === 'win32' ? 'NTFS-DACL' : '0600'
  requireThat(data.state === 'pass' && data.grants === 3 && data.retired === 4
    && data.denied === 7 && data.staleDenied === 3 && data.privateFiles === 3
    && data.privateCheck === method && data.terminalRedacted === true
    && data.otherTenantPreserved === true && data.sessions === 0 && data.pending === 0
    && data.chargedSeats === 0, 'incomplete_tenant_regression')
  return { grants: 3, retired: 4, denied: 7, staleDenied: 3, privateFiles: 3,
    privateCheck: method, terminalRedacted: true, otherTenantPreserved: true,
    sessions: 0, pending: 0, chargedSeats: 0 }
}

async function suite(dir, temp, lab) {
  const [relay, mesh] = names.map(name => join(temp, name))
  if (!await check('artifacts', () => inspect(dir, temp))) return
  if (!await check('versions', () => versions(lab, relay, mesh))) return
  await check('mesh', () => meshDemo(lab, mesh))

  const config = join(temp, 'node.json')
  const initialized = await check('init', async () => {
    const { poolPort, ...settings } = await ports()
    await lab.run(relay, ['init', '--config', config], settings)
    const first = JSON.parse(await readFile(config, 'utf8'))
    requireThat(first.production === false && first.relay_ip === loopback && first.public_ip === loopback
      && !first.cert && !first.key && !first.site_dir && !first.coturn, 'unexpected_node_mode')

    // Same semantic version may cover different development builds. Detect
    // the pool configuration format independently from the version string.
    const second = join(temp, 'second.json')
    const pool = join(temp, 'pool.json')
    await lab.run(relay, ['init', '--config', second], {
      ...settings, JR_API_PORT: settings.JR_TLS_PORT, JR_TLS_PORT: settings.JR_API_PORT
    })
    await lab.run(relay, ['pool-init', '--port', poolPort, '--config', pool, '--node', config, '--node', second])
    const spec = JSON.parse(await readFile(pool, 'utf8'))
    requireThat(spec.production === false && spec.nodes?.length === 2, 'unexpected_pool_mode')
    report.poolQuotaFields = [spec.tenant_limit, spec.subject_limit].every(n => Number.isSafeInteger(n) && n > 0)
    report.poolConfig = report.poolQuotaFields ? 'with-quota-fields' : 'legacy-no-quota-fields'
    return { loopback: true }
  })
  if (initialized) {
    const ready = await check('serve', async () => { await lab.serve(relay, config) })
    if (ready) {
      await check('turn', () => turn(lab, relay, config))
      await check('sustain', () => sustain(lab, relay, config))
    }
    await lab.cleanup()
  }
  if (!lab.cancelled()) await check('control', () => control(lab, relay))
  if (!lab.cancelled()) await check('tenants', () => tenants(lab, relay))
}

async function main() {
  const [dir, flag, destination, ...extra] = process.argv.slice(2)
  const options = dir && !dir.startsWith('--') && !extra.length
    && (flag === undefined || (flag === '--out' && destination))
  let temp
  let lab
  try {
    const ready = await check('host', async () => {
      report.host = await platformIdentity()
      requireThat(options, 'usage_binary_directory_then_optional_out')
      if (destination) {
        try {
          await lstat(destination)
          throw new Rejected('output_exists')
        } catch (err) { if (err.code !== 'ENOENT') throw err }
      }
      requireThat(Number(process.versions.node.split('.')[0]) >= 20, 'node_20_required')
      requireThat(['darwin', 'linux', 'win32'].includes(process.platform), 'unsupported_os')
      requireThat(!report.host.translationDetected && report.host.cpu !== 'unknown', 'native_runtime_required')
      temp = await mkdtemp(join(resolve(tmpdir()), 'jobs-relay-host-'))
      lab = laboratory(temp)
      for (const signal of ['SIGINT', 'SIGTERM']) process.on(signal, lab.interrupt)
    })
    if (ready) await suite(resolve(dir), temp, lab)
  } catch (err) {
    report.failure = errorCode(err)
  } finally {
    if (temp) {
      await check('cleanup', async () => {
        await lab?.cleanup()
        await rm(temp, { recursive: true, force: true, maxRetries: 6 })
      })
    }
  }
  if (lab?.cancelled()) report.failure = 'interrupted'
  for (const key of ['artifacts', 'versions', 'mesh', 'init', 'serve', 'turn', 'sustain', 'control', 'tenants', 'cleanup']) {
    report.checks[key] ??= { state: 'skipped' }
  }
  report.ok = !report.failure && Object.values(report.checks).every(c => c.state === 'pass')
  report.completed = new Date().toISOString()
  if (options && destination && report.checks.host?.error !== 'output_exists') {
    try {
      await writeFile(destination, JSON.stringify(report, null, 2) + '\n', { flag: 'wx', mode: 0o600 })
    } catch (err) {
      report.ok = false
      report.failure = 'output_' + errorCode(err)
    }
  }
  console.log(JSON.stringify(report))
  process.exitCode = report.ok ? 0 : 1
}

await main()
