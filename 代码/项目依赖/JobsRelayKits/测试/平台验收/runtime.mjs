import { spawn, fork } from 'node:child_process'
import { createSocket } from 'node:dgram'
import { once } from 'node:events'
import { createServer } from 'node:net'
import { randomInt } from 'node:crypto'
import { setTimeout as sleep } from 'node:timers/promises'
import { Rejected, requireThat } from './artifacts.mjs'

export const loopback = '127.0.0.1'

// Check that the TURN port can serve both protocols. Keep a small contiguous
// loopback-only forwarding range out of the OS ephemeral port range.
export async function ports() {
  for (let attempt = 0; attempt < 8; attempt++) {
    const sockets = []
    try {
      for (let n = 0; n < 4; n++) {
        const server = createServer()
        sockets.push(server)
        server.listen(0, loopback)
        await once(server, 'listening')
      }
      const [turn, api, tls, pool] = sockets.map(s => s.address().port)
      const low = randomInt(18000, 29000)
      const high = low + 15
      if ([turn, api, tls, pool].some(p => p >= low && p <= high)) continue
      for (const port of [turn, ...Array.from({ length: 16 }, (_, i) => low + i)]) {
        const socket = createSocket('udp4')
        sockets.push(socket)
        socket.bind(port, loopback)
        await once(socket, 'listening')
      }
      return {
        JR_RELAY_IP: loopback, JR_PUBLIC_IP: loopback, JR_PORT: String(turn),
        JR_API_PORT: String(api), JR_TLS_PORT: String(tls), JR_MIN_PORT: String(low),
        JR_MAX_PORT: String(high), poolPort: String(pool)
      }
    } catch (error) {
      if (error.code !== 'EADDRINUSE') throw error
    } finally {
      await Promise.all(sockets.map(socket => new Promise(resolve => {
        try { socket.close(() => resolve()) } catch { resolve() }
      })))
    }
  }
  throw new Rejected('no_loopback_ports')
}

export function laboratory(dir) {
  const children = new Set()
  const env = { TMPDIR: dir, TMP: dir, TEMP: dir, HOME: dir, NO_PROXY: '*' }
  if (process.platform === 'win32') {
    env.SystemRoot = process.env.SystemRoot
    env.WINDIR = process.env.WINDIR
    env.USERPROFILE = dir
  }
  let interrupted = false

  function launch(binary, args, extra, control = false) {
    requireThat(!interrupted, 'interrupted')
    const options = { cwd: dir, env: { ...env, ...extra }, windowsHide: true }
    const child = control
      ? fork(new URL('./controller.mjs', import.meta.url), control === 'tenants' ? [binary, '--tenants'] : [binary], {
          ...options, execArgv: [], stdio: ['ignore', 'pipe', 'ignore', 'ipc']
        })
      : spawn(binary, args, { ...options, stdio: ['ignore', 'pipe', 'ignore'] })
    let output = ''
    let reason
    let stopping
    const job = { finished: false }
    children.add(job)
    job.finishedPromise = new Promise(resolve => {
      child.once('error', error => { reason = error.code === 'EACCES' ? 'execution_denied' : 'process_error' })
      child.once('close', code => {
        children.delete(job)
        job.finished = true
        resolve({ code, reason, output })
      })
    })
    job.stop = () => {
      if (stopping) return stopping
      stopping = (async () => {
        if (job.finished) return
        // Let control.mjs stop its own workers on Windows as well as on POSIX.
        if (control && child.connected) child.send('cancel', () => {})
        else child.kill('SIGTERM')
        const guard = setTimeout(() => {
          if (!job.finished) child.kill('SIGKILL')
        }, control ? 15000 : 3000)
        try { await job.finishedPromise } finally { clearTimeout(guard) }
      })()
      return stopping
    }
    child.stdout.setEncoding('utf8')
    child.stdout.on('data', text => {
      if (output.length + text.length > 256 * 1024) {
        reason = 'unexpected_output_size'
        void job.stop()
      } else output += text
    })
    return job
  }

  async function run(binary, args, extra = {}, control = false) {
    const job = launch(binary, args, extra, control)
    let timedOut = false
    const timeout = setTimeout(() => {
      timedOut = true
      void job.stop()
    }, control ? 120000 : 24000)
    try {
      const { code, reason, output } = await job.finishedPromise
      requireThat(!interrupted, 'interrupted')
      requireThat(!timedOut, 'timeout')
      requireThat(!reason, reason)
      requireThat(code === 0, Number.isInteger(code) ? 'exit_' + code : 'process_terminated')
      return output.trim()
    } finally { clearTimeout(timeout) }
  }

  async function serve(binary, config) {
    const job = launch(binary, ['serve', '--config', config])
    for (let i = 0; i < 60; i++) {
      requireThat(!job.finished, 'node_exited')
      try {
        const state = JSON.parse(await run(binary, ['status', '--config', config]))
        if (state.production === false && state.draining === false && state.active === 0 && !job.finished) return job
      } catch (err) {
        if (interrupted || err.message !== 'exit_1') throw err
      }
      await sleep(80)
    }
    throw new Rejected('node_not_ready')
  }

  async function cleanup() {
    await Promise.all([...children].map(job => job.stop()))
  }
  function interrupt() {
    interrupted = true
    void cleanup()
  }
  return { run, serve, cleanup, interrupt, cancelled: () => interrupted }
}
