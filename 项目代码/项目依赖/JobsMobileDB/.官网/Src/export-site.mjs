import { createHash } from 'node:crypto'
import { lstatSync, mkdirSync, readFileSync, realpathSync, writeFileSync } from 'node:fs'
import { dirname, isAbsolute, join, relative, resolve, sep } from 'node:path'
import { fileURLToPath } from 'node:url'
import { checkArtifact, checkIndex } from './measurement.mjs'

const site = fileURLToPath(new URL('../', import.meta.url))
export const builtAssets = fileURLToPath(new URL('../../Build/WebsiteAssets/', import.meta.url))

// 本地构建资源留在工程的 Build 目录。Dist 是托管站点的公开 URL。
function source(name) {
  if (name === 'index.html') return join(site, 'Src/page.html.in')
  if (name.startsWith('Dist/')) return join(builtAssets, name.slice('Dist/'.length))
  return join(site, 'public', name)
}

export function readSiteFile(name) {
  const path = source(name)
  if (realpathSync(path) !== path || !lstatSync(path).isFile()) throw new Error('Invalid site file ' + name)
  const data = readFileSync(path)
  if (!data.length) throw new Error('Empty site file ' + name)
  return data
}

// 只向官网目录外的新目录写入公开文件。历史批次和模板均不对外发布。
export function exportSite(destination) {
  const output = resolve(destination)
  const parent = relative(site, realpathSync(dirname(output)))
  if (!(isAbsolute(parent) || parent === '..' || parent.startsWith('..' + sep))) {
    throw new Error('Site output must be outside the website source directory')
  }

  const files = new Map()
  for (const file of [
    'index.html', 'site.css', 'report-help.js', 'Results/latest.json',
    'Dist/main.js', 'Dist/layers.js', 'Dist/THREE-LICENSE.txt',
    'Dist/Example.cpp.txt', 'Dist/Support.hpp.txt', 'Dist/jmdb.h.txt'
  ]) {
    files.set(file, readSiteFile(file))
  }
  const index = checkIndex(JSON.parse(files.get('Results/latest.json')))
  if (index.batch) {
    const file = 'Results/' + index.batch + '.json'
    const data = readSiteFile(file)
    const report = checkArtifact(JSON.parse(data))
    if (createHash('sha256').update(data).digest('hex') !== index.sha256 ||
        report.batch !== index.batch || report.measuredAt > index.through) {
      throw new Error('Report does not match the published index')
    }
    files.set(file, data)
  }

  mkdirSync(output)
  for (const [file, data] of files) {
    const path = join(output, file)
    mkdirSync(dirname(path), { recursive: true })
    writeFileSync(path, data, { flag: 'wx' })
  }
}
