import { readFileSync, writeFileSync, mkdirSync, copyFileSync, readdirSync, lstatSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { createRequire } from "node:module";
import { componentSites } from "./component-sites.mjs";
import { dirname, join } from "node:path";
import { build } from "esbuild";
import { load } from "cheerio";


const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, "..");

const web = join(root, "代码/项目代码/项目代码/Web");
const pages = process.argv.includes("--pages");
const dist = pages ? join(root, "Build/Pages") : here;
const read = path => readFileSync(path, "utf8");

const output = (name, data) => writeFileSync(join(dist, name), data);
const requireWeb = createRequire(join(web, "package.json"));
const assets = ["style.css", "space.css", "earth.js", "Layers.svg", "Stars.svg", "page-jump.css",
  "page-jump.js", "diagram-viewport.js", "Globe.svg"];
const publicFiles = new Set([...assets, "index.html", "website.js", "NOTICES.txt", "Logo.svg", "mermaid.min.js"]);
let componentFiles;
const folders = new Set();
if (pages) {
  await import("../代码/项目依赖/JobsMobileDB/官网/build.mjs");
  componentFiles = componentSites(root, file => {
    const source = join(root, "代码/项目依赖/JobsMobileDB/Build/WebsiteAssets", file);
    if (!lstatSync(source).isFile()) throw new Error("Invalid component asset: " + source);
    return readFileSync(source);
  });
  for (const name of componentFiles.keys()) {
    folders.add(name.split("/")[0]);
    folders.add(dirname(name));
    publicFiles.add(name);
  }
}
mkdirSync(dist, { recursive: true });
function checkPublicDirectory(prefix = "") {
  const directory = join(dist, prefix);
  if (!lstatSync(directory).isDirectory()) throw new Error("Invalid Pages output directory");
  for (const leaf of readdirSync(directory)) {
    const name = prefix + leaf;
    const file = lstatSync(join(dist, name));
    if (file.isDirectory() && folders.has(name)) {
      checkPublicDirectory(name + "/");
      continue;
    }
    if (!publicFiles.has(name) || !file.isFile() || file.nlink !== 1) {
      throw new Error("Unexpected file in Pages output: " + name);
    }
  }
}
if (pages) checkPublicDirectory();

// Build from the same Markdown sections as the Web gateway, including unpublished edits.
function diagramsIn(file, id) {
  const section = read(join(root, file)).split(`id="${id}">`)[1]?.split(/^#{1,6} /m)[0] ?? "";
  return [...section.matchAll(/^```mermaid[ \t]*\r?\n([\s\S]*?)\r?\n```[ \t]*$/gm)].map(match => match[1]);
}

const $ = load(read(join(here,"index.html")));
// Check every heading in reading order, including the four feature cards.
const headings = $("main > section[aria-label], main h2").toArray();
const menu = $("#main-sections a").slice(1).toArray();
if (headings.length !== menu.length) throw new Error("Navigation and section counts differ");
for (const [i, node] of headings.entries()) {
  const title = $(node);
  const id = title.closest("article[id],section[id]").attr("id") ?? title.attr("id");
  const text = title.attr("aria-label") ?? title.text().trim();
  const key = title.attr("data-i18n-aria") ?? title.attr("data-i18n") ?? title.find("[data-i18n]").attr("data-i18n");
  const link = $(menu[i]);
  if (!id || $("#" + id).length !== 1 || link.attr("href") !== "#" + id ||
      link.text() !== text || link.attr("data-i18n") !== key) {
    throw new Error("Navigation mismatch at " + text);
  }
}
const diagrams = {};
for (const [id, selector] of [["deployment", "#deployment-system"], ["architecture", "#architecture-topic"]]) {
  const values = $(selector + " option").map((_, el) => el.attribs.value).get();
  const graphs = id === "deployment"
    ? values.map(os => diagramsIn(`部署/${os}/README.md`, "deployment-flow")[0])
    : diagramsIn("README.md", "flows");
  if (graphs.length !== values.length || graphs.some(graph => !/^(flowchart |stateDiagram-v2)/.test(graph))) {
    throw new Error("Missing diagram for " + id);
  }
  diagrams[id] = Object.fromEntries(values.map((key, i) => [key, graphs[i]]));
}

const legal = ["three", "topojson-client", "world-atlas", "lucide"].map(pkg =>
  pkg + "\n" + read(join(here, "node_modules", pkg, "LICENSE"))).join("\n\n");
const options = { absWorkingDir: here, target: "es2022", format: "iife", bundle: true, minify: true };
await build({
  ...options, entryPoints: ["Src/earth.js"], outfile: pages ? join(dist, "earth.js") : "earth.js",
  banner: { js: "/*!\n" + legal.replaceAll("*/", "* /") + "\n*/" },
});

// The gateway serves ES modules. A file preview needs a classic script and embedded diagram data.
await build({
  ...options, outfile: join(dist, pages ? "website.js" : "offline.js"),
  stdin: {
    resolveDir: here,
    contents: pages ? 'import "./website.js";' :
      'import "../代码/项目依赖/JobsIMKits/代码/项目代码/Web/JobsIMHostChat.js"; import "./website.js";',
  },
  banner: { js: "window.JobsIMPreviewCharts = " + JSON.stringify(diagrams) + ";" },
});
copyFileSync(join(web, "Public/Logo.svg"),join(dist,"Logo.svg"));
const mermaid = requireWeb.resolve("mermaid/dist/mermaid.min.js");
copyFileSync(mermaid, join(dist,"mermaid.min.js"));
output("NOTICES.txt", [legal,...["LICENSE","THIRD_PARTY_NOTICES"].map(file =>
  read(join(dirname(mermaid),"..",file)))].join("\n\n"));
// 离线构建只写依赖。发布时从唯一首页提取公开内容，去掉自托管入口。
if (pages) {
  for (const name of assets) {
    if (name !== "earth.js") copyFileSync(join(here, name), join(dist, name));
  }
  $('.hero-entries, .hero-qr-preview, [data-website-contact]').remove();
  output("index.html", $.html().replace('"./offline.js"', '"./website.js"'));
  for (const folder of folders) mkdirSync(join(dist, folder), { recursive: true });
  for (const [target, data] of componentFiles) output(target, data);
  checkPublicDirectory();
  for (const name of publicFiles) {
    if (!lstatSync(join(dist, name)).size) throw new Error("Empty Pages asset: " + name);
  }
  const html = load(read(join(dist, "index.html")));
  if (html('[src^="/"], [href^="/"], .hero-entries, [data-website-contact]').length ||
      html("#products .product-platforms a").length !== 7 || html(".desktop-badges li").length !== 2) {
    throw new Error("Invalid Pages markup or origin-dependent assets");
  }
  for (const node of html("[src], [href]").toArray()) {
    const url = node.attribs.src ?? node.attribs.href;
    if (url.startsWith("./") && !publicFiles.has(url.slice(2))) throw new Error("Unknown Pages asset: " + url);
  }
  const home = "https://jobskits.github.io/JobsIM/";
  for (const name of ["JobsIMKits", "JobsMobileDB"]) {
    const url = home + name + "/";
    const site = load(read(join(dist, name, "index.html")));
    if (html('.product-tools a[href="' + url + '"]').length !== 1 ||
        html('h2 a[href="' + url + '"]').length !== 1 || !site('a[href="' + home + '"]').length) {
      throw new Error("Missing website link: " + name);
    }
    for (const el of site("[src], [href]").toArray()) {
      const target = new URL(el.attribs.src ?? el.attribs.href, url);
      if (target.href.startsWith(url) && target.pathname !== new URL(url).pathname &&
          !publicFiles.has(target.href.slice(home.length))) throw new Error("Unknown site asset: " + target.href);
    }
  }
  console.log("Verified " + publicFiles.size + " static files for GitHub Pages.");
}
