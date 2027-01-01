// Compare the product, the JobsIM clients and the self-contained demo checkouts.
// Read-only unless --sync is passed. Never follow a symlink into another checkout.
import { createHash } from 'node:crypto'
import { execFileSync } from 'node:child_process'
import { existsSync, lstatSync, mkdirSync, readFileSync, readdirSync, renameSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { parseArgs } from 'node:util'

const { values: args } = parseArgs({ options: {
  sync: { type: 'boolean' }, local: { type: 'boolean' }, product: { type: 'boolean' },
  base: { type: 'string' }, pods: { type: 'string' }, help: { type: 'boolean' }
} })
if (args.help) {
  console.log('node Tools/Sync.mjs [--product | --local | --sync] [--base JobsBaseConfig] [--pods JobsOCBaseConfigDemo@ByPods]')
  process.exit()
}
if ([args.sync, args.local, args.product].filter(Boolean).length > 1) throw Error('Select only one mode')
const root = fileURLToPath(new URL('../', import.meta.url))
// Resolve both standalone and embedded copies without following a sibling checkout's symlink.
const product = resolve(root, '..')
const embedded = existsSync(join(product, '../../大前端代码/PC／Web端代码/Web/package.json'))
const products = resolve(product, embedded ? '../../../../..' : '..')
const base = resolve(args.base ?? join(products, '../JobsBaseConfig'))
const pods = resolve(args.pods ?? join(products, '../JobsOCBaseConfigDemo@ByPods'))
const modulesDemoPod = 'JobsModules/JobsMobileDB@Pods'
const examples = fileAt(product, '.测试/接入验证')
const packages = join(root, 'Packages')
const lock = join(packages, 'Checksums.json')
const baseline = existsSync(lock) ? readFileSync(lock) : null
const previous = baseline ? JSON.parse(baseline) : {}
const ignored = new Set(['.git', '.build', 'build', 'Build', '.DS_Store', '.swiftpm', '.dart_tool',
  'node_modules', 'Pods', 'DerivedData', '.gradle', 'local.properties', '.cxx', '.hvigor',
  'oh_modules', '.idea', '.kotlin', 'xcuserdata', '.flutter-plugins-dependencies', 'pubspec.lock'])
const digest = data => createHash('sha256').update(data).digest('hex')
const files = new Map()
const problems = []
const plan = []
const hashes = {}
const version = JSON.parse(readFileSync(join(packages, 'Web/package.json'))).version

function fileAt(dir, name) {
  let result = dir
  for (const part of name.split('/')) {
    if (!part || part === '..' || part === '.') throw Error('Invalid relative path ' + name)
    result = join(result, part)
    if (lstatSync(result, { throwIfNoEntry: false })?.isSymbolicLink()) throw Error('Unexpected link ' + result)
  }
  return result
}
function scan(dir, prefix = '') {
  const names = []
  for (const item of readdirSync(join(dir, prefix), { withFileTypes: true })) {
    if (ignored.has(item.name)) continue
    const name = prefix + item.name
    if (item.isDirectory()) names.push(...scan(dir, name + '/'))
    else if (item.isFile()) names.push(name)
    else throw Error('Unsupported file ' + name)
  }
  return names.sort()
}
function contains(dir, path, ...tokens) {
  const file = fileAt(dir, path)
  if (!existsSync(file)) return problems.push('Missing declaration ' + file)
  const body = readFileSync(file, 'utf8')
  for (const token of tokens) if (!body.includes(token)) problems.push(file + ' missing ' + token)
}
function compare(a, b) {
  if (!readFileSync(a).equals(readFileSync(b))) problems.push('Different inputs ' + a + ' / ' + b)
}
function stage(path, data, prior) {
  const before = existsSync(path) ? digest(readFileSync(path)) : null
  if (before === digest(data)) return
  if (!args.sync) return problems.push('Out of sync ' + path)
  if (before && before !== prior) return problems.push('Keep local edit ' + path)
  plan.push({ path, data, before })
}

for (const pkg of ['Android', 'Apple', 'CocoaPods', 'Expo', 'Flutter', 'HarmonyOS', 'Web']) {
  const dir = fileAt(packages, pkg)
  for (const name of scan(dir)) {
    // The HarmonyOS build writes these into the source HAR alongside the manifest.
    if (pkg === 'HarmonyOS' && ['BuildProfile.ets', 'oh-package-lock.json5'].includes(name)) continue
    const key = pkg + '/' + name
    const data = readFileSync(join(dir, name))
    files.set(key, data)
    hashes[key] = digest(data)
  }
  if (pkg === 'Android' || pkg === 'HarmonyOS') {
    const receipt = pkg + '/SHA256SUMS'
    const data = Buffer.from([...files.keys()]
      .filter(key => key.startsWith(pkg + '/') && key !== receipt)
      .map(key => hashes[key] + '  ' + key.slice(pkg.length + 1) + '\n').join(''))
    stage(fileAt(packages, receipt), data, previous.hashes?.[receipt])
    files.set(receipt, data)
    hashes[receipt] = digest(data)
  }
}
if (files.has('Apple/Package.swift')) problems.push('Apple distribution must be a local pod')
contains(packages, 'Apple/JobsMobileDB.podspec', "spec.name = 'JobsMobileDB'", "spec.module_name = 'JobsMobileDBKit'", version)
for (const [file, marker] of [
  ['CocoaPods/JobsMobileDB.podspec', 'spec.version'], ['Expo/android/build.gradle', 'version'],
  ['Expo/ios/JobsMobileDBModule.podspec', 'spec.version'], ['Flutter/pubspec.yaml', 'version:'],
  ['HarmonyOS/oh-package.json5', 'version']
]) contains(packages, file, marker, version)
contains(root, 'Core/Database.cpp', version)
compare(join(root, 'LICENSE'), join(product, 'LICENSE'))
for (const platform of ['Android', 'Apple', 'HarmonyOS']) {
  compare(join(root, 'ThirdPartyNotices.txt'), join(packages, platform, 'ThirdPartyNotices.txt'))
}
for (const [source, copy] of [
  ['Bridges/iOS/JobsMobileDB.swift', 'Apple/Core/JobsMobileDB.swift'],
  ['Bridges/iOS/JMDBConnection.h', 'Apple/Core/JMDBConnection.h'],
  ['Bridges/iOS/JMDBConnection.m', 'Apple/Core/JMDBConnection.m'],
  ['Include/jmdb.h', 'Apple/Core/jmdb.h'],
  ['Bridges/Web/Worker.mjs', 'Web/Assets/Worker.mjs'], ['Bridges/Web/Demo.mjs', 'Web/Assets/Demo.mjs']
]) compare(join(root, source), join(packages, copy))
for (const abi of ['ios-arm64', 'ios-arm64_x86_64-simulator']) {
  const core = join(packages, 'Apple/JobsMobileDB.xcframework', abi, 'libJobsMobileDB.a')
  compare(join(packages, 'Apple/Core/jmdb_demo.h'), join(dirname(core), 'Headers/jmdb_demo.h'))
  for (const dir of ['Expo/ios', 'Flutter/ios/Frameworks']) {
    compare(core, join(packages, dir, 'JobsMobileDB.xcframework', abi, 'libJobsMobileDB.a'))
  }
  compare(core, join(packages, 'CocoaPods/Frameworks/JobsMobileDBCore.xcframework', abi, 'libJobsMobileDBCore.a'))
}
for (const file of ['Demo.mjs', 'Mobile.mjs', 'Mobile.wasm', 'Worker.mjs']) {
  compare(join(packages, 'Web/Assets', file), join(packages, 'Flutter/assets/web', file))
}
const source = join(packages, 'Android/Native/Source.tar.gz')
compare(source, join(packages, 'HarmonyOS/Native/Source.tar.gz'))
const archive = execFileSync('tar', ['-tzf', source], { encoding: 'utf8' }).trim().split('\n')
for (const key of ['Core/Database.cpp', 'Core/Dispatcher.cpp', 'Include/jmdb.h', 'Demo/Demo.cpp']) {
  if (!archive.includes(key)) problems.push('Incomplete source archive ' + key)
}
for (const name of archive) {
  // The same portable native bundle is consumed by both Android and HarmonyOS.
  const template = ['Demo/README.md', 'Demo/CMakeLists.txt', 'Demo/Package.cmake'].includes(name)
  const path = template ? 'Cpp/Archive/' + name.slice('Demo/'.length) + '.in' : name.replace(/^Demo\//, 'Cpp/')
  const data = readFileSync(fileAt(name.startsWith('Demo/') ? examples : root, path))
  if (!execFileSync('tar', ['-xOzf', source, '--', name]).equals(data)) problems.push('Repack source ' + name)
}
const engine = digest(Buffer.concat(['Core/Database.cpp', 'Core/Dispatcher.cpp', 'Core/Internal.hpp',
  'Include/jmdb.h', 'Dependencies.cmake'].map(name => readFileSync(join(root, name)))))
if (previous.engine && previous.engine !== engine) {
  for (const [key, hash] of Object.entries(hashes)) {
    if (/\.(a|so|wasm)$/.test(key) && previous.hashes[key] === hash) problems.push('Rebuild core for ' + key)
  }
}
for (const key of Object.keys(previous.hashes ?? {})) {
  if (!hashes[key]) problems.push('Review removed package file ' + key)
}
const legacyBytes = {}
const legacy = {}
for (const name of ['JMDBDemoBridge.h', 'JMDBDemoBridge.m']) {
  const text = files.get('CocoaPods/Core/JMDBDemoBridge/' + name).toString()
  legacyBytes[name] = Buffer.from(text.replace('@import JobsMobileDBCore;', '@import JobsMobileDB;'))
  legacy[name] = digest(legacyBytes[name])
}
const manifest = Buffer.from(JSON.stringify({ version, engine, hashes, legacy }, null, 2) + '\n')

function mirror(host, pkg, dest, report) {
  const sums = new Map()
  for (const [key, bytes] of files) {
    if (!key.startsWith(pkg + '/')) continue
    const rest = key.slice(pkg.length + 1)
    if (pkg === 'CocoaPods' && rest === 'README.md') continue // The host has its own links.
    const name = dest + '/' + rest
    // UIKit maintains its own integration examples, scores and test runs.
    if (pkg === 'Apple' && dest === modulesDemoPod && ['README.md', '.官网/index.html', '.官网/验证记录.json'].includes(rest)) {
      const path = fileAt(host, name)
      if (!existsSync(path)) {
        problems.push('Missing UIKit documentation ' + path)
        continue
      }
      const local = readFileSync(path)
      if (rest === '.官网/验证记录.json') {
        const evidence = JSON.parse(local)
        if (evidence.package !== 'JobsMobileDB@Pods' || !Array.isArray(evidence.runs)) {
          problems.push('Invalid UIKit test record ' + path)
        }
      } else {
        contains(host, name, dest, 'Package.swift', 'JobsModules:JobsMobileDB')
      }
      sums.set(name, digest(local))
      continue
    }
    stage(fileAt(host, name), bytes, previous.hashes?.[key])
    sums.set(name, digest(bytes))
  }
  if (!report) return
  const receipt = fileAt(host, report + '/SHA256SUMS')
  const text = readFileSync(receipt, 'utf8')
  for (const line of text.trimEnd().split('\n')) {
    const match = /^([0-9a-f]{64})  (.+)$/.exec(line)
    if (!match) throw Error('Invalid SHA256SUMS in ' + host)
    const [, sum, name] = match
    if (sums.has(name)) continue
    const path = fileAt(host, name)
    if (name === report + '/Source.tar.gz') {
      stage(path, readFileSync(source), previous.hashes?.['Android/Native/Source.tar.gz'])
      sums.set(name, digest(readFileSync(source)))
    } else {
      if (!existsSync(path) || digest(readFileSync(path)) !== sum) problems.push('Local checksum mismatch ' + path)
      sums.set(name, sum)
    }
  }
  if (!sums.has(report + '/Source.tar.gz')) problems.push('Missing source checksum ' + host)
  const updated = [...sums.keys()].sort().map(key => sums.get(key) + '  ' + key + '\n').join('')
  stage(receipt, Buffer.from(updated), digest(text))
}

function swiftPod(host, target, report) {
  const standalonePackage = target === 'JobsSwiftBaseConfigDemo' && existsSync(fileAt(host, 'JobsModules'))
  const dest = standalonePackage ? modulesDemoPod : 'JobsByPods/JobsMobileDB@Pods'
  mirror(host, 'Apple', dest, report)
  contains(host, 'Podfile', 'Podfile.deps')
  const deps = readFileSync(fileAt(host, 'Podfile.deps'), 'utf8').split('\n')
    .filter(line => /^\s*pod\s+['"]JobsMobileDB['"]/.test(line))
  if (deps.length !== 1 || /:path\s*=>\s*['"]([^'"]+)['"]/.exec(deps[0])?.[1] !== dest ||
      !/:testspecs\s*=>\s*\[\s*['"]Stability['"]\s*\]/.test(deps[0])) {
    problems.push('Expected one local JobsMobileDB pod with Stability in ' + host)
  }
  contains(host, 'Podfile.lock', 'JobsMobileDB (' + version + ')', 'JobsMobileDB/Stability (' + version + ')',
    'JobsMobileDB:\n    :path: "' + dest + '"')
  const project = target + '.xcodeproj/project.pbxproj'
  contains(host, project, 'Pods_' + target + '.framework in Frameworks')
  const settings = readFileSync(fileAt(host, project), 'utf8')
  const manifest = dest + '/Package.swift'
  if (standalonePackage) {
    contains(host, manifest, '.library(name: "JobsMobileDB", targets: ["JobsMobileDBKit"])', 'JobsMobileDB.xcframework')
    if (readFileSync(fileAt(host, 'Package.swift'), 'utf8').includes('JobsMobileDB')) {
      problems.push('JobsMobileDB must remain outside JobsAllPods in ' + host)
    }
  }
  if (/productName\s*=\s*"?JobsMobileDB"?;|JobsMobileDB in Frameworks|Packages\/Apple\b|JobsBySwiftPackageManager\/JobsMobileDB\b/.test(settings) ||
      existsSync(fileAt(host, 'JobsBySwiftPackageManager/JobsMobileDB')) ||
      (!standalonePackage && existsSync(fileAt(host, manifest)))) {
    problems.push('Unexpected JobsMobileDB Swift package in ' + host)
  }
}

const harmony = 'JobsByHarmonyPackages/JobsMobileDB'
function client(dir, isExample) {
  const web = isExample ? dir : fileAt(dir, 'PC／Web端代码')
  const mobile = isExample ? dir : fileAt(dir, '移动端代码')
  const prefix = isExample ? '../../../项目代码/Packages/' : '../../../项目依赖/JobsMobileDB/项目代码/Packages/'
  swiftPod(join(mobile, isExample ? 'Apple/iOS' : 'iOS'), isExample ? 'JobsMobileDBExample' : 'JobsIM')
  contains(mobile, isExample ? 'Android/settings.gradle' : 'Android/settings.gradle.kts', prefix + 'Android')
  contains(mobile, isExample ? 'Android/app/build.gradle' : 'Android/app/build.gradle.kts', ':jobsmobiledb')
  contains(web, 'Web/package.json', '"@jobs/mobile-db": "file:' + prefix + 'Web"')
  contains(web, 'Web/package-lock.json', 'node_modules/@jobs/mobile-db', prefix + 'Web')
  contains(mobile, 'HarmonyOS/entry/oh-package.json5', 'jobs_mobile_db',
    isExample ? 'file:../../../../项目代码/Packages/HarmonyOS' : 'file:../' + harmony)
  if (isExample) {
    contains(dir, 'Apple/CocoaPods/Podfile.deps', '../../../../项目代码/Packages/CocoaPods', "pod 'JobsMobileDBExample'")
    contains(dir, 'Apple/CocoaPods/JobsMobileDBExample.podspec', "spec.dependency 'JobsMobileDB'", 'OfflineReceipt.{h,m}')
    contains(dir, 'Apple/MacOS/CMakeLists.txt', '../../../../项目代码', 'jmdb_apple')
    contains(dir, 'ReactNative/link.mjs', prefix + 'Expo/')
    contains(dir, 'HarmonyOS/build-profile.json5', prefix + 'HarmonyOS')
    contains(dir, 'Flutter/pubspec.lock', prefix + 'Flutter')
    contains(dir, 'Flutter/pubspec.yaml', 'jobs_mobile_db:', '../../../项目代码/Packages/Flutter')
    contains(dir, 'Web/Store.mjs', "from '@jobs/mobile-db'", 'db.write')
  } else {
    mirror(join(mobile, 'HarmonyOS'), 'HarmonyOS', harmony)
    contains(web, 'Web/Src/MobileDBProbe.ts', 'openDatabase', 'next.resolve')
    contains(mobile, 'iOS/JobsIM/Services/IMMobileDBProbe/IMMobileDBProbe.swift', 'JobsMobileDB')
  }
}
client(examples, true)
if (!args.product) {
  const editions = embedded
    ? [resolve(product, '../../..')]
    : ['JobsIM@1', 'JobsIM@2'].map(name => fileAt(products, 'JobsIM/' + name))
  for (const edition of editions) client(fileAt(edition, '项目代码/大前端代码'), false)
}
if (!args.local && !args.product) {
  const repo = name => join(base, 'JobsBaseConfig@Jobs' + name + 'BaseConfigDemo')
  const expected = ['JavaScript', 'Vue3', 'UniApp', 'Swift', 'SwiftUI', 'AndroidJava', 'AndroidKotlin',
    'HarmonyOSArkTS', 'HarmonyOSCangjie', 'Flutter', 'RN', 'OC'].map(repo)
  const modules = readFileSync(join(base, '.gitmodules'), 'utf8')
  const actual = [...modules.matchAll(/^\s*path\s*=\s*(.+)$/gm)].map(m => join(base, m[1].trim()))
  if (actual.length !== expected.length || !expected.every(dir => actual.includes(dir))) {
    problems.push('JobsBaseConfig membership changed. Review all hosts before syncing.')
  }
  const report = '.项目相关报告/JobsMobileDB'
  for (const name of ['JavaScript', 'Vue3', 'UniApp']) {
    mirror(repo(name), 'Web', 'Packages/JobsMobileDB', report)
    contains(repo(name), 'package.json', '"@jobs/mobile-db": "file:Packages/JobsMobileDB"')
    contains(repo(name), 'package-lock.json', 'node_modules/@jobs/mobile-db', 'Packages/JobsMobileDB')
  }
  for (const name of ['Swift', 'SwiftUI']) {
    swiftPod(repo(name), 'Jobs' + name + 'BaseConfigDemo', report)
  }
  for (const name of ['AndroidJava', 'AndroidKotlin']) {
    mirror(repo(name), 'Android', 'jobsmobiledb', report)
    contains(repo(name), 'settings.gradle', "include ':jobsmobiledb'")
    contains(repo(name), 'demos/build.gradle', "implementation project(':jobsmobiledb')")
  }
  for (const name of ['HarmonyOSArkTS', 'HarmonyOSCangjie']) {
    mirror(repo(name), 'HarmonyOS', harmony, report)
    contains(repo(name), 'entry/oh-package.json5', 'jobs_mobile_db')
  }
  mirror(repo('Flutter'), 'Flutter', 'JobsByPubs/JobsMobileDBByPub', report)
  contains(repo('Flutter'), 'pubspec.yaml', 'jobs_mobile_db:', 'JobsByPubs/JobsMobileDBByPub')
  mirror(repo('RN'), 'Expo', 'modules/jobs-mobile-db', report)
  contains(repo('RN'), 'modules/jobs-mobile-db/expo-module.config.json', 'JobsMobileDBModule')
  mirror(pods, 'CocoaPods', modulesDemoPod, report)
  contains(pods, 'Podfile.deps', "pod 'JobsMobileDB'", modulesDemoPod)
  contains(pods, 'Podfile.lock', 'JobsMobileDB:\n    :path: "./' + modulesDemoPod + '"')
  contains(pods, 'Package.swift', '.package(path: "' + modulesDemoPod + '")')

  // The legacy Objective-C target is the only consumer without a package manager.
  mirror(repo('OC'), 'Apple/JobsMobileDB.xcframework', 'Frameworks/JobsMobileDB.xcframework', report)
  contains(repo('OC'), 'JobsOCBaseConfigDemo.xcodeproj/project.pbxproj', 'JobsMobileDB.xcframework in Frameworks', 'JMDBDemoBridge.m')
  const bridge = 'JobsOCBaseConfigDemo/业务逻辑/Demo@功能列表/Demo@数据库/JobsMobileDB/JMDBDemoBridge/'
  for (const [name, bytes] of Object.entries(legacyBytes)) {
    stage(fileAt(repo('OC'), bridge + name), bytes, previous.legacy?.[name])
  }
}
stage(lock, manifest, baseline && digest(baseline))
if (problems.length) {
  console.error(problems.join('\n'))
  process.exitCode = 1
} else {
  for (const {path, data, before} of plan) {
    if ((existsSync(path) ? digest(readFileSync(path)) : null) !== before) throw Error('Changed during sync ' + path)
    mkdirSync(dirname(path), { recursive: true })
    const temp = path + '.tmp-' + process.pid
    writeFileSync(temp, data, { flag: 'wx' })
    renameSync(temp, path)
  }
  console.log('PASS', version, files.size, 'package files, examples' +
    (args.product ? '' : ', JobsIM') + (args.local || args.product ? '' : ', 13 testbeds') +
    (args.sync ? ', ' + plan.length + ' files synchronized' : ''))
}
