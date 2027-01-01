// Created by Jobs on 2026年12月17日，星期四.
const assert = require("node:assert/strict");
const https = require("node:https");
const path = require("node:path");
const fs = require("node:fs");
const { randomUUID } = require("node:crypto");

function debugGateway(receipt) {
  const marker = path.join(path.dirname(receipt), "host-chat-debug-owner");
  assert.equal(fs.readFileSync(marker, "utf8").trim(), "jobsim-host-chat-debug-v1");
  const {url, bearer, caFile} = JSON.parse(fs.readFileSync(receipt));
  assert.match(url, /^https:\/\/127\.0\.0\.1:\d+$/);
  const ca = fs.readFileSync(caFile);
  return body => new Promise((resolve, reject) => {
    const req = https.request(url + "/api/host-chat", {
      method: "POST", ca, headers: {Authorization: "Bearer " + bearer, "Content-Type": "application/json"},
    }, response => {
      let result = "";
      response.on("data", chunk => { result += chunk; });
      response.on("end", () => {
        try {
          const data = JSON.parse(result);
          assert.equal(response.statusCode, 200, body.action + ": " + (data.error?.code || response.statusCode));
          resolve(data);
        } catch (error) { reject(error); }
      });
    });
    req.setTimeout(12000, () => req.destroy(Error("JobsIM timeout")));
    req.on("error", reject);
    req.end(JSON.stringify(body));
  });
}

async function checkHostVoiceControls(browser) {
  const page = await browser.newPage({viewport: {width: 320, height: 560}});
  page.setDefaultTimeout(6000);
  try {
    const origin = "https://voice-control.jobsim.test/";
    await page.route(origin, route => route.fulfill({
      contentType: "text/html", body: '<html lang="zh-CN"><body><main></main></body></html>'
    }));
    await page.goto(origin);
    await page.addScriptTag({path: path.resolve(__dirname, "../../../../项目代码/项目依赖/JobsIMKits/项目代码/Web/JobsIMHostChat.js")});
    await page.evaluate(() => {
      let fixture;
      window.events = [];
      navigator.mediaDevices.getUserMedia = async () => {
        window.events.push("microphone");
        throw new DOMException("denied", "NotAllowedError");
      };
      window.mount = (kind, enabled) => {
        fixture?.dispose();
        const api = kind === "group" ? JobsIMChatRoom : JobsIMDirectChat;
        fixture = api.mountPanel(document.querySelector("main"), {
          resolveTarget() {
            return {
              kind, conversationId: "controls", listMessages: () => [],
              voiceCall: enabled ? {
                async signal({action}) {
                  window.events.push(action);
                  return {state: "idle", remaining_ms: 900000};
                }
              } : undefined,
            };
          }
        });
      };
      window.changeLanguage = lang => {
        document.documentElement.lang = lang;
        fixture.setLabels({});
      };
    });
    for (const [kind, enabled] of [["direct", false], ["group", true]]) {
      await page.evaluate(([kind, enabled]) => mount(kind, enabled), [kind, enabled]);
      await page.locator(".composer").waitFor();
      assert.equal(await page.locator(".voice").count(), 0);
      assert.deepEqual(await page.evaluate(() => window.events), []);
    }
    await page.evaluate(() => mount("direct", true));
    await page.getByRole("button", {name: "语音通话"}).waitFor();
    assert.ok(!(await page.evaluate(() => window.events)).includes("microphone"));
    await page.evaluate(() => changeLanguage("en"));
    await page.getByRole("button", {name: "Voice call"}).click();
    await page.getByText("Allow microphone access").waitFor();
    assert.ok(await page.locator(".voice").evaluate(row => row.scrollWidth <= row.clientWidth));
    assert.ok(await page.locator(".composer textarea").isEnabled());
    assert.ok(!(await page.evaluate(() => window.events)).includes("voice_offer"));
    await checkNegotiationTimeout(page);
  } finally {
    await page.close();
  }
}

async function checkNegotiationTimeout(page) {
  await page.clock.install();
  await page.evaluate(() => {
    // Exercise an uncooperative transport without opening a device or a network socket.
    window.RTCPeerConnection = class {
      iceGatheringState = "complete";
      addTrack() {}
      close() {}
      async setRemoteDescription() {}
      async createOffer() { return {sdp: "offer"}; }
      async createAnswer() { return {sdp: "answer"}; }
      async setLocalDescription(description) { this.localDescription = description; }
    };
    const tracks = [];
    navigator.mediaDevices.getUserMedia = async () => {
      const track = {stopped: false, stop() { this.stopped = true; }};
      tracks.push(track);
      return {getAudioTracks: () => [track], getTracks: () => [track]};
    };
    const probes = [];
    for (const stall of ["voice_offer", "voice_accept", "voice_answer"]) {
      const root = document.createElement("section");
      document.body.append(root);
      const probe = {root, stall, ended: []};
      probes.push(probe);
      probe.panel = JobsIMDirectChat.mountPanel(root, {
        resolveTarget: () => ({
          kind: "direct", conversationId: stall, listMessages: () => [],
          voiceCall: {async signal({action, signal, call_id}) {
            if (action === "voice_poll") return stall === "voice_offer" || probe.request
              ? {state: "idle"} : {state: "ringing", direction: "incoming", id: stall};
            if (action === "voice_end") { probe.ended.push(call_id); return {}; }
            if (action === stall) {
              probe.request = signal;
              return new Promise(resolve => { probe.complete = resolve; });
            }
            return {state: "accepted", offer: "offer"};
          }},
        }),
      });
    }
    window.negotiation = {probes, tracks};
  });
  await page.evaluate(() => {
    for (const {root} of window.negotiation.probes) {
      root.firstElementChild.shadowRoot.querySelector(".voice-start").click();
    }
  });
  assert.ok(await page.evaluate(() => window.negotiation.probes.every(probe => !!probe.request)));
  await page.clock.fastForward(10100);
  assert.deepEqual(await page.evaluate(() => {
    const {probes, tracks} = window.negotiation;
    return [tracks.length, tracks.every(track => track.stopped), probes.every(probe => probe.request.aborted)];
  }), [3, true, true]);
  await page.evaluate(() => window.negotiation.probes[0].complete({state: "ringing", id: "late-offer"}));
  assert.deepEqual(await page.evaluate(() => window.negotiation.probes.map(probe => probe.ended)),
    [["late-offer"], ["voice_accept"], ["voice_answer"]]);
  await page.evaluate(() => window.negotiation.probes.forEach(probe => probe.panel.dispose()));
}

async function checkHostVoice(browser, receipt) {
  const gateway = debugGateway(receipt);
  const first = randomUUID(), second = randomUUID(), scope = randomUUID();
  const buyer = {actor_id: first, peer_id: second};
  const tutor = {actor_id: second, peer_id: first};
  const lookup = await gateway({action: "lookup", actor_id: "admin", peer_id: second});
  const opened = await gateway({...buyer, action: "open", assigned_pair: true});
  const conversation_id = opened.conversation_id;
  assert.equal(lookup.peer_username, opened.peer_username);
  assert.ok(lookup.peer_user_id && conversation_id);
  const message = {...buyer, action: "send_text", conversation_id, client_id: randomUUID(), text: "试讲前留言"};
  const sent = await gateway(message);
  assert.equal((await gateway(message)).id, sent.id);
  assert.equal((await gateway({...tutor, action:"open", assigned_pair:true})).conversation_id, conversation_id);
  assert.ok((await gateway({...tutor, action: "messages", conversation_id})).items.some(item => !item.own && item.id === sent.id));

  const pages = [];
  const errors = [];
  const quota = {voice_scope: scope, voice_seconds: process.env.JOBS_IM_FULL_TRIAL === "1" ? 900 : 9};
  let revoked = false;
  try {
    for (const party of [buyer, tutor]) {
      const page = await browser.newPage({viewport: party === buyer ? {width: 390, height: 844} : {width: 900, height: 650}});
      pages.push(page);
      page.setDefaultTimeout(16000);
      page.on("pageerror", error => errors.push(error.message));
      const origin = "https://voice.jobsim.test/";
      await page.route(origin, route => route.fulfill({contentType: "text/html", body: '<html lang="zh-CN"><body><main></main></body></html>'}));
      await page.goto(origin);
      await page.addScriptTag({path: path.resolve(__dirname, "../../../../项目代码/项目依赖/JobsIMKits/项目代码/Web/JobsIMHostChat.js")});
      await page.exposeFunction("voiceSignal", async ({action, client_id, call_id, sdp}) => {
        assert.match(action, /^voice_(poll|offer|accept|answer|end)$/);
        if (revoked) throw Error("Host permission withdrawn");
        try {
          return await gateway({...party, action, conversation_id, client_id, call_id, sdp, ...quota});
        } catch (error) {
          errors.push(error.message);
          throw error;
        }
      });
      await page.evaluate(conversationId => {
        const createTone = AudioContext.prototype.createOscillator;
        window.tones = 0;
        AudioContext.prototype.createOscillator = function() {
          window.tones++;
          return createTone.call(this);
        };
        const getMic = navigator.mediaDevices.getUserMedia.bind(navigator.mediaDevices);
        navigator.mediaDevices.getUserMedia = async constraints => window.mic = await getMic(constraints);
        window.fixture = JobsIMDirectChat.mountPanel(document.querySelector("main"), {
          resolveTarget() {
            return {kind: "direct", conversationId, listMessages: () => [], voiceCall: {signal: voiceSignal}};
          }
        });
      }, conversation_id);
      await page.getByRole("button", {name: "语音通话"}).waitFor();
    }
    await pages[0].getByRole("button", {name: "语音通话"}).click();
    await pages[1].getByRole("button", {name: "接听"}).click();
    await Promise.all(pages.map(async page => {
      await page.getByText("通话剩余").waitFor();
      await page.waitForFunction(() => {
        const remote = document.querySelector("main > div").shadowRoot.querySelector("audio");
        return remote.srcObject?.getAudioTracks().some(track => !track.muted) && remote.currentTime > 0;
      });
      const countdown = await page.locator(".voice strong").textContent();
      const [minutes, seconds] = countdown.split(":").map(Number);
      assert.ok(minutes * 60 + seconds > 0 && minutes * 60 + seconds <= quota.voice_seconds);
      if (process.env.JOBS_IM_VOICE_CAPTURE && page === pages[0]) {
        await page.screenshot({path: process.env.JOBS_IM_VOICE_CAPTURE});
      }
    }));
    revoked = process.env.JOBS_IM_REVOKE_TRIAL === "1";
    await Promise.all(pages.map(async page => {
      await page.getByText(revoked ? "语音暂不可用" : "通话时长已用完").waitFor({timeout: revoked ? 4500 : (quota.voice_seconds + 7) * 1000});
      if (!revoked) assert.equal(await page.evaluate(() => window.tones), 3);
      assert.equal(await page.evaluate(() => window.mic.getTracks().every(track => track.readyState === "ended")), true);
      assert.equal(await page.locator(".voice-start").isVisible(), false);
      await page.evaluate(() => window.fixture.dispose());
    }));
    if (!revoked) {
      const exhausted = await gateway({...buyer, ...quota, action: "voice_poll", client_id: randomUUID(), conversation_id});
      assert.equal(exhausted.state, "expired");
    }
    assert.deepEqual(errors, []);
  } catch (error) {
    for (const page of pages) console.error("Voice state", await page.locator(".voice").allTextContents());
    console.error(errors);
    throw error;
  } finally {
    await Promise.all(pages.map(page => page.close()));
  }
}
module.exports = { checkHostVoice, checkHostVoiceControls };
