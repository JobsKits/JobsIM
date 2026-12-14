// Created by Jobs on 2026年12月3日，星期四.
// Uses newly registered fixtures on an explicitly isolated loopback instance.
const fs = require('node:fs');
const https = require('node:https');
const crypto = require('node:crypto');
const assert = require('node:assert/strict');
if (!process.env.JOBSIM_RTC_TEST_SEED) throw Error('Provide a private isolated RTC fixture seed');
const seed = JSON.parse(fs.readFileSync(process.env.JOBSIM_RTC_TEST_SEED, 'utf8'));
if (!seed.isolatedRTCFixture || !/^https:\/\/127\.0\.0\.1:\d+$/.test(seed.server))
  throw Error('Explicit isolation and a local HTTPS fixture are required');
const { chromium } = require(process.env.JOBSIM_PLAYWRIGHT_MODULE || 'playwright');
const pem = fs.readFileSync(seed.cert);
const agent = new https.Agent({ ca: pem });
const pin = crypto.createHash('sha256').update(new crypto.X509Certificate(pem).publicKey.export({ type: 'spki', format: 'der' })).digest('base64');
const uuid = crypto.randomUUID;
async function request(path, method = 'GET', body, token) {
  return new Promise((resolve, reject) => {
    const outgoing = https.request(seed.server + '/api' + path, { agent, method, headers: {
      'Content-Type': 'application/json', ...(token && { Authorization: 'Bearer ' + token }),
    } }, response => {
      const chunks = [];
      response.on('data', chunk => chunks.push(chunk));
      response.on('error', reject);
      response.on('end', () => {
        const value = JSON.parse(Buffer.concat(chunks));
        if (response.statusCode >= 400) {
          const error = Error(method + ' ' + path.split('?')[0] + ' ' + response.statusCode + ' ' + value.error?.code);
          error.status = response.statusCode;
          error.code = value.error?.code;
          reject(error);
        } else resolve(value);
      });
    });
    outgoing.on('error', reject);
    outgoing.setTimeout(10000, () => outgoing.destroy(Error('Fixture HTTP timeout')));
    outgoing.end(body === undefined ? undefined : JSON.stringify(body));
  });
}
async function go() {
  const { features } = await request('/bootstrap');
  assert.equal(features.video_calls, true);
  const stamp = Date.now().toString(36);
  const password = 'JobsIM RTC test ' + crypto.randomBytes(12).toString('hex');
  const register = username => request('/auth/register', 'POST', { username, password, requestId: uuid(), deviceName: 'RTC fixture' });
  const [a, b, outsider] = await Promise.all(['caller', 'callee', 'outsider'].map(who => register('rtc_' + who + '_' + stamp)));
  const invite = await request('/contacts/requests', 'POST', { userId: b.user.id, requestId: uuid() }, a.token);
  await request('/contacts/requests/' + invite.id + '/accept', 'POST', {}, b.token);
  const direct = await request('/conversations', 'POST', { kind: 'direct', memberIds: [b.user.id], requestId: uuid() }, a.token);
  assert.deepEqual(await request('/calls/ice?conversationId=' + direct.id, 'GET', undefined, a.token), { iceServers: [] });
  await assert.rejects(request('/calls/ice?conversationId=' + direct.id, 'GET', undefined, outsider.token), error => error.status === 403);
  const browser = await chromium.launch({ executablePath: process.env.BROWSER_EXECUTABLE || '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', headless: true, args: [
    '--ignore-certificate-errors-spki-list=' + pin, '--use-fake-device-for-media-stream', '--use-fake-ui-for-media-stream',
  ] });
  const errors = [];
  const newContext = () => browser.newContext({ permissions: ['camera', 'microphone'], viewport: { width: 1220, height: 970 } });
  try {
    const makePage = async () => {
      const context = await newContext();
      await context.addInitScript(() => {
        const Original = RTCPeerConnection;
        window.rtcTestPeers = [];
        window.RTCPeerConnection = class extends Original {
          constructor(...args) {
            super(...args);
            window.rtcTestPeers.push(this);
          }
        };
      });
      const page = await context.newPage();
      page.setDefaultTimeout(17000);
      page.on('pageerror', error => errors.push(error.name + ' ' + error.message));
      page.on('response', r => { if (new URL(r.url()).pathname.startsWith('/api/calls') && r.status() >= 400) console.log('Call API', r.request().method(), new URL(r.url()).pathname, r.status()); });
      return page;
    };
    const aPage = await makePage();
    const bPage = await makePage();
    async function login(page, actor, peer) {
      await page.goto(seed.server);
      await page.getByRole('button', { name: '登录', exact: true }).click();
      await page.locator('input[name=username]').fill(actor.user.username);
      await page.locator('input[name=password]').fill(password);
      await page.locator('.modal form').getByRole('button', { name: '登录', exact: true }).click();
      await page.locator('.modal-overlay').waitFor({ state: 'hidden' });
      await page.locator('.conversation-row').filter({ hasText: peer.user.username }).click();
    }
    await Promise.all([login(aPage, a, b), login(bPage, b, a)]);
    const label = (page, name) => page.getByRole('button', { name, exact: true });
    const incoming = (page, name = '收到视频来电') => page.getByText(name, { exact: true }).waitFor();
    await label(aPage, '视频通话').click();
    await incoming(bPage);
    const { call: ringing } = await request('/calls/active', 'GET', undefined, b.token);
    assert.equal(ringing.state, 'ringing');
    assert.ok(!('offer' in ringing));
    assert.equal((await request('/calls/' + ringing.id, 'GET', undefined, b.token)).offer, undefined);
    await assert.rejects(request('/calls/' + ringing.id, 'GET', undefined, outsider.token), error => error.status === 404);
    await assert.rejects(request('/calls/' + ringing.id, 'GET', undefined, a.token), error => error.status === 404);
    const resumed = await request('/calls/' + ringing.id + '/heartbeat', 'POST', {}, b.token).catch(error => error.status);
    assert.equal(resumed, 409, 'A ringing invitation cannot be kept alive by a heartbeat');
    await label(bPage, '接听').click();
    async function observeMedia(page) {
      await page.waitForFunction(() => {
        const video = document.querySelector('.video-call-remote');
        return video?.currentTime > 0 && video.videoWidth > 0 && video.srcObject?.getAudioTracks().some(track => track.readyState === 'live');
      });
      const bytes = await page.evaluate(async () => {
        const stats = await window.rtcTestPeers.at(-1).getStats();
        const rows = [...stats.values()].filter(row => row.type === 'inbound-rtp');
        return [rows.find(row => row.kind === 'audio')?.bytesReceived ?? 0, rows.find(row => row.kind === 'video')?.bytesReceived ?? 0];
      });
      assert.ok(bytes.every(n => n > 0), 'Both RTP media inputs must carry bytes');
    }
    await Promise.all([observeMedia(aPage), observeMedia(bPage)]);
    assert.equal((await request('/calls/active', 'GET', undefined, b.token)).call, null, 'Winning device has sole post-answer access');
    await label(aPage, '关闭麦克风').click();
    await label(aPage, '打开麦克风').waitFor();
    await label(aPage, '关闭摄像头').click();
    await label(aPage, '打开摄像头').waitFor();
    for (const page of [aPage,bPage]) {
      await page.evaluate(() => { window.rtcTestLocal = document.querySelector('.video-call-local').srcObject.getTracks(); });
    }
    await label(aPage, '挂断').click();
    await bPage.getByText('通话已结束', { exact: true }).waitFor();
    await label(bPage, '关闭').click();
    for (const page of [aPage,bPage]) {
      assert.ok(await page.evaluate(() => window.rtcTestLocal.every(track => track.readyState === 'ended')));
    }
    await aPage.waitForTimeout(2000);
    await label(aPage, '视频通话').click();
    await incoming(bPage);
    await label(bPage, '拒绝').click();
    await aPage.getByText('通话已结束', { exact: true }).waitFor();
    await label(aPage, '关闭').click();
    const native = await makePage();
    await native.exposeFunction('rtcFixtureRequest', async (path, method, body) => {
      try {
        return { ok: true, value: await request(path, method, body, a.token) };
      } catch (error) {
        return { ok: false, code: error.code ?? 'CALL_REQUEST_FAILED' };
      }
    });
    await native.addInitScript(() => {
      window.JobsIMCallBridge = { request: async (path, method, body) => {
        const response = await window.rtcFixtureRequest(path, method, body);
        if (!response.ok) throw Error(response.code);
        return response.value;
      } };
    });
    await native.goto(seed.server + '/rtc-call/?conversationId=' + direct.id + '&locale=zh-Hans');
    await aPage.close();
    await label(native, '视频通话').click();
    await incoming(bPage);
    await label(bPage, '接听').click();
    await Promise.all([observeMedia(native), observeMedia(bPage)]);
    await label(bPage, '挂断').click();
    await native.getByText('通话已结束', { exact: true }).waitFor();
    await native.getByRole('dialog').getByRole('button', { name: '关闭', exact: true }).click();
    await native.waitForTimeout(2000);
    await label(native, '视频通话').click();
    await incoming(bPage);
    const { call: revoked } = await request('/calls/active', 'GET', undefined, b.token);
    await request('/blocks/' + a.user.id, 'PUT', {}, b.token);
    await assert.rejects(request('/calls/' + revoked.id + '/accept', 'POST', {}, b.token), error => error.status === 403);
    await native.getByText('通话已结束', { exact: true }).waitFor();
    assert.deepEqual(errors, []);
    console.log('PASS: real TLS/PG/JetStream; two WebRTC browser accounts; bidirectional audio+video RTP; pre-consent SDP isolation and device exclusivity; mute/camera/decline/hangup and released tracks; native bridge page ⇄ Web call');
  } finally {
    await browser.close();
  }
}
go().catch(error => { console.error(error); process.exitCode = 1; });
