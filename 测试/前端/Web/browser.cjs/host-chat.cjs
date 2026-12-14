// Created by Jobs on 2026年12月12日，星期六.
const assert = require("node:assert/strict");
const path = require("node:path");

async function checkHostChat(browser) {
  const page = await browser.newPage();
  page.setDefaultTimeout(7000);
  const origin = "https://jobsim-host-fixture.test/";
  await page.route(origin, route => route.fulfill({
    contentType: "text/html",
    body: '<html lang="zh-CN"><body><main></main></body></html>',
  }));
  try {
    await page.goto(origin);
    await page.addScriptTag({ path: path.resolve(__dirname, "../../../../JobsIMKits/Web/JobsIMHostChat.js") });
    await page.evaluate(() => {
      const history = { first: [], next: [] }, calls = [], discards = [];
      let active = "first", denied = false, textOnly = true, fileAttachments;
      const send = (source, intent) => new Promise((resolve, reject) => {
        calls.push({ ...intent, source, resolve, reject });
      });
      const mount = () => window.JobsIMDirectChat.mountPanel(document.querySelector("main"), {
        textOnly, fileAttachments,
        shouldPoll: () => false,
        resolveTarget() {
          const source = active;
          return {
            kind: "direct", conversationId: source,
            listMessages() {
              if (source === "first" && denied) throw Object.assign(Error("Denied"), { status: 403 });
              return history[source];
            },
            sendText: intent => send(source, intent),
            sendFiles: intent => send(source, intent),
            attachmentURL: id => "/attachment/" + id,
            discardFiles({ files }) { discards.push(files.map(file => file.id)); },
          };
        },
      });
      let panel = mount();
      window.hostFixture = {
        calls, history, discards,
        refresh: () => panel.refresh(),
        attachments() {
          panel.dispose();
          textOnly = false;
          fileAttachments = { maxCount: 2, maxBytes: 16 };
          panel = mount();
        },
        switchSource() {
          denied = true;
          active = "next";
          return panel.refresh();
        },
        dispose: () => panel.dispose(),
      };
    });
    const own = page.locator("article.own");
    const send = page.getByRole("button", { name: "发送", exact: true });
    const resend = page.getByRole("button", { name: "重新发送", exact: true });
    const draft = page.locator("textarea");
    const put = async text => {
      await draft.fill(text);
      await send.click();
      await own.getByText(text, { exact: true }).waitFor();
    };
    await send.waitFor();
    assert.equal(await page.locator("input[type=file]").count(), 0);
    await put("本机先显示");
    assert.equal(await draft.inputValue(), "");
    await page.evaluate(() => hostFixture.calls[0].reject(Error("offline")));
    await resend.waitFor();
    assert.equal(await resend.evaluate(button => getComputedStyle(button).color), "rgb(165, 36, 46)");
    await resend.click();
    await page.evaluate(() => {
      window.hostFixture.calls[1].resolve({ id: "legacy-receipt" });
    });
    await resend.waitFor({ state: "hidden" });
    assert.equal(await own.getByText("本机先显示", { exact: true }).count(), 1);
    const ids = await page.evaluate(() => {
      const { history, calls } = hostFixture;
      history.first = [{ id: "legacy-receipt", text: "本机先显示", own: true }];
      return calls.map(call => call.clientId);
    });
    assert.equal(ids[0], ids[1]);
    await page.evaluate(() => hostFixture.refresh());
    assert.equal(await own.getByText("本机先显示", { exact: true }).count(), 1);

    await put("历史先确认");
    await page.evaluate(() => {
      const { history, calls } = hostFixture;
      history.first.push({ id: "polled-receipt", clientId: calls[2].clientId, text: "历史先确认", own: true });
      return hostFixture.refresh();
    });
    await page.evaluate(() => hostFixture.calls[2].reject(Error("late disconnect")));
    assert.equal(await own.getByText("历史先确认", { exact: true }).count(), 1);
    assert.equal(await resend.count(), 0);

    await page.evaluate(() => hostFixture.attachments());
    const files = page.locator("input[type=file]");
    const testFile = (name, size = 1) => ({ name, mimeType: "text/plain", buffer: Buffer.alloc(size, "a") });
    await files.setInputFiles([testFile("a.txt"), testFile("b.txt"), testFile("c.txt")]);
    await page.getByText("文件数量超过上限。", { exact: true }).waitFor();
    await files.setInputFiles([testFile("too-big.txt", 20)]);
    await page.getByText("请选择体积符合要求的非空文件。", { exact: true }).waitFor();
    await files.setInputFiles([testFile("a.txt"), testFile("b.txt")]);
    await put("附件先显示");
    await own.getByText("a.txt", { exact: true }).waitFor();
    await own.getByText("b.txt", { exact: true }).waitFor();
    await page.evaluate(() => {
      const call = hostFixture.calls[3];
      call.files[0].nextChunk = 1;
      call.reject(Object.assign(Error("quota"), { status: 413 }));
    });
    await page.getByText("附件超出剩余空间。", { exact: true }).waitFor();
    await resend.click();
    const attachmentIds = await page.evaluate(() => {
      const { calls, history } = hostFixture;
      const original = calls[3], retried = calls[4];
      if (original.files !== retried.files || retried.files[0].nextChunk !== 1) throw Error("Attachment session changed");
      history.first.push({
        id: "files-receipt", text: original.text, own: true,
        attachments: retried.files.map(({ id, file }) => ({ id, name: file.name })),
      });
      retried.resolve({ id: "files-receipt" });
      return [original.clientId, retried.clientId];
    });
    assert.equal(attachmentIds[0], attachmentIds[1]);
    await own.getByRole("link", { name: "a.txt" }).waitFor();
    assert.equal(await own.getByText("附件先显示", { exact: true }).count(), 1);

    await put("原会话待确认");
    await page.evaluate(() => hostFixture.switchSource());
    await own.getByText("原会话待确认", { exact: true }).waitFor({ state: "hidden" });
    await page.evaluate(() => hostFixture.calls[5].resolve({ id: "stale-receipt" }));
    await put("新会话");
    const source = await page.evaluate(() => {
      hostFixture.dispose();
      const call = hostFixture.calls[6];
      call.resolve({ id: "too-late" });
      return [call.source, call.signal.aborted];
    });
    assert.deepEqual(source, ["next", true]);
    assert.equal(await page.locator("article").count(), 0);
  } finally {
    await page.close();
  }
}

module.exports = { checkHostChat };

if (require.main === module) {
  const { chromium } = require(process.env.JOBSIM_PLAYWRIGHT_MODULE || "playwright");
  (async () => {
    const browser = await chromium.launch({
      executablePath: process.env.BROWSER_EXECUTABLE || "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
    });
    try {
      await checkHostChat(browser);
      console.log("Host chat browser regression passed");
    } finally {
      await browser.close();
    }
  })().catch(error => {
    console.error(error);
    process.exitCode = 1;
  });
}
