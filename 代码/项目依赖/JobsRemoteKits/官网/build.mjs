import { createRequire } from 'node:module'
import { fileURLToPath } from 'node:url'
import { copyFileSync, writeFileSync } from 'node:fs'
import { resolve, dirname } from 'node:path'
import { page, mark } from './Src/Page.mjs'

const here = dirname(fileURLToPath(import.meta.url))
const deps = resolve(process.env.JOBS_WEB_DEPS || here, 'node_modules')
const require = createRequire(resolve(deps, '../package.json'))
const { build } = require('esbuild')
const product = process.env.JOBS_REMOTE_SITE
const sites = [[here, true]]
if (product) {
  const out = resolve(here, product)
  if (out === here) throw new Error('两个官网的输出目录不能相同')
  sites.push([out, false])
}

for (const [out, kit] of sites) {
  await build({
    entryPoints: [resolve(here, 'Src/App.js')],
    nodePaths: [deps], outfile: resolve(out, 'App.js'),
    bundle: true, minify: true, target: 'es2021', charset: 'utf8',
    banner: { js: '/* Bundled with Three.js r180 • MIT • see THREE.txt */' },
    define: { __KIT__: String(kit) }
  })
  copyFileSync(resolve(deps, 'three/LICENSE'), resolve(out, 'THREE.txt'))
  copyFileSync(resolve(here, 'Src/Style.css'), resolve(out, 'Style.css'))
  writeFileSync(resolve(out, 'index.html'), page(kit))
  writeFileSync(resolve(out, 'Mark.svg'), mark(kit))
}
