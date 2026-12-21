// Created by Jobs on 2026年12月12日，星期六.
const assert = require("node:assert/strict");
const { randomUUID } = require("node:crypto");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const { installChatFixture } = require("../会话接口夹具.cjs");

module.exports = async function chatFeedback(browser, url, check) {
  const context = await browser.newContext({
    viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true, locale: "zh-CN",
    geolocation: { latitude: 31.23456, longitude: 121.23345 }, permissions: ["geolocation"],
  });
  const page = await context.newPage();
  page.setDefaultTimeout(6500);
  const samplePoster = Buffer.from(await page.evaluate(() => {
    const canvas = document.createElement("canvas");
    canvas.width = canvas.height = 16;
    const context = canvas.getContext("2d");
    context.fillStyle = "#3a906d";
    context.fillRect(0, 0, 16, 16);
    return canvas.toDataURL("image/jpeg").split(",")[1];
  }), "base64");
  const fixture = await installChatFixture(page, { featureOverrides: { groups: true, mentions: true, role_admission: true } });
  const original = fixture.seed().conversations[0];
  const [peerId, actorId] = [fixture.messages[0].senderId, fixture.messages[1].senderId];
  const secondId = randomUUID(), videoId = randomUUID(), videoObject = randomUUID();
  const lin = { id: peerId, displayName: "林间", username: "lin_fixture" };
  const second = { id: secondId, displayName: "同事乙", username: "other_fixture" };
  const video = {
    ...fixture.messages[1], id: videoId, clientMsgId: randomUUID(), sequence: "3",
    text: "测试视频.mp4", type: "video", attachmentId: videoObject,
  };
  fixture.messages.push(video);
  original.cursor = video.sequence;
  let requests = [peerId, peerId, secondId].map(requesterId => ({
    id: randomUUID(), requesterId, recipientId: actorId, state: "pending",
  }));
  let created;
  const groupMessages = [];
  const existingGroup = { ...original, id: randomUUID(), kind: "group", state: "active", title: "目录中的旧群" };
  const locationAttempts = [];
  let releaseLocation;
  const holdLocation = new Promise(resolve => { releaseLocation = resolve; });
  let receivedOriginal = 0;
  const videoChunks = [];
  const uploadObjects = new Map();
  const sampleVideo = path.join(__dirname, "../../Android/InstrumentationAssets/avatar-with-audio.mp4");
  const localFiles = fs.mkdtempSync(path.join(os.tmpdir(), "jobsim-browser-album-"));
  const largeVideo = path.join(localFiles, "长视频.mp4");
  const interruptedVideo = path.join(localFiles, "中断视频.mp4");
  fs.copyFileSync(sampleVideo, largeVideo);
  fs.copyFileSync(sampleVideo, interruptedVideo);
  const largeBytes = 65 * 1024 * 1024;
  fs.truncateSync(largeVideo, largeBytes);
  let releaseChunk, releaseInterrupted;
  const holdChunk = new Promise(resolve => { releaseChunk = resolve; });
  const holdInterrupted = new Promise(resolve => { releaseInterrupted = resolve; });
  await page.route("**/api/contacts", route => route.fulfill({ json: { items: [lin, second], requests } }));
  await page.route("**/api/contacts/requests/*/*", route => {
    const id = new URL(route.request().url()).pathname.split("/").at(-2);
    requests = requests.filter(row => row.id !== id);
    return route.fulfill({ json: {} });
  });
  await page.route("**/api/conversations", route => {
    if (route.request().method() === "GET") {
      return route.fulfill({ json: { items: created ? [created, original] : [original] } });
    }
    const body = route.request().postDataJSON();
    assert.equal(body.contactSelection, true);
    assert.deepEqual(new Set(body.memberIds), new Set([peerId, secondId]));
    created = {
      ...original, kind: "group", id: randomUUID(), title: body.title,
      memberIds: [actorId, ...body.memberIds], state: "active", cursor: "0",
    };
    return route.fulfill({ json: created });
  });
  await page.route("**/api/conversations/*", route => {
    if (created && new URL(route.request().url()).pathname.endsWith("/" + created.id)) {
      return route.fulfill({ json: created });
    }
    return route.fallback();
  });
  await page.route("**/api/conversations/groups?*", route =>
    route.fulfill({ json: { items: created ? [existingGroup, created] : [existingGroup], nextCursor: "" } }));
  await page.route("**/api/conversations/*/members?*", route =>
    route.fulfill({ json: { items: [{ id: actorId, displayName: "Jobs", username: "chat_fixture" }, lin, second] } }));
  await page.route("**/api/conversations/*/message-results", route => {
    const body = route.request().postDataJSON();
    if (created && new URL(route.request().url()).pathname.includes(created.id)) {
      const row = groupMessages.find(message => message.clientMsgId === body.clientMsgId);
      return row ? route.fulfill({ json: row }) : route.fulfill({ status: 404, json: { error: { code: "MESSAGE_RESULT_NOT_FOUND" } } });
    }
    if (locationAttempts.includes(body.clientMsgId)) {
      return route.fulfill({ status: 404, json: { error: { code: "MESSAGE_RESULT_NOT_FOUND" } } });
    }
    return route.fallback();
  });
  await page.route("**/api/conversations/*/messages*", async route => {
    const path = new URL(route.request().url()).pathname;
    if (!path.endsWith("/messages")) return route.fallback();
    if (created && path.includes(created.id)) {
      if (route.request().method() === "GET") return route.fulfill({ json: { items: groupMessages, cursor: created.cursor } });
      const body = route.request().postDataJSON();
      assert.equal(body.sendAdmission, created.sendAdmission);
      const row = { ...fixture.messages[1], ...body, id: randomUUID(), conversationId: created.id, sequence: String(groupMessages.length + 1) };
      groupMessages.push(row);
      created.cursor = row.sequence;
      return route.fulfill({ json: row });
    }
    if (route.request().method() === "GET") {
      return route.fallback();
    }
    const body = route.request().postDataJSON();
    if (body.text.startsWith("https://maps.apple.com/")) {
      locationAttempts.push(body.clientMsgId);
      if (locationAttempts.length === 1) {
        await holdLocation;
        return route.abort("timedout");
      }
    }
    return route.fallback();
  });
  await page.route("**/api/media/" + videoObject + "/poster", route =>
    route.fulfill({ contentType: "image/jpeg", body: samplePoster }));
  await page.route("**/api/media/" + videoObject, route => {
    receivedOriginal++;
    return route.fulfill({ status: 404 });
  });
  await page.route("**/api/media/video-uploads", route => {
    const body = route.request().postDataJSON();
    assert.equal(body.conversationId, original.id);
    const upload = { ...body, state: "prepared", received: "0" };
    uploadObjects.set(body.requestId, { upload, id: randomUUID() });
    return route.fulfill({ json: upload });
  });
  await page.route("**/api/media/video-uploads/**", async route => {
    const url = new URL(route.request().url());
    const [requestId, action] = url.pathname.split("/").slice(4);
    const entry = uploadObjects.get(requestId);
    if (!entry) return route.fulfill({ status: 404, json: { error: { code: "UPLOAD_NOT_FOUND" } } });
    const { upload, id } = entry;
    if (action === "poster") {
      const bytes = route.request().postDataBuffer();
      assert(bytes.length <= 512 * 1024 && bytes.length > 1 && bytes[0] === 0xff && bytes[1] === 0xd8);
      entry.poster = bytes;
    } else if (action === "finish") {
      assert.equal(upload.received, upload.size);
      assert(entry.poster);
      Object.assign(upload, { id, contentType: "video/mp4", state: "committed" });
    } else if (route.request().method() === "PUT") {
      const offset = Number(url.searchParams.get("offset"));
      const length = route.request().postDataBuffer().length;
      assert.equal(offset, Number(upload.received));
      assert(length <= 2 * 1024 * 1024 && length > 0);
      videoChunks.push({ name: upload.name, offset, length });
      upload.received = String(offset + length);
      if (offset === 0) await (upload.name === "长视频.mp4" ? holdChunk : holdInterrupted);
    }
    return route.fulfill({ json: upload }).catch(() => {});
  });
  await page.route(/\/api\/media\/[0-9a-f-]{36}\/poster$/, route => {
    const object = [...uploadObjects.values()].find(value => route.request().url().endsWith("/" + value.id + "/poster"));
    return object?.poster ? route.fulfill({ body: object.poster, contentType: "image/jpeg" }) : route.fallback();
  });
  const contacts = page.locator('.rail-links button[aria-label="联系人"]');
  const messages = page.locator(".message-tab-wrap > button");
  try {
    await page.goto(url);
    await check("same requester occupies one badge slot until the last pending request is handled", async () => {
      await contacts.locator(".tab-count", { hasText: "2" }).waitFor();
      await contacts.tap();
      await page.getByRole("button", { name: /新的朋友/ }).tap();
      await page.locator(".contact-request").first().locator("button").first().tap();
      await page.waitForFunction(() => document.querySelectorAll(".contact-request").length === 2);
      assert.equal(await contacts.locator(".tab-count").textContent(), "2");
      await page.locator(".contact-request").first().locator("button").first().tap();
      await contacts.locator(".tab-count", { hasText: "1" }).waitFor();
      await page.locator(".contact-request").first().locator("button").last().tap();
      await page.getByRole("dialog").waitFor({ state: "hidden" });
      assert.equal(await contacts.locator(".tab-count").count(), 0);
    });
    await check("video poster paints from the authorized JPEG before requesting the original", async () => {
      await messages.tap();
      await page.locator(".conversation-row").first().tap();
      const poster = page.getByRole("button", { name: video.text });
      await poster.waitFor();
      await page.waitForFunction(() => document.querySelector(".video-poster img")?.naturalWidth === 16);
      const rgb = await poster.locator("img").evaluate(image => {
        const canvas = document.createElement("canvas"), context = canvas.getContext("2d");
        canvas.width = canvas.height = 1;
        context.drawImage(image, 0, 0, 1, 1);
        return [...context.getImageData(0, 0, 1, 1).data.slice(0, 3)];
      });
      assert(rgb[1] > rgb[0] + 40, JSON.stringify(rgb));
      assert.equal(receivedOriginal, 0);
    });
    await check("typing @ selects an inline member and sends structured mention metadata", async () => {
      const draft = page.locator(".composer textarea");
      await draft.fill("@lin");
      await page.locator(".inline-mention-choices button").filter({ hasText: lin.displayName }).tap();
      assert.match(await draft.inputValue(), /@lin_fixture/);
      const posted = page.waitForRequest(request => request.method() === "POST" &&
        new URL(request.url()).pathname === "/api/conversations/" + original.id + "/messages");
      await page.locator(".send-button").tap();
      assert.deepEqual((await posted).postDataJSON().mentionedUserIds, [peerId]);
      await page.waitForFunction(() => !document.querySelector(".composer textarea").value);
      await page.waitForFunction(() => document.querySelector(".thread-body").textContent.includes("@lin_fixture"));
    });
    await check("location is visible before network completion and explicitly resends the original ID", async () => {
      const draft = page.locator(".composer textarea");
      await page.locator(".composer-add-button").tap();
      await page.locator('.composer-tools button[aria-label="位置"]').tap();
      await page.getByRole("dialog").getByRole("button", { name: "发送", exact: true }).tap();
      await page.locator(".thread-body").getByRole("link", { name: "位置" }).waitFor();
      await page.locator(".message-retry").waitFor();
      assert.equal(await draft.inputValue(), "");
      releaseLocation();
      await page.locator(".message-retry").tap();
      await page.locator(".message-retry").waitFor({ state: "hidden" });
      assert.equal(locationAttempts.length, 2);
      assert.equal(locationAttempts[0], locationAttempts[1]);
    });
    await check("recall has one countdown control and becomes disabled after expiry", async () => {
      await page.clock.install();
      const message = page.locator(".thread-body article.message").filter({ has: page.locator(".video-poster") });
      await message.focus();
      await message.locator('.message-actions button[aria-label="管理"]').tap();
      await message.locator(".message-menu").getByText("撤回", { exact: true }).tap();
      const confirm = page.getByRole("dialog").locator(".recall-confirm");
      assert.match(await confirm.textContent(), /^撤回 +\d:\d\d$/);
      assert.equal(await page.locator(".recall-cancel").evaluate(node => getComputedStyle(node).backgroundColor), "rgba(0, 0, 0, 0)");
      assert.equal(await confirm.isEnabled(), true);
      await page.clock.fastForward(301000);
      assert.equal(await confirm.isDisabled(), true);
      assert.match(await confirm.textContent(), /0:00$/);
      await page.getByRole("dialog").getByRole("button", { name: "取消", exact: true }).tap();
    });
    await check("group creation selects two contacts, opens the thread and updates contact groups", async () => {
      await page.locator('.thread-header button[aria-label="返回"]').tap();
      await contacts.tap();
      await page.locator(".sidebar-heading .icon-button").tap();
      const dialog = page.getByRole("dialog");
      await dialog.getByRole("checkbox", { name: new RegExp(lin.displayName) }).check();
      await dialog.getByRole("checkbox", { name: new RegExp(second.displayName) }).check();
      await dialog.locator('input[name="title"]').fill("新建好友群");
      await dialog.locator("form button").tap();
      await page.locator(".thread-header").getByText("新建好友群").waitFor();
      assert.equal(await page.locator(".thread-header").getByRole("button", { name: "提及" }).count(), 0);
      const sent = page.waitForResponse(response => response.request().method() === "POST" &&
        new URL(response.url()).pathname === "/api/conversations/" + created.id + "/messages");
      await page.locator(".composer textarea").fill("群聊第一条");
      await page.locator(".send-button").tap();
      assert((await sent).ok());
      await page.locator(".thread-body").getByText("群聊第一条").waitFor();
      await page.locator('.thread-header button[aria-label="返回"]').tap();
      await contacts.tap();
      await page.locator(".contact-groups summary").tap();
      await page.locator(".contact-groups").getByText("目录中的旧群").waitFor();
      await page.locator(".contact-groups").getByText("新建好友群").waitFor();
    });
    await check("album video uploads more than 64 MiB by confirmed offset and resumes the same staged object", async () => {
      await messages.tap();
      await page.locator(".conversation-row").filter({ hasNotText: "新建好友群" }).first().tap();
      await page.locator(".composer-add-button").tap();
      const [chooser] = await Promise.all([
        page.waitForEvent("filechooser"), page.getByRole("button", { name: "相册视频" }).tap(),
      ]);
      const firstChunk = page.waitForRequest(request =>
        request.method() === "PUT" && request.url().includes("/api/media/video-uploads/"),
      { timeout: 15000 }).catch(error => error);
      await chooser.setFiles(largeVideo);
      await page.locator(".chat-video-upload img").waitFor({ timeout: 15000 });
      const upload = page.locator(".chat-video-progress");
      await upload.waitFor();
      const firstRequest = await firstChunk;
      if (firstRequest instanceof Error) throw firstRequest;
      await upload.tap();
      await page.getByRole("button", { name: /^继续上传/ }).waitFor();
      releaseChunk();
      await upload.tap();
      const videoTile = page.getByRole("button", { name: "长视频.mp4" });
      await videoTile.locator("img").waitFor({ timeout: 20000 });
      assert.equal(videoChunks.at(0).offset, 0);
      assert.equal(videoChunks.at(1).offset, videoChunks.at(0).length);
      assert.equal(videoChunks.filter(row => row.name === "长视频.mp4").reduce((total, row) => total + row.length, 0), largeBytes);
      assert.equal([...uploadObjects.values()].filter(row => row.upload.name === "长视频.mp4").length, 1);
      assert.equal(await page.locator(".thread-body article[aria-label$='长视频.mp4']").count(), 1);
    });
    await check("interrupted album video keeps its poster and failed indicator after reloading", async () => {
      await page.locator('input[accept="video/*"]').setInputFiles(interruptedVideo);
      const row = page.locator(".thread-body article[aria-label$='中断视频.mp4']");
      await row.locator(".chat-video-upload img").waitFor({ timeout: 15000 });
      await row.locator(".chat-video-progress").waitFor();
      await page.reload();
      releaseInterrupted();
      if (!await page.locator(".thread-header button[aria-label='返回']").isVisible()) {
        await page.locator(".conversation-row").filter({ hasNotText: "新建好友群" }).first().tap();
      }
      await row.locator(".chat-video-upload img").waitFor();
      await row.getByRole("img", { name: "上传中断" }).waitFor();
      assert.equal(await row.locator(".chat-video-progress").count(), 0);
    });
  } finally {
    releaseLocation();
    releaseChunk();
    releaseInterrupted();
    await context.close();
    fs.rmSync(localFiles, { recursive: true, force: true });
  }
};
