import fs from "node:fs";
import { fileURLToPath } from "node:url";

export function readFrontendBuildReceipt() {
  const path = process.env.JOBS_IM_FRONTEND_BUILD_RECEIPT;
  if (!path) {
    if (process.env.JOBS_IM_ALLOW_UNCONFIGURED_BUILD === "1") return null;
    throw new Error("Deploy JobsIM first and set JOBS_IM_FRONTEND_BUILD_RECEIPT to its frontend-build.json.");
  }
  try {
    const { mode, url, deploymentId } = JSON.parse(fs.readFileSync(path, "utf8"));
    if ((mode !== "debug" && mode !== "online") || typeof url !== "string" ||
        typeof deploymentId !== "string" || deploymentId.trim() !== deploymentId ||
        !/^[a-zA-Z0-9_-]{1,128}$/.test(deploymentId) || url.trim() !== url ||
        !/^https:\/\/(?:\[[0-9a-fA-F:]+\]|[a-zA-Z0-9.-]+):[0-9]{1,5}$/.test(url)) {
      throw new Error();
    }
    const origin = new URL(url);
    if (!origin.hostname || Number(url.slice(url.lastIndexOf(":") + 1)) < 1) throw new Error();
    return { mode, url, deploymentId };
  } catch {
    throw new Error("JOBS_IM_FRONTEND_BUILD_RECEIPT must contain a public deployment receipt with an explicit HTTPS port.");
  }
}

if (process.argv[1] === fileURLToPath(import.meta.url)) readFrontendBuildReceipt();
