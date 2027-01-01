import {execFileSync} from 'node:child_process'
import {cpSync, mkdtempSync, rmSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {fileURLToPath} from 'node:url'

if (process.platform !== 'darwin') throw Error('请在有 Xcode 和 CocoaPods 的 Mac 上运行')
const root = fileURLToPath(new URL('../', import.meta.url))
const work = mkdtempSync(join(tmpdir(), 'JobsRemoteKits Pods '))
const example = '.测试/接入验证/Apple/CocoaPods'
const sdk = '项目代码/Packages/Apple'
const cwd = join(work, example)
const run = (tool, args) => execFileSync(tool, args, {
  cwd, stdio: 'inherit', timeout: 300_000, env: {...process.env, COCOAPODS_DISABLE_STATS: 'true'}
})

// 空的 Pod 目标也可能构建成功，必须让宿主链接并实际调用两个模块。
function build(platform, sdkName, target) {
  const products = join(work, sdkName)
  const config = platform === 'macOS' ? 'Debug' : 'Debug-' + sdkName
  const path = join(products, config)
  const core = join(path, 'XCFrameworkIntermediates/JobsRemoteKits')
  const output = join(path, 'ConsentDemo')
  const destination = {macosx: "macOS", iphonesimulator: "iOS Simulator", iphoneos: "iOS"}[sdkName]
  run('xcodebuild', ['-quiet', '-project', 'Pods/Pods.xcodeproj',
    '-destination', 'generic/platform=' + destination,
    '-scheme', 'JobsRemoteKitsExample-' + platform, '-sdk', sdkName, '-configuration', 'Debug',
    '-derivedDataPath', join(work, 'DerivedData', sdkName), 'SYMROOT=' + products,
    'CODE_SIGNING_ALLOWED=NO', 'ARCHS=' + target.split('-')[0], 'ONLY_ACTIVE_ARCH=NO', 'build'])
  run('xcrun', ['--sdk', sdkName, 'swiftc', '-target', target, 'main.swift', '../iOS/Consent.swift',
    '-F', join(path, 'JobsRemoteKits-' + platform), '-F', join(path, 'JobsRemoteKitsExample-' + platform),
    '-I', join(core, 'Headers'), '-L', core, '-lCJobsRemoteKits', '-o', output])
  console.log('链接通过', target)
  if (platform === 'macOS') run(output, [])
}

try {
  for (const file of ['Podfile', 'Podfile.lock', 'JobsRemoteKitsExample.podspec',
    'CoordinateExample.swift', 'main.swift', '../iOS/Consent.swift']) {
    cpSync(join(root, example, file), join(cwd, file))
  }
  for (const file of ['JobsRemoteKits.podspec', 'Sources', 'CJobsRemoteKits.xcframework']) {
    cpSync(join(root, sdk, file), join(work, sdk, file), {recursive: true})
  }
  run('pod', ['install', '--no-repo-update', '--deployment'])
  build('macOS', 'macosx', (process.arch === 'arm64' ? 'arm64' : 'x86_64') + '-apple-macosx12.0')
  build('iOS', 'iphonesimulator', 'arm64-apple-ios15.0-simulator')
  build('iOS', 'iphoneos', 'arm64-apple-ios15.0')
} finally {
  rmSync(work, {recursive: true, force: true})
}
