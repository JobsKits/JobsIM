import { createHash } from "node:crypto";
import { lstatSync, readFileSync, realpathSync } from "node:fs";
import { join } from "node:path";
import { checkIndex, checkArtifact } from "../项目代码/项目依赖/JobsMobileDB/.官网/Src/measurement.mjs";

// 精简部署包可以只留一个系统。其余图表从已有官网快照读取，不执行网页脚本。
export function deploymentDiagram(readme, platform, readSource) {
  try {
    if (!lstatSync(readme).isFile()) throw new Error("Invalid deployment README: " + platform);
  } catch (error) {
    if (error.code !== "ENOENT") throw error;
    const file = new URL("./offline.js", import.meta.url);
    const first = readFileSync(file, "utf8").split(/\r?\n/, 1)[0];
    const json = /^window\.JobsIMPreviewCharts = (\{.*\});$/.exec(first)?.[1];
    const diagram = json && JSON.parse(json).deployment?.[platform];
    if (typeof diagram !== "string" || !diagram.startsWith("flowchart ")) {
      throw new Error("Missing deployment flowchart: " + platform);
    }
    return diagram;
  }
  return readSource();
}

// 两种发布方式使用同一份公开文件清单。只替换三站互链，保留 GitHub 文档和仓库地址。
export function gatewayLinks(html) {
  const home = "https://jobskits.github.io/JobsIM/";
  for (const route of ["", "JobsIMKits/", "JobsMobileDB/"]) {
    html = html.replaceAll('href="' + home + route + '"', 'href="/website/' + route + '"');
  }
  return html;
}

// 本地首页使用离线资源。网关直接提供模块和统一的根路径资源。
export function gatewayHome(html, mode) {
  // 临时公网域名也可能用于本地调试，只按构建收据显示当前模式。
  if (mode === "debug" || mode === "online") {
    const marker = 'data-instance-mode="' + mode + '"';
    html = html.replaceAll(marker + " hidden", marker);
  }
  return gatewayLinks(html)
    .replaceAll('"./Logo.svg"', '"/Logo.svg"')
    .replace('<script defer src="./offline.js"></script>',
      '<script defer src="/JobsIMHostChat.js"></script>\n  <script type="module" src="./website.js"></script>');
}

export function componentSites(root, databaseBundle) {
  root = realpathSync(root);
  const files = new Map();
  function include(name, source) {
    if (!lstatSync(source).isFile() || realpathSync(source) !== source) {
      throw new Error("Invalid site source: " + source);
    }
    const data = readFileSync(source);
    if (!data.length) throw new Error("Empty site source: " + source);
    files.set(name, data);
    return data;
  }
  for (const file of ["index.html", "kit.svg", "postcard.svg", "site.css", "site.js", "languages.js", "report-help.js"]) {
    include("JobsIMKits/" + file, join(root, "项目代码/项目依赖/JobsIMKits/.官网", file));
  }
  const site = join(root, "项目代码/项目依赖/JobsMobileDB/.官网/public");
  const add = file => include("JobsMobileDB/" + file, join(site, file));
  include("JobsMobileDB/index.html", join(site, "../Src/page.html.in"));
  add("site.css");
  if (!add("report-help.js").equals(files.get("JobsIMKits/report-help.js"))) {
    throw new Error("The two standalone sites must use the same report controls");
  }
  const index = checkIndex(JSON.parse(add("Results/latest.json")));
  if (index.batch) {
    const data = add("Results/" + index.batch + ".json");
    const report = checkArtifact(JSON.parse(data));
    if (createHash("sha256").update(data).digest("hex") !== index.sha256 ||
        report.batch !== index.batch || report.measuredAt > index.through) {
      throw new Error("JobsMobileDB benchmark does not match the published index");
    }
  }
  for (const file of ["main.js", "layers.js", "THREE-LICENSE.txt", "Example.cpp.txt", "Support.hpp.txt", "jmdb.h.txt"]) {
    const data = databaseBundle(file);
    if (!data?.length) throw new Error("Missing database website asset: " + file);
    files.set("JobsMobileDB/Dist/" + file, data);
  }
  return files;
}
