import { existsSync, mkdirSync, realpathSync, symlinkSync } from 'node:fs'
import { join, relative } from 'node:path'
import { fileURLToPath } from 'node:url'

// Expo 默认用目录名识别本地包。使用独立名字，避免遮蔽 expo 本身。
const sdk = realpathSync(fileURLToPath(new URL('../../../项目代码/Packages/Expo/', import.meta.url)))
const modules = fileURLToPath(new URL('./modules/', import.meta.url))
const link = join(modules, 'jobs-mobile-db')
if (!existsSync(join(sdk, 'expo-module.config.json'))) throw Error('Missing JobsMobileDB Expo module')
mkdirSync(modules, { recursive: true })
if (existsSync(link)) {
  if (realpathSync(link) !== sdk) throw Error('Existing jobs-mobile-db differs from local SDK')
} else if (process.platform === 'win32') {
  symlinkSync(sdk, link, 'junction')
} else {
  symlinkSync(relative(modules, sdk), link, 'dir')
}
