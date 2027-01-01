const assert = require('node:assert/strict');
const { X509Certificate } = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { rootCertificates } = require('node:tls');
const deploymentReceipt = require('../../../../项目代码/大前端代码/移动端代码/HarmonyOS/entry/Deployment.cjs');

const certificate = rootCertificates.map((pem) => new X509Certificate(pem))
  .find((ca) => ca.ca && Date.parse(ca.validFrom) < Date.now() && Date.now() < Date.parse(ca.validTo));

function fixture(t) {
  const repo = fs.mkdtempSync(path.join(os.tmpdir(), 'JobsIM Harmony-'));
  t.after(() => fs.rmSync(repo, { recursive: true, force: true }));
  const mobile = path.join(repo, '.jobsim-local/mobile');
  fs.mkdirSync(mobile, { recursive: true });
  const entry = path.join(repo, '项目代码/大前端代码/移动端代码/HarmonyOS/entry');
  const address = path.join(mobile, '部署地址.json');
  const ca = path.join(mobile, '信任证书.crt');
  const receipt = {
    mode: 'debug', url: 'https://192.168.1.15:9443',
    deploymentId: '12345678-1234-1234-abcd-123456789123', caSha256: certificate.fingerprint256,
  };
  fs.writeFileSync(ca, certificate.toString());
  fs.writeFileSync(address, JSON.stringify(receipt));
  return { entry, mobile, address, ca, receipt, certificate };
}

test('手动和 ASCII 快照构建读取同一工程的本轮地址和证书', (t) => {
  const { entry, mobile, receipt, certificate } = fixture(t);
  const embedded = deploymentReceipt(entry, 'debug', {});
  assert.deepEqual(embedded, {
    mode: receipt.mode, url: receipt.url, deploymentId: receipt.deploymentId, caPem: certificate.toString(),
  });
  assert.deepEqual(deploymentReceipt('/unused', 'debug', { JOBS_IM_HARMONY_MOBILE_DIR: mobile }), embedded);
});

test('显式配置优先，隔离测试不读取本地配置，Release 拒绝调试收据', (t) => {
  const { entry, address, ca, mobile } = fixture(t);
  const explicit = { JOBS_IM_FRONTEND_BUILD_RECEIPT: address, JOBS_IM_ALLOW_UNCONFIGURED_BUILD: '1' };
  assert.equal(deploymentReceipt(entry, 'debug', explicit).caPem, undefined);
  assert.ok(deploymentReceipt(entry, 'debug', { ...explicit, JOBS_IM_FRONTEND_PUBLIC_CA_FILE: ca }).caPem);
  assert.equal(deploymentReceipt(entry, 'debug', { JOBS_IM_ALLOW_UNCONFIGURED_BUILD: '1' }), undefined);
  assert.throws(() => deploymentReceipt(entry, 'release', {}), /Debug/);
  assert.throws(() => deploymentReceipt(entry, 'release', explicit), /Debug/);
  fs.mkdirSync(path.join(mobile, 'TLS'));
  fs.renameSync(address, path.join(mobile, 'frontend-build.json'));
  fs.renameSync(ca, path.join(mobile, 'TLS/ca.crt'));
  assert.ok(deploymentReceipt(entry, 'debug', { JOBS_IM_DEPLOY_STATE: mobile }).caPem);
});

test('正式配置只嵌入地址和身份，无调试证书或额外字段', (t) => {
  const { entry, address, receipt } = fixture(t);
  const online = { mode: 'online', url: 'https://example.com:443', deploymentId: receipt.deploymentId };
  fs.writeFileSync(address, JSON.stringify({ ...online, caPem: 'unexpected' }));
  assert.deepEqual(deploymentReceipt(entry, 'release', {}), online);
});

test('拒绝缺失、混杂或指纹不匹配的证书', (t) => {
  const { entry, ca, certificate } = fixture(t);
  fs.writeFileSync(ca, rootCertificates.find((pem) => new X509Certificate(pem).fingerprint256 !== certificate.fingerprint256));
  assert.throws(() => deploymentReceipt(entry, 'debug', {}));
  fs.writeFileSync(ca, certificate.toString() + rootCertificates[1]);
  assert.throws(() => deploymentReceipt(entry, 'debug', {}));
  fs.unlinkSync(ca);
  assert.throws(() => deploymentReceipt(entry, 'debug', {}));
});

test('拒绝无效原点、缺失身份或部署地址符号链接', (t) => {
  const { entry, address, ca, receipt } = fixture(t);
  for (const changes of [{ deploymentId: '' }, { url: 'http://example.com:80' }, { url: 'https://example.com' },
    { url: 'https://example.com:443/path' }, { url: 'https://example.com:65536' }]) {
    fs.writeFileSync(address, JSON.stringify({ ...receipt, ...changes }));
    assert.throws(() => deploymentReceipt(entry, 'debug', {}));
  }
  fs.unlinkSync(address);
  fs.symlinkSync(ca, address);
  assert.throws(() => deploymentReceipt(entry, 'debug', {}));
});

test('共用收据严格检查 UUID、局域网地址和 CA 有效期，显式收据支持原有格式', (t) => {
  const { entry, address, receipt, certificate } = fixture(t);
  const explicit = { JOBS_IM_FRONTEND_BUILD_RECEIPT: address };
  for (const changes of [{ deploymentId: 'custom-id' }, { url: 'https://example.com:443' },
    { url: 'https://127.0.0.1:9443' }, { url: 'https://172.32.1.1:9443' }, { url: 'https://10.1:9443' }]) {
    fs.writeFileSync(address, JSON.stringify({ ...receipt, ...changes }));
    assert.throws(() => deploymentReceipt(entry, 'debug', {}), /UUID|IPv4/);
    assert.ok(deploymentReceipt(entry, 'debug', explicit));
  }
  fs.writeFileSync(address, JSON.stringify(receipt));
  const now = Date.now;
  try {
    Date.now = () => Date.parse(certificate.validTo) + 1000;
    assert.throws(() => deploymentReceipt(entry, 'debug', {}), /有效期/);
  } finally {
    Date.now = now;
  }
});
