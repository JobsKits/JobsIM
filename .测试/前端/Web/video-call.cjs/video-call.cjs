// Created by Jobs on 2026年12月3日，星期四.
// Uses newly registered fixtures on an explicitly isolated loopback instance.
const fs = require('node:fs');
const path = require('node:path');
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
  assert.equal(features.audio_calls, true);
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
        window.rtcTestCaptures = [];
        const capture = navigator.mediaDevices.getUserMedia.bind(navigator.mediaDevices);
        navigator.mediaDevices.getUserMedia = async constraints => {
          window.rtcTestCaptures.push(constraints);
          if (window.rtcTestDenyMic) throw new DOMException('Denied', 'NotAllowedError');
          return capture(constraints);
        };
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
    let bPage = await makePage();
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
    let nextInvite = 0;
    const callNative = async name => {
      // The server enforces a two-second interval between invites from the same caller.
      if (Date.now() < nextInvite) await bPage.waitForTimeout(nextInvite - Date.now());
      await label(bPage, name).click();
      await bPage.getByText('正在呼叫', { exact: true }).waitFor();
      nextInvite = Date.now() + 2100;
    };
    const voiceConstraints = { echoCancellation: true, noiseSuppression: true, autoGainControl: false, channelCount: 1 };
    const incoming = (page, name = '收到视频来电') => page.getByText(name, { exact: true }).waitFor();
    async function waitForRTP(page, media) {
      const deadline = Date.now() + 12000;
      while (Date.now() < deadline) {
        const live = await page.evaluate(async () => {
          const peer = window.rtcTestPeers.at(-1);
          const stats = [...(await peer.getStats()).values()];
          return stats.filter(row => row.type === 'inbound-rtp' && row.bytesReceived > 0).map(row => row.kind);
        });
        if (media.every(kind => live.includes(kind))) return;
        await page.waitForTimeout(100);
      }
      assert.fail('Missing inbound RTP for ' + media.join(' + '));
    }
    async function observeVoice(page) {
      await page.waitForFunction(() => {
        const audio = document.querySelector('.video-call audio, .call-screen audio');
        return audio?.currentTime > 0 && !audio.paused && audio.srcObject?.getAudioTracks().some(track => track.readyState === 'live');
      });
      await waitForRTP(page, ['audio']);
      assert.deepEqual(await page.evaluate(() => {
        const peer = window.rtcTestPeers.at(-1);
        window.rtcTestLocal = peer.getSenders().map(sender => sender.track);
        return {
          capture: window.rtcTestCaptures.at(-1),
          sent: window.rtcTestLocal.map(track => track.kind),
          received: peer.getReceivers().map(receiver => receiver.track.kind),
          videos: document.querySelectorAll('.video-call video, .call-screen video').length,
        };
      }), { capture: { audio: voiceConstraints, video: false }, sent: ['audio'], received: ['audio'], videos: 0 });
      assert.equal(await label(page, '关闭摄像头').count(), 0);
    }
    async function audioStats(page) {
      return page.evaluate(async () => {
        const stats = [...(await window.rtcTestPeers.at(-1).getStats()).values()];
        const audio = stats.find(item => item.type === 'inbound-rtp' && item.kind === 'audio');
        return { energy: audio.totalAudioEnergy, duration: audio.totalSamplesDuration, level: audio.audioLevel };
      });
    }
    async function hearAudio(page, previous = 0) {
      await page.waitForFunction(async energy => {
        const stats = [...(await window.rtcTestPeers.at(-1).getStats()).values()];
        return stats.some(item => item.type === 'inbound-rtp' && item.kind === 'audio' && item.totalAudioEnergy > energy + .001);
      }, previous, { timeout: 5000 });
    }
    async function callMessage(call, status, original) {
      const key = 'jobsim-call:' + call.id;
      const title = call.mode === 'audio' ? '[语音通话] ' : '[视频通话] ';
      const deadline = Date.now() + 12000;
      let texts = [];
      while (Date.now() < deadline) {
        const rows = await Promise.all([a, b].map(async user => {
          const history = await request('/conversations/' + direct.id + '/messages?limit=200&after=0', 'GET', undefined, user.token);
          const records = history.items.filter(m => m.clientMsgId === key);
          assert.ok(records.length <= 1, 'A call retry or result must not append another chat message');
          return records[0];
        }));
        texts = rows.map(row => row?.text);
        const [message, peer] = rows;
        if (message && peer && message.text === peer.text && message.text.startsWith(title) &&
            status.test(message.text.slice(title.length))) {
          for (const row of rows) {
            assert.equal(row.type, 'text');
            assert.equal(row.senderId, call.callerId);
            assert.equal(row.id, original?.id ?? message.id);
            assert.equal(row.creationSequence, original?.creationSequence ?? message.creationSequence);
            if (original) assert.ok(BigInt(row.version) > BigInt(original.version));
          }
          // Check the rendered history too, even when a modal call covers the conversation.
          await Promise.all([aPage, bPage].map((page, index) => page.waitForFunction(({ id, text, own }) => {
            const entries = document.querySelectorAll('#message-' + id);
            return entries.length === 1 && entries[0].classList.contains('own') === own &&
              entries[0].querySelector('.bubble p')?.textContent === text;
          }, { id: message.id, text: message.text, own: [a, b][index].user.id === message.senderId }, { timeout: 12000 })));
          return message;
        }
        await aPage.waitForTimeout(200);
      }
      assert.fail('Missing matching call messages for ' + title + status + ': ' + JSON.stringify(texts));
    }
    // Let the first real invite commit, lose its response, then observe the browser retry.
    await aPage.evaluate(() => {
      const original = window.fetch;
      let body;
      window.rtcInviteRetry = { statuses: [] };
      window.fetch = async (url, init) => {
        const response = await original.call(window, url, init);
        if (url !== '/api/calls' || init?.method !== 'POST') return response;
        window.rtcInviteRetry.statuses.push(response.status);
        if (!body && response.ok) {
          body = init.body;
          throw new TypeError('Fixture dropped committed invite response');
        }
        window.fetch = original;
        window.rtcInviteRetry.identical = init.body === body;
        return response;
      };
    });
    await label(aPage, '视频通话').click();
    await incoming(bPage);
    const { call: ringing } = await request('/calls/active', 'GET', undefined, b.token);
    assert.equal(ringing.state, 'ringing');
    await aPage.getByText('正在呼叫', { exact: true }).waitFor();
    assert.deepEqual(await aPage.evaluate(() => window.rtcInviteRetry), { statuses: [201, 200], identical: true });
    const started = await callMessage(ringing, /^已发起$/);
    assert.ok(!('offer' in ringing));
    assert.equal((await request('/calls/' + ringing.id, 'GET', undefined, b.token)).offer, undefined);
    await assert.rejects(request('/calls/' + ringing.id, 'GET', undefined, outsider.token), error => error.status === 404);
    await assert.rejects(request('/calls/' + ringing.id, 'GET', undefined, a.token), error => error.status === 404);
    const resumed = await request('/calls/' + ringing.id + '/heartbeat', 'POST', {}, b.token).catch(error => error.status);
    assert.equal(resumed, 409, 'A ringing invitation cannot be kept alive by a heartbeat');
    const accepting = Date.now();
    await label(bPage, '接听').click();
    async function observeMedia(page) {
      await page.waitForFunction(() => {
        const video = document.querySelector('.video-call-remote, .call-remote');
        const audio = document.querySelector('.video-call audio, .call-screen audio');
        return video?.currentTime > 0 && video.videoWidth > 0 && audio?.currentTime > 0 && !audio.paused;
      });
      await waitForRTP(page, ['audio', 'video']);
      const capture = await page.evaluate(() => window.rtcTestCaptures.at(-1));
      if (capture) assert.deepEqual(capture.audio, voiceConstraints);
      assert.ok(await page.evaluate(() => {
        const call = document.querySelector('.video-call, .call-screen');
        const media = [...call.querySelectorAll('audio,video')];
        const remote = window.rtcTestPeers.at(-1).getReceivers().find(receiver => receiver.track.kind === 'audio');
        const audible = media.filter(element => element.srcObject?.getAudioTracks().length);
        window.rtcTestOutput = audible[0];
        window.rtcTestLocal = window.rtcTestPeers.at(-1).getSenders().map(sender => sender.track);
        return audible.length === 1 && audible[0].tagName === 'AUDIO' && !audible[0].muted &&
          audible[0].srcObject.getTracks().length === 1 && audible[0].srcObject.getAudioTracks()[0] === remote.track &&
          media.filter(el => el.tagName === 'VIDEO').every(el => el.muted && el.srcObject.getVideoTracks().length === 1);
      }), 'Only one remote receiver may play sound. Neither video element may hold a microphone track.');
    }
    await Promise.all([observeMedia(aPage), observeMedia(bPage)]);
    assert.equal((await request('/calls/active', 'GET', undefined, b.token)).call, null, 'Winning device has sole post-answer access');
    await label(aPage, '关闭麦克风').click();
    await label(aPage, '打开麦克风').waitFor();
    await label(aPage, '关闭摄像头').click();
    await label(aPage, '打开摄像头').waitFor();
    await aPage.waitForTimeout(1500);
    await label(aPage, '挂断').click();
    await bPage.getByText('通话已结束', { exact: true }).waitFor();
    await label(bPage, '关闭').click();
    const finished = await callMessage(ringing, /^通话时长 00:[0-5]\d$/, started);
    const seconds = Number(finished.text.slice(-2));
    assert.ok(seconds >= 1 && seconds <= Math.ceil((Date.now() - accepting) / 1000));
    for (const page of [aPage,bPage]) {
      assert.ok(await page.evaluate(() => window.rtcTestLocal.every(track => track.readyState === 'ended')));
      assert.ok(await page.evaluate(() => window.rtcTestOutput.paused && window.rtcTestOutput.srcObject === null));
    }
    await aPage.waitForTimeout(2000);
    await label(aPage, '视频通话').click();
    await incoming(bPage);
    const { call: declined } = await request('/calls/active', 'GET', undefined, b.token);
    const pending = await callMessage(declined, /^已发起$/);
    await label(bPage, '拒绝').click();
    await aPage.getByText('通话已结束', { exact: true }).waitFor();
    await label(aPage, '关闭').click();
    await callMessage(declined, /^已拒绝$/, pending);
    await callNative('语音通话');
    await incoming(aPage, '收到语音来电');
    const { call: cancelled } = await request('/calls/active?audio=1', 'GET', undefined, a.token);
    const outgoing = await callMessage(cancelled, /^已发起$/);
    await label(bPage, '挂断').click();
    await aPage.getByText('通话已结束', { exact: true }).waitFor();
    await label(aPage, '关闭').click();
    await callMessage(cancelled, /^已取消$/, outgoing);
    const captureCount = page => page.evaluate(() => window.rtcTestCaptures.length);
    const beforeVoice = await captureCount(bPage);
    await label(aPage, '语音通话').click();
    await incoming(bPage, '收到语音来电');
    assert.equal(await captureCount(bPage), beforeVoice, 'Ringing must not open the microphone');
    const { call: voice } = await request('/calls/active?audio=1', 'GET', undefined, b.token);
    assert.equal(voice.mode, 'audio');
    const voiceStarted = await callMessage(voice, /^已发起$/);
    assert.ok(!('offer' in voice));
    assert.equal((await request('/calls/active', 'GET', undefined, b.token)).call, null, 'Legacy video clients must not see audio calls');
    await label(bPage, '接听').click();
    await Promise.all([observeVoice(aPage), observeVoice(bPage)]);
    await label(bPage, '关闭麦克风').click();
    await label(bPage, '打开麦克风').waitFor();
    assert.equal(await bPage.evaluate(() => window.rtcTestLocal[0].enabled), false);
    await label(bPage, '打开麦克风').click();
    await aPage.waitForTimeout(1500);
    await label(aPage, '挂断').click();
    await bPage.getByText('通话已结束', { exact: true }).waitFor();
    await label(bPage, '关闭').click();
    const voiceEnded = await callMessage(voice, /^通话时长 00:[0-5]\d$/, voiceStarted);
    assert.ok(Number(voiceEnded.text.slice(-2)) >= 1);
    for (const page of [aPage, bPage]) {
      assert.equal(await page.locator('article.message .edited-mark').count(), 0, 'Call results are not user edits');
    }
    const shots = process.env.JOBSIM_RTC_SCREENSHOTS;
    if (shots) {
      await aPage.screenshot({ path: path.join(shots, 'records-caller.png') });
      await bPage.screenshot({ path: path.join(shots, 'records-callee.png') });
    }
    async function checkEdit(row, available) {
      await row.hover();
      await label(row, '管理').click();
      const menu = row.locator('.message-menu');
      await menu.waitFor();
      assert.equal(await label(menu, '编辑').count(), available ? 1 : 0);
      await label(row, '管理').click();
    }
    await checkEdit(aPage.locator('#message-' + voiceEnded.id), false);
    // A user can type identical text without creating a system-owned call record.
    await aPage.locator('textarea').fill('[语音通话] 已取消');
    await label(aPage, '发送').click();
    await checkEdit(aPage.locator('article.message.own').filter({ hasText: '[语音通话] 已取消' }), true);
    console.log('PASS: lost invite response retried once; both users read one chat row per call, updated in place for voice/video duration, rejection and cancellation; only ordinary text is editable');
    for (const page of [aPage,bPage]) {
      assert.ok(await page.evaluate(() => window.rtcTestLocal.every(track => track.readyState === 'ended')));
    }
    await aPage.evaluate(() => { window.rtcTestDenyMic = true; });
    await label(aPage, '语音通话').click();
    await aPage.getByText('无法访问麦克风', { exact: true }).waitFor();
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
      window.bridgeClosed = 0;
      window.rtcTestDenyMic = sessionStorage.getItem('denyMic') === '1';
      const source = sessionStorage.getItem('simulator');
      const host = window.hostCapture = { starts: 0, reads: 0, stops: 0, states: [], polls: 0, heartbeats: 0 };
      window.setCallVisibility = value => {
        Object.defineProperty(document, 'visibilityState', { value, configurable: true });
        document.dispatchEvent(new Event('visibilitychange'));
      };
      if (source) window.AudioContext = class extends AudioContext {
        constructor(...args) {
          super(...args);
          host.context = this;
        }
        async resume() {
          if (document.visibilityState === 'hidden') {
            await new Promise(resolve => document.addEventListener('visibilitychange', resolve, { once: true }));
          }
          return super.resume();
        }
      };
      const pixels = document.createElement('canvas');
      pixels.width = 320;
      pixels.height = 240;
      // Synthetic input belongs only to this test bridge. Native mode must never fall back to getUserMedia.
      const bytes = new Uint8Array(960);
      const pcm = new DataView(bytes.buffer);
      for (let i = 0; i < bytes.length / 2; i++) pcm.setInt16(2 * i, 12000 * Math.sin(2 * Math.PI * i / 60), true);
      const audio = btoa(String.fromCharCode(...bytes));
      window.JobsIMCallBridge = {
        audio: sessionStorage.getItem('audioBridge') === '1',
        fullscreen: sessionStorage.getItem('fullscreen') === '1',
        backgroundAudio: true,
        callState: status => { host.states.push(status); },
        peerName: 'Demo',
        simulatorCapture: !!source,
        capture: async operation => {
          if (operation === 'stop') {
            host.stops++;
            host.completeStart?.();
            return {};
          }
          if (operation === 'start') {
            host.starts++;
            if (source === 'denied' || !window.jobsIMSimulatorCaptureSupported) throw Error('Capture unavailable');
            if (source === 'authorizing') await new Promise(resolve => { host.completeStart = resolve; });
            return { ok: true };
          }
          if (operation !== 'read') throw Error('Unknown operation');
          if (host.lost) return { ok: false };
          await new Promise(resolve => setTimeout(resolve, 20));
          host.reads++;
          if (host.reads === 1) return {};
          if (!host.sendVideo) return { audio };
          const ctx = pixels.getContext('2d');
          ctx.fillStyle = '#ee3545';
          ctx.fillRect(0, 0, 320, 240);
          ctx.fillStyle = '#fff';
          ctx.fillRect(host.reads % 300, 0, 20, 20);
          return { audio, video: pixels.toDataURL('image/jpeg').split(',')[1] };
        },
        close: () => { window.bridgeClosed++; },
        request: async (path, method, body) => {
          if (path.endsWith('/heartbeat')) host.heartbeats++;
          if (path.match(/^\/calls\/[a-f0-9-]+$/) && method === 'GET') host.polls++;
          const response = await window.rtcFixtureRequest(path, method, body);
          if (!response.ok) throw Error(response.code);
          // Hide the page between the native signal response and its delivery to React.
          if (host.hideOnEnd && method === 'GET' && response.value?.state === 'ended') {
            window.setCallVisibility('hidden');
          }
          return response.value;
        },
      };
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
    const voiceURL = seed.server + '/rtc-call/?conversationId=' + direct.id + '&locale=zh-Hans&mode=audio';
    await native.goto(voiceURL);
    await native.getByText('语音通话暂不可用', { exact: true }).waitFor();
    assert.equal(await captureCount(native), 0, 'An old native bridge must not start video for a voice request');
    await native.evaluate(() => sessionStorage.setItem('audioBridge', '1'));
    await native.goto(voiceURL);
    await label(native, '语音通话').click();
    await incoming(bPage, '收到语音来电');
    await label(bPage, '接听').click();
    await Promise.all([observeVoice(native), observeVoice(bPage)]);
    await label(native, '挂断').click();
    await bPage.getByText('通话已结束', { exact: true }).waitFor();
    await label(bPage, '关闭').click();
    await native.goto(voiceURL + '&incoming=1');
    await callNative('语音通话');
    await incoming(native, '收到语音来电');
    await label(native, '拒绝').click();
    await bPage.getByText('通话已结束', { exact: true }).waitFor();
    await label(bPage, '关闭').click();
    assert.equal(await captureCount(native), 0, 'Declining a voice invitation must not capture media');
    const snapshot = async name => {
      assert.ok(await native.evaluate(() => {
        const node = document.querySelector('main.call-screen');
        return node && node.scrollWidth <= innerWidth && node.scrollHeight <= innerHeight &&
          [...node.querySelectorAll('button')].every(button => {
            const r = button.getBoundingClientRect();
            return r.width >= 44 && r.height >= 44 && r.x >= 0 && r.right <= innerWidth && r.bottom <= innerHeight;
          });
      }), 'Call controls must fit the screen: ' + name);
      const dir = process.env.JOBSIM_RTC_SCREENSHOTS;
      if (dir) await native.screenshot({ path: path.join(dir, name + '.png') });
    };
    const awaitClose = () => native.waitForFunction(() => window.bridgeClosed === 1);
    await native.evaluate(() => sessionStorage.setItem('fullscreen', '1'));
    await native.setViewportSize({ width: 390, height: 844 });
    await native.goto(voiceURL);
    await incoming(bPage, '收到语音来电');
    assert.equal(await native.locator('dialog,h1').count(), 0);
    assert.equal(await native.locator('.call-peer-name').innerText(), 'Demo');
    assert.equal(await captureCount(native), 1, 'The native call must auto-dial once');
    await snapshot('voice-dial');
    const avatar = 'data:image/png;base64,' + fs.readFileSync(path.resolve(__dirname, '../../../../icon.png')).toString('base64');
    await native.evaluate(detail => window.dispatchEvent(new CustomEvent('jobsIMPeerAvatar', { detail })), avatar);
    await native.locator('.call-avatar img').waitFor();
    await label(bPage, '接听').click();
    await Promise.all([observeVoice(native), observeVoice(bPage)]);
    await native.waitForFunction(() => document.querySelector('.call-duration')?.textContent > '00:00');
    await label(native, '关闭麦克风').click();
    await label(native, '打开麦克风').waitFor();
    await snapshot('voice-connected');
    await native.waitForFunction(() => window.hostCapture.states.at(-1) === 'connected');
    const previous = await native.evaluate(() => {
      const host = window.hostCapture;
      host.output = document.querySelector('.call-screen audio');
      window.setCallVisibility('hidden');
      host.output.pause();
      host.output.srcObject.getAudioTracks()[0].dispatchEvent(new Event('unmute'));
      return [host.polls, host.heartbeats];
    });
    await native.waitForFunction(() => !window.hostCapture.output.paused);
    await native.evaluate(() => window.hostCapture.output.pause());
    await native.waitForTimeout(2400);
    assert.deepEqual(await native.evaluate(() => [window.hostCapture.polls, window.hostCapture.heartbeats]), previous);
    await native.evaluate(() => window.setCallVisibility('visible'));
    await native.waitForFunction(previous => {
      const host = window.hostCapture;
      return host.polls > previous[0] && host.heartbeats > previous[1] &&
        host.output === document.querySelector('.call-screen audio') && !host.output.paused;
    }, previous);
    assert.equal(await captureCount(native), 1, 'Resuming a voice call must reuse the microphone');
    await native.evaluate(() => { window.hostCapture.hideOnEnd = true; });
    await label(bPage, '挂断').click();
    await awaitClose();
    assert.equal(await native.evaluate(() => document.visibilityState), 'hidden', 'A terminal reply must win a background transition');
    assert.equal(await native.evaluate(() => window.hostCapture.states.at(-1)), 'ended');
    assert.ok(await native.evaluate(() => window.rtcTestLocal.every(track => track.readyState === 'ended')));
    await callNative('视频通话');
    await native.goto(voiceURL.replace('mode=audio', 'mode=video') + '&incoming=1');
    await incoming(native);
    assert.equal(await captureCount(native), 0, 'A full-screen incoming call needs explicit acceptance');
    await snapshot('video-ringing');
    await label(native, '接听').click();
    await Promise.all([observeMedia(native), observeMedia(bPage)]);
    await native.locator('main[data-live=true] .call-preview video').waitFor();
    await snapshot('video-connected');
    const swap = native.locator('button[data-action=swap]');
    const large = native.locator('button[data-action=restore]');
    const checkPlacement = async expected => {
      await native.locator('main[data-main=' + expected + ']').waitFor();
      assert.ok(await native.evaluate(expected => {
        const box = selector => document.querySelector(selector).getBoundingClientRect();
        const screen = document.querySelector('.call-screen');
        const style = getComputedStyle(screen);
        const hit = box('[data-action=swap]');
        const full = box(expected === 'local' ? '.call-preview video' : '.call-remote');
        const inset = box(expected === 'local' ? '.call-remote' : '.call-preview video');
        const same = ['x', 'y', 'width', 'height'].every(key => Math.abs(inset[key] - hit[key]) < 1);
        const audible = screen.querySelector('audio');
        return same && full.width >= innerWidth - 1 && full.height >= innerHeight - 1 &&
          inset.left >= parseFloat(style.paddingLeft) - 1 && inset.top >= parseFloat(style.paddingTop) - 1 &&
          inset.right <= innerWidth - parseFloat(style.paddingRight) + 1 && inset.bottom <= box('.call-controls').top &&
          audible === window.rtcTestOutput && !audible.paused && audible.srcObject === window.rtcTestAudioStream;
      }, expected), 'The ' + expected + ' picture fills the screen, the inset stays in bounds, and the audio element is reused');
    };
    await native.evaluate(() => { window.rtcTestAudioStream = window.rtcTestOutput.srcObject; });
    await checkPlacement('remote');
    const start = await swap.boundingBox();
    await native.mouse.move(start.x + start.width / 2, start.y + start.height / 2);
    await native.mouse.down();
    await native.mouse.move(1, 842, { steps: 10 });
    await native.mouse.up();
    const moved = await swap.boundingBox();
    assert.ok(moved.x < start.x - 80 && moved.y > start.y + 80);
    await checkPlacement('remote');
    await swap.click();
    await checkPlacement('local');
    await snapshot('video-local-main');
    await large.click();
    await checkPlacement('remote');
    await native.setViewportSize({ width: 844, height: 390 });
    await native.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
    await checkPlacement('remote');
    await swap.click();
    await checkPlacement('local');
    await snapshot('video-swapped-landscape');
    await large.click();
    await checkPlacement('remote');
    await label(native, '关闭摄像头').click();
    await native.locator('.call-preview video').waitFor({ state: 'hidden' });
    await native.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
    await snapshot('video-landscape');
    await label(native, '挂断').click();
    await awaitClose();
    await bPage.getByText('通话已结束', { exact: true }).waitFor();
    await label(bPage, '关闭').click();
    await callNative('语音通话');
    await native.goto(voiceURL + '&incoming=1');
    await incoming(native, '收到语音来电');
    await label(native, '拒绝').click();
    await awaitClose();
    await bPage.getByText('通话已结束', { exact: true }).waitFor();
    await label(bPage, '关闭').click();
    assert.equal(await captureCount(native), 0);
    await native.setViewportSize({ width: 320, height: 568 });
    await native.evaluate(() => sessionStorage.setItem('denyMic', '1'));
    await native.goto(voiceURL);
    await native.getByText('无法访问麦克风', { exact: true }).waitFor();
    await snapshot('voice-unavailable');
    await label(native, '关闭').click();
    await awaitClose();
    const useHost = async source => native.evaluate(source => sessionStorage.setItem('simulator', source), source);
    const videoURL = voiceURL.replace('mode=audio', 'mode=video');
    await useHost('denied');
    await native.goto(voiceURL);
    await native.getByText('请检查 Mac 的麦克风权限').waitFor();
    assert.equal(await captureCount(native), 0);
    assert.equal(await native.evaluate(() => window.hostCapture.stops), 1);
    await useHost('delayed');
    await native.goto(videoURL);
    await native.waitForFunction(() => window.hostCapture.reads >= 3);
    assert.equal(await native.evaluate(() => window.rtcTestPeers.length), 0, 'Audio alone must not start a video call');
    await label(native, '挂断').click();
    await awaitClose();
    assert.equal(await native.evaluate(() => window.hostCapture.stops), 1);
    await native.goto(videoURL);
    await native.waitForFunction(() => window.hostCapture.reads >= 3);
    await native.evaluate(() => { window.hostCapture.sendVideo = true; });
    await incoming(bPage);
    await label(bPage, '接听').click();
    await Promise.all([observeMedia(native), observeMedia(bPage)]);
    assert.equal(await captureCount(native), 0);
    assert.equal(await bPage.evaluate(() => {
      const probe = document.createElement('canvas').getContext('2d');
      probe.drawImage(document.querySelector('.video-call-remote'), 0, 0, 32, 24);
      return probe.getImageData(16, 12, 1, 1).data[0] > 180;
    }), true, 'Remote video must show the host JPEG');
    await label(native, '关闭摄像头').click();
    assert.equal(await native.evaluate(() => document.querySelector('.call-preview video').srcObject.getVideoTracks()[0].enabled), false);
    await label(native, '打开摄像头').click();
    await native.evaluate(() => { window.hostCapture.lost = true; });
    await native.getByText('请检查 Mac 的摄像头和麦克风权限').waitFor();
    assert.equal(await native.evaluate(() => window.hostCapture.stops), 1);
    await bPage.getByText('通话已结束', { exact: true }).waitFor();
    await label(bPage, '关闭').click();
    await useHost('authorizing');
    for (const end of [bPage, native]) {
      await callNative('语音通话');
      await native.goto(voiceURL + '&incoming=1');
      await incoming(native, '收到语音来电');
      await label(native, '接听').click();
      await native.waitForFunction(() => window.hostCapture.starts === 1);
      await label(end, '挂断').click();
      await awaitClose();
      assert.deepEqual(await native.evaluate(() => [window.hostCapture.stops, window.hostCapture.reads]), [1, 0]);
      assert.equal(await captureCount(native), 0);
      if (end === native) {
        await bPage.getByText('通话已结束', { exact: true }).waitFor();
        await label(bPage, '关闭').click();
      }
    }
    await useHost('delayed');
    await callNative('语音通话');
    const { call: lost } = await request('/calls/active?audio=1', 'GET', undefined, a.token);
    await native.goto(voiceURL + '&incoming=1');
    await incoming(native, '收到语音来电');
    assert.equal(await native.evaluate(() => window.hostCapture.starts), 0);
    await label(native, '接听').click();
    await observeVoice(bPage);
    assert.equal(await captureCount(native), 0);
    await native.waitForFunction(() => document.querySelector('.call-screen audio')?.currentTime > 0);
    const sides = [native, bPage];
    await Promise.all(sides.map(page => hearAudio(page)));
    await native.evaluate(async () => {
      window.setCallVisibility('hidden');
      await window.hostCapture.context.suspend();
    });
    // A suspended WKWebView cannot supply PCM for longer than the foreground watchdog.
    await native.waitForTimeout(5800);
    assert.deepEqual(await native.evaluate(() => [window.hostCapture.stops, window.hostCapture.states.at(-1)]), [0, 'connected']);
    const suspended = await audioStats(bPage);
    await native.evaluate(() => window.setCallVisibility('visible'));
    await native.waitForFunction(() => window.hostCapture.context.state === 'running');
    await hearAudio(bPage, suspended.energy);
    assert.equal(await native.evaluate(() => window.hostCapture.starts), 1);
    await Promise.all(sides.map(page => label(page, '关闭麦克风').click()));
    // Drain playout buffers before measuring a complete silent interval in both directions.
    await native.waitForTimeout(1500);
    const muted = await Promise.all(sides.map(audioStats));
    await native.waitForTimeout(1250);
    const silent = await Promise.all(sides.map(audioStats));
    for (const [index, page] of sides.entries()) {
      const duration = silent[index].duration - muted[index].duration;
      const delta = silent[index].energy - muted[index].energy;
      // Opus may decode digital silence one signed 16-bit quantization step away from zero.
      const silence = 1.5 / 32767;
      assert.ok(duration > .8 && delta >= 0 && delta <= duration * silence ** 2 && silent[index].level <= silence,
        'Both receivers must decode silence while muted: ' + JSON.stringify({ index, duration, delta, level: silent[index].level }));
      assert.deepEqual(await page.evaluate(() => window.rtcTestPeers.at(-1).getSenders()
        .map(sender => [sender.track.kind, sender.track.enabled])), [['audio', false]]);
    }
    await Promise.all(sides.map(page => label(page, '打开麦克风').click()));
    await Promise.all(sides.map((page, index) => hearAudio(page, silent[index].energy)));
    console.log('PASS: both receivers decode sound, silence with both microphones off, and sound again after unmuting');

    await native.evaluate(() => {
      window.rtcTestLocal = window.rtcTestPeers.at(-1).getSenders().map(sender => sender.track);
      window.rtcTestOutput = document.querySelector('.call-screen audio');
    });
    // Crash just the remote fixture renderer. No visibility callback or /hangup can help the surviving client.
    const cdp = await bPage.context().newCDPSession(bPage);
    const crashed = bPage.waitForEvent('crash');
    const began = Date.now();
    void cdp.send('Page.crash').catch(() => {});
    await crashed;
    await native.waitForFunction(() => window.bridgeClosed === 1, null, { timeout: 15000 });
    const elapsed = Date.now() - began;
    assert.ok(elapsed <= 15000, 'Peer disappearance took ' + elapsed + ' ms to close the surviving call');
    assert.ok(await native.evaluate(() => window.hostCapture.stops === 1 && window.hostCapture.context.state === 'closed' &&
      window.rtcTestPeers.at(-1).connectionState === 'closed' && window.rtcTestLocal.every(track => track.readyState === 'ended') &&
      window.rtcTestOutput.paused && window.rtcTestOutput.srcObject === null));
    assert.ok(['ended', 'expired'].includes((await request('/calls/' + lost.id, 'GET', undefined, a.token)).state));
    bPage = await makePage();
    await login(bPage, b, a);
    await native.goto(voiceURL);
    await incoming(bPage, '收到语音来电');
    await label(bPage, '接听').click();
    await observeVoice(bPage);
    await Promise.all([hearAudio(native), hearAudio(bPage)]);
    await label(native, '挂断').click();
    await awaitClose();
    assert.equal(await native.evaluate(() => window.hostCapture.stops), 1);
    await bPage.getByText('通话已结束', { exact: true }).waitFor();
    await label(bPage, '关闭').click();
    console.log('PASS: peer renderer crashed; full-screen survivor closed in ' + elapsed + ' ms, released capture and successfully redialed');
    console.log('PASS: simulator bridge PCM and JPEG over WebRTC, late frames, permission denial, cancellation, mute, camera toggle, stream loss, cleanup and no default capture');
    console.log('PASS: echo control constraints, video-only previews, one remote audio sink, native voice heartbeat handoff, resumed audio graph, inset drag, swap and rotation');
    await native.evaluate(() => sessionStorage.clear());
    await native.goto(seed.server + '/rtc-call/?conversationId=' + direct.id + '&locale=zh-Hans');
    await native.waitForTimeout(2000);
    await label(native, '视频通话').click();
    await incoming(bPage);
    const { call: revoked } = await request('/calls/active', 'GET', undefined, b.token);
    await request('/blocks/' + a.user.id, 'PUT', {}, b.token);
    await assert.rejects(request('/calls/' + revoked.id + '/accept', 'POST', {}, b.token), error => error.status === 403);
    await native.getByText('通话已结束', { exact: true }).waitFor();
    assert.deepEqual(errors, []);
    console.log('PASS: real TLS/PG/JetStream; two WebRTC browser accounts; bidirectional video+audio and microphone-only RTP; pre-consent SDP isolation, legacy compatibility, device exclusivity; mute/camera/decline/hangup, permission denial and released tracks; native bridge ⇄ Web; fullscreen auto-dial, incoming consent, timer, late avatar, video preview, rotation and close');
  } finally {
    await browser.close();
  }
}
go().catch(error => { console.error(error); process.exitCode = 1; });
