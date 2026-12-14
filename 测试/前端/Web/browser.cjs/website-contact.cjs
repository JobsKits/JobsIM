// Created by Jobs on 2026年12月8日，星期二.

const assert = require("node:assert/strict");
const { randomUUID } = require("node:crypto");
const path = require("node:path");

const inboxPath = "/api/admin/website-contact";

async function setup(page, webURL, { admin, enabled, canWrite = true, attachments = false }) {
  const features = { auth_refresh: true, admin_totp_required: false, admin_writes: canWrite, website_contact: enabled };
  const ids = [randomUUID(), randomUUID(), randomUUID()];
  const now = new Date();
  const consultationTime = "2026-12-08T08:00:00.000Z";
  const session = {
    user: { id: randomUUID(), username: "inbox_fixture", displayName: "Fixture", admin },
    deviceId: randomUUID(), familyId: randomUUID(), restoreEpoch: "1", sourceContextId: "personal",
    refreshGeneration: "0", accessExpiresAt: new Date(+now + 600_000).toISOString(),
    idleExpiresAt: new Date(+now + 1_200_000).toISOString(),
    absoluteExpiresAt: new Date(+now + 1_800_000).toISOString(),
  };
  const deploymentId = randomUUID();
  const threadRows = ids.map(id => ({ id, waiting: true, updatedAt: consultationTime }));
  const histories = ids.map((_, index) => [{
    id: randomUUID(), text: "咨询正文 " + index, own: false, senderName: "visitor", createdAt: consultationTime,
  }]);
  const requests = [];
  const replies = [];
  const chunks = [];
  const staged = new Map();
  const downloads = [];
  const visitorFile = { id: randomUUID(), name: "访客文件.txt", size: 7 };
  if (attachments) histories[0][0].attachments = [visitorFile];
  let chunkRetry = false;
  let confirmed = false;
  let holdFirstHistory;
  let missingFirstHistory = false;

  await page.route("**/api/**", async route => {
    const request = route.request();
    const { pathname, searchParams } = new URL(request.url());
    const respond = (json, status = 200) => route.fulfill({ status, json });
    const fail = (status, code) => respond({ error: { code } }, status);
    if (pathname === "/api/bootstrap") return respond({ features, restoreEpoch: "1", deploymentId });
    if (pathname === "/api/auth/login") return respond(session);
    if (pathname === "/api/auth/csrf") return respond({ csrfToken: "website-contact-fixture" });
    if (pathname === "/api/auth/confirm") {
      confirmed = true;
      return route.fulfill({ status: 204 });
    }
    if (pathname.startsWith(inboxPath)) requests.push(pathname);
    if (!confirmed) return fail(401, "AUTH_REQUIRED");
    if (pathname === "/api/auth/context") return respond(session);
    if (pathname === "/api/capabilities") return respond({ features });
    if (pathname === "/api/admin/users") return respond({ items: [] });
    if (pathname === "/api/contacts") return respond({ items: [], requests: [] });
    if (pathname === "/api/conversations") return respond({ items: [] });
    if (!pathname.startsWith(inboxPath)) return fail(404, "NOT_FOUND");
    if (!admin || !enabled) return fail(403, "ADMIN_REQUIRED");
    if (pathname === inboxPath) {
      return searchParams.has("before")
        ? respond({ items: threadRows.slice(2) })
        : respond({ items: threadRows.slice(0, 2), nextCursor: "fixture-cursor" });
    }
    const [, id, operation, fileId, segment, part] = pathname.slice(inboxPath.length).split("/");
    const index = ids.indexOf(id);
    if (index === -1) return fail(404, "NOT_FOUND");
    if (operation === "history") {
      const hold = holdFirstHistory;
      if (index === 0 && hold) await hold;
      if (index === 0 && missingFirstHistory) return fail(404, "NOT_FOUND");
      return respond({ items: histories[index] });
    }
    if (operation === "attachments") {
      assert.equal(request.headers()["x-jobsim-auth-family"], session.familyId);
      if (request.method() === "GET") {
        downloads.push(fileId);
        const file = staged.get(fileId);
        const body = fileId === visitorFile.id ? Buffer.from("visitor") : file && Buffer.concat([...file.chunks.values()]);
        if (!body) return fail(404, "NOT_FOUND");
        return route.fulfill({ body, contentType: "application/octet-stream" });
      }
      assert.equal(request.headers()["x-csrf-token"], "website-contact-fixture");
      if (request.method() === "PUT" && segment === "chunks") {
        assert.equal(request.headers()["content-type"], "application/octet-stream");
        const number = Number(part);
        const body = request.postDataBuffer();
        const name = searchParams.get("name");
        const size = Number(searchParams.get("size"));
        if (!staged.has(fileId)) staged.set(fileId, { id: fileId, name, size, chunks: new Map() });
        const file = staged.get(fileId);
        if (file.chunks.has(number)) assert.deepEqual(file.chunks.get(number), body);
        file.chunks.set(number, body);
        chunks.push({ fileId, number, size: body.length });
        if (!chunkRetry && number === 1) {
          chunkRetry = true;
          return fail(503, "OUTCOME_UNKNOWN");
        }
        return respond({
          id: fileId,
          uploadedBytes: [...file.chunks.values()].reduce((total, chunk) => total + chunk.length, 0),
        });
      }
      if (request.method() === "DELETE") {
        return route.fulfill({ status: staged.delete(fileId) ? 204 : 404 });
      }
    }
    if (operation === "reply" && request.method() === "POST") {
      assert.equal(request.headers()["x-csrf-token"], "website-contact-fixture");
      const payload = request.postDataJSON();
      replies.push(payload);
      if (replies.length === 1) {
        const files = payload.attachments.map(attachment => {
          const { id, name, size } = staged.get(attachment);
          return { id, name, size };
        });
        histories[index].push({
          id: randomUUID(), text: payload.text, own: true, senderName: "support", createdAt: consultationTime,
          attachments: files,
        });
        threadRows[index].waiting = false;
        return fail(503, "OUTCOME_UNKNOWN");
      }
      assert.deepEqual(payload, replies[0]);
      return respond({ id: histories[index].at(-1).id });
    }
    return fail(404, "NOT_FOUND");
  });

  await page.goto(new URL("/admin/#admin-section-website-contact", webURL).href);
  await page.getByRole("button", { name: "登录", exact: true }).click();
  const dialog = page.getByRole("dialog", { name: "登录", exact: true });
  await dialog.locator('input[name="username"]').fill("inbox_fixture");
  await dialog.locator('input[name="password"]').fill("ABc_12");
  await dialog.getByRole("button", { name: "登录", exact: true }).click();
  await dialog.waitFor({ state: "hidden" });

  return {
    ids, requests, replies, chunks, downloads, visitorFile,
    hold(promise) { holdFirstHistory = promise; },
    expireFirst() { missingFirstHistory = true; },
    addHistory(index, count) {
      for (let item = 0; item < count; item++) {
        histories[index].push({
          id: randomUUID(), text: "更多咨询 " + item, own: false, createdAt: consultationTime,
        });
      }
    },
  };
}

async function checkWebsiteContact(browser, webURL, out) {
  for (const role of [{ admin: false, enabled: true }, { admin: true, enabled: false }]) {
    const page = await browser.newPage();
    try {
      const fixture = await setup(page, webURL, role);
      assert.equal(await page.getByRole("link", { name: "官网咨询", exact: true }).count(), 0);
      assert.deepEqual(fixture.requests, []);
    } finally {
      await page.close();
    }
  }

  const page = await browser.newPage({ viewport: { width: 1440, height: 900 } });
  try {
    const fixture = await setup(page, webURL, { admin: true, enabled: true });
    const row = index => page.getByRole("button", { name: new RegExp(`访客 ${fixture.ids[index].slice(0, 8)}`) });
    await page.getByRole("heading", { name: "官网咨询", exact: true }).waitFor();
    await page.getByRole("button", { name: "加载更多", exact: true }).click();
    await row(2).waitFor();
    await page.getByRole("button", { name: "返回", exact: true }).click();
    await row(0).waitFor();

    const pendingHistory = Promise.withResolvers();
    fixture.hold(pendingHistory.promise);
    const requestedFirst = page.waitForRequest(request => request.url().endsWith(inboxPath + "/" + fixture.ids[0] + "/history"));
    await row(0).click();
    await requestedFirst;
    await row(1).click();
    await page.getByText("咨询正文 1", { exact: true }).waitFor();
    pendingHistory.resolve();
    assert.equal(await page.getByText("咨询正文 0", { exact: true }).count(), 0);

    const draft = page.getByRole("textbox", { name: "回复", exact: true });
    const send = page.getByRole("button", { name: "发送", exact: true });
    const inboxRefresh = page.locator(".admin-website-inbox").getByRole("button", { name: "刷新", exact: true });
    const historyRefresh = page.locator(".admin-website-thread").getByRole("button", { name: "刷新", exact: true });
    const language = page.getByRole("combobox", { name: "语言", exact: true });
    await language.selectOption("en");
    assert.equal(await page.getByRole("button", { name: "Refresh", exact: true }).count(), 2);
    await page.getByRole("combobox", { name: "Language", exact: true }).selectOption("zh-CN");
    await historyRefresh.waitFor();

    const inboxRequest = page.waitForRequest(request => new URL(request.url()).pathname === inboxPath);
    await inboxRefresh.click();
    await inboxRequest;
    const historyPath = inboxPath + "/" + fixture.ids[1] + "/history";
    const historyRequest = page.waitForRequest(request => new URL(request.url()).pathname === historyPath);
    await historyRefresh.click();
    await historyRequest;

    const panel = page.locator(".admin-website-contact");
    const thread = page.locator(".admin-website-thread");
    const [panelBox, replyBox, draftBox] = await Promise.all([
      panel.boundingBox(), thread.locator(".admin-website-reply").boundingBox(), draft.boundingBox(),
    ]);
    const bottomGap = panelBox.y + panelBox.height - (replyBox.y + replyBox.height);
    assert.ok(bottomGap >= 0 && bottomGap < 3, "reply fills the panel down to its bottom border");
    assert.ok(draftBox.height >= 100, "desktop reply field uses the extra height");
    assert.ok(panelBox.y + panelBox.height > 840, "consultation fills the visible workspace");
    assert.ok(panelBox.y + panelBox.height <= 900, "the panel fits the desktop viewport");
    if (out) await page.screenshot({ path: path.join(out, "Web-Admin-Website-Contact.png") });

    await draft.fill("😀".repeat(2001));
    assert.ok(await send.isDisabled());
    const reply = "😀".repeat(2000);
    await draft.fill(reply);
    await send.click();
    await page.getByRole("alert").waitFor();
    assert.ok(await draft.inputValue() === reply, "failed reply keeps the original draft");
    await send.click();
    await page.locator(".admin-website-messages").getByText(reply, { exact: true }).waitFor();
    await page.waitForFunction(() => document.querySelector("#admin-website-reply")?.value === "");
    assert.equal(fixture.replies.length, 2);

    fixture.addHistory(1, 24);
    await historyRefresh.click();
    await thread.getByText("更多咨询 23", { exact: true }).waitFor();
    const history = thread.locator(".admin-website-messages");
    assert.ok(await history.evaluate(list => list.scrollHeight > list.clientHeight), "long history scrolls independently");
    assert.equal(await thread.evaluate(section => section.scrollTop), 0);
    assert.ok((await send.boundingBox()).y + (await send.boundingBox()).height <= 900);

    await row(0).click();
    await page.getByText("咨询正文 0", { exact: true }).waitFor();
    assert.equal(await page.getByText("咨询正文 1", { exact: true }).count(), 0);
    fixture.expireFirst();
    await historyRefresh.click();
    await page.locator(".admin-website-thread").getByRole("status").waitFor();
    assert.equal(await page.getByText("咨询正文 0", { exact: true }).count(), 0);
    assert.equal(await send.count(), 0);

    await page.setViewportSize({ width: 360, height: 740 });
    assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth));
    await page.getByRole("button", { name: "返回", exact: true }).click();
    await row(1).waitFor();
    if (out) await page.screenshot({ path: path.join(out, "Web-Admin-Website-Contact-Mobile.png") });
  } finally {
    await page.close();
  }

  const attachmentsPage = await browser.newPage({ viewport: { width: 360, height: 740 }, acceptDownloads: true });
  try {
    const fixture = await setup(attachmentsPage, webURL, { admin: true, enabled: true, attachments: true });
    await attachmentsPage.getByRole("button", { name: new RegExp(`访客 ${fixture.ids[0].slice(0, 8)}`) }).click();
    await attachmentsPage.getByText("咨询正文 0", { exact: true }).waitFor();
    const visitorDownload = attachmentsPage.waitForEvent("download");
    await attachmentsPage.getByRole("button", { name: "下载 访客文件.txt", exact: true }).click();
    assert.equal((await visitorDownload).suggestedFilename(), fixture.visitorFile.name);
    assert.deepEqual(fixture.downloads, [fixture.visitorFile.id]);

    const picker = attachmentsPage.locator('.admin-website-reply input[type="file"]');
    const files = Array.from({ length: 10 }, (_, index) => ({
      name: `回复附件 ${index + 1}.txt`,
      mimeType: "text/plain",
      buffer: Buffer.alloc(index === 0 ? 1024 * 1024 + 5 : 10, index + 34),
    }));
    await picker.setInputFiles(files);
    await attachmentsPage.getByText("每条消息最多可添加 9 个文件", { exact: true }).waitFor();
    assert.equal(fixture.chunks.length, 0);
    await picker.setInputFiles(files.slice(0, 9));
    const send = attachmentsPage.getByRole("button", { name: "发送", exact: true });
    await send.click();
    await attachmentsPage.getByRole("alert").waitFor();
    assert.equal(fixture.replies.length, 0);
    assert.deepEqual(fixture.chunks.map(item => item.number), [0, 1]);
    const firstReply = attachmentsPage.waitForResponse(response => response.request().method() === "POST" && response.url().endsWith("/reply"));
    await send.click();
    await firstReply;
    await attachmentsPage.getByRole("alert").waitFor();
    assert.equal(fixture.replies.length, 1);
    assert.equal(fixture.replies[0].text, "");
    assert.equal(fixture.replies[0].attachments.length, 9);
    assert.equal(fixture.chunks[0].fileId, fixture.chunks[2].fileId);
    assert.deepEqual(fixture.chunks.slice(0, 3).map(item => item.number), [0, 1, 1]);
    await send.click();
    await attachmentsPage.getByRole("button", { name: "下载 回复附件 9.txt", exact: true }).waitFor();
    assert.equal(fixture.replies.length, 2);
    assert.equal(fixture.chunks.length, 11);
    assert.ok(await attachmentsPage.evaluate(() => document.documentElement.scrollWidth <= innerWidth));
  } finally {
    await attachmentsPage.close();
  }

  const readOnlyPage = await browser.newPage();
  try {
    const fixture = await setup(readOnlyPage, webURL, { admin: true, enabled: true, canWrite: false, attachments: true });
    await readOnlyPage.getByRole("button", { name: new RegExp(`访客 ${fixture.ids[0].slice(0, 8)}`) }).click();
    await readOnlyPage.getByRole("button", { name: "下载 访客文件.txt", exact: true }).waitFor();
    assert.equal(await readOnlyPage.getByRole("button", { name: "添加文件", exact: true }).count(), 0);
    assert.equal(await readOnlyPage.getByRole("button", { name: "发送", exact: true }).count(), 0);
  } finally {
    await readOnlyPage.close();
  }
}

module.exports = { checkWebsiteContact };
