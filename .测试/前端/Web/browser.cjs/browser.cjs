const reportRun = String(Date.now()) + "-" + process.pid;
const { chromium } = require(
  process.env.JOBSIM_PLAYWRIGHT_MODULE || "playwright",
);
const fs = require("fs"),
  path = require("path"),
  assert = require("node:assert/strict");
const { randomUUID } = require("node:crypto");
const { installChatFixture } = require("../会话接口夹具.cjs");
const { checkWebsiteContact } = require("./website-contact.cjs");
const { installWorkbench } = require("./admin-workbench.cjs");
const { checkSupportLogs } = require("./support-logs.cjs");

async function checkChatWorkspace(browser, webURL, out) {
  const page = await browser.newPage({ viewport: { width: 1440, height: 900 }, colorScheme: "dark" });
  try {
    await installChatFixture(page, { featureOverrides: { sync_self_state: true } });
    await page.route("**/api/conversations", route => route.fulfill({ json: { items: [] } }));
    await page.goto(webURL);
    const filter = page.getByRole("combobox", { name: "我的同步状态", exact: true });
    await filter.waitFor();
    assert.equal(await filter.inputValue(), "inbox");
    await filter.selectOption("archived");
    assert.equal(await filter.inputValue(), "archived");
    await filter.selectOption("inbox");
    for (const width of [1440, 390, 320]) {
      await page.setViewportSize({ width, height: 900 });
      const arrow = await filter.evaluate(select => {
        const chevron = select.nextElementSibling;
        const selectBounds = select.getBoundingClientRect();
        const arrowBounds = chevron.getBoundingClientRect();
        return {
          rightInset: selectBounds.right - arrowBounds.right,
          centerDelta: Math.abs(selectBounds.top + selectBounds.height / 2 - arrowBounds.top - arrowBounds.height / 2),
          pointerEvents: getComputedStyle(chevron).pointerEvents,
          fits: selectBounds.right <= innerWidth && document.documentElement.scrollWidth <= innerWidth,
        };
      });
      assert.ok(arrow.rightInset >= 12 && arrow.centerDelta < 1 && arrow.fits && arrow.pointerEvents === "none", JSON.stringify(arrow));
    }
    await page.setViewportSize({ width: 1440, height: 900 });
    await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
    await page.screenshot({ path: path.join(out, "Web-Chat-Empty.png") });
    const profileOpener = page.locator("button.me-avatar");
    const profileDialog = page.getByRole("dialog", { name: "Jobs", exact: true });
    await profileOpener.click();
    await profileDialog.waitFor();
    const closeProfile = profileDialog.getByRole("button", { name: "关闭", exact: true });
    assert.ok(await closeProfile.evaluate(button => button === document.activeElement));
    await page.keyboard.press("Escape");
    await profileDialog.waitFor({ state: "hidden" });
    assert.ok(await profileOpener.evaluate(button => button === document.activeElement));
    await page.locator(".workspace-empty").getByRole("button", { name: "发起聊天", exact: true }).click();
    await page.getByRole("dialog", { name: "发起聊天", exact: true }).waitFor();
  } finally {
    await page.close();
  }
}

async function checkSyncConnectionPresentation(browser, webURL) {
  const page = await browser.newPage({ viewport: { width: 1440, height: 900 } });
  try {
    await installChatFixture(page, { featureOverrides: { authoritative_sync: true } });
    await page.route("**/api/sync/device", route => route.fulfill({
      status: 503,
      json: { error: { code: "SYNC_OWNER_INCOMPLETE", message: "Fixture owner range is incomplete" } },
    }));
    const waitForSyncFailure = () => page.waitForResponse(response =>
      new URL(response.url()).pathname === "/api/sync/device" && response.status() === 503);
    await Promise.all([waitForSyncFailure(), page.goto(webURL)]);
    const sidebar = page.locator(".sidebar");
    const reload = sidebar.getByRole("button", { name: "重新加载", exact: true });
    // Starting another pull establishes that the first failure has been processed.
    await Promise.all([waitForSyncFailure(), reload.click()]);
    await sidebar.locator(".space-label").getByText("同步暂停", { exact: true }).waitFor();
    assert.ok(await sidebar.locator(".status-dot.connected").isVisible());
    assert.equal(await sidebar.getByText("离线", { exact: true }).count(), 0);
    assert.equal(await sidebar.getByRole("button", { name: "连接服务器", exact: true }).count(), 0);
    assert.equal(await sidebar.getByText("正在校验同步数据，请稍后重试。").count(), 0);
    assert.equal(await sidebar.getByText("还没有会话").count(), 0);
    assert.equal(await page.getByText("Fixture owner range is incomplete").count(), 0);
  } finally {
    await page.close();
  }
}

async function checkPreferenceFallback(browser, webURL) {
  const page = await browser.newPage({ colorScheme: "dark" });
  const errors = [];
  page.on("pageerror", error => errors.push(error.message));
  try {
    await installChatFixture(page, { signedIn: false });
    await page.addInitScript(() => {
      localStorage.setItem("jobsim.theme", JSON.stringify("glass"));
      localStorage.setItem("jobsim.locale", JSON.stringify("invalid"));
      Storage.prototype.setItem = () => { throw new DOMException("Disabled", "QuotaExceededError"); };
    });
    await page.goto(webURL);
    await page.locator('html[lang="zh-CN"][data-theme="dark"]').waitFor({ state: "attached" });
    await page.emulateMedia({ colorScheme: "light" });
    await page.locator('html[data-theme="light"]').waitFor({ state: "attached" });
    await page.getByRole("button", { name: "登录", exact: true }).waitFor();
    assert.deepEqual(errors, []);
  } finally {
    await page.close();
  }
}

async function checkAdminEntry(browser, webURL) {
  const context = await browser.newContext({ viewport: { width: 390, height: 844 } });
  const page = await context.newPage();
  try {
    const fixture = await installChatFixture(page, { signedIn: false });
    const entry = new URL("/admin/", webURL);
    const dialog = page.getByRole("dialog", { name: "登录", exact: true });
    if (entry.protocol === "https:") {
      await page.route("**/api/auth/administrator-setup/status", route => route.fulfill({ status: 204 }));
      await page.goto(entry.href + "#jobsim-setup=" + "a".repeat(43));
      await page.locator(".production-admin-setup").waitFor();
      assert.equal(await dialog.count(), 0, "first administrator setup takes precedence");
      await page.goto("about:blank");
    }
    await page.goto(entry.href + "#admin-section-accounts");
    await dialog.waitFor();
    await page.keyboard.press("Escape");
    await dialog.waitFor({ state: "hidden" });
    await page.locator(".admin-sidebar a[aria-current=page]").click();
    await dialog.waitFor();
    await page.reload();
    await dialog.waitFor();
    assert.equal(new URL(page.url()).hash, "#admin-section-accounts");
    fixture.setSignedIn(true);
    await page.reload();
    await page.locator(".admin-entry-auth [role=status]").filter({ hasText: "没有管理员权限" }).waitFor();
    assert.equal(await dialog.count(), 0, "an ordinary account must see the permission notice");
    const choices = page.locator(".admin-entry-tools select");
    await choices.last().selectOption("system");
    await page.evaluate(() => {
      Object.defineProperty(navigator, "languages", { value: ["it-IT", "fr-CA"] });
      window.dispatchEvent(new Event("languagechange"));
    });
    await page.locator('html[lang="fr"]').waitFor({ state: "attached" });
    assert.equal(await choices.last().inputValue(), "system");
    const recovery = await context.newPage();
    try {
      await recovery.route("**/api/bootstrap", route => route.fulfill({ json: { features: { email_otp: true } } }));
      await recovery.goto(new URL("/?accountHelp=recover", webURL).href);
      const draft = recovery.locator('input[autocomplete="username"]');
      await draft.fill("draft_42");
      await choices.last().selectOption("ja");
      await choices.first().selectOption("light");
      await recovery.emulateMedia({ colorScheme: "dark" });
      await recovery.locator('html[lang="ja"][data-theme="light"]').waitFor({ state: "attached" });
      assert.equal(await draft.inputValue(), "draft_42");
      assert.equal(await recovery.locator("#modal-title").innerText(), await page.evaluate(async () =>
        (await import("/Src/i18n.ts")).translate("ja", "recovery")));
    } finally {
      await recovery.close();
    }
    await page.emulateMedia({ colorScheme: "dark" });
    await page.reload();
    await page.locator('html[lang="ja"][data-theme="light"]').waitFor({ state: "attached" });
    assert.equal(await choices.last().inputValue(), "ja");
  } finally {
    await context.close();
  }
}

async function checkAdminAuthentication(browser, webURL, requiresOTP, out) {
  const page = await browser.newPage();
  const attempts = [];
  const deploymentId = randomUUID();
  const features = {
    auth_refresh: true, auth_retirement_chain: true,
    admin_totp_required: requiresOTP, admin_writes: true,
  };
  const target = { id: randomUUID(), username: "test_user", displayName: "Fixture User", version: "1", state: "active" };
  const authorizationId = randomUUID();
  let stepUp, write;
  let pinsEnabled = true;
  let pinsVersion = 1;
  let lostCapabilityReplies = 0;
  const capabilityRequests = [];
  const capabilityResults = new Map();
  const session = {
    user: { id: randomUUID(), username: "admin", displayName: "Fixture", admin: true },
    deviceId: randomUUID(), familyId: randomUUID(), restoreEpoch: "1",
    sourceContextId: "personal", refreshGeneration: "0",
    accessExpiresAt: new Date(Date.now() + 600_000).toISOString(),
    idleExpiresAt: new Date(Date.now() + 1_200_000).toISOString(),
    absoluteExpiresAt: new Date(Date.now() + 1_800_000).toISOString(),
  };
  let confirmed = false;
  await page.route("**/api/**", async route => {
    const request = route.request();
    const pathname = new URL(request.url()).pathname;
    const fail = (status, code) => route.fulfill({ status, json: { error: { code } } });
    if (pathname === "/api/bootstrap") {
      return route.fulfill({ json: { deploymentId, restoreEpoch: "1", features } });
    }
    if (pathname === "/api/auth/login" || pathname === "/api/auth/reauthenticate") {
      const { requestId, previousRequestId, previousRequestIds, otp } = request.postDataJSON();
      attempts.push({ pathname, requestId, previousRequestId, previousRequestIds, otp });
      if (!requiresOTP && !otp) return route.fulfill({ json: session });
      if (!otp) return fail(403, "MFA_REQUIRED");
      if (otp === "123456") return route.abort("failed");
      if (pathname === "/api/auth/reauthenticate" && otp === "654321") return route.fulfill({ json: session });
      return fail(403, "MFA_INVALID");
    }
    if (pathname === "/api/auth/csrf") return route.fulfill({ json: { csrfToken: "fixture-csrf" } });
    if (pathname === "/api/auth/confirm") {
      confirmed = true;
      return route.fulfill({ status: 204 });
    }
    if (pathname === "/api/auth/context" && confirmed) return route.fulfill({ json: session });
    if (pathname === "/api/capabilities") {
      return route.fulfill({ json: { features: { ...features, groups:true, media:true, search:true, reactions:true, favorites:true, registration:true, pins: pinsEnabled, email_otp: true, sms_otp: false, registration_captcha: false }, versions: { groups:"1", media:"1", search:"1", reactions:"1", favorites:"1", registration:"1", email_otp:"1", sms_otp:"1", registration_captcha:"1", pins: String(pinsVersion) } } });
    }
    if (pathname === "/api/admin/users" && confirmed) return route.fulfill({ json: { items: [target] } });
    if (pathname === "/api/auth/step-up" && confirmed) {
      stepUp = request.postDataJSON();
      if (requiresOTP && stepUp.otp !== "121212") return fail(403, "MFA_INVALID");
      return route.fulfill({ json: { authorizationId } });
    }
    if (pathname === `/api/admin/users/${target.id}/state` && confirmed && !requiresOTP) {
      write = request.postDataJSON();
      return route.fulfill({ json: {} });
    }
    if (pathname === "/api/capabilities/email_otp" && request.method() === "PUT" && confirmed) {
      const body = request.postDataJSON();
      assert.equal(body.stepUpId, authorizationId);
      assert.equal(body.requestId, stepUp.requestId);
      assert.equal(body.enabled, false);
      return route.fulfill({json:{name:"email_otp",enabled:false,version:"2",requestId:body.requestId}});
    }
    if (pathname === "/api/capabilities/pins" && request.method() === "PUT" && confirmed && !requiresOTP) {
      const body = request.postDataJSON();
      capabilityRequests.push(body);
      assert.equal(body.stepUpId, authorizationId);
      assert.equal(body.requestId, stepUp.requestId);
      let result = capabilityResults.get(body.requestId);
      if (!result) {
        if (body.expectedVersion !== String(pinsVersion)) return fail(409, "VERSION_CONFLICT");
        pinsEnabled = body.enabled;
        result = { name: "pins", enabled: pinsEnabled, version: String(++pinsVersion), requestId: body.requestId };
        capabilityResults.set(body.requestId, result);
      }
      if (lostCapabilityReplies > 0) {
        lostCapabilityReplies--;
        return route.abort("failed");
      }
      return route.fulfill({ json: result });
    }
    return confirmed ? fail(404, "NOT_FOUND") : fail(401, "AUTH_REQUIRED");
  });
  try {
    const checkWorkbench = await installWorkbench(page, out);
    await page.goto(new URL("/admin/", webURL).href);
    const dialog = page.getByRole("dialog", { name: "登录", exact: true });
    await dialog.waitFor();
    assert.equal(attempts.length, 0, "opening the login form must not submit it");
    const login = dialog.getByRole("button", { name: "登录", exact: true });
    const otp = dialog.locator('input[name="otp"]');
    const submit = async () => {
      const request = page.waitForRequest(req => /\/api\/auth\/(login|reauthenticate)$/.test(req.url()));
      await login.click();
      await request;
    };
    await dialog.locator('input[name="username"]').fill("admin");
    await dialog.locator('input[name="password"]').fill("ABc_12");
    await submit();
    if (!requiresOTP) {
      await dialog.waitFor({ state: "hidden" });
      assert.equal(attempts.length, 1);
      assert.equal(attempts[0].otp, undefined);
      await checkWorkbench();
      await page.getByRole("button", { name: /Fixture User/ }).click();
      const operation = page.locator(".admin-operation");
      await operation.locator('[name="reason"]').fill("Local browser fixture");
      assert.equal(await operation.locator('[name="otp"]').count(), 0);
      await operation.getByRole("button", { name: "提交", exact: true }).click();
      await operation.waitFor({ state: "hidden" });
      assert.equal(stepUp.targetId, target.id);
      assert.equal(stepUp.otp, undefined);
      assert.equal(write.requestId, stepUp.requestId);
      assert.equal(write.stepUpId, authorizationId);
      await page.getByRole("link", { name: "功能开关", exact: true }).click();
      const pins = page.getByRole("switch", {name:"置顶"});
      const state = value => page.locator('[role=switch][aria-label="置顶"][aria-checked="'+value+'"]').waitFor();
      await state(true);
      await page.getByRole("switch", {name:"邮箱绑定"}).waitFor();
      await page.getByRole("switch", {name:"手机短信验证码绑定"}).getByText("尚未接入").waitFor();
      await page.getByRole("switch", {name:"邮箱绑定"}).click();
      const success = page.getByText("邮箱绑定功能设置成功", {exact:true});
      await success.waitFor();
      assert.equal(await page.locator(".toast:visible").count(), 1);
      if (out) await page.screenshot({path:path.join(out, "switches.png"), animations:"disabled"});
      await success.waitFor({state:"hidden", timeout:4400});
      lostCapabilityReplies = 1;
      await pins.click();
      await state(false);
      assert.equal(await page.locator(".admin-operation:visible").count(), 0);
      const tip = page.getByText("置顶功能设置成功");
      await tip.waitFor();
      await tip.waitFor({state:"hidden", timeout:4400});
      assert.equal(capabilityRequests.length, 2);
      assert.deepEqual(capabilityRequests[1], capabilityRequests[0]);
      assert.equal(pinsVersion, 2);
      lostCapabilityReplies = 2;
      await pins.click();
      await pins.getByText("核对原结果").waitFor();
      await state(false);
      await pins.click();
      await state(true);
      assert.equal(capabilityRequests.length, 5);
      assert.deepEqual(capabilityRequests[3], capabilityRequests[2]);
      assert.deepEqual(capabilityRequests[4], capabilityRequests[2]);
      assert.equal(capabilityRequests[2].expectedVersion, "2");
      assert.equal(pinsVersion, 3);
      await page.reload();
      await page.locator(".admin-entry-logout").waitFor();
      assert.equal(await dialog.count(), 0, "a restored administrator session must not prompt again");
      return;
    }
    await otp.waitFor();
    assert.equal(await dialog.getByRole("button", { name: "重新验证身份", exact: true }).count(), 0);

    await otp.fill("123456");
    await submit();
    await login.waitFor();
    await submit();
    await login.waitFor();
    assert.equal(attempts[1].otp, "123456");
    assert.deepEqual(attempts[2], attempts[1], "identical proof must retry its original request");

    await otp.fill("654321");
    await submit();
    await dialog.waitFor({ state: "hidden" });
    assert.equal(attempts.length, 4);
    assert.equal(attempts[3].pathname, "/api/auth/reauthenticate");
    assert.notEqual(attempts[3].requestId, attempts[2].requestId);
    assert.equal(attempts[3].previousRequestId, attempts[2].requestId);
    assert.ok(attempts[3].previousRequestIds.includes(attempts[2].requestId));
    assert.equal(attempts[3].otp, "654321");
    assert.ok(confirmed, "the same click must complete administrator sign-in");
    await page.locator('a[aria-label="功能开关"]').click();
    const token = page.locator(".capability-switches [name=otp]");
    const email = page.getByRole("switch", {name:"邮箱绑定"});
    await email.click();
    assert.equal(stepUp, undefined);
    assert(await token.evaluate(n => document.activeElement === n));
    await token.fill("121212");
    await email.click();
    await page.getByText("邮箱绑定功能设置成功",{exact:true}).waitFor();
    assert.equal(stepUp.otp,"121212");
    assert.equal(await token.inputValue(),"");
    assert.equal(await page.locator(".admin-operation:visible").count(),0);
  } finally {
    await page.close();
  }
}

(async () => {
  const out = process.env.JOBSIM_WEB_OUTPUT || path.join(__dirname, "../../../../.项目相关报告/测试/前端/Web/执行记录", reportRun);
  fs.mkdirSync(out, { recursive: true });
  const b = await chromium.launch({
    headless: true,
    executablePath:
      process.env.BROWSER_EXECUTABLE ||
      "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
  });
  const page = await b.newPage({ viewport: { width: 1440, height: 960 } });
  const errors = [];
  page.on("pageerror", (e) => errors.push(e.message));
  try {
    const fixture = await installChatFixture(page, { signedIn: false });
    const webURL = process.env.JOBSIM_WEB_URL || "http://127.0.0.1:5178";
    await checkChatWorkspace(b, webURL, out);
    await checkSyncConnectionPresentation(b, webURL);
    await checkPreferenceFallback(b, webURL);
    await checkAdminEntry(b, webURL);
    await checkAdminAuthentication(b, webURL, true);
    await checkAdminAuthentication(b, webURL, false, out);
    await checkSupportLogs(b, webURL, out);
    await checkWebsiteContact(b, webURL, out);
    for (const url of [new URL("/admin/", webURL), webURL]) {
      await page.goto(url.toString());
      const signIn = page.getByRole("button", { name: "登录", exact: true });
      const dialog = page.getByRole("dialog", { name: "登录", exact: true });
      const username = dialog.locator('input[name="username"]');
      const password = dialog.locator('input[name="password"]');
      if (new URL(url).pathname === "/admin/") await dialog.waitFor();
      else await signIn.click();
      await username.fill("fixture_login");
      await password.fill("fixture login password");
      await page.locator(".modal-overlay").click({ position: { x: 8, y: 8 } });
      assert.ok(await dialog.isVisible(), `Backdrop dismissed sign-in at ${url}`);
      assert.equal(await username.inputValue(), "fixture_login");
      assert.equal(await password.inputValue(), "fixture login password");
      assert.ok(await password.evaluate(input => input === document.activeElement));
      await page.keyboard.press("Escape");
      await dialog.waitFor({ state: "hidden" });
      await signIn.click();
      await dialog.getByRole("button", { name: "关闭", exact: true }).click();
      await dialog.waitFor({ state: "hidden" });
    }
    assert.equal(await page.locator(".conversation-row").count(), 0);
    fixture.setSignedIn(true);
    await page.reload();
    await page.getByRole("button", { name: "发送", exact: true }).waitFor();
    const currentPage = new URL(page.url());
    const sidebar = page.locator(".sidebar");
    const footerConnect = sidebar.locator(".sidebar-footer").getByRole("button", { name: "连接服务器", exact: true });
    assert.equal(await footerConnect.count(), 0, "connected footer must not offer a redundant connection action");
    const refreshSidebar = () => sidebar.getByRole("button", { name: "重新加载", exact: true }).first().click();
    const interrupted = route => route.abort("failed");
    await page.route("**/api/conversations", interrupted);
    const healthCheck = page.waitForResponse(response => new URL(response.url()).pathname === "/api/health");
    await refreshSidebar();
    assert.equal((await healthCheck).status(), 200);
    assert.equal(await footerConnect.count(), 0, "a reachable gateway must remain connected when a conversation request fails");
    await page.route("**/api/health", interrupted);
    await refreshSidebar();
    await footerConnect.click();
    const connection = page.getByRole("dialog", { name: "连接服务器", exact: true });
    const server = connection.getByRole("textbox", { name: "服务器地址", exact: true });
    await server.focus();
    await page.waitForFunction(() => document.activeElement?.getAttribute("name") === "server"
      && document.activeElement.value.length > 0);
    const serverValue = await server.inputValue();
    if (currentPage.protocol === "https:") assert.equal(serverValue, currentPage.origin);
    else assert.equal(serverValue, "http://");
    await server.fill("https://jobsim.example");
    assert.equal(await server.inputValue(), "https://jobsim.example");
    assert.equal(page.url(), currentPage.href);
    await server.press("Escape");
    await connection.waitFor({ state: "hidden" });
    await page.unroute("**/api/conversations", interrupted);
    await page.unroute("**/api/health", interrupted);
    await refreshSidebar();
    await footerConnect.waitFor({ state: "hidden" });
    await page.evaluate(async (seed) => {
      const store = await import("/Src/storage.ts");
      const key = "browser-test|" + crypto.randomUUID();
      const original = seed.messages[seed.conversations[0].id][0];
      const pending = {
        ...original,
        id: crypto.randomUUID(),
        clientMsgId: crypto.randomUUID(),
        pending: true,
        restoreEpoch: "1",
      };
      await store.queueMessage(key, seed, pending);
      await store.saveView(key, seed);
      const recovered = await store.loadSpace(key);
      if (
        recovered.outbox.length !== 1 ||
        !recovered.messages[pending.conversationId].some(
          (m) => m.clientMsgId === pending.clientMsgId,
        )
      )
        throw Error("A stale view erased the committed Outbox");
      if ((await store.loadSpace(key + "|other-account")).outbox.length)
        throw Error("Account Outbox leaked");
      const reference = {
        ...pending,
        clientMsgId: crypto.randomUUID(),
        type: "forward",
        text: "must not be copied",
        attachmentId: "must-not-be-forwarded",
        forwardOfId: "source-id",
        forwardSourceVersion: "9007199254740997",
        forwardAdmission: "original-source-permit",
        sendAdmission: "original-target-permit",
      };
      const forwardKey = key + "|forward";
      await store.queueMessage(forwardKey, seed, reference);
      const first = await store.prepareOutboxAttempt(
        forwardKey,
        reference.clientMsgId,
      );
      if (!first || first.sendAttempted)
        throw Error("First attempt lost its original state");
      await store.saveView(forwardKey, seed);
      const second = await store.prepareOutboxAttempt(
        forwardKey,
        reference.clientMsgId,
      );
      const { messagePayload, unavailableForward, attachmentPath } =
        await import("/Src/forward.ts");
      if (
        !second?.sendAttempted ||
        JSON.stringify(messagePayload(first)) !==
          JSON.stringify(messagePayload(second))
      )
        throw Error("Retry changed the original forward payload");
      const payload = messagePayload(second);
      if (
        "text" in payload ||
        "attachmentId" in payload ||
        payload.forwardSourceVersion !== "9007199254740997" ||
        payload.forwardAdmission !== "original-source-permit"
      )
        throw Error("Forward copied content or lost original proof");
      const masked = unavailableForward({
        ...reference,
        attachmentURL: "/api/messages/id/attachment",
        attachmentName: "private.jpg",
      });
      if (
        masked.text ||
        masked.attachmentId ||
        masked.attachmentURL ||
        masked.attachmentName ||
        masked.forwardAdmission ||
        !masked.forwardUnavailable
      )
        throw Error("Unavailable projection retained source content");
      const available = {
        ...reference,
        id: "f",
        forwarded: true,
        attachmentURL: "/api/messages/f/attachment",
      };
      if (
        attachmentPath(available) !== "/api/messages/f/attachment" ||
        attachmentPath({ ...available, attachmentURL: "/api/media/source" }) ||
        attachmentPath({
          ...available,
          attachmentURL: "https://other.example/attachment",
        }) ||
        attachmentPath(masked)
      )
        throw Error(
          "Forward media leaked a source ID or accepted a different origin/path",
        );
      await store.freezeOutboxMessage(forwardKey, reference.clientMsgId);
      if (await store.prepareOutboxAttempt(forwardKey, reference.clientMsgId))
        throw Error("Frozen forward was granted a new attempt");
      await store.acknowledgeOutbox(key, ["unrelated-result"]);
      if ((await store.loadSpace(key)).outbox.length !== 1)
        throw Error("Unrelated acknowledgement removed queued work");
      const other = {
        ...pending,
        id: crypto.randomUUID(),
        clientMsgId: crypto.randomUUID(),
        conversationId: "other-conversation",
      };
      await store.queueMessage(key, seed, other);
      await store.freezeConversation(key, pending.conversationId, {
        ...seed,
        conversations: [],
        messages: {},
        outbox: [],
      });
      await store.saveView(key, seed);
      const frozen = await store.loadSpace(key);
      if (
        !frozen.outbox.find((m) => m.clientMsgId === pending.clientMsgId)
          ?.frozen ||
        frozen.outbox.find((m) => m.clientMsgId === other.clientMsgId)?.frozen
      )
        throw Error(
          "Conversation withdrawal failed to isolate its committed queue",
        );
      if (
        frozen.messages[pending.conversationId]?.some(
          (m) => m.clientMsgId === pending.clientMsgId,
        )
      )
        throw Error("A frozen original was projected into history");
      await store.freezeNamespace(
        key,
        { ...seed, restoreEpoch: "2", messages: {} },
        "1",
      );
      await store.saveView(key, { ...seed, restoreEpoch: "2" });
      const restored = await store.loadSpace(key);
      if (
        restored.outbox.length !== 2 ||
        restored.outbox.some(
          (message) => !message.frozen || message.restoreEpoch !== "1",
        )
      )
        throw Error(
          "Restore did not freeze every authoritative queued original",
        );
      if (
        Object.values(restored.messages)
          .flat()
          .some((message) => message.pending)
      )
        throw Error(
          "A stale view resurrected an old pending body after restore",
        );
      await store.saveIntent(key, "report", { requestId: "new-operation" });
      await store.clearIntent(key, "report", "old-operation");
      if (
        (await store.loadIntent(key, "report"))?.requestId !== "new-operation"
      )
        throw Error("An older completion erased a newer operation");
      await store.clearIntent(key, "report", "new-operation");
      await store.acknowledgeOutbox(key, [
        pending.clientMsgId,
        other.clientMsgId,
      ]);
      if ((await store.loadSpace(key)).outbox.length)
        throw Error("Accepted message remains queued");
      const db = await new Promise((resolve, reject) => {
        const r = indexedDB.open("JobsIM", 1);
        r.onsuccess = () => resolve(r.result);
        r.onerror = () => reject(r.error);
      });
      await new Promise((resolve, reject) => {
        const tx = db.transaction("spaces", "readwrite");
        tx.objectStore("spaces").delete(key);
        tx.objectStore("spaces").delete("outbox|" + key);
        tx.oncomplete = resolve;
        tx.onerror = () => reject(tx.error);
      });
      db.close();
    }, fixture.seed());

    const days = await page.locator(".date-divider").allTextContents();
    assert.ok(
      new Set(days).size >= 2,
      "cross-day history needs distinct date headings",
    );
    assert.equal(await page.locator(".rail [aria-current=page]").count(), 1);
    await page.screenshot({ path: path.join(out, "Web-Light.png") });
    await page
      .getByRole("textbox", { name: "写一条消息…" })
      .fill("浏览器交互验证：保留消息和输入上下文");
    await page.getByRole("button", { name: "发送", exact: true }).click();
    await page
      .locator(".thread-body")
      .getByText("浏览器交互验证：保留消息和输入上下文", { exact: true })
      .waitFor();
    await expectAccepted(fixture.messages, "浏览器交互验证：保留消息和输入上下文");
    await page.getByRole("button", { name: "设置", exact: true }).click();
    await page.getByRole("region", { name: "设置", exact: true }).waitFor();
    const settings = page.locator(".settings-content");
    const settingsNav = page.getByRole("navigation", { name: "设置", exact: true });
    const appearance = settingsNav.getByRole("link", { name: "外观与通知", exact: true });
    const account = settingsNav.getByRole("link", { name: "账号管理", exact: true });
    const theme = settings.getByRole("button", { name: /^主题切换/ });
    const font = settings.getByRole("button", { name: /^字号/ });
    await settingsNav.waitFor();
    assert.equal(await page.locator(".sidebar").isVisible(), false);
    assert.equal(await appearance.getAttribute("aria-current"), "page");
    const navBounds = await settingsNav.boundingBox();
    const themeBounds = await theme.boundingBox();
    assert.ok(navBounds.x + navBounds.width <= themeBounds.x, "category navigation must sit beside the settings pane");
    assert.equal(await settings.getByRole("button", { name: "退出登录", exact: true }).count(), 0);
    await page.screenshot({ path: path.join(out, "Web-Light-Settings.png") });

    await account.focus();
    await page.keyboard.press("Enter");
    await settings.getByRole("button", { name: "退出登录", exact: true }).waitFor();
    assert.equal(await account.getAttribute("aria-current"), "page");
    assert.equal(await theme.count(), 0, "the previous category must leave the tab order");
    await page.goBack();
    await theme.waitFor();
    await page.goForward();
    await settings.getByRole("button", { name: "退出登录", exact: true }).waitFor();
    await appearance.click();
    const languageLink = settings.locator('a[href*="settings=language"]');
    const languagePath = await languageLink.getAttribute("href");
    await languageLink.click();
    await settings.getByRole("button", { name: "简体中文", exact: true }).waitFor();
    await page.setViewportSize({ width: 1440, height: 350 });
    await page.waitForFunction(() => {
      const region = document.querySelector(".settings-content");
      return region.scrollHeight > region.clientHeight;
    });
    await settings.focus();
    await page.keyboard.press("End");
    await page.waitForFunction(() => document.querySelector(".settings-content").scrollTop > 0);
    await page.setViewportSize({ width: 1440, height: 960 });

    await page.goto(new URL(languagePath, webURL).href);
    await settings.getByRole("button", { name: "简体中文", exact: true }).waitFor();
    await page.getByRole("button", { name: "返回", exact: true }).click();
    await theme.waitFor();

    const rootFontSize = () => page.locator("html").evaluate(el => parseFloat(getComputedStyle(el).fontSize));
    const baseSize = await rootFontSize();
    await font.focus();
    await page.keyboard.press("Enter");
    const fontDialog = page.getByRole("dialog", { name: "字号", exact: true });
    await fontDialog.getByRole("button", { name: /^(大|大号)$/, exact: true }).click();
    await page.waitForFunction(() => document.documentElement.dataset.font === "large");
    assert.ok(await rootFontSize() > baseSize, "large font must visibly scale");
    await fontDialog.getByRole("button", { name: "完成", exact: true }).click();
    await fontDialog.waitFor({ state: "hidden" });
    assert.ok(await font.evaluate(element => element === document.activeElement));

    for (const [choice, palette, label] of [
      ["light", "light", "浅色"],
      ["dark", "dark", "深色"],
    ]) {
      await theme.click();
      await page.waitForFunction(([choice, palette]) => JSON.parse(localStorage.getItem("jobsim.theme")) === choice &&
        document.documentElement.dataset.theme === palette, [choice, palette]);
      await settings.getByRole("button", { name: new RegExp("^主题切换.*" + label) }).waitFor();
      assert.equal(await page.getByRole("dialog").count(), 0);
    }
    await page.screenshot({ path: path.join(out, "Web-Dark-Settings.png") });
    await page.reload();
    await theme.waitFor();
    assert.equal(await page.locator("html").getAttribute("data-theme"), "dark");
    assert.equal(await page.locator("html").getAttribute("data-font"), "large");

    await theme.click();
    await settings.getByRole("button", { name: /^主题切换.*跟随系统/ }).waitFor();
    await page.emulateMedia({ colorScheme: "dark" });
    await page.waitForFunction(
      () => document.documentElement.dataset.theme === "dark",
    );
    assert.equal(await page.locator("html").getAttribute("data-theme"), "dark");
    await page.screenshot({ path: path.join(out, "Web-System-Settings.png") });
    await page.emulateMedia({ colorScheme: "light" });
    await page.waitForFunction(
      () => document.documentElement.dataset.theme === "light",
    );
    const locales = await page.evaluate(async () => (await import("/Src/i18n.ts")).languages);
    for (const [locale, label] of Object.entries(locales)) {
      await settings.locator('a[href*="settings=language"]').click();
      await settings.getByRole("button", { name: label, exact: true }).click();
      await page.waitForFunction(locale => document.documentElement.lang === locale, locale);
      assert.ok(
        await page.evaluate(
          () => document.documentElement.scrollWidth <= innerWidth,
        ),
        "overflow " + locale,
      );
    }
    await settings.locator('a[href*="settings=language"]').click();
    await settings.getByRole("button", { name: locales["zh-CN"], exact: true }).click();
    await settingsNav.waitFor();
    await page.setViewportSize({ width: 390, height: 844 });
    await settingsNav.waitFor({ state: "hidden" });
    await page.screenshot({ path: path.join(out, "Web-Mobile-Settings.png") });
    assert.ok(
      await page.evaluate(
        () => document.documentElement.scrollWidth <= innerWidth,
      ),
    );
    assert.deepEqual(errors, []);
    console.log(
      JSON.stringify({
        status: "passed",
        checks: [
          "signed-out entry and authenticated send through isolated HTTP fixture",
          "admin login opens on anonymous entry and refresh, respects restored sessions and reopens from the sidebar",
          "admin and user sign-in retain fields and focus when clicking the backdrop",
          "admin login retries identical proof and completes sign-in in one click with a new authenticator code",
          "debug admin signs in and obtains a bound write authorization without an authenticator field",
          "read-only log search, localized titles, views, filters, histogram, pagination, failures and revocation",
          "workbench shortcuts, role alerts, registration chart, automatic recovery and missing readings",
          "registered-user table, mouse, touch, keyboard, username and ID search, page changes, stale and invalid responses",
          "inline switches, three-second confirmation, OTP-aware step-up and lost-response reconciliation",
          "website inquiry permission, pagination, thread isolation, reply retry and mobile layout",
          "cross-day grouping and current navigation semantics",
          "connected and disconnected sidebar actions",
          "native inbox filter alignment and empty-workspace chat action",
          "desktop settings use category navigation, browser history, keyboard controls and retained preferences",
          "strict Outbox survives stale view and account isolation",
          "theme",
          "visible font scaling",
          "10 languages",
          "desktop/mobile overflow",
          "no JS errors",
        ],
        screenshots: out,
      }),
    );
    fs.writeFileSync(
      path.join(out, "browser-result.json"),
      JSON.stringify(
        { status: "passed", errors, at: new Date().toISOString() },
        null,
        2,
      ),
    );
  } finally {
    await b.close();
  }
})().catch((e) => {
  console.error(e);
  process.exitCode = 1;
});

async function expectAccepted(messages, text) {
  for (let attempt = 0; attempt < 50 && !messages.some(row => row.text === text); attempt++) {
    await new Promise(resolve => setTimeout(resolve, 50));
  }
  assert.ok(messages.some(row => row.text === text), "The test API must accept the sent message.");
}
