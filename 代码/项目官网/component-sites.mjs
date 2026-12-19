import { createHash } from "node:crypto";
import { lstatSync, readFileSync, realpathSync } from "node:fs";
import { join } from "node:path";
import { checkIndex, checkArtifact } from "../../JobsMobileDB/Site/Src/measurement.mjs";

// 两种发布方式使用同一份公开文件清单。只替换三站互链，保留 GitHub 文档和仓库地址。
export function gatewayLinks(html) {
  const home = "https://jobskits.github.io/JobsIM/";
  for (const route of ["", "JobsIMKits/", "JobsMobileDB/"]) {
    html = html.replaceAll('href="' + home + route + '"', 'href="/website/' + route + '"');
  }
  return html;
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
  for (const file of ["index.html", "kit.svg", "postcard.svg", "site.css", "site.js", "languages.js"]) {
    include("JobsIMKits/" + file, join(root, "JobsIMKits/Site", file));
  }
  const site = join(root, "JobsMobileDB/Site/public");
  const add = file => include("JobsMobileDB/" + file, join(site, file));
  add("index.html");
  add("site.css");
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
