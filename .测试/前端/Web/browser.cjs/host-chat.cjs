// Created by Jobs on 2026年12月12日，星期六.
const assert = require("node:assert/strict");
const path = require("node:path");

async function checkImageCaption(page) {
  await page.evaluate(() => {
    const calls = [];
    const messages = [];
    let authorized = false;
    const session = window.JobsIMDirectChat.mount(document.querySelector("main"), {
      label: "联系客服",
      beforeOpen() { return authorized; },
      shouldPoll() { return false; },
      resolveTarget() {
        calls.push("open");
        return {
          kind: "direct", conversationId: "image-test",
          listMessages() { return messages; },
          senderLabel: message => message.own ? "JobsMe" : "客服",
          sendText() { calls.push("text"); },
          sendImage({file, text, clientId}) {
            calls.push([file.name, text]);
            messages.push({id: "image-1", own: true, clientId, image: true, text, senderName: "debug_test"});
            return {id: "image-1"};
          },
          loadImage({messageId}) { calls.push(messageId); return window.imageFixture.file; }
        };
      }
    });
    window.imageFixture = {calls, session, login() { authorized = true; }};
  });
  const launcher = page.locator(".launcher");
  await launcher.click();
  assert.equal(await page.locator(".panel").count(), 0);
  assert.deepEqual(await page.evaluate(() => window.imageFixture.calls), []);
  await page.evaluate(() => window.imageFixture.login());
  await launcher.click();
  await page.locator(".composer input").evaluate(input => {
    const canvas = document.createElement("canvas");
    return new Promise(resolve => canvas.toBlob(blob => {
      const file = new File([blob], "sample.png", {type: "image/png"});
      const transfer = new DataTransfer();
      transfer.items.add(file);
      window.imageFixture.file = file;
      input.files = transfer.files;
      input.dispatchEvent(new Event("change"));
      resolve();
    }));
  });
  const text = page.locator(".composer textarea");
  await text.fill("一张图和说明");
  await page.locator(".composer .send").click();
  const bubble = page.locator(".message");
  await bubble.locator("img").waitFor();
  assert.equal(await bubble.count(), 1);
  assert.equal(await bubble.locator("p").textContent(), "一张图和说明");
  assert.equal(await bubble.locator(".caption").textContent(), "JobsMe");
  assert.equal(await text.inputValue(), "");
  assert.deepEqual(await page.evaluate(() => window.imageFixture.calls), ["open", ["sample.png", "一张图和说明"], "image-1"]);
  await page.evaluate(() => window.imageFixture.session.dispose());
}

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
    await page.addScriptTag({ path: path.resolve(__dirname, "../../../../项目代码/项目依赖/JobsIMKits/项目代码/Web/JobsIMHostChat.js") });
    for (const name of ["JobsIMDirectChat", "JobsIMChatRoom"]) {
      await page.evaluate(name => {
        window.launcherFixture = window[name].mount(document.querySelector("main"), {
          label: "联系客服", openingMode: "new-page",
          async resolveTarget() { throw Error("Unavailable"); },
          onNavigate() {},
        });
      }, name);
      const button = page.getByRole("button", { name: "联系客服" });
      assert.equal((await button.boundingBox()).width, 48);
      await button.hover();
      await page.waitForFunction(() => document.querySelector("main > div").shadowRoot.querySelector(".launcher").offsetWidth > 80);
      const icon = button.locator("svg[data-jobsim-support]");
      assert.equal(await icon.getAttribute("aria-hidden"), "true");
      assert.equal(await icon.locator("circle").getAttribute("fill"), "#407FE2");
      assert.ok(await icon.evaluate(svg => svg.nextElementSibling.textContent === "联系客服"));
      await page.evaluate(() => window.launcherFixture.setLabel("Contact support"));
      const localized = page.getByRole("button", { name: "Contact support" });
      await localized.click();
      await page.getByRole("button", { name: "打开失败，点此重试" }).waitFor();
      assert.equal(await page.locator("svg[data-jobsim-support]").count(), 1);
      await page.mouse.move(0, 0);
      await page.evaluate(() => window.launcherFixture.dispose());
      assert.equal(await page.locator("svg[data-jobsim-support]").count(), 0);
      await checkHistoryAndRevocation(page, name);
    }
    await checkImageCaption(page);
    const {checkChatLifecycle, checkLongHistory, checkPreviewCleanup} = require("./host-history.cjs");
    await checkChatLifecycle(page);
    await checkLongHistory(page);
    await checkPreviewCleanup(page);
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

async function checkHistoryAndRevocation(page, name) {
  await page.evaluate(name => {
    const calls = [];
    const history = [];
    const denied = Object.assign(Error("Denied"), {status: 403});
    let revoked = false;
    const panel = window[name].mountPanel(document.querySelector("main"), {
      textOnly: true,
      shouldPoll: () => false,
      resolveTarget: () => ({
        kind: name === "JobsIMDirectChat" ? "direct" : "group",
        conversationId: name,
        listMessages() {
          if (revoked) throw denied;
          return history;
        },
        sendText: intent => new Promise((resolve, reject) => calls.push({...intent, resolve, reject})),
      }),
    });
    window.delivery = {panel, calls, history, revoke: () => { revoked = true; }};
  }, name);
  const draft = page.locator("textarea");
  const send = page.locator(".composer .send");
  await draft.fill("history first");
  await send.click();
  await page.evaluate(() => {
    const {calls, history, panel} = window.delivery;
    history.push({own: true, id: "confirmed", clientId: calls[0].clientId, text: calls[0].text});
    return panel.refresh();
  });
  assert.ok(await draft.isEnabled());
  assert.ok(await send.isEnabled());
  await draft.fill("still pending");
  await send.click();
  await page.evaluate(() => window.delivery.calls[0].reject(Error("late failure")));
  assert.ok(await send.isDisabled());
  assert.equal(await page.locator("article.own").count(), 2);
  assert.equal(await page.locator(".resend").count(), 0);
  await page.evaluate(() => {
    window.delivery.revoke();
    return window.delivery.panel.refresh();
  });
  assert.ok(await page.evaluate(() => window.delivery.calls[1].signal.aborted));
  assert.ok(await draft.isHidden());
  await page.evaluate(() => window.delivery.calls[1].resolve({id: "late"}));
  assert.equal(await page.locator("article").count(), 0);
  await page.evaluate(() => window.delivery.panel.dispose());
}

module.exports = { checkHostChat };

if (require.main === module) {
  const { chromium } = require(process.env.JOBSIM_PLAYWRIGHT_MODULE || "playwright");
  (async () => {
    const browser = await chromium.launch({
      args: process.env.JOBS_IM_TEST_READY_FILE ? ["--use-fake-device-for-media-stream", "--use-fake-ui-for-media-stream"] : [],
      executablePath: process.env.BROWSER_EXECUTABLE || "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
    });
    try {
      await checkHostChat(browser);
      await require("./host-voice.cjs").checkHostVoiceControls(browser);
      if (process.env.JOBS_IM_TEST_READY_FILE) {
        await require("./host-teacher.cjs").checkHostTeacher(chromium, process.env.JOBS_IM_TEST_READY_FILE);
        console.log("Host teacher registration and mandatory initial password rotation passed");
        await require("./host-voice.cjs").checkHostVoice(browser, process.env.JOBS_IM_TEST_READY_FILE);
        console.log("Host voice two-party WebRTC regression passed");
      }
      console.log("Host chat browser regression passed");
    } finally {
      await browser.close();
    }
  })().catch(error => {
    console.error(error);
    process.exitCode = 1;
  });
}
