import { readFileSync, writeFileSync, mkdirSync, copyFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { createRequire } from "node:module";
import { dirname, join } from "node:path";
import { build } from "esbuild";
import { load } from "cheerio";


const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, "../..");

const web = join(root, "代码/项目代码/项目代码/Web");
const dist = join(here, "Dist");
const read = path => readFileSync(path, "utf8");

const output = (name, data) => writeFileSync(join(dist, name), data);
const requireWeb = createRequire(join(web, "package.json"));
mkdirSync(dist, { recursive: true });

// Build from the same Markdown sections as the Web gateway, including unpublished edits.
function diagramsIn(file, id) {
  const section = read(join(root, file)).split(`id="${id}">`)[1]?.split(/^#{1,6} /m)[0] ?? "";
  return [...section.matchAll(/^```mermaid[ \t]*\r?\n([\s\S]*?)\r?\n```[ \t]*$/gm)].map(match => match[1]);
}

const $ = load(read(join(here,"index.html")));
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
  ...options, entryPoints: ["Src/earth.js"], outfile: "earth.js",
  banner: { js: "/*!\n" + legal.replaceAll("*/", "* /") + "\n*/" },
});

// The gateway serves ES modules. A file preview needs a classic script and embedded diagram data.
await build({
  ...options, entryPoints: ["website.js"], outfile: "Dist/website.js",
  banner: { js: "window.JobsIMPreviewCharts = " + JSON.stringify(diagrams) + ";" },
});
for (const name of ["style.css","space.css","earth.js","Layers.svg","Stars.svg","page-jump.css","page-jump.js",
  "diagram-viewport.js","Globe.svg"]) {
  copyFileSync(join(here,name),join(dist,name));
}
copyFileSync(join(web, "Public/Logo.svg"),join(dist,"Logo.svg"));
copyFileSync(join(root, "JobsIMKits/Web/JobsIMHostChat.js"),join(dist,"JobsIMHostChat.js"));
const mermaid = requireWeb.resolve("mermaid/dist/mermaid.min.js");
copyFileSync(mermaid, join(dist,"mermaid.min.js"));
output("NOTICES.txt", [legal,...["LICENSE","THIRD_PARTY_NOTICES"].map(file =>
  read(join(dirname(mermaid),"..",file)))].join("\n\n"));
output("index.html", read(join(here, "index.html"))
  .replaceAll('"/Logo.svg"', '"./Logo.svg"')
  .replace('"/JobsIMHostChat.js"', '"./JobsIMHostChat.js"')
  .replace('type="module" src="./website.js"', 'defer src="./website.js"'));
