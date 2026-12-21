function resource(name, base) {
  return new URL('JobsMobileDB/' + name, new URL(base, document.baseURI))
}

export async function loadDemo(base = './') {
  const url = resource('Demo.mjs', base).href
  return import(/* @vite-ignore */ url)
}

export async function openDatabase(config, base = './') {
  if (!globalThis.isSecureContext || !WebAssembly.promising || !navigator.locks ||
      !navigator.storage?.getDirectory) throw new Error('unsupported')
  const worker = new Worker(resource('Worker.mjs', base), { type: 'module' })
  const pending = new Map()
  let handle, serial = 0, closed = false, closing, drained
  function finish(reason) {
    if (closed) return
    closed = true
    worker.terminate()
    for (const { timer, reject } of pending.values()) {
      clearTimeout(timer)
      reject(new Error(reason))
    }
    pending.clear()
    drained?.reject(new Error(reason))
    drained = undefined
  }
  worker.onerror = worker.onmessageerror = () => finish('worker')
  worker.onmessage = ({ data: { id, result } }) => {
    const entry = pending.get(id)
    if (!entry) return
    pending.delete(id)
    clearTimeout(entry.timer)
    if (result.ok) entry.resolve(result)
    else entry.reject(new Error(result.error || 'unknown'))
    if (!pending.size && drained) {
      drained.resolve()
      drained = undefined
    }
  }
  function request(op, fields) {
    if (closed || (closing && op !== 'close')) return Promise.reject(new Error('closed'))
    if (pending.size >= 64) return Promise.reject(new Error('queue_full'))
    const id = ++serial
    return new Promise((resolve, reject) => {
      const timer = setTimeout(() => finish('timeout'), 30000)
      pending.set(id, { timer, resolve, reject })
      try {
        worker.postMessage({ id, request: { ...fields, op, handle } })
      } catch (error) {
        clearTimeout(timer)
        pending.delete(id)
        reject(error)
      }
    })
  }
  async function closeAfterDrain() {
    // Stop admission immediately. Keep the worker alive until every earlier call has a result.
    try {
      if (pending.size) await new Promise((resolve, reject) => { drained = { resolve, reject } })
      return await request('close')
    } finally {
      finish('closed')
    }
  }
  try {
    const info = await request('open', config)
    handle = info.handle
    if (info.abi !== 1 || !handle) throw new Error('abi')
    return {
      version: info.version,
      engine: info.engine,
      read: (stmt, values = [], limit = 50) => request('read', { stmt, values, limit }),
      write: (id, steps) => request('write', { id, steps }),
      resolve: id => request('resolve', { id }),
      close() {
        return closing ??= closeAfterDrain()
      }
    }
  } catch (error) {
    finish('closed')
    throw error
  }
}
