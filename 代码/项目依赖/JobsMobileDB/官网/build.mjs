import { build } from 'esbuild'
import { createHash } from 'node:crypto'
import { existsSync, realpathSync } from 'node:fs'
import { copyFile, writeFile } from 'node:fs/promises'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { builtAssets, exportSite, readSiteFile } from './Src/export-site.mjs'

const root = fileURLToPath(new URL('./', import.meta.url))
await build({
  absWorkingDir: root,
  entryPoints: ['Src/main.mjs', 'Src/layers.mjs'],
  bundle: true, format: 'iife', minify: true, target: 'es2022', outdir: builtAssets
})
await copyFile(new URL('./node_modules/three/LICENSE', import.meta.url), join(builtAssets, 'THREE-LICENSE.txt'))
for (const sample of ['Example.cpp', 'Support.hpp', 'jmdb.h']) {
  const source = sample === 'jmdb.h' ? 'Include' : 'Tests'
  await copyFile(new URL('../代码/项目代码/' + source + '/' + sample, import.meta.url), join(builtAssets, sample + '.txt'))
}

// 单文件预览只允许本次生成的内联脚本和样式。
const read = file => readSiteFile(file).toString('utf8')
const hash = text => "'sha256-" + createHash('sha256').update(text).digest('base64') + "'"
const styles = read('site.css')
const files = {}
for (const file of ['Example.cpp.txt', 'Support.hpp.txt', 'jmdb.h.txt', 'THREE-LICENSE.txt']) {
  files['Dist/' + file] = read('Dist/' + file)
}
const scripts = [
  read('report-help.js'), read('Dist/main.js'), read('Dist/layers.js'),
  `for (const [name, text] of Object.entries(${JSON.stringify(files)})) {
    const link = document.querySelector('a[href="' + name + '"]')
    link.href = URL.createObjectURL(new Blob([text], {type: 'text/plain;charset=utf-8'}))
  }`
].map(text => text.replace(/<\/script/gi, '<\\/script'))
const csp = 'script-src ' + scripts.map(hash).join(' ') + '; style-src ' + hash(styles)
const preview = read('index.html')
  .replace("style-src 'self'", csp)
  .replace('<link rel="stylesheet" href="site.css">', () => '<style>' + styles + '</style>')
  .replace(/^  <script defer src="[^"]+"><\/script>\n/gm, '')
  .replace('</body>', () => scripts.map(text =>
    '<script data-results="public/Results/">' + text + '</script>').join('\n') + '\n</body>')
await writeFile(new URL('./index.html', import.meta.url), preview)

// 作为宿主的构建依赖时，不解释宿主的命令行参数。
const entry = process.argv[1]
if (process.argv[2] && entry && existsSync(entry) && realpathSync(entry) === realpathSync(fileURLToPath(import.meta.url))) {
  exportSite(process.argv[2])
}
