// 交付文件只用相对路径。维护时从当前期工作树重建，不依赖分支名或启动目录。
import { readFileSync, writeFileSync, existsSync } from "node:fs";
import { basename, dirname, join, relative, resolve, sep } from "node:path";
import { fileURLToPath } from "node:url";
import { createRequire } from "node:module";
import { parseArgs } from "node:util";
import { demoInputs, logPreview } from "../.官网/demo-inputs.mjs";
import { translations } from "../.官网/translations.js";
import { adminPlugin } from "./Src/admin-build.mjs";
import { lookupPlugin } from "./Src/lookup-build.mjs";

const { values: {check} } = parseArgs({options:{check:{type:"boolean"}}});
const ui = dirname(fileURLToPath(import.meta.url));
const root = dirname(ui);
const site = join(root, ".官网");
const web = join(root, "项目代码/大前端代码/PC／Web端代码/Web");
const requireSite = createRequire(join(site, "package.json"));
const { build } = requireSite("esbuild");
const { load } = requireSite("cheerio");
const read = file => readFileSync(file, "utf8");
const standard = existsSync(join(web, "Src/AdminMembership.tsx"));
for (const component of ["LookupMembership", "VideoCallDevices"]) {
  if (existsSync(join(web, "Src", component + ".tsx")) !== standard) {
    throw new Error("Web 分期组件不完整，请核对管理端、分页及通话。");
  }
}
const phase = standard ? "standard" : "basic";
const $ = load(read(join(site, "index.html")));
const labels = ["basic","standard","admin","nav","theme","light","dark","system","language"];
const chrome = Object.fromEntries(Object.entries(translations).map(([lang, copy]) =>
  [lang, Object.fromEntries(labels.map(key => [key, copy[key]]))]));
const outputs = new Map();
const inputs = {};
const files = {
  index: "all", 全端预览: "all", 移动端: "phone", 电脑端: "pc", Web端: "web",
  命令行: "cli", 管理端: "admin", 内部日志平台: "logs", 搜索与收藏: "lookup", 登录注册: "login",
};
if (standard) files.通话设备 = "devices";
const policy = "default-src 'none'; script-src 'self' file:; style-src 'self' file: 'unsafe-inline'; " +
  "img-src 'self' file: data: blob:; font-src data:; media-src blob:; frame-src 'self' file:; " +
  "connect-src 'none'; form-action 'none'; base-uri 'none'; object-src 'none'";
function html(title, name, content, route = "") {
  return `<!doctype html>
<html lang="zh-CN" data-theme="light" data-phase="${phase}" data-start="${route}">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
  <meta http-equiv="Content-Security-Policy" content="${policy}">
  <title>JobsIM · ${chrome["zh-CN"][phase]} · ${title}</title>
  <link rel="icon" href="./Logo.svg">
  <link rel="stylesheet" href="./${name}.css">
  <script defer src="./${name}.js"></script>
</head>
<body>
${content}
</body>
</html>
`;
}
const template = read(join(ui, "Src/preview.html")).replace("<!-- live -->", $.html($("#demo .demo-live")));
for (const [name, route] of Object.entries(files)) {
  outputs.set(name + ".html", html(name === "index" ? "全端预览" : name, "preview", template, route));
}
for (const name of ["admin","lookup"]) {
  outputs.set(name + ".html", html(name, name, `<div id="${name}-root"></div>`));
}
outputs.set("Logo.svg", read(join(web,"Public/Logo.svg")));
const notices = ["lucide","lucide-react","react","react-dom","scheduler"].map(pkg =>
  pkg+"\n"+read(join(pkg==="lucide" ? site : web, "node_modules",pkg,"LICENSE")));
notices.push("Source Sans 3\n"+read(join(web,"Public/Fonts/OFL.txt")), "AuthBackground.jpg · James Wheeler · CC0");
outputs.set("NOTICES.txt", notices.join("\n\n"));

const options = {
  absWorkingDir:ui, bundle:true, minify:true, target:"es2022", format:"iife", charset:"utf8",
  write:false, metafile:true, legalComments:"inline", nodePaths:[join(web,"node_modules"),join(site,"node_modules")],
};
async function pack(config) {
  const {outputFiles,metafile} = await build({...options, ...config});
  for (const [file, info] of Object.entries(metafile.outputs)) {
    const modules = Object.keys(info.inputs).map(path => relative(root, resolve(ui, path)).split(sep).join("/"));
    if (modules.some(path => /\/Web\/Src\/(api|AuthSession|storage|LiveSync)\.ts$/.test(path))) {
      throw new Error("离线包包含真实网络或存储模块 " + file);
    }
    inputs[basename(file)] = modules.filter(path => path.startsWith("项目代码/大前端代码/"));
  }
  for (const file of outputFiles) outputs.set(basename(file.path), file.contents);
}
await pack({
  entryPoints:["Src/preview.js"], outfile:"preview.js", jsx:"automatic", plugins:[logPreview(site, web)],
  define:{"process.env.NODE_ENV":'"production"', ...demoInputs(site,web,$), JOBSIM_PREVIEW_LABELS:JSON.stringify(chrome)},
});
const siteStyle = read(join(site, "space.css"));
const start = siteStyle.indexOf(".im-demo {");
if (start < 0) throw new Error("请核对官网互动样式入口");
await pack({
  outfile:"preview.css", loader:{".svg":"dataurl"},
  stdin:{resolveDir:site, loader:"css", contents:siteStyle.slice(start)+"\n"+read(join(ui,"Src/preview.css"))},
});
for (const [name, plugin] of Object.entries({admin:adminPlugin,lookup:lookupPlugin})) {
  await pack({
    stdin:{resolveDir:ui, contents:`import "./Src/frame.js"; import "./Src/${name}.tsx";`},
    outfile:name+".js", jsx:"automatic", plugins:[plugin], define:{"process.env.NODE_ENV":'"production"'},
  });
}

const stale = [];
for (const [file, bytes] of outputs) {
  const path = join(ui,file);
  if (existsSync(path) && readFileSync(path).equals(Buffer.from(bytes))) continue;
  if (check) stale.push(file);
  else writeFileSync(path,bytes);
}
if (stale.length) throw new Error("预览成品缺失或未同步，请在本期执行 node .UI/build.mjs 后复验\n"+stale.join("\n"));
if (process.env.JOBSIM_UI_INPUTS === "1") console.log("JOBSIM_UI_INPUTS="+JSON.stringify(inputs));
console.log("JobsIM", chrome["zh-CN"][phase], check ? "核对通过" : "已生成", outputs.size, "个文件");
