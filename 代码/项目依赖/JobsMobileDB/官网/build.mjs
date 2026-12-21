import { build } from 'esbuild'
import { copyFile } from 'node:fs/promises'
import { fileURLToPath } from 'node:url'

const root = fileURLToPath(new URL('./', import.meta.url))
await build({
  absWorkingDir: root,
  entryPoints: ['Src/main.mjs', 'Src/layers.mjs'],
  bundle: true, format: 'iife', minify: true, target: 'es2022', outdir: 'public/Dist'
})
await copyFile(new URL('./node_modules/three/LICENSE', import.meta.url), new URL('./public/Dist/THREE-LICENSE.txt', import.meta.url))
for (const sample of ['Example.cpp', 'Support.hpp', 'jmdb.h']) {
  const source = sample === 'jmdb.h' ? 'Include' : 'Tests'
  await copyFile(new URL('../代码/项目代码/' + source + '/' + sample, import.meta.url), new URL('./public/Dist/' + sample + '.txt', import.meta.url))
}
