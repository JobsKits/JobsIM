const { readFileSync } = require('node:fs')
const { join } = require('node:path')

// Keep the module worker, Emscripten loader and Wasm side by side in dev and production.
function jobsMobileDB({ demo = false } = {}) {
  const names = ['Worker.mjs', 'Mobile.mjs', 'Mobile.wasm', 'LICENSE', 'ThirdPartyNotices.txt']
  if (demo) names.push('Demo.mjs')
  const assets = new Map(names.map(name => [
    'JobsMobileDB/' + name, join(__dirname, 'Assets', name)
  ]))
  return {
    name: 'jobs-mobile-db',
    configureServer(server) {
      server.middlewares.use((req, res, next) => {
        const path = req.url?.split('?')[0].slice(1)
        const source = assets.get(path)
        if (!source) return next()
        const type = path.endsWith('.wasm') ? 'application/wasm'
          : path.endsWith('.mjs') ? 'text/javascript' : 'text/plain'
        res.setHeader('Content-Type', type)
        res.end(readFileSync(source))
      })
    },
    generateBundle() {
      for (const [fileName, url] of assets) {
        this.emitFile({ type: 'asset', fileName, source: readFileSync(url) })
      }
    }
  }
}

exports.jobsMobileDB = jobsMobileDB
