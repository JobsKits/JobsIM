// The component must serve every resource without a JobsRemote product checkout.
import assert from 'node:assert/strict'
import {once} from 'node:events'
import {readFileSync} from 'node:fs'
import {createServer} from 'node:http'
import {fileURLToPath} from 'node:url'
import {kitFiles, serveFile} from '../.测试/接入验证/Web/Preview.mjs'

const root = fileURLToPath(new URL('../', import.meta.url))
const server = createServer((req, res) => serveFile(req, res))
server.listen(0, '127.0.0.1')
try {
  await once(server, 'listening')
  const origin = 'http://127.0.0.1:' + server.address().port
  for (const url of ['/kits/', '/kits/App.js', '/demo/', '/sdk/remote.wasm', '/offline/']) {
    assert(kitFiles.has(url), url)
  }
  for (const [url, file] of kitFiles) {
    assert(fileURLToPath(file).startsWith(root), url)
    const response = await fetch(origin + url)
    assert.equal(response.status, 200, url)
    const bytes = Buffer.from(await response.arrayBuffer())
    assert(bytes.length && bytes.equals(readFileSync(file)), url)
  }
  const wasm = readFileSync(kitFiles.get('/sdk/remote.wasm'))
  assert(WebAssembly.validate(wasm))
  assert(readFileSync(kitFiles.get('/offline/'), 'utf8').includes(wasm.toString('base64')))
  assert.equal((await fetch(origin + '/Core/Sources/Session.rs')).status, 404)
  console.log('PASS', kitFiles.size, 'preview routes, standalone site and offline WebAssembly')
} finally {
  server.close()
  server.closeAllConnections()
}
