import { jobsMobileDB } from '@jobs/mobile-db/vite';
import { build, defineConfig, type Plugin } from "vite";
import { X509Certificate } from "node:crypto";
import { createRequire } from "node:module";
import https from "node:https";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { readFrontendBuildReceipt } from "./Scripts/FrontendBuildReceipt.mjs";
import { componentSites, deploymentDiagram, gatewayHome, gatewayLinks } from "../../../../.官网/component-sites.mjs";

function readMermaidSection(readme: URL, anchor: string) {
  const markdown = fs.readFileSync(readme, "utf8");
  const section = markdown.split(`id="${anchor}">`)[1]?.split(/^#{1,6} /m)[0] ?? "";
  return [...section.matchAll(/^```mermaid[ \t]*\r?\n([\s\S]*?)\r?\n```[ \t]*$/gm)].map(([, diagram]) => diagram);
}

// 自托管只需 Web 的锁定依赖。直接从源码编译，不读取上次官网构建留下的 Dist。
async function componentAssets() {
  const root = fileURLToPath(new URL("../../../../", import.meta.url));
  const database = path.join(root, "项目代码/项目依赖/JobsMobileDB");
  const site = path.join(database, ".官网");
  const web = fileURLToPath(new URL(".", import.meta.url));
  const version = JSON.parse(fs.readFileSync(path.join(web, "package.json"), "utf8")).devDependencies.three;
  // 保留使用旧 Web 依赖缓存的开发机，允许复用数据库官网完全相同的 Three.js。
  const three = [web, site].map(dir => path.join(dir, "node_modules/three")).find(dir => {
    try {
      const manifest = JSON.parse(fs.readFileSync(path.join(dir, "package.json"), "utf8"));
      return manifest.version === version && fs.statSync(path.join(dir, "LICENSE")).size > 0;
    } catch {
      return false;
    }
  });
  if (!three) throw new Error("请按 Web 的 package-lock.json 准备 Three.js 依赖");

  const bundle = new Map<string, string | Buffer>();
  for (const entry of ["main", "layers"]) {
    const output = await build({
      root: site, configFile: false, envFile: false, publicDir: false, logLevel: "error",
      resolve: { alias: { three } },
      build: {
        write: false, target: "es2022",
        lib: { entry: path.join(site, "Src", entry + ".mjs"), name: "JobsMobileDB", formats: ["iife"] },
      },
    });
    const result = Array.isArray(output) ? output[0] : output;
    if (!result || !("output" in result)) throw new Error("Missing website bundle: " + entry);
    const [script] = result.output;
    if (result.output.length !== 1 || script.type !== "chunk") throw new Error("Unexpected website bundle: " + entry);
    bundle.set(entry + ".js", script.code);
  }
  bundle.set("THREE-LICENSE.txt", fs.readFileSync(path.join(three, "LICENSE")));
  for (const sample of ["Tests/Example.cpp", "Tests/Support.hpp", "Include/jmdb.h"]) {
    bundle.set(path.basename(sample) + ".txt", fs.readFileSync(path.join(database, "项目代码", sample)));
  }
  return componentSites(root, (file: string) => bundle.get(file));
}

function websiteAssets(deploymentMode?: string): Plugin {
  const directory = new URL("../../../../.官网/", import.meta.url);
  const deployment = new URL("../../../../部署/", import.meta.url);
  const rootReadme = new URL("../../../../README.md", import.meta.url);
  const platforms = ["MacOS", "Windows", "Ubuntu", "Debian", "RockyLinux", "AlibabaCloudLinux"];
  const require = createRequire(import.meta.url);
  return {
    name: "jobsim-website-assets",
    apply: "build",
    async generateBundle() {
      for (const [filename, data] of await componentAssets()) {
        this.emitFile({
          type: "asset",
          fileName: "website/" + filename,
          source: filename.endsWith("/index.html") ? gatewayLinks(data.toString("utf8")) : data,
        });
      }
      this.emitFile({
        type: "asset",
        fileName: "JobsIMHostChat.js",
        source: fs.readFileSync(new URL("../../../项目依赖/JobsIMKits/项目代码/Web/JobsIMHostChat.js", import.meta.url)),
      });
      for (const filename of [
        "index.html", "style.css", "space.css", "earth.js", "Stars.svg", "Layers.svg", "website.js", "translations.js", "diagram-viewport.js", "page-jump.css", "page-jump.js",
        "Globe.svg",
      ]) {
        const file = new URL(filename, directory);
        this.emitFile({
          type: "asset",
          fileName: "website/" + filename,
          source: filename === "index.html" ? gatewayHome(fs.readFileSync(file, "utf8"), deploymentMode) : fs.readFileSync(file),
        });
      }
      const diagrams = Object.fromEntries(platforms.map((platform) => {
        const readme = new URL(`${platform}/README.md`, deployment);
        const diagram = deploymentDiagram(readme, platform, () => readMermaidSection(readme, "deployment-flow")[0]);
        if (!diagram?.startsWith("flowchart ")) {
          throw new Error(`Missing Mermaid deployment flowchart in ${platform}/README.md`);
        }
        return [platform, diagram];
      }));
      this.emitFile({ type: "asset", fileName: "website/deployment-flowcharts.json", source: JSON.stringify(diagrams) });
      const architecture = readMermaidSection(rootReadme, "flows");
      const architectureTopics = ["modules", "send", "forwarding", "mobile-db"];
      if (architecture.length !== architectureTopics.length ||
          !architecture[0].startsWith("flowchart ") || !architecture[1].startsWith("flowchart ") ||
          !architecture[2].startsWith("stateDiagram-v2") || !architecture[3].startsWith("flowchart ") ||
          !architecture[3].includes("JobsMobileDB")) {
        throw new Error("Expected module topology, message send flow, forwarding states and JobsMobileDB in README.md#flows");
      }
      const architectureDiagrams = Object.fromEntries(architectureTopics.map((topic, index) => [topic, architecture[index]]));
      this.emitFile({ type: "asset", fileName: "website/architecture-flowcharts.json", source: JSON.stringify(architectureDiagrams) });
      const mermaidBundle = require.resolve("mermaid/dist/mermaid.min.js");
      const mermaidPackage = path.dirname(path.dirname(mermaidBundle));
      const copyright = ["LICENSE", "THIRD_PARTY_NOTICES"]
        .map((filename) => fs.readFileSync(path.join(mermaidPackage, filename), "utf8"))
        .join("\n\n").replaceAll("*/", "* /");
      this.emitFile({
        type: "asset",
        fileName: "website/mermaid.min.js",
        source: `/*!\n${copyright}\n*/\n${fs.readFileSync(mermaidBundle, "utf8")}`,
      });
    },
  };
}

function localHTTPS() {
  const instance = process.env.JOBS_IM_DEPLOY_STATE;
  const { JOBSIM_DEV_TLS_CERT, JOBSIM_DEV_TLS_KEY } = process.env;
  if ((JOBSIM_DEV_TLS_CERT || JOBSIM_DEV_TLS_KEY) && !(JOBSIM_DEV_TLS_CERT && JOBSIM_DEV_TLS_KEY)) {
    throw new Error("请同时设置 JOBSIM_DEV_TLS_CERT 和 JOBSIM_DEV_TLS_KEY。");
  }
  const certFile = JOBSIM_DEV_TLS_CERT || (instance && path.join(instance, "TLS", "server.crt"));
  const keyFile = JOBSIM_DEV_TLS_KEY || (instance && path.join(instance, "TLS", "server.key"));
  if (!certFile || !keyFile) {
    throw new Error("Web 本地调试需要 HTTPS 证书。请设置 JOBS_IM_DEPLOY_STATE，或指定 JOBSIM_DEV_TLS_CERT 和 JOBSIM_DEV_TLS_KEY。");
  }
  const cert = fs.readFileSync(certFile);
  if (!new X509Certificate(cert).checkIP("127.0.0.1")) {
    throw new Error("Web 开发证书的 SAN 须覆盖 127.0.0.1。");
  }
  return { cert, key: fs.readFileSync(keyFile) };
}

export default defineConfig(({ command, mode }) => {
  const receipt = command === "build" ? readFrontendBuildReceipt() : null;
  const tls = command === "serve" ? localHTTPS() : undefined;
  const target = process.env.JOBSIM_API ?? "https://127.0.0.1:8443";
  if (tls && new URL(target).protocol !== "https:") {
    throw new Error("JOBSIM_API 必须是 HTTPS 地址。");
  }
  const instance = process.env.JOBS_IM_DEPLOY_STATE;
  const upstreamCA = process.env.JOBSIM_CA_FILE || (instance && path.join(instance, "TLS", "ca.crt"));
  return {
    plugins: [websiteAssets(receipt?.mode), ...(mode === "mobile-db" ? [jobsMobileDB(), {
      name: "jobsim-local-db-probe",
      buildStart() {
        this.emitFile({ type: "chunk", id: path.resolve("Src/MobileDBProbe.ts"), fileName: "MobileDBProbe.js", preserveSignature: "strict" });
      },
    } as Plugin] : []), ...(receipt ? [{
      name: "jobsim-frontend-build-receipt",
      generateBundle() {
        this.emitFile({ type: "asset", fileName: "frontend-build.json", source: JSON.stringify(receipt) + "\n" });
      },
    }] : [])],
    publicDir: "Public",
    server: {
      host: "127.0.0.1",
      port: 5178,
      strictPort: true,
      https: tls,
      proxy: tls ? {
        "/api": {
          target,
          secure: true,
          agent: new https.Agent(
            upstreamCA ? { ca: fs.readFileSync(upstreamCA) } : {},
          ),
        },
      } : undefined,
    },
    preview: {
      host: "127.0.0.1",
      https: tls,
    },
    build: { outDir: "Dist", sourcemap: true },
  };
});
