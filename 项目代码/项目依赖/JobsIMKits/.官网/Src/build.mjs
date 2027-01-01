import { build } from 'esbuild'
import { readFile, writeFile } from 'node:fs/promises'
import { fileURLToPath } from 'node:url'
const dir = fileURLToPath(new URL('./', import.meta.url))
const read = name => readFile(new URL(name, import.meta.url), 'utf8')
const { outputFiles } = await build({
  absWorkingDir: dir, entryPoints: ['Scene.js'], format: 'iife', bundle: true,
  minify: true, target: 'es2020', legalComments: 'inline', write: false
})
// 复用各部署环境已允许的 site.js，双击首页也能离线运行。
const js = [await read('Chat.js'), '/* Three.js\n' + await read('node_modules/three/LICENSE') + '*/',
  outputFiles[0].text].join('\n')
await writeFile(new URL('../site.js', import.meta.url), js)
