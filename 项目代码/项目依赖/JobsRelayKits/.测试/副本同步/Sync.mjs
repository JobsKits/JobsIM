// 只从本轮共同基线推断修改来源。任何两份修改不一致时整轮停下，交给维护者合并。
import {createHash, randomUUID} from 'node:crypto'
import {
  chmodSync, existsSync, lstatSync, mkdirSync, mkdtempSync, readFileSync,
  readdirSync, realpathSync, renameSync, unlinkSync, watch, writeFileSync
} from 'node:fs'
import {tmpdir} from 'node:os'
import {basename, dirname, join, relative, resolve, sep} from 'node:path'
import {fileURLToPath} from 'node:url'

const own = realpathSync(fileURLToPath(new URL('../../', import.meta.url)))
const local = new Set([
  '.git', '.github', '.agents', '.codegraph', '.jobs-markdown-toc', '.graphify-out', 'graphify-out',
  '.项目相关报告', '项目相关报告', '.发布包', 'Local', '.DS_Store', 'target', 'Build', 'build', 'Dist', 'dist',
  '.build', '.swiftpm', 'node_modules', 'Pods', 'DerivedData', '.gradle', '.hvigor', 'oh_modules',
  '.dart_tool', 'xcuserdata', '.flutter-plugins-dependencies', 'local.properties', '.idea', '.cxx',
  '.kotlin', 'ephemeral', 'Generated.xcconfig', 'flutter_export_environment.sh', '__pycache__'
])
const privateName = /^(?:\.env|\.sync-tmp-|(?:config|node|pool|controller)\.json$)|~$|\.(?:sw[opx]|pem|key|p12|pfx|log|pyc|ticket|tenant|observer|xcuserstate|(?:db|sqlite)(?:-.+)?)$/i
const digest = data => createHash('sha256').update(data).digest('hex')

function locate() {
  let root = dirname(own)
  if (basename(root) === '项目依赖') {
    root = resolve(root, '../../..')
    if (basename(root) === 'JobsIM') root = dirname(root)
  }
  const im = join(root, 'JobsIM')
  const editions = readdirSync(im).filter(name => /^JobsIM@[1-9]\d*$/.test(name)).sort()
  if (!editions.includes('JobsIM@1') || !editions.includes('JobsIM@2')) throw Error('缺少 JobsIM 已启动的工作区')
  const dirs = [join(root, 'JobsRelayKits'), ...['JobsRemote', ...editions.map(name => join('JobsIM', name))]
    .map(host => join(root, host, '项目代码', '项目依赖', 'JobsRelayKits'))]
  if (!dirs.includes(own)) throw Error('请从 JobsProds 中的 JobsRelayKits 副本运行')
  for (const dir of dirs) {
    if (!lstatSync(dir).isDirectory() || realpathSync(dir) !== dir) throw Error('副本必须是实体目录 ' + dir)
    if (dir !== dirs[0] && existsSync(join(dir, '.git'))) throw Error('内嵌副本存在独立 Git 元数据 ' + dir)
  }
  return {dirs, labels: dirs.map(dir => relative(root, dir))}
}

function inspect(path) {
  const stat = lstatSync(path, {throwIfNoEntry: false})
  if (!stat) return null
  if (!stat.isFile() || stat.nlink !== 1) throw Error('拒绝链接或特殊文件 ' + path)
  const data = readFileSync(path)
  const mode = stat.mode & 0o777
  return {data, mode, hash: (mode & 0o111 ? 'x' : '-') + digest(data)}
}

function scan(dir) {
  const files = new Map()
  function walk(folder) {
    for (const item of readdirSync(folder, {withFileTypes: true})) {
      const name = item.name
      if (local.has(name) || privateName.test(name)) continue
      if (folder === dir && ['.gitignore', '.gitattributes'].includes(name)) continue
      const file = join(folder, name)
      if (item.isDirectory()) walk(file)
      else files.set(relative(dir, file), inspect(file).hash)
    }
  }
  walk(dir)
  for (const name of ['README.md', join('项目代码', 'README.md')]) {
    if (!files.has(name)) throw Error('缺失组件入口 ' + join(dir, name))
  }
  return files
}

function compare(trees, base, labels) {
  const paths = [...new Set(trees.flatMap(tree => [...tree.keys()]))].sort()
  const changes = []
  let failed = false
  for (const name of paths) {
    const versions = trees.map(files => files.get(name))
    if (new Set(versions).size === 1) continue
    const old = base?.get(name)
    const updated = new Set(versions.filter(hash => hash !== old))
    if (!base || updated.size !== 1) {
      failed = true
      console.error(base ? '修改冲突' : '副本不一致', name)
      versions.forEach((version, i) => console.error(' ', labels[i], version ?? '缺失'))
      continue
    }
    const [next] = updated
    const source = versions.indexOf(next)
    versions.forEach((version, target) => {
      if (version === old) changes.push({name, source, target, old, next})
    })
  }
  if (failed) throw Error('请先逐文件合并，未写入任何副本')
  return changes
}

// 目标缺少目录时逐层创建。拒绝经由符号链接写出工作区。
function pathFor(root, name, create) {
  let dir = root
  for (const part of name.split(sep).slice(0, -1)) {
    dir = join(dir, part)
    if (create && !existsSync(dir)) mkdirSync(dir)
    if (!existsSync(dir)) break
    if (!lstatSync(dir).isDirectory()) throw Error('目录冲突 ' + dir)
  }
  if (realpathSync(root) !== root) throw Error('副本目录已变化')
  return join(root, name)
}

function apply(change, dirs) {
  const {name, source, target, old, next} = change
  const content = inspect(pathFor(dirs[source], name, false))
  const file = pathFor(dirs[target], name, true)
  if (content?.hash !== next || inspect(file)?.hash !== old) throw Error('文件又有新改动 ' + name)
  if (!content) {
    unlinkSync(file)
    return
  }
  const temp = join(dirname(file), '.sync-tmp-' + randomUUID())
  writeFileSync(temp, content.data, {flag: 'wx', mode: 0o600})
  try {
    chmodSync(temp, content.mode)
    if (inspect(file)?.hash !== old) throw Error('目标已改变 ' + name)
    renameSync(temp, file)
  } finally {
    if (existsSync(temp)) unlinkSync(temp)
  }
}

function snapshot(workspace, files) {
  const file = join(mkdtempSync(join(tmpdir(), 'jobsrelay-sync-')), 'baseline.json')
  writeFileSync(file, JSON.stringify({version:1, workspace, files:[...files]}), {flag:'wx', mode:0o600})
  return file
}

function synchronize(trees, base, dirs, labels, action, deletion) {
  const changes = compare(trees, base, labels)
  for (const {source,target,name,old,next} of changes) {
    console.log(!next ? '删除' : old ? '更新' : '新增', name, labels[source], '→', labels[target])
  }
  if (action === '--plan') {
    console.log('演练', changes.length, '项，未写入')
    return
  }
  if (changes.length) {
    if (!deletion && changes.some(change => !change.next)) throw Error('含删除或改名，请确认后加 --allow-delete')
    for (const change of changes) apply(change, dirs)
    trees = dirs.map(scan)
    compare(trees, null, labels)
    console.log('已同步', changes.length, '项')
  }
  if (changes.length || action !== '--watch') {
    console.log(dirs.length, '份副本一致，每份', trees[0].size, '个文件')
  }
  return trees[0]
}

// 文件事件仅触发核对。编辑器可能多次写入或先改名，等本轮保存结束再按共同基线比较。
function monitor(dirs, labels, workspace, base) {
  const watchers = []
  let timer
  function stop(error) {
    clearTimeout(timer)
    for (const watcher of watchers) watcher.close()
    console.error('同步已停止，保留上次共同基线', snapshot(workspace, base))
    console.error(error.message)
    process.exitCode = 1
  }
  function refresh() {
    try {
      if (digest(JSON.stringify(locate().dirs)) !== workspace) throw Error('工作区目录已变化')
      base = synchronize(dirs.map(scan), base, dirs, labels, '--watch', false)
    } catch (error) {
      stop(error)
    }
  }
  function changed(event, name) {
    if (name && name.split(sep).some(part => local.has(part) || privateName.test(part))) return
    clearTimeout(timer)
    timer = setTimeout(refresh, 600)
  }
  try {
    for (const dir of dirs) watchers.push(watch(dir, {recursive:true}, changed).on('error', stop))
    console.log('正在监听', dirs.length, '份副本，按 Ctrl+C 退出')
    changed()
  } catch (error) {
    stop(error)
  }
}

function run([action, path, flag, ...extra]) {
  const changing = action === '--apply'
  const withPlan = changing || action === '--plan'
  const deletion = flag === '--allow-delete'
  if (!(withPlan ? path : (!action || action === '--snapshot' || action === '--watch') && !path) ||
      (flag && !(changing && deletion)) || extra.length) {
    throw Error('用法：node Sync.mjs [--watch | --snapshot | --plan 基线 | --apply 基线 [--allow-delete]]')
  }
  const {dirs, labels} = locate()
  const trees = dirs.map(scan)
  const workspace = digest(JSON.stringify(dirs))
  let base
  if (withPlan) {
    const saved = JSON.parse(readFileSync(path, 'utf8'))
    if (saved.workspace !== workspace || saved.version !== 1 || !Array.isArray(saved.files)) {
      throw Error('基线与当前工作区不匹配')
    }
    base = new Map(saved.files)
  }
  if (action === '--snapshot' || action === '--watch') {
    compare(trees, null, labels)
    if (action === '--snapshot') return console.log(snapshot(workspace, trees[0]))
    return monitor(dirs, labels, workspace, trees[0])
  }
  synchronize(trees, base, dirs, labels, action, deletion)
}

try {
  run(process.argv.slice(2))
} catch (error) {
  console.error(error.message)
  process.exitCode = 1
}
