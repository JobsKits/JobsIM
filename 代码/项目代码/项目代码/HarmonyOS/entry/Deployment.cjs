const { X509Certificate } = require('node:crypto');
const { lstatSync, readFileSync } = require('node:fs');
const { isIPv4 } = require('node:net');
const { dirname, join, resolve } = require('node:path');

function publicFile(file, limit) {
  const stat = lstatSync(file, { throwIfNoEntry: false });
  if (!stat?.isFile() || !stat.size || stat.size > limit) {
    throw new Error('JobsIM 部署资料缺失或格式异常，请重新部署。' + file);
  }
  return readFileSync(file);
}

// 手动构建和 ASCII 快照共用同一份校验，显式收据不借用本地部署的证书。
module.exports = function deploymentReceipt(entry, buildMode, env = process.env) {
  const state = env.JOBS_IM_DEPLOY_STATE;
  const source = env.JOBS_IM_FRONTEND_BUILD_RECEIPT || (state && join(state, 'frontend-build.json'));
  if (!source && env.JOBS_IM_ALLOW_UNCONFIGURED_BUILD === '1') return;
  const mobile = env.JOBS_IM_HARMONY_MOBILE_DIR || resolve(entry, '../../../../../.jobsim-local/mobile');
  if (!source && ![dirname(mobile), mobile].every((dir) => lstatSync(dir, { throwIfNoEntry: false })?.isDirectory())) {
    throw new Error('请先在当前 JobsIM 工程完成部署，或指定 JOBS_IM_FRONTEND_BUILD_RECEIPT。');
  }
  const descriptor = JSON.parse(publicFile(source || join(mobile, '部署地址.json'), 4096).toString('utf8'));
  const { mode, url, deploymentId } = descriptor;
  const match = typeof url === 'string' && /^https:\/\/(?:\[[0-9a-fA-F:]+\]|[a-zA-Z0-9.-]+):([0-9]{1,5})$/.exec(url);
  if (!['debug', 'online'].includes(mode) || !match || url.trim() !== url ||
      !new URL(url).hostname || Number(match[1]) < 1 || typeof deploymentId !== 'string' ||
      !/^[a-zA-Z0-9_-]{1,128}$/.test(deploymentId) || deploymentId.trim() !== deploymentId) {
    throw new Error('JobsIM 部署收据必须包含有效的 HTTPS 原点、端口和部署身份。');
  }
  if (!source) {
    if (!/^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(deploymentId)) {
      throw new Error('JobsIM 移动端部署身份必须为 UUID。');
    }
    const host = url.slice('https://'.length, url.lastIndexOf(':'));
    if (mode === 'debug' && (!isIPv4(host) || !/^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)/.test(host))) {
      throw new Error('JobsIM 移动端调试地址须使用私有 IPv4。');
    }
  }
  const receipt = { mode, url, deploymentId };
  if (mode === 'online') return receipt;
  if (buildMode !== 'debug') throw new Error('调试部署只允许使用 Debug 构建。');
  let ca = env.JOBS_IM_FRONTEND_PUBLIC_CA_FILE;
  if (!ca && !source) ca = join(mobile, '信任证书.crt');
  if (!ca && !env.JOBS_IM_FRONTEND_BUILD_RECEIPT && state) ca = join(state, 'TLS/ca.crt');
  if (!ca) return receipt;
  const bytes = publicFile(ca, 65536);
  const certificate = new X509Certificate(bytes);
  if (!certificate.ca) throw new Error('JobsIM 构建证书必须为公开 CA。');
  if (!source) {
    const fingerprint = certificate.fingerprint256.replaceAll(':', '').toLowerCase();
    const now = Date.now();
    if (certificate.toString().trim() !== bytes.toString('utf8').replaceAll('\r\n', '\n').trim() ||
        !(Date.parse(certificate.validFrom) <= now && now <= Date.parse(certificate.validTo)) ||
        typeof descriptor.caSha256 !== 'string' || descriptor.caSha256.replaceAll(':', '').toLowerCase() !== fingerprint) {
      throw new Error('JobsIM 公开 CA 格式错误、有效期异常或与本轮收据的指纹不符。');
    }
  }
  return { ...receipt, caPem: certificate.toString() };
};
