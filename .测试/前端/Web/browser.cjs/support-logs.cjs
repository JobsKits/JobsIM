// Created by Jobs on 2026年12月28日，星期一.

const assert = require("node:assert/strict");
const { randomUUID } = require("node:crypto");
const path = require("node:path");
const { installChatFixture } = require("../会话接口夹具.cjs");
const { installWorkbench } = require("./admin-workbench.cjs");

const views = [
  { id: "chat", name: "消息与媒体", services: ["message", "media", "conversation"] },
  { id: "account", name: "登录与同步", services: ["identity", "sync"] },
];
const href = "/admin/#admin-section-support-logs";
const titles = {
  "zh-CN": ["内部日志平台", "日志查询"],
  "zh-TW": ["內部日誌平台", "日誌查詢"],
  en: ["Internal logs", "Log search"],
  ja: ["内部ログ管理", "ログ検索"],
  fr: ["Journaux internes", "Recherche de journaux"],
  es: ["Registros internos", "Búsqueda de registros"],
  de: ["Interne Protokolle", "Protokollsuche"],
  ru: ["Внутренние журналы", "Поиск по журналам"],
  ko: ["내부 로그", "로그 검색"],
  bo: ["ནང་ཁུལ་གྱི་ཐོ་དེབ།", "ཐོ་དེབ་འཚོལ་ཞིབ།"],
};

async function checkSupportLogs(browser, webURL, out) {
  const page = await browser.newPage({ viewport: { width: 1440, height: 900 }, hasTouch: true, reducedMotion: "reduce" });
  const errors = [], requests = [], restrictedRequests = [];
  page.on("pageerror", e => errors.push(e.message));
  page.on("request", request => {
    const { pathname } = new URL(request.url());
    if (/^\/api\/(?:admin|contacts|conversations|sync)(?:\/|$)/.test(pathname)) restrictedRequests.push(pathname);
  });
  const traceId = randomUUID();
  const entry = { at: new Date().toISOString(), traceId, service: "message", status: 503, level: "error", durationMs: 42, code: "DEPENDENCY_UNAVAILABLE" };
  const first = Array.from({ length: 30 }, (_, i) => i === 0 ? entry : { ...entry, traceId: randomUUID() });
  const result = {
    from: new Date(Date.now() - 900_000).toISOString(), to: new Date().toISOString(),
    oldestAt: new Date(Date.now() - 600_000).toISOString(), limited: true,
    total: 31, buckets: [0, 0, 0, 0, 1, 4, 2, 0, 8, 2, 10, 4], nextBefore: 3, items: first,
  };
  let access = { allowed: false, views: [] };
  let fail = 0, delayed;
  const gate = new Promise(resolve => { delayed = resolve; });
  try {
    const fixture = await installChatFixture(page);
    await page.route("**/api/support/logs/access", route => {
      assert.equal(route.request().method(), "GET");
      return route.fulfill({ json: access });
    });
    await page.route("**/api/support/logs/query", async route => {
      const request = route.request();
      assert.equal(request.method(), "POST");
      assert.equal(request.headers()["x-csrf-token"], "fixture-csrf");
      const body = request.postDataJSON();
      requests.push(body);
      if (fail) return route.fulfill({ status: fail, json: { error: { code: "LOG_QUERY_FAILED", message: "hidden detail" } } });
      if (body.query === "code:LATE") await gate;
      if (body.viewId === "@instance") return route.fulfill({ json: {
        ...result, oldestAt: result.from, limited: false, total: 1, nextBefore: 0,
        buckets: [...Array(11).fill(0), 1],
        items: [body.query === "service:identity AND status:503" ? { ...entry, service: "identity", code: "HTTP_503" } : entry],
      } });
      if (body.query === "code:MALFORMED") return route.fulfill({ json: { ...result, items: [{ ...entry, code: "hidden detail" }] } });
      if (body.viewId === "account") return route.fulfill({ json: { ...result, limited: false, total: 0, nextBefore: 0, buckets: Array(12).fill(0), items: [] } });
      return route.fulfill({ json: body.before ? { ...result, items: [{ ...entry, traceId: randomUUID() }], nextBefore: 0 } : result });
    });
    const panel = page.locator(".support-logs");
    const query = panel.getByRole("searchbox");
    const view = panel.getByRole("combobox", { name: "日志数据视图" });
    const range = panel.getByRole("combobox", { name: "时间范围" });
    const service = panel.locator("select[name=service]");
    const services = () => service.locator("option").evaluateAll(options => options.map(option => option.value));
    const statusCode = panel.locator("input[name=status]");
    const quick = key => panel.locator('button[data-quick="' + key + '"]');
    const selected = () => panel.locator('button[data-quick][aria-pressed=true]').evaluateAll(buttons => buttons.map(button => button.dataset.quick));
    const search = panel.getByRole("button", { name: "查询", exact: true });
    const retry = page.getByRole("button", { name: "重试", exact: true });
    const rows = panel.locator(".logs-row");
    const denied = page.locator(".admin-entry-auth [role=status]").filter({ hasText: "没有管理员权限" });
    const sidebarLinks = page.locator(".admin-sidebar a");
    const logLink = page.locator('.admin-nav-group').filter({
      has: page.getByRole("heading", { name: "设置", exact: true }),
    }).locator('a[href="#admin-section-support-logs"]');
    await page.goto(new URL(href, webURL).href);
    await denied.waitFor();
    assert.equal(await panel.count(), 0);
    assert.equal(await sidebarLinks.count(), 0);
    access = { allowed: true, views };
    await page.goto(new URL("/admin/#admin-section-accounts", webURL).href);
    await retry.click();
    await panel.waitFor();
    assert.equal(await sidebarLinks.count(), 1);
    assert.equal(await sidebarLinks.innerText(), "内部日志平台");
    assert.equal(await logLink.count(), 1);
    assert.equal(await view.inputValue(), "chat");
    assert.equal(await range.inputValue(), "15");
    assert.deepEqual(await services(), ["", ...views[0].services]);
    assert.equal(await service.inputValue(), "");
    assert.equal(await statusCode.inputValue(), "");
    assert.deepEqual(await selected(), ["all"]);
    assert.doesNotMatch(await panel.locator("form").textContent(), /查询语法|service:|status:| AND /);
    assert.doesNotMatch(await query.getAttribute("placeholder") ?? "", /service:|status:| AND /);
    assert.equal(requests.length, 0);
    for (const shortcut of ["Meta+k", "Control+k"]) {
      await query.focus();
      await page.keyboard.press(shortcut);
      await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
      assert.equal(await page.getByRole("dialog").count(), 0, shortcut + " opened chat search in the support workspace");
    }
    for (const select of [view, range, service]) {
      const inset = await select.evaluate(node => node.getBoundingClientRect().right - node.nextElementSibling.getBoundingClientRect().right);
      assert.ok(inset >= 10 && inset <= 16, "selector chevron must stay inside the control");
    }
    const box = await query.boundingBox();
    const action = await search.boundingBox();
    assert.ok(Math.abs(box.y - action.y) < 2);
    await service.selectOption("message");
    assert.equal(requests.length, 0);
    await quick("503").click();
    await rows.first().waitFor();
    assert.equal(requests.length, 1);
    assert.equal(await statusCode.inputValue(), "503");
    assert.deepEqual(requests[0], { viewId: "chat", minutes: 15, query: "service:message AND status:503", before: 0 });
    assert.equal(await rows.count(), 30);
    assert.equal(await panel.locator(".logs-bars span").count(), 12);
    assert.match(await panel.locator(".logs-graph").innerText(), /可能缺少日志/);
    await rows.first().locator("summary").tap();
    await rows.first().getByText(traceId, { exact: true }).waitFor();
    assert.match(await rows.first().innerText(), /向运维提供排查码/);
    if (out) await page.screenshot({ path: path.join(out, "Support-Logs.png") });
    await panel.getByRole("button", { name: "加载更多" }).click();
    await rows.nth(30).waitFor();
    assert.equal(requests.at(-1).query, requests[0].query);
    assert.equal(requests.at(-1).before, 3);
    assert.equal(requests.at(-1).from, result.from);
    assert.equal(requests.at(-1).to, result.to);
    await panel.getByRole("button", { name: "刷新" }).click();
    await rows.first().waitFor();
    assert.equal(requests.at(-1).before, 0);
    assert.equal(requests.at(-1).query, requests[0].query);
    await rows.first().locator("summary").click();
    const tools = page.locator(".admin-entry-tools select");
    const filters = panel.getByRole("combobox");
    const checkLocale = async lang => {
      const [sectionTitle, searchTitle] = titles[lang];
      await page.waitForFunction(code => document.documentElement.lang === code, lang);
      assert.equal(await sidebarLinks.innerText(), sectionTitle);
      assert.equal(await page.locator("#admin-section-title").innerText(), sectionTitle);
      assert.equal(await panel.locator("form h2").textContent(), searchTitle);
      assert.equal(await page.getByRole("region", { name: searchTitle, exact: true }).count(), 1);
      assert.equal(await filters.first().inputValue(), "chat");
      assert.equal(await filters.nth(1).inputValue(), "15");
      assert.equal(await service.inputValue(), "message");
      if (lang === "zh-CN" || lang === "en") {
        const label = await service.locator("option:checked").innerText();
        assert.equal(label, lang === "zh-CN" ? "消息服务" : "Messages");
        assert.equal(await rows.first().locator('[title="message"]').innerText(), label);
        assert.equal(await quick("503").innerText(), lang === "zh-CN" ? "503 服务不可用" : "503 Service unavailable");
      }
      assert.deepEqual(await selected(), ["503"]);
      assert.equal(await statusCode.inputValue(), "503");
      assert.equal(await query.inputValue(), "");
      assert.ok(await rows.first().getByText(traceId, { exact: true }).isVisible());
    };
    const beforeSwitch = requests.length;
    for (const width of [1440, 390, 320]) {
      await page.setViewportSize({ width, height: 920 });
      for (const lang of Object.keys(titles)) {
        await tools.last().selectOption(lang);
        await checkLocale(lang);
        if (out && width === 1440 && lang === "en") await page.screenshot({ path: path.join(out, "Support-Logs-English.png") });
        assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1), width + " " + lang);
      }
    }
    await tools.last().selectOption("system");
    for (const [locale, lang] of [["fr-CA", "fr"], ["zh-CN", "zh-CN"]]) {
      await page.evaluate(locale => {
        Object.defineProperty(navigator, "languages", { configurable: true, value: [locale] });
        window.dispatchEvent(new Event("languagechange"));
      }, locale);
      await checkLocale(lang);
    }
    assert.equal(requests.length, beforeSwitch, "changing language must not repeat the search");
    await tools.last().selectOption("zh-CN");
    for (const mode of ["light", "system", "dark"]) {
      await tools.first().selectOption(mode);
      await page.locator('html[data-theme="' + (mode === "dark" ? "dark" : "light") + '"]').waitFor({ state: "attached" });
    }
    await panel.locator("form h2").scrollIntoViewIfNeeded();
    if (out) await page.screenshot({ path: path.join(out, "Support-Logs-Narrow.png") });
    await view.selectOption("account");
    assert.equal(await rows.count(), 0);
    assert.deepEqual(await services(), ["", ...views[1].services]);
    assert.equal(await service.inputValue(), "");
    assert.equal(requests.length, beforeSwitch);
    await service.selectOption("identity");
    await query.fill(" 401 ");
    await range.selectOption("1440");
    assert.equal(await range.inputValue(), "1440");
    await range.selectOption("60");
    assert.equal(await range.inputValue(), "60");
    await range.selectOption("0");
    const dateValues = () => panel.locator('input[type="datetime-local"]').evaluateAll(inputs => inputs.map(input => input.value));
    const dates = await dateValues();
    assert.equal(dates.length, 2);
    await tools.last().selectOption("en");
    assert.equal(await filters.first().inputValue(), "account");
    assert.equal(await filters.nth(1).inputValue(), "0");
    assert.equal(await service.inputValue(), "identity");
    assert.equal(await query.inputValue(), " 401 ");
    assert.deepEqual(await dateValues(), dates);
    await tools.last().selectOption("zh-CN");
    assert.equal(requests.length, beforeSwitch);
    await query.press("Enter");
    await panel.getByText(/没有匹配的日志/).waitFor();
    const custom = requests.at(-1);
    assert.equal(custom.query, "service:identity AND status:401");
    assert.equal(await query.inputValue(), "");
    assert.equal(await statusCode.inputValue(), "401");
    assert.deepEqual(await selected(), ["401"]);
    assert.equal(custom.minutes, 0);
    assert.deepEqual([custom.from, custom.to], await panel.locator('input[type="datetime-local"]').evaluateAll(
      inputs => inputs.map(input => new Date(input.value).toISOString())
    ));
    assert.ok(Date.parse(custom.from) >= Date.now() - 86_401_000 && Date.parse(custom.to) <= Date.now());
    assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1));
    await panel.locator('input[type="datetime-local"]').last().fill(dates[0]);
    await search.click();
    await panel.getByRole("alert").filter({ hasText: "24 小时" }).waitFor();
    assert.equal(requests.length, beforeSwitch + 1);
    await range.selectOption("60");
    await query.fill("unauthorized");
    const checkAccount = async (action, condition) => {
      const before = requests.length;
      await Promise.all([page.waitForResponse("**/api/support/logs/query"), action()]);
      await panel.getByText(/没有匹配的日志/).waitFor();
      assert.equal(requests.length, before + 1);
      assert.deepEqual(requests.at(-1), { viewId: "account", minutes: 60, query: condition, before: 0 });
    };
    for (const key of ["warn", "401", "403", "429", "503", "all", "error"]) {
      const status = /^\d+$/.test(key) ? key : "";
      const term = status ? "status:" + status : key === "all" ? "" : "level:" + key;
      const condition = ["service:identity", term, "code:UNAUTHORIZED"].filter(Boolean).join(" AND ");
      await checkAccount(() => quick(key).tap(), condition);
      assert.deepEqual(await selected(), [key]);
      assert.equal(await statusCode.inputValue(), status);
    }
    await statusCode.fill("418");
    assert.deepEqual(await selected(), []);
    await query.fill(traceId + " HTTP_418");
    await checkAccount(() => search.click(), "service:identity AND status:418 AND code:HTTP_418 AND traceId:" + traceId);
    const beforeInvalid = requests.length;
    for (const value of ["399", "600", "41"]) {
      await statusCode.fill(value);
      await search.click();
      await panel.getByRole("alert").filter({ hasText: /400.*599/ }).waitFor();
      assert.equal(await statusCode.getAttribute("aria-invalid"), "true");
    }
    await statusCode.fill("");
    await query.fill("不是排查码");
    await search.click();
    await panel.getByRole("alert").filter({ hasText: /排查码.*诊断码/ }).waitFor();
    assert.equal(await query.getAttribute("aria-invalid"), "true");
    assert.equal(requests.length, beforeInvalid);
    await panel.getByRole("button", { name: "清空" }).tap();
    assert.equal(await view.inputValue(), "chat");
    assert.equal(await range.inputValue(), "15");
    assert.equal(await query.inputValue(), "");
    assert.equal(await service.inputValue(), "");
    assert.equal(await statusCode.inputValue(), "");
    assert.deepEqual(await selected(), ["all"]);
    assert.equal(await panel.getByRole("alert").count(), 0);
    await query.fill("LATE");
    await Promise.all([page.waitForRequest("**/api/support/logs/query"), search.click()]);
    await query.fill("MALFORMED");
    delayed();
    await search.click();
    await panel.getByRole("alert").filter({ hasText: "暂时无法读取日志" }).waitFor();
    assert.equal(await rows.count(), 0);
    await query.fill(traceId);
    for (const [status, message] of [[400, "24 小时"], [429, "频繁"], [503, "暂时无法读取"]]) {
      fail = status;
      await search.click();
      await panel.getByRole("alert").filter({ hasText: message }).waitFor();
      assert.equal(requests.at(-1).query, "traceId:" + traceId);
      assert.equal(await panel.getByText("hidden detail").count(), 0);
    }
    fail = 0;
    await retry.click();
    await rows.first().waitFor();
    assert.ok(!page.url().includes(traceId));
    assert.equal(await page.evaluate(id => JSON.stringify([localStorage, sessionStorage]).includes(id), traceId), false);
    fail = 403;
    await panel.getByRole("button", { name: "刷新" }).click();
    await denied.waitFor();
    assert.equal(await rows.count(), 0);
    assert.equal(await panel.count(), 0);
    assert.deepEqual(restrictedRequests, []);
    await retry.click();
    assert.equal(await query.inputValue(), "");
    await page.reload();
    await panel.waitFor();
    assert.equal(await rows.count(), 0);

    assert.deepEqual(restrictedRequests, []);
    fail = 0;
    await page.setViewportSize({ width: 1440, height: 900 });
    await tools.first().selectOption("system");
    fixture.session.user.admin = true;
    await installWorkbench(page);
    await page.route("**/api/admin/users?q=*", route => route.fulfill({ json: { items: [] } }));
    await page.route("**/api/splash", route => route.fulfill({ json: { deploymentId: fixture.deploymentId, image: null } }));
    access = { allowed: true, views: [{
      id: "@instance", name: "JobsIM · HTTP 4xx / 5xx",
      services: ["identity", "directory", "conversation", "message", "media", "control", "governance", "sync"],
    }] };
    await page.reload();
    await page.locator(".admin-workspace-section").first().waitFor();
    assert.equal(await sidebarLinks.filter({ hasText: "内部日志平台" }).count(), 1);
    await logLink.click();
    await panel.waitFor();
    assert.equal(await view.inputValue(), "@instance");
    assert.deepEqual(await services(), ["", ...access.views[0].services]);
    assert.equal(await range.inputValue(), "15");
    assert.equal(await logLink.getAttribute("aria-current"), "page");
    await search.click();
    await rows.first().waitFor();
    assert.deepEqual(requests.at(-1), { viewId: "@instance", minutes: 15, query: "", before: 0 });
    assert.equal(await rows.count(), 1);
    await rows.first().locator("summary").click();
    await rows.first().getByText(traceId, { exact: true }).waitFor();
    assert.equal(await page.locator(".toast").count(), 0);
    if (out) await page.screenshot({ path: path.join(out, "Admin-Logs.png") });
    await service.selectOption({ label: "身份认证" });
    await quick("503").click();
    await rows.first().getByText("身份认证", { exact: true }).waitFor();
    assert.deepEqual(requests.at(-1), { viewId: "@instance", minutes: 15, query: "service:identity AND status:503", before: 0 });
    await rows.first().locator("summary").click();
    await rows.first().getByText(traceId, { exact: true }).waitFor();
    if (out) await page.screenshot({ path: path.join(out, "Admin-Logs-Quick.png") });
    access.advanced = true;
    await checkDesk(page, panel, entry, result, out);
    // Explicitly removing all configured views leaves an empty state until an operator restores one.
    access = { allowed: true, views: [] };
    await page.locator('.admin-sidebar a[href="#admin-section-workbench"]').click();
    await page.locator('.desk-links a[href="#admin-section-support-logs"]').click();
    await page.getByText(/暂无日志数据视图/).waitFor();
    assert.equal(await panel.count(), 0);
    access = { allowed: true, views };
    await retry.click();
    await panel.waitFor();
    assert.equal(await view.inputValue(), "chat");
    assert.equal(await rows.count(), 0);
    fixture.setSignedIn(false);
    await page.route("**/api/auth/login", route => route.fulfill({
      status: 401, headers: { "X-JobsIM-Trace-ID": traceId }, json: { error: { code: "UNAUTHORIZED" } },
    }));
    await page.reload();
    const dialog = page.getByRole("dialog", { name: "登录", exact: true });
    await dialog.locator('input[name="username"]').fill("log_fixture");
    await dialog.locator('input[name="password"]').fill("WrongPass_01");
    await dialog.getByRole("button", { name: "登录", exact: true }).click();
    await page.locator(".toast").filter({ hasText: "排查码 " + traceId }).waitFor();
    assert.equal(await panel.count(), 0);
    assert.deepEqual(errors, []);
  } finally {
    delayed();
    await page.close();
  }
}
module.exports = { checkSupportLogs };

// 查正式构建的页面。接口返回聚合值与首屏数量故意不同，防止按当前页统计。
async function checkDesk(page, panel, entry, result, out) {
  const log = [], operations = [], userId = randomUUID(), ticketId = randomUUID(), alertId = randomUUID();
  const group = { ...entry, count: 41, lastAt: entry.at };
  const item = { ...entry, userId, client: "web", version: "3.2.1", action: "send" };
  const state = { admin: true, aiEnabled: true, tickets: [], alerts: [], threshold: 0 };
  let revoke = false;
  await page.route("**/api/support/logs/*", async (route) => {
    const request = route.request();
    const name = request.url().split("/").at(-1);
    if (name === "access") return route.fallback();
    const q = request.postDataJSON();
    assert.equal(request.headers()["x-csrf-token"], "fixture-csrf");
    assert.equal(request.method(), "POST");
    assert.equal(q.viewId, "@instance");
    if (name === "query") {
      log.push(q);
      return route.fulfill({ json: {
        ...result, total: 41, oldestAt: result.from, limited: false, items: [item], nextBefore: 0,
        buckets: [...Array(11).fill(0), 41], stats: { warn: 0, error: 41, users: 7, services: 1,
          previous: 18, groups: [group], rankings: [{service: "message", count: 41}] },
      } });
    }
    if (name === "timeline") {
      assert.equal(q.traceId, item.traceId);
      if (revoke) return route.fulfill({ status: 403, json: { error: { code: "LOG_VIEW_REQUIRED" } } });
      return route.fulfill({json: { events: [
        { ...entry, source: "gateway", action: "send" }, { ...entry, source: "service", service: "identity", action: "authorize", status: 200 },
        { ...entry, source: "client", traceId: randomUUID(), status: 0 },
      ] }});
    }
    assert.equal(name, "ops");
    operations.push(q.action);
    switch (q.action) {
      case "list": break;
      case "create": state.tickets = [{ ...entry, id: ticketId, resolved: false }]; break;
      case "resolve": assert.equal(q.id,ticketId); state.tickets[0].resolved = true; break;
      case "configure":
        assert.equal(q.threshold,3);
        state.threshold = q.threshold;
        state.alerts = [{ id: alertId, service: "message", at: entry.at, count: 3, acknowledged: false }];
        break;
      case "ack": assert.equal(q.id,alertId); state.alerts[0].acknowledged = true; break;
      case "analyze":
        assert.deepEqual(Object.keys(q).sort(), ["action","language","traceId","viewId"]);
        return route.fulfill({ json: { ...state, analysis:"检查服务状态。", source:"ai" } });
      default: assert.fail(q.action);
    }
    return route.fulfill({ json: state });
  });
  await page.reload();
  const rows = panel.locator(".logs-row");
  const field = key => panel.locator("[name=" + key + "]");
  const tool = key => panel.locator("[data-tool=" + key + "]");
  const choose = key => panel.locator("[data-row=" + key + "]");
  const action = async task => {
    const before = log.length;
    await Promise.all([page.waitForResponse("**/api/support/logs/query"), task()]);
    await panel.locator('.logs-results[aria-busy="false"] .logs-row').waitFor();
    assert.equal(log.length, before + 1);
    return log.at(-1);
  };
  await rows.waitFor();
  assert.deepEqual(log.at(-1), { viewId: "@instance", minutes: 15, before: 0, query: "" });
  assert.deepEqual(await panel.locator(".logs-metrics strong").allTextContents(), ["0","41","7","1","18"]);
  assert.equal(await panel.locator("#logs-title strong").innerText(), "41");
  assert.equal(await panel.locator(".logs-bars button").count(),12);
  assert.doesNotMatch(await panel.innerText(),/查询语法|service:|status:| AND /);
  assert.ok(!operations.includes("analyze"));
  if (out) await page.screenshot({ path: path.join(out,"Admin-Logs-Desk.png") });
  const enter = async value => {
    await field("query").fill(value);
    return action(() => field("query").press("Enter"));
  };
  assert.equal((await enter("消息发不出去")).scene,"send");
  assert.equal((await enter("消息服务")).query,"service:message");
  await tool("favorite").click();
  await tool("saved").click();
  await action(() => panel.locator(".logs-saved section").first().locator("button").first().click());
  await panel.locator("[data-mode=groups]").click();
  const groupQuery = await action(() => panel.locator(".logs-groups button").click());
  assert.equal(groupQuery.query,"service:message AND status:503 AND code:DEPENDENCY_UNAVAILABLE");
  await panel.getByRole("button",{name:"折线图"}).click();
  assert.equal(await panel.locator(".logs-bars polyline").count(),1);
  const bucket = await action(() => panel.locator('[data-bucket="11"]').click());
  assert.equal(bucket.minutes,0);
  assert.equal(Date.parse(bucket.to) - Date.parse(bucket.from),75000);
  const reset = () => action(() => panel.getByRole("button",{name:"清空",exact:true}).click());
  await reset();
  await tool("more").click();
  await field("client").selectOption("web");
  await field("version").fill("3.2.1");
  await field("user").fill("演示昵称");
  assert.deepEqual(await action(() => field("user").press("Enter")),
    {viewId:"@instance", minutes:15, before:0, query:"", client:"web", version:"3.2.1", user:"演示昵称"});
  assert.equal((await enter("+12025550101")).user,"+12025550101");
  await tool("favorite").click();
  assert.equal(await page.evaluate(() => /12025550101|演示昵称|3\.2\.1/.test(JSON.stringify([localStorage, sessionStorage]))),false);
  await reset();
  await page.evaluate(() => {
    Object.defineProperty(navigator, "clipboard", {value:{writeText: async value => {window.testCopy = value;}}});
  });
  await field("interval").selectOption("5");
  await page.waitForResponse("**/api/support/logs/query",{timeout:8000});
  await rows.locator("summary").click();
  await field("interval").locator("option[value='0']:checked").waitFor({state:"attached"});
  await choose("trace").click();
  assert.equal(await page.evaluate(() => window.testCopy),entry.traceId);
  await choose("reply").click();
  const clipboard = await page.evaluate(() => window.testCopy);
  assert.match(clipboard,/请稍后重试/);
  assert.ok(!clipboard.includes(userId));
  await choose("timeline").click();
  await rows.locator(".logs-steps").nth(1).waitFor();
  await choose("analyze").click();
  await rows.locator(".logs-advice").filter({hasText:"检查服务状态"}).waitFor();
  await choose("ticket").click();
  await choose("ticket").filter({hasText:"技术工单"}).waitFor();
  await tool("ops").click();
  const ops = panel.locator(".logs-ops");
  await ops.getByText("标为已解决",{exact:true}).click();
  await ops.getByText("已解决",{exact:true}).waitFor();
  await field("threshold").fill("3");
  await ops.locator("[type=submit]").click();
  await ops.getByText("确认告警",{exact:true}).click();
  await ops.getByText("已确认",{exact:true}).waitFor();
  await tool("ops").click();
  await action(() => choose("nearby").click());
  assert.equal(log.at(-1).user,userId);
  assert.equal(log.at(-1).minutes,0);
  await page.reload();
  await rows.waitFor();
  await tool("saved").click();
  assert.match(await panel.locator(".logs-saved section").first().innerText(), /消息发送失败/);
  assert.doesNotMatch(await panel.locator(".logs-saved").innerText(), /12025550101/);
  await tool("saved").click();
  await panel.getByText("查看服务监控").click();
  await page.locator('.desk-service[data-role="message"] .desk-log-link').click();
  await rows.waitFor();
  assert.equal(await field("service").inputValue(),"message");
  assert.equal(log.at(-1).query,"service:message");
  await panel.getByText("查看服务监控").click();
  await page.locator('.desk-service[data-role="message"]').waitFor();
  assert.equal(await page.locator(".desk-service").count(),1);
  await page.locator(".desk-log-link").click();
  await rows.locator("summary").click();
  revoke = true;
  await choose("timeline").click();
  await panel.waitFor({state:"detached"});
  assert.equal(await page.getByText(entry.traceId).count(),0);
  await page.unroute("**/api/support/logs/*");
}
