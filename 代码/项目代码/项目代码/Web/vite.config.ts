import { defineConfig, type Plugin } from "vite";
import { X509Certificate } from "node:crypto";
import https from "node:https";
import fs from "node:fs";
import path from "node:path";
import { readFrontendBuildReceipt } from "./Scripts/FrontendBuildReceipt.mjs";

function websiteAssets(): Plugin {
  const directory = new URL("../../../项目官网/", import.meta.url);
  return {
    name: "jobsim-website-assets",
    apply: "build",
    generateBundle() {
      for (const filename of ["index.html", "style.css", "signal-valley.webp"]) {
        const file = new URL(filename, directory);
        this.emitFile({
          type: "asset",
          fileName: "website/" + filename,
          source: fs.readFileSync(file),
        });
      }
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

export default defineConfig(({ command }) => {
  const receipt = command === "build" ? readFrontendBuildReceipt() : null;
  const tls = command === "serve" ? localHTTPS() : undefined;
  const target = process.env.JOBSIM_API ?? "https://127.0.0.1:8443";
  if (tls && new URL(target).protocol !== "https:") {
    throw new Error("JOBSIM_API 必须是 HTTPS 地址。");
  }
  const instance = process.env.JOBS_IM_DEPLOY_STATE;
  const upstreamCA = process.env.JOBSIM_CA_FILE || (instance && path.join(instance, "TLS", "ca.crt"));
  return {
    plugins: [websiteAssets(), ...(receipt ? [{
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
