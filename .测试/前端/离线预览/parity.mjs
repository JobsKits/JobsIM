import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { existsSync, readFileSync, realpathSync } from "node:fs";
import { relative, resolve, sep } from "node:path";
import { fileURLToPath } from "node:url";
import { parseArgs } from "node:util";

const root = realpathSync(fileURLToPath(new URL("../../../", import.meta.url)));
const clients = "项目代码/大前端代码/";
const kits = "项目代码/项目依赖/JobsIMKits/项目代码/";
const pages = ["index", "全端预览", "移动端", "电脑端", "命令行", "Web端", "管理端", "内部日志平台", "搜索与收藏", "登录注册"];
const git = (...args) => execFileSync("git", ["--no-optional-locks", "--literal-pathspecs", ...args], {
  cwd: root, maxBuffer: 32 * 1024 * 1024,
});
const paths = (...args) => git(...args).toString().split("\0").filter(Boolean);
const hash = input => createHash("sha256").update(input).digest("hex");

function read(file) {
  const path = resolve(root, file);
  if (!existsSync(path)) return null;
  if (!realpathSync(path).startsWith(root + sep)) throw new Error("文件越出当前工作区 " + file);
  return readFileSync(path);
}

// 只匹配实际界面、翻译和交互资源。按端判断，不能拿管理端改动代替聊天端。
function client(file) {
  if (file.startsWith(kits)) {
    const path = file.slice(kits.length);
    if (/^Web\/.+\.js$/.test(path)) return ["web"];
    if (/Chat.*(?:Panel|View)|chat_panels|\/strings\.xml$|^RN\/index\.tsx$|^Flutter\/.+\.dart$/i.test(path)) return ["mobile"];
  }
  if (!file.startsWith(clients)) return;
  const path = file.slice(clients.length)
    .replace(/^(?:移动端代码|PC／Web端代码)\//, "")
    .replace(/^CLI端代码\//, "CLI/");
  if (/^Web\/(?:Src\/|Public\/|index\.html)/.test(path)) {
    if (/\/(?:Admin|ProductionAdmin|SupportLog)/.test(path)) return ["admin"];
    if (/\.(?:tsx?|jsx?|css|html?|svg|png|webp|woff2?|ttf|json)$/i.test(path)
      && !/(?:Protocol|Store|Engine|Archive|Actions|Cleanup|api|storage|types|env\.d)\.ts$/.test(path)) return ["web"];
  }
  if (/^CLI\/cmd\/jobsim\/.*\.(?:go|html|js|tsv)$/.test(path)
    && !/\/(?:auth_vault|credentials|store|local)|_(?:store|engine|protocol|cleanup)\.go$/.test(path)) return ["cli"];
  if (/^MacOS\/Sources\/(?:Desktop|Resources)\//.test(path)
    || /^WindowsOS\/(?:App\.xaml|MainWindow|.*Words\.cs|Appearance\.cs|FlightMark|Calling|JobsIM\.ico)/.test(path)) return ["desktop"];
  if (/^iOS\/JobsIM\/(?:UI|Resource|App)\//.test(path)
    || /^Android\/(?:app|jobsmediagrid)\/src\/main\//.test(path)
    || /^HarmonyOS\/(?:AppScope\/|entry\/src\/main\/|JobsByHarmonyPackages\/jobs_media_)/.test(path)
    || /^Flutter\/.+\.dart$/.test(path)) {
    if (!/(?:Api|Store|Engine|Protocol|Model|Service|Models|Files|Coordinator|Transport|LiveSync|StorageBudget)\.\w+$/.test(path)) return ["mobile"];
  }
}

function preview(file) {
  if (file === ".UI/Src/preview.css" || file === ".官网/space.css") return ["mobile", "desktop", "web", "cli", "admin"];
  if (/^\.UI\/Src\//.test(file)) {
    const path = file.slice(".UI/Src/".length);
    if (/^(?:preview\.(?:html|js)|frame\.js|(?:admin|lookup)-build\.mjs)$|(?:^|[-/])(?:fixtures?|mock|sample-data)[./-]/i.test(path)) return;
    if (/^admin/i.test(path)) return ["admin"];
    if (/^(?:lookup|web)/i.test(path)) return ["web"];
    if (/^(?:phone|mobile)/i.test(path)) return ["mobile"];
    if (/^(?:pc|desktop)/i.test(path)) return ["desktop"];
    if (/^(?:cli|terminal)/i.test(path)) return ["cli"];
    return ["mobile", "desktop", "web", "cli"];
  }
  if (file === ".官网/Src/AuthBackground.jpg") return ["mobile", "desktop"];
  if (!/^\.官网\/Src\/demo[-\w]*\.js$/.test(file)) return;
  if (/demo-scene\.js$/.test(file)) return;
  if (/demo-discover\.js$/.test(file)) return ["admin"];
  if (/demo-(?:profile|parking|group)\.js$/.test(file)) return ["mobile"];
  if (/demo-auth\.js$/.test(file)) return ["mobile", "desktop"];
  if (/demo-(?:media|timeline)\.js$/.test(file)) return ["mobile", "desktop", "web"];
  return ["mobile", "desktop", "web", "cli"];
}

function classify(file) {
  if (/\/(?:Tests?|androidTest|ohosTest|\.?测试|Scripts|Pods|Vendor|ThirdParty|node_modules|build|dist|DerivedData|\.dart_tool|\.官网|官网|Generated)\//i.test(file)
    || /(?:\.md|\.test\.\w+|\.spec\.\w+|_test\.go|Tests?\.\w+|\.generated\.\w+|\.map|\.lock|\.txt|\.pdf)$/i.test(file)) return;
  if (file === ".UI/Logo.svg" || /^\.UI\/(?:admin|lookup|preview)\.(?:js|css)$/.test(file)) return { side: "bundle" };
  const live = client(file);
  if (live) return { side: "client", targets: live };
  const offline = preview(file);
  if (offline) return { side: "preview", targets: offline };
}

// 预览框架和消息界面共用样式表。导航、设备外框等规则不算客户端改动。
function styleTargets(selector) {
  if (!/\.im-(?!demo\b)|\[data-(?:media-kind|message|timeline)/.test(selector)) return;
  if (/\.im-work.*\.im-terminal.*\.im-discover/.test(selector)) return "desktop,web,cli,admin";
  if (/\[data-end=["']?phone|\.im-(?:island|tabs|profile|park|group|read-menu|chat-sheet)/.test(selector)) return "mobile";
  if (/\.im-(?:cli-|terminal|output)/.test(selector)) return "cli";
  if (/\.im-(?:discover|log-)/.test(selector)) return "admin";
  if (/\.im-(?:call|panel|pages|range)\b/.test(selector)) return "web";
  if (/\.im-filter|\[data-channel=["']?(?:macos|windowsos)/.test(selector)) return "desktop";
  if (/\[data-end=["']?desk|\.im-(?:rail|pane|work|brand)\b/.test(selector)) return "desktop,web";
  if (/\.im-auth/.test(selector)) return "mobile,desktop";
  return "mobile,desktop,web";
}

function normalize(text) {
  return text.split(/\r?\n/).map(line => line.trim())
    .filter(line => !/^(?:\/\/|\/\*|\*(?: |\/)|<!--)/.test(line))
    .join("").replace(/\d{4}[-/]\d\d[-/]\d\d(?:[T ]\d\d:\d\d(?::\d\d(?:\.\d+)?Z?)?)?/g, "");
}

function signatures(file, content) {
  if (!content) return {};
  if (content.includes(0)) return { all: hash(content) };
  const text = content.toString();
  const groups = new Map();
  function add(key, ...values) {
    if (!groups.has(key)) groups.set(key, []);
    groups.get(key).push(...values);
  }
  if (file === ".UI/Src/preview.css" || file === ".官网/space.css") {
    const stack = [];
    // 保留 @media 条件，这样只改聊天页的窄屏断点也会命中。
    for (const [, value, brace] of text.replace(/\/\*[\s\S]*?\*\//g, "").matchAll(/([^{}]*)([{}])/g)) {
      if (brace === "{") {
        stack.push(value.trim());
      } else {
        const selector = stack.pop();
        const key = styleTargets(selector);
        if (key) add(key, ...stack, selector, normalize(value));
      }
    }
  } else if (file === ".官网/Src/demo.js") {
    // mountDemo 中的专用界面分别核对，公共状态与事件仍按共享逻辑处理。
    const shared = text.replace(/^  function (\w+)\([^\n]*\) \{.*?^  \}$/gms, (body, name) => {
      let key;
      if (/^(?:phoneScreen|directory|clearPhoneChat|removeGroup|callScreen|changeCall|showParking|renderParking)$/.test(name)) key = "mobile";
      if (/^(?:prompt|cliGuide|openCLIChat|cliPicker|cliAccount|terminal|printLine|command|recallCommand)$/.test(name)) key = "cli";
      if (/^(?:selector|equipment|favorites)$/.test(name)) key = "web";
      if (name === "webScreen") key = "desktop,web";
      if (!key) return body;
      add(key, normalize(body));
      return "";
    });
    const code = normalize(shared);
    if (code) add("all", code);
  } else {
    const code = normalize(text);
    if (code) add("all", code);
  }
  return Object.fromEntries(Array.from(groups, ([key, parts]) => [key, hash(JSON.stringify(parts))]));
}

// 只认本次新增的依据。同一份记录中必须能定位每个没有配对的文件。
function evidenceLines(content) {
  return (content?.toString() || "").split(/\r?\n/).map(line => line.trim())
    .filter(line => /无可见变化|验证依据|项目代码\/|\.UI\/Src\/|\.官网\//.test(line));
}

function checkBuild() {
  const output = execFileSync(process.execPath, [".UI/build.mjs", "--check"], {
    cwd: root, env: { ...process.env, JOBSIM_UI_INPUTS: "1" }, encoding: "utf8", stdio: ["ignore", "pipe", "inherit"],
  });
  for (const page of pages) {
    if (!read(".UI/" + page + ".html")?.length) throw new Error("缺少入口 " + page + ".html");
  }
  const standard = existsSync(resolve(root, clients + "PC／Web端代码/Web/Src/AdminMembership.tsx"));
  if (standard !== Boolean(read(".UI/通话设备.html")?.length)) throw new Error("通话设备.html 只应在标准版提供。");
  const metadata = output.split("\n").find(line => line.startsWith("JOBSIM_UI_INPUTS="));
  if (!metadata) throw new Error(".UI/build.mjs --check 未返回实际复用的前端模块清单。");
  return JSON.parse(metadata.slice("JOBSIM_UI_INPUTS=".length));
}

function run() {
  const { values } = parseArgs({ options: {
    base: { type: "string" }, evidence: { type: "string" }, snapshot: { type: "boolean" },
    since: { type: "string" }, help: { type: "boolean" },
  } });
  if (values.help) {
    console.log("node .测试/前端/离线预览/parity.mjs [--base <开始前提交> | --since <开工快照.json>] [--evidence <仓内记录.md>]\n已有改动时开工前运行同一命令加 --snapshot > <临时快照.json>。");
    return;
  }
  if (realpathSync(git("rev-parse", "--show-toplevel").toString().trim()) !== root) throw new Error("请在独立 JobsIM 子仓中检查。");
  if (values.since && (values.base || values.snapshot)) throw new Error("--since 与 --base、--snapshot 不能同时使用。");
  const before = values.since && JSON.parse(readFileSync(values.since, "utf8"));
  if (values.since && (!before?.files || !before.notes || !before.base)) throw new Error("开工快照格式不正确。");
  const base = git("rev-parse", "--verify", "--end-of-options", (before?.base ?? values.base ?? "HEAD") + "^{commit}").toString().trim();
  const tree = new Set(paths("ls-tree", "-rz", "--name-only", base));
  const changed = new Set([
    ...paths("diff", "--no-ext-diff", "--no-textconv", "--no-renames", "--name-only", "-z", base, "--"),
    ...paths("ls-files", "--others", "--exclude-standard", "-z"),
  ]);
  const dirty = Array.from(changed).filter(classify);
  // 工作树已有未提交的双端修改时，只比较开工后新增、撤销、继续修改的部分。
  if (values.snapshot) {
    const files = Object.fromEntries(dirty.map(file => [file, signatures(file, read(file))]));
    const notes = Object.fromEntries(Array.from(changed).filter(file => file.endsWith(".md"))
      .map(file => [file, evidenceLines(read(file)).map(hash)]));
    console.log(JSON.stringify({ base, files, notes, installed: existsSync(resolve(root, ".UI/index.html")) }));
    return;
  }
  const inputs = checkBuild();
  const old = file => tree.has(file) ? git("show", base + ":" + file) : null;
  const modifications = [];
  for (const file of new Set([...dirty, ...Object.keys(before?.files ?? {})])) {
    const item = classify(file);
    if (!item) continue;
    const previous = before && Object.hasOwn(before.files, file) ? before.files[file] : signatures(file, old(file));
    const current = signatures(file, read(file));
    for (const group of new Set([...Object.keys(previous), ...Object.keys(current)])) {
      if (previous[group] !== current[group]) {
        modifications.push({ file, side: item.side, targets: group === "all" ? item.targets : group.split(",") });
      }
    }
  }

  const first = !(before?.installed ?? tree.has(".UI/index.html"));
  const product = modifications.filter(item => item.side === "client");
  const prototype = modifications.filter(item => item.side === "preview");
  const bundles = modifications.filter(item => item.side === "bundle");
  // Web 标志和 iOS 个人中心翻译经直接复制或 define 读入，不在 esbuild 模块图里。
  const reused = item => bundles.some(bundle => {
    if (bundle.file === ".UI/Logo.svg") return item.file === clients + "PC／Web端代码/Web/Public/Logo.svg";
    if (bundle.file === ".UI/preview.js" && /\/iOS\/JobsIM\/Resource\/[^/]+\.lproj\/Localizable\.strings$/.test(item.file)) return true;
    return inputs[bundle.file.slice(".UI/".length)]?.includes(item.file);
  });
  const pairs = (item, other) => other.some(candidate => candidate.targets.some(target => item.targets.includes(target)));
  const missing = [
    ...product.filter(item => !reused(item) && !pairs(item, prototype)),
    ...prototype.filter(item => !first && !pairs(item, product)),
  ];
  console.log("对照", base.slice(0, 12), before ? "与开工快照" : "", first ? "首次接入预览" : "双向检查",
    "正式前端", product.length, "预览源码", new Set(prototype.map(item => item.file)).size, "同源打包", product.filter(reused).length);
  if (missing.length) {
    for (const item of missing) console.error(item.side === "client" ? "缺离线预览" : "缺正式前端", item.targets.join("/"), item.file);
    const file = values.evidence && relative(root, resolve(root, values.evidence)).split(sep).join("/");
    if (!file?.endsWith(".md") || !changed.has(file)) throw new Error("请按端同步并重建。无可见变化时用 --evidence 指定仓内本轮新增的核对依据。");
    const prior = new Set(before?.notes[file] ?? evidenceLines(old(file)).map(hash));
    const lines = evidenceLines(read(file)).filter(line => !prior.has(hash(line)));
    if (!lines.some(line => /无可见变化[：:]\s*\S.{7,}/.test(line))
      || !lines.some(line => /验证依据[：:]\s*\S.{7,}/.test(line))
      || missing.some(item => !lines.some(line => line.includes("\x60" + item.file + "\x60")))) {
      throw new Error("记录须新增无可见变化、验证依据及每个未配对文件的完整相对路径（用反引号标出）。");
    }
    console.log("请人工复核无可见变化依据", file);
  }
  console.log("离线成品与源码变更核对通过。仍须逐端实测界面和业务行为。");
}

try {
  run();
} catch (error) {
  console.error("JobsIM 离线预览核对失败。", error.message);
  process.exitCode = 1;
}
