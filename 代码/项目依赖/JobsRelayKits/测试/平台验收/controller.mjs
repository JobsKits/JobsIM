// IPC allows the regression to clean up its own processes on Windows.
if (!process.send) throw Error('请从 verify.mjs 启动')
let cancelled = false
process.on('message', message => {
  if (message === 'cancel') {
    cancelled = true
    if (process.listenerCount('SIGTERM')) process.emit('SIGTERM')
  }
})
try {
  await import('../双节点验收/control.mjs')
  if (cancelled) process.exitCode = 1
} finally {
  if (process.connected) process.disconnect()
}
