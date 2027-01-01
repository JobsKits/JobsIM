// Created by Jobs on 2026年12月23日，星期三.
// Synthetic media and local signaling. Browser senders use real replaceTrack without connecting to another device.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const { pathToFileURL } = require("node:url");
const { chromium } = require(process.env.JOBSIM_PLAYWRIGHT_MODULE || "playwright");
const web = path.resolve(__dirname, "../../../../项目代码/大前端代码/PC／Web端代码/Web");

const fixture = `
  import React from "react";
  import { createRoot } from "react-dom/client";
  import { VideoCallDialog, useVideoCall, videoCallLabel } from "/Src/VideoCall.tsx";
  import { callDeviceLabel } from "/Src/VideoCallDevices.tsx";
  import "/Src/styles.css";
  const f = window.fixture = { locale: "zh-CN", videoCallLabel, callDeviceLabel, captures: [], tracks: [], samples: 0 };
  const audio = new AudioContext();
  const canvas = document.createElement("canvas");
  const names = {
    audioinput: ["内置麦克风", "USB Microphone"],
    videoinput: ["前置摄像头", "USB Camera"],
    audiooutput: ["耳机", "Bluetooth Earphones"],
  };
  navigator.mediaDevices.enumerateDevices = async () => {
    if (f.noDevices) return [];
    return Object.entries(names).flatMap(([kind, devices]) =>
      devices.map((label, index) => ({ kind, deviceId: kind + index, label })));
  };
  navigator.mediaDevices.getUserMedia = async constraints => {
    f.captures.push(constraints);
    if (f.denied) throw new DOMException("Fixture", "NotAllowedError");
    const stream = new MediaStream();
    for (const kind of ["audio", "video"]) {
      if (!constraints[kind]) continue;
      const source = kind === "audio" ? audio.createMediaStreamDestination().stream : canvas.captureStream(2);
      const track = source.getTracks()[0];
      track.getSettings = () => ({
        deviceId: constraints[kind].deviceId?.exact || kind + "input0",
        facingMode: constraints[kind].deviceId?.exact === "videoinput1" ? "environment" : "user",
      });
      f.tracks.push(track);
      stream.addTrack(track);
    }
    if (f.delayCapture) await new Promise(resolve => { f.releaseCapture = resolve; });
    return stream;
  };
  Object.defineProperty(HTMLAudioElement.prototype, "sinkId", { get() { return this.output || ""; } });
  HTMLAudioElement.prototype.setSinkId = async function (value) {
    if (f.denied) throw new DOMException("Fixture", "NotAllowedError");
    this.output = value;
  };
  const NativePeer = RTCPeerConnection;
  window.RTCPeerConnection = class {
    native = new NativePeer();
    connectionState = "new";
    iceGatheringState = "complete";
    constructor() { f.peer = this; }
    addTrack(track, stream) {
      const sender = this.native.addTrack(track, stream);
      const replace = sender.replaceTrack.bind(sender);
      sender.replaceTrack = async next => {
        if (f.rejectReplace) throw new DOMException("Fixture", "InvalidModificationError");
        if (f.delayReplace) await new Promise(resolve => { f.releaseReplace = resolve; });
        await replace(next);
      };
    }
    getSenders() { return this.native.getSenders(); }
    async createOffer() { return { type: "offer", sdp: "local\\na=candidate:synthetic" }; }
    async setLocalDescription(description) { this.localDescription = description; }
    async setRemoteDescription() { this.connectionState = "connected"; this.onconnectionstatechange(); }
    async getStats() {
      f.samples++;
      f.received = (f.received || 0) + 95;
      f.lost = (f.lost || 0) + (f.loss || 0);
      return new Map([
        ["rtp", { type: "inbound-rtp", id: "rtp", packetsReceived: f.received, packetsLost: f.lost }],
        ["transport", { type: "transport", selectedCandidatePairId: "active" }],
        ["active", { type: "candidate-pair", currentRoundTripTime: f.delay || 0.02 }],
        ["unused", { type: "candidate-pair", currentRoundTripTime: 1.2 }],
      ]);
    }
    close() { this.native.close(); this.connectionState = "closed"; }
  };
  async function request(url, method, body) {
    if (url.startsWith("/calls/active")) return { call: null };
    if (url.startsWith("/calls/ice")) return { iceServers: [] };
    if (url === "/calls") f.signal = { ...body, direction: "outgoing", state: "connected", answer: "synthetic" };
    return f.signal;
  }
  function App() {
    f.call = useVideoCall({ identity: "fixture", selected: "test", enabled: true, active: true, audioEnabled: true, request });
    return React.createElement(VideoCallDialog, { call:f.call, locale:f.locale, peerName:"林岚" });
  }
  const root = createRoot(document.body);
  (f.render = () => root.render(React.createElement(App)))();
`;

async function run() {
  const { createServer } = await import(pathToFileURL(path.join(web, "node_modules/vite/dist/node/index.js")).href);
  const work = fs.mkdtempSync(path.join(os.tmpdir(), "jobsim-call-devices-"));
  const server = await createServer({
    root: web, configFile: false, publicDir: "Public", cacheDir: path.join(work, "cache"),
    server: { host: "127.0.0.1", port: 0, watch: null, hmr: false },
    plugins: [{
      name: "call-test",
      configureServer(vite) {
        vite.middlewares.use((req, res, next) => {
          if (req.url !== "/") return next();
          res.setHeader("Content-Type", "text/html; charset=utf-8");
          res.end('<!doctype html><script type="module" src="/fixture.js"></script><body>');
        });
      },
      resolveId(id) { if (id === "/fixture.js") return "\0fixture.js"; },
      load(id) { if (id === "\0fixture.js") return fixture; },
    }],
  });
  let browser;
  try {
    await server.listen();
    browser = await chromium.launch({
      executablePath: process.env.BROWSER_EXECUTABLE || "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
      args: ["--mute-audio", "--use-fake-device-for-media-stream"],
    });
    const page = await browser.newPage({ viewport: { width: 1024, height: 800 } });
    const errors = [];
    page.on("pageerror", error => errors.push(error.message));
    const origin = server.resolvedUrls.local[0];
    await page.route("**/*", route => route.request().url().startsWith(origin) ? route.continue() : route.abort());
    await page.goto(origin);
    page.setDefaultTimeout(8000);
    const summary = page.locator(".video-call-devices summary");
    const device = kind => page.locator('select[name="' + kind + '"]');
    const start = async mode => {
      await page.waitForFunction(() => !!window.fixture?.call);
      await page.evaluate(mode => fixture.call.start("test", "林岚", mode), mode);
      await summary.waitFor();
      await summary.focus();
      await page.keyboard.press("Enter");
      await device("audioinput").waitFor();
    };
    const click = async key => {
      const label = await page.evaluate(key => fixture.videoCallLabel(fixture.locale, key), key);
      await page.getByRole("button", { name: label, exact: true }).click();
    };
    const allStopped = () => page.waitForFunction(() => fixture.tracks.every(track => track.readyState === "ended"));
    const idle = () => page.waitForFunction(() => !document.querySelector("select:disabled"));
    const shot = async name => {
      if (process.env.JOBSIM_RTC_DEVICES_REPORT) {
        await page.screenshot({ path: path.join(process.env.JOBSIM_RTC_DEVICES_REPORT, name + ".png") });
      }
    };

    await start("video");
    assert.equal(await summary.innerText(), "通话设备");
    await page.keyboard.press("Escape");
    await device("audioinput").waitFor({ state: "hidden" });
    assert.equal(await page.locator("summary:focus").count(), 1);
    await page.keyboard.press("Enter");
    await device("audioinput").waitFor();
    await shot("desktop");
    await click("mute");
    await click("cameraOff");
    for (const kind of ["audio", "video"]) {
      await device(kind + "input").selectOption(kind + "input1");
      await idle();
      const track = await page.evaluate(kind => {
        const sent = fixture.peer.getSenders().find(item => item.track.kind === kind).track;
        const preview = document.querySelector(".video-call-local").srcObject;
        return {
          deviceId: sent.getSettings().deviceId,
          muted: !sent.enabled,
          oldStopped: fixture.tracks.find(item => item.kind === kind).readyState === "ended",
          local: fixture.call.view.local.getTracks().includes(sent),
          preview: kind === "audio" ? !preview.getAudioTracks().length : preview.getVideoTracks()[0] === sent,
        };
      }, kind);
      assert.deepEqual(track, { deviceId: kind + "input1", muted: true, oldStopped: true, local: true, preview: true });
    }
    await click("unmute");
    await click("cameraOn");
    assert.equal(await page.locator(".video-call-local").evaluate(element => getComputedStyle(element).transform), "none");
    await device("audiooutput").selectOption("audiooutput1");
    await idle();
    assert.equal(await page.locator("audio").evaluate(element => element.sinkId), "audiooutput1");
    await page.evaluate(() => { fixture.denied = true; });
    for (const kind of ["audiooutput", "audioinput"]) {
      await device(kind).selectOption(kind + "0");
      await page.getByRole("alert").waitFor();
      assert.equal(await device(kind).inputValue(), kind + "1");
    }
    await page.evaluate(() => { fixture.denied = false; fixture.rejectReplace = true; });
    await device("videoinput").selectOption("videoinput0");
    await idle();
    assert.equal(await device("videoinput").inputValue(), "videoinput1");
    assert.equal(await page.evaluate(() => fixture.tracks.at(-1).readyState), "ended");
    assert.ok(await page.evaluate(() => fixture.peer.getSenders().every(item => item.track.enabled && item.track.readyState === "live")));
    await page.evaluate(() => { fixture.rejectReplace = false; fixture.loss = 6; });
    const quality = page.locator(".video-call-devices > [role=status]");
    await quality.waitFor();
    assert.equal(await quality.innerText(), "网络不稳定");
    await page.setViewportSize({ width: 320, height: 568 });
    for (const locale of ["en", "zh-TW", "bo", "ja", "fr", "es", "de", "ru", "ko", "zh-CN"]) {
      const expected = await page.evaluate(locale => {
        document.documentElement.dataset.theme = "dark";
        document.documentElement.dataset.font = "large";
        fixture.locale = locale;
        fixture.render();
        return fixture.callDeviceLabel(locale, "devices");
      }, locale);
      await page.getByText(expected, { exact: true }).waitFor();
      if (locale === "en") assert.equal(expected, "Call devices");
      assert.ok(await page.locator(".video-call").evaluate(dialog => dialog.scrollWidth <= dialog.clientWidth + 1), locale);
      assert.ok(await page.locator(".video-call").evaluate(dialog => {
        const actions = dialog.querySelector(".video-call-actions").getBoundingClientRect();
        const devices = dialog.querySelector(".video-call-devices").getBoundingClientRect();
        return actions.bottom <= innerHeight && devices.bottom <= actions.top;
      }), locale);
      if (locale === "en") await shot("mobile");
    }
    await page.evaluate(() => { fixture.loss = 0; });
    await quality.waitFor({ state: "hidden" });
    await page.evaluate(() => { fixture.delay = 0.55; });
    await quality.waitFor();
    await page.evaluate(() => { fixture.delay = 0; fixture.noDevices = true; navigator.mediaDevices.dispatchEvent(new Event("devicechange")); });
    await device("audioinput").waitFor({ state: "detached" });
    await device("audiooutput").selectOption("");
    await device("audiooutput").waitFor({ state: "detached" });
    assert.equal(await page.locator("audio").evaluate(element => element.sinkId), "");
    await page.evaluate(() => { fixture.noDevices = false; });
    await page.getByRole("button", { name: "刷新设备" }).click();
    await device("audioinput").waitFor();
    await page.evaluate(() => { fixture.delayCapture = true; });
    await device("audioinput").selectOption("audioinput0");
    await page.waitForFunction(() => !!fixture.releaseCapture);
    await click("hangup");
    await page.evaluate(() => { fixture.delayCapture = false; fixture.releaseCapture(); });
    await allStopped();

    await page.evaluate(() => {
      fixture.captures = [];
      HTMLAudioElement.prototype.setSinkId = undefined;
    });
    await start("audio");
    assert.equal(await device("videoinput").count(), 0);
    assert.equal(await device("audiooutput").count(), 0);
    assert.equal(await page.locator("video").count(), 0);
    await page.evaluate(() => { fixture.delayReplace = true; });
    await device("audioinput").selectOption("audioinput1");
    await page.waitForFunction(() => !!fixture.releaseReplace);
    assert.ok(await page.evaluate(() => fixture.captures.length === 2 && fixture.captures.every(item => item.video === false)));
    await click("hangup");
    await allStopped();
    const lastSample = await page.evaluate(() => { fixture.releaseReplace(); return fixture.samples; });
    await page.waitForTimeout(2150);
    assert.equal(await page.evaluate(() => fixture.samples), lastSample);

    await page.evaluate(() => { fixture.delayReplace = false; });
    await start("audio");
    await device("audioinput").selectOption("audioinput1");
    await idle();
    await page.evaluate(() => fixture.tracks.at(-1).dispatchEvent(new Event("ended")));
    await summary.waitFor({ state: "detached" });
    await allStopped();
    assert.deepEqual(errors, []);
    console.log("PASS Web call devices: camera, mic, mute, sink, denials, hotplug, weak network, ten locales, audio-only, late capture and replacement cleanup");
  } finally {
    await browser?.close();
    await server.close();
    fs.rmSync(work, { recursive: true });
  }
}

run().catch(error => { console.error(error); process.exitCode = 1; });
