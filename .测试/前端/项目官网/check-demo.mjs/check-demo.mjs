import { execFileSync } from "node:child_process";
import { readFileSync, realpathSync, statSync } from "node:fs";
import { relative, sep } from "node:path";
import { fileURLToPath } from "node:url";
import { parseArgs } from "node:util";

const root = realpathSync(fileURLToPath(new URL("../../../../", import.meta.url)));
const script = "node .测试/前端/项目官网/check-demo.mjs/check-demo.mjs";
const stages = new Map([["main", "基础版"], ["standard", "标准版"], ["advanced", "进阶版"]]);
const targets = [
  "项目代码/大前端代码/",
  "项目代码/项目依赖/JobsIMKits/项目代码/",
  "项目代码/项目依赖/JobsRemoteKits/项目代码/Packages/",
];
const demoSource = /^\.官网\/Src\/demo[\w-]*\.js$/;
const shared = new Set([".官网/index.html", ".官网/space.css", ".官网/translations.js"]);
const git = (...args) => execFileSync("git", ["--no-optional-locks", "--literal-pathspecs", ...args], {
  cwd: root, encoding: "utf8", maxBuffer: 16 * 1024 * 1024,
});
const paths = (...args) => git(...args).split("\0").filter(Boolean);

function clientFile(file) {
  if (!targets.some(prefix => file.startsWith(prefix))) return false;
  if (/\/(?:Tests?|androidTest|ohosTest|测试|Scripts|Pods|ThirdParty|Vendor|node_modules|build|Dist|DerivedData|\.dart_tool)\//i.test(file)) return false;
  if (/(?:_test\.go|\.(?:test|spec)\.[jt]sx?|Tests?\.(?:swift|kt|java|ets|cs))$/i.test(file)) return false;
  return /\.(?:swift|m|mm|kt|java|ets|ts|tsx|js|jsx|mjs|cjs|css|html|cs|xaml|go|dart|plist|strings|stringsdict|xcstrings|storyboard|xib|xml|json5?|svg|png|jpg|jpeg|webp|gif|ico|ttf|woff2?)$/i.test(file)
    && !/\/(?:package-lock|tsconfig|package)\.json$/.test(file);
}

function run() {
  const { values } = parseArgs({ options: {
    base: { type: "string", default: "HEAD" }, evidence: { type: "string" }, help: { type: "boolean" },
  } });
  if (values.help) {
    console.log(script + " [--base <本轮开始前的提交>] [--evidence <本轮核对记录.md>]");
    return;
  }
  if (realpathSync(git("rev-parse", "--show-toplevel").trim()) !== root) {
    throw new Error("请先检出 JobsIM 子仓，不能使用外层工程的 Git 记录。");
  }
  const branch = git("branch", "--show-current").trim();
  const ref = branch || process.env.GITHUB_HEAD_REF || process.env.GITHUB_REF_NAME;
  const base = git("rev-parse", "--verify", "--end-of-options", values.base + "^{commit}").trim();
  console.log("JobsIM", branch || "分离 HEAD", stages.get(ref) || "请核对所属标段", "对照", base.slice(0, 12));
  const read = file => {
    const location = realpathSync(root + "/" + file);
    if (!location.startsWith(root + sep) || !statSync(location).isFile()) throw new Error("无效文件 " + file);
    return readFileSync(location, "utf8");
  };
  if (!/<section\b[^>]*\sid=["']demo["']/.test(read(".官网/index.html")) || !read(".官网/Src/demo.js").trim()) {
    throw new Error("请恢复官网 #demo 与 .官网/Src/demo.js 的可操作入口。");
  }

  // 直接比较基线与工作树，覆盖已提交、暂存及未暂存差异。关闭重命名折叠以捕获移出目录的文件。
  const diff = ["diff", "--no-ext-diff", "--no-textconv", "--no-renames", "--no-color"];
  const added = new Set(paths("ls-files", "-z", "--others", "--exclude-standard"));
  const changed = [...new Set([...paths(...diff, "--name-only", "-z", base, "--"), ...added])];
  const clients = changed.filter(clientFile);
  if (!clients.length) {
    console.log("未发现客户端源码差异。后端或依赖引起的交互变化仍须人工核对。");
    return;
  }
  console.log("待核对的客户端文件", clients.length, "\n" + clients.join("\n"));

  function hunks(file, lines = 0) {
    if (added.has(file)) return [read(file).replace(/^/gm, "+")];
    return git(...diff, "-U" + lines, base, "--", file).split(/^@@ .*?@@/m).slice(1);
  }

  function demoChanged(file) {
    if (!demoSource.test(file) && !shared.has(file)) return false;
    return hunks(file, 3).some(hunk => {
      if (shared.has(file) && !/demo|\.im-/i.test(hunk)) return false;
      // 时间、空行和独立注释不能代替交互更新。
      const content = side => hunk.split("\n").filter(line => line.startsWith(side))
        .map(line => line.slice(1).trim()).filter(line => !/^(?:\/\/|\/\*|\*|<!--)/.test(line))
        .join("").replace(/\d{4}[-/]\d\d[-/]\d\d(?:[T ]\d\d:\d\d(?::\d\d(?:\.\d+)?Z?)?)?/g, "")
        .replace(/\s+/g, "");
      return content("+") !== content("-");
    });
  }
  const updates = changed.filter(demoChanged);
  if (updates.length) {
    console.log("发现同轮演示改动", updates.join("、"), "。仍须逐端实测交互与分期差异。");
    return;
  }

  // 只接受同一基线后新增的记录。禁止复用旧理由或全局跳过。
  if (values.evidence) {
    const file = relative(root, realpathSync(root + "/" + values.evidence));
    if (!file.endsWith(".md") || !changed.includes(file)) throw new Error("请指定仓内本轮更新的核对记录。");
    const evidence = hunks(file).join("\n").split("\n").filter(line => line.startsWith("+"))
      .map(line => line.slice(1)).join("\n");
    const missing = clients.filter(path => !evidence.includes("`" + path + "`"));
    if (!missing.length && /无可见变化[：:]\s*\S.{7,}/.test(evidence) && /验证依据[：:]\s*\S.{7,}/.test(evidence)) {
      console.log("已列出全部变更文件及无可见变化依据，请人工复核", file);
      return;
    }
    throw new Error("核对记录需新增具体的“无可见变化”和“验证依据”，并用反引号逐项列出路径。缺少 " + missing.join("、"));
  }
  throw new Error("前端已有变更，未发现对应的官网三期演示改动。请同步 .官网/Src/demo*.js 或演示相关样式、入口、翻译，并执行 demo.mjs 浏览器回归。仅内部变更请按同目录 README.md 提供 --evidence。");
}

try {
  run();
} catch (error) {
  console.error("JobsIM 官网演示核对失败。", error.message);
  process.exitCode = 1;
}
