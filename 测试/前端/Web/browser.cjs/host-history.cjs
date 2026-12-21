// Created by Jobs on 2026年12月20日，星期日.
const assert = require("node:assert/strict");

async function checkChatLifecycle(page) {
  const result = await page.evaluate(async () => {
    const root = document.querySelector("main");
    const calls = [], navigated = [];
    const launcher = JobsIMDirectChat.mount(root, {
      openingMode: "new-page",
      resolveTarget: ({signal}) => new Promise((resolve, reject) => calls.push({signal, resolve, reject})),
      onNavigate: ({conversationId}) => navigated.push(conversationId),
    });
    const trigger = root.firstElementChild.shadowRoot.querySelector(".launcher");
    const first = launcher.open().catch(() => {});
    launcher.close();
    const second = launcher.open();
    calls[0].reject(Error("late refusal"));
    await first;
    const stillOpening = trigger.disabled;
    calls[1]?.resolve({kind: "direct", conversationId: "fresh"});
    await second;
    launcher.dispose();

    // Keep a reference to each detached panel like a host waiting on a transport.
    let cleanups = 0, detached = 0, stale = 0;
    const late = [];
    for (let i = 0; i < 24; i++) {
      const kind = i % 2 ? "group" : "direct";
      const kit = kind === "direct" ? JobsIMDirectChat : JobsIMChatRoom;
      const panel = kit.mountPanel(root, {
        renderActions: () => () => { cleanups++; },
        resolveTarget: () => ({
          kind, conversationId: String(i),
          listMessages: () => [{id:"same-id", text:"private " + i}],
          sendText: request => new Promise(resolve => late.push({request, resolve})),
        }),
      });
      await new Promise(resolve => setTimeout(resolve));
      const view = root.firstElementChild.shadowRoot.querySelector(".panel");
      if (view.querySelector("article p")?.textContent !== "private " + i) stale++;
      view.querySelector("textarea").value = "still waiting";
      view.querySelector(".send").click();
      panel.dispose();
      panel.dispose();
      if (view.querySelector("article")) detached++;
    }
    for (const {resolve} of late.reverse()) resolve({id:"old"});
    await new Promise(resolve => setTimeout(resolve));
    return {
      aborted: calls[0].signal.aborted, stillOpening, navigated, cleanups, detached, stale,
      late: late.length, cancelled: late.filter(({request}) => request.signal.aborted).length,
      mounted: root.childElementCount,
    };
  });
  console.log("Host switch regression", JSON.stringify(result));
  assert.deepEqual(result, {
    aborted:true, stillOpening:true, navigated:["fresh"], cleanups:24, detached:0, stale:0,
    late:24, cancelled:24, mounted:0,
  });
}

async function checkLongHistory(page) {
  await page.evaluate(() => {
    const root = document.querySelector("main");
    const messages = Array.from({length: 5000}, (_, index) => ({
      id: String(index), text: "row " + index, own: index % 2 === 0,
    }));
    messages.push(messages.at(-1), {id: "", text: "no id"}, {id: "photo", image:true});
    const requests = [];
    const panel = JobsIMChatRoom.mountPanel(root, {
      shouldPoll: () => false,
      resolveTarget: () => ({
        kind: "group", conversationId: "history",
        listMessages: () => messages,
        loadImage: request => new Promise(resolve => requests.push({request, resolve})),
      }),
    });
    window.longHistory = {panel, messages, requests};
  });
  await page.waitForFunction(() => window.longHistory.requests.length === 1);
  const result = await page.evaluate(async () => {
    const {panel, messages, requests} = window.longHistory;
    const shadow = document.querySelector("main > div").shadowRoot;
    const history = shadow.querySelector(".history");
    const first = history.firstElementChild;
    const before = history.childElementCount;
    const start = performance.now();
    await panel.refresh();
    const elapsedMs = Math.round(performance.now() - start);
    const stable = history.firstElementChild === first;
    messages.pop();
    await panel.refresh();
    const aborted = requests[0].request.signal.aborted;
    requests[0].resolve(new Blob([], {type:"image/png"}));
    await Promise.resolve();
    const after = history.childElementCount;
    panel.dispose();
    delete window.longHistory;
    return {before, after, stable, aborted, elapsedMs, detached: history.childElementCount};
  });
  console.log("Host long history regression", JSON.stringify(result));
  assert.deepEqual([result.before, result.after, result.stable, result.aborted, result.detached],
    [5001, 5000, true, true, 0]);
}

async function checkPreviewCleanup(page) {
  await page.evaluate(async () => {
    const create = URL.createObjectURL, revoke = URL.revokeObjectURL;
    const live = new Set();
    URL.createObjectURL = blob => {
      const url = create.call(URL, blob);
      live.add(url);
      return url;
    };
    URL.revokeObjectURL = url => {
      live.delete(url);
      revoke.call(URL, url);
    };
    const canvas = document.createElement("canvas");
    canvas.width = canvas.height = 1;
    const image = await new Promise(resolve => canvas.toBlob(resolve));
    const calls = [], messages = [{id:"first", image:true}];
    const panel = JobsIMDirectChat.mountPanel(document.querySelector("main"), {
      shouldPoll: () => false,
      resolveTarget: () => ({
        kind:"direct", conversationId:"photos",
        listMessages: () => messages,
        loadImage: () => image,
        sendText: ({clientId}) => {
          calls.push(clientId);
          if (calls.length === 1) return {id:" "};
          messages.push({id:"text", text:"retry me", own:true, clientId});
          return {id:"text"};
        },
      }),
    });
    window.previews = {panel, calls, messages, live, restore() {
      URL.createObjectURL = create;
      URL.revokeObjectURL = revoke;
    }};
  });
  try {
    const preview = page.locator(".preview img");
    await preview.waitFor();
    await page.locator("textarea").fill("retry me");
    await page.locator(".send").click();
    await page.locator(".resend").click();
    await page.locator(".resend").waitFor({state:"detached"});
    const calls = await page.evaluate(() => window.previews.calls);
    assert.equal(calls.length, 2);
    assert.equal(calls[0], calls[1]);
    for (let index = 0; index < 12; index++) {
      const previous = await preview.getAttribute("src");
      await page.evaluate(async index => {
        const {messages, panel} = window.previews;
        messages[0] = {id:"replacement-" + index, image:true};
        await panel.refresh();
      }, index);
      await preview.waitFor();
      assert.deepEqual(await page.evaluate(url => [
        window.previews.live.size, window.previews.live.has(url),
      ], previous), [1, false]);
    }
    assert.equal(await page.evaluate(() => {
      window.previews.panel.dispose();
      return window.previews.live.size;
    }), 0);
  } finally {
    await page.evaluate(() => {
      window.previews.panel.dispose();
      window.previews.restore();
      delete window.previews;
    });
  }
}

module.exports = {checkChatLifecycle, checkLongHistory, checkPreviewCleanup};
