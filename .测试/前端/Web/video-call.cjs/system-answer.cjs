// Created by Jobs on 2026年12月25日，星期五.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { chromium } = require("../../../../.官网/node_modules/playwright-core");

async function verify(browser, root, action, mode) {
  const page = await browser.newPage();
  const id = "823a80b0-468d-4cee-a482-bf4149387023";
  await page.route("**/*", route => {
    const url = new URL(route.request().url());
    if (url.origin !== "https://fixture.invalid") return route.abort();
    const file = path.resolve(root, url.pathname === "/rtc-call/" ? "index.html" : "." + url.pathname);
    if (!file.startsWith(root + path.sep) || !fs.existsSync(file)) return route.abort();
    return route.fulfill({ path: file });
  });
  await page.addInitScript(({ id, action, mode }) => {
    const signal = { id, conversationId: "direct", direction: "incoming", callerId: "caller", mode, state: "ringing" };
    window.probe = { accepts: 0, answers: 0, capture: 0, states: [] };
    const probe = window.probe;
    const capture = navigator.mediaDevices.getUserMedia.bind(navigator.mediaDevices);
    navigator.mediaDevices.getUserMedia = options => {
      probe.capture++;
      probe.video = !!options.video;
      return capture(options);
    };
    window.JobsIMCallBridge = {
      fullscreen: true, audio: true,
      systemAnswerID: action === "answer" ? id : action === "stale" ? "another" : undefined,
      callState(state) { probe.states.push(state); },
      async request(route, method, body) {
        if (route.startsWith("/calls/active")) return { call: signal };
        if (route.startsWith("/calls/ice")) return { iceServers: [] };
        if (route.endsWith("/accept")) {
          probe.accepts++;
          const caller = window.fixtureCaller = new RTCPeerConnection({ iceServers: [] });
          caller.addTransceiver("audio");
          if (mode === "video") caller.addTransceiver("video");
          await caller.setLocalDescription(await caller.createOffer());
          signal.state = "accepted";
          return { ...signal, offer: caller.localDescription.sdp };
        }
        if (route.endsWith("/answer")) {
          await window.fixtureCaller.setRemoteDescription({ type: "answer", sdp: body.answer });
          probe.answers++;
          signal.state = "connected";
        }
        return { ...signal };
      },
    };
  }, { id, action, mode });
  try {
    await page.goto("https://fixture.invalid/rtc-call/?incoming=1&conversationId=direct&mode=" + mode);
    if (action === "answer") {
      await page.waitForFunction(() => window.probe.answers === 1, undefined, { timeout: 20000 });
      const probe = await page.evaluate(() => window.probe);
      assert.equal(probe.accepts, 1);
      assert.equal(probe.capture, 1);
      assert.equal(probe.video, mode === "video");
      assert(!probe.states.includes("incoming"));
      assert.equal(await page.evaluate(() => window.jobsIMSetSystemMute(true)), true);
      assert.equal(await page.evaluate(() => window.jobsIMSetSystemMute(false)), true);
    } else {
      await page.waitForFunction(() => window.probe.states.includes("incoming"));
      const probe = await page.evaluate(() => window.probe);
      assert.equal(probe.capture, 0);
      assert.equal(probe.accepts, 0);
    }
    console.log("PASS", action, mode);
  } catch (error) {
    console.error(await page.evaluate(() => window.probe));
    throw error;
  } finally {
    await page.close();
  }
}

(async () => {
  const root = path.resolve(process.argv[2]);
  assert(fs.existsSync(path.join(root, "index.html")));
  const browser = await chromium.launch({
    executablePath: process.env.BROWSER_EXECUTABLE,
    args: ["--use-fake-device-for-media-stream", "--use-fake-ui-for-media-stream"],
  });
  try {
    for (const action of ["manual", "stale", "answer"]) {
      await verify(browser, root, action, "audio");
    }
    await verify(browser, root, "answer", "video");
  } finally {
    await browser.close();
  }
})().catch(error => { console.error(error); process.exitCode = 1; });
