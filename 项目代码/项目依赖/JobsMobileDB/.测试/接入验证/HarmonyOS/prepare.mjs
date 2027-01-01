// Hvigor requires an ASCII project path. Copy only the build inputs to a fresh workspace.
import assert from 'node:assert/strict'
import { cpSync, lstatSync, mkdtempSync, readFileSync, realpathSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { basename, dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const example = dirname(fileURLToPath(import.meta.url))
const dependency = '../../../项目代码/Packages/HarmonyOS'
const sdk = join(example, dependency)
const temporary = realpathSync(tmpdir())
assert.match(temporary, /^[A-Za-z0-9_@. ()/\\:-]+$/, 'Choose an ASCII temporary directory using TMPDIR or TEMP')

const stage = mkdtempSync(join(temporary, 'JobsMobileDB-HarmonyOS-'))
function copy(source, target, entries) {
  for (const entry of entries) {
    cpSync(join(source, entry), join(target, entry), {
      recursive: true,
      filter(path) {
        if (basename(path) === '.DS_Store') return false
        const stat = lstatSync(path)
        assert.ok(stat.isFile() || stat.isDirectory(), 'Unexpected link or special file ' + path)
        return true
      }
    })
  }
}

try {
  assert.equal(realpathSync(sdk), sdk)
  copy(example, stage, ['AppScope', 'hvigor', 'hvigorfile.ts', 'oh-package.json5', 'build-profile.json5',
    'entry/src', 'entry/hvigorfile.ts', 'entry/build-profile.json5', 'entry/oh-package.json5'])
  copy(sdk, join(stage, 'library'), ['Index.ets', 'build-profile.json5', 'hvigorfile.ts', 'oh-package.json5',
    'libs', 'src', 'LICENSE', 'ThirdPartyNotices.txt'])
  for (const [file, before, after] of [
    ['build-profile.json5', dependency, './library'],
    ['entry/oh-package.json5', 'file:../' + dependency, 'file:../library']
  ]) {
    const path = join(stage, file)
    const data = readFileSync(path, 'utf8')
    assert.equal(data.split(before).length, 2, 'Expected one local SDK reference in ' + file)
    writeFileSync(path, data.replace(before, after))
  }
  console.log(stage)
} catch (error) {
  rmSync(stage, { recursive: true, force: true })
  throw error
}
