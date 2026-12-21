// Created by Jobs on 2026年12月18日，星期五.

const assert = require("node:assert/strict");
const path = require("node:path");

const roles = ["gateway", "identity", "directory", "conversation", "message", "media", "control", "journal", "governance", "sync"];

function snapshot(mode) {
  const services = roles.map(role => ({ role, status: "healthy", stage: "ok", latencyMs: 4 }));
  if (mode === "alert") {
    Object.assign(services[4], { status: "overloaded", stage: "pool" });
    Object.assign(services[9], { status: "failed", stage: "jetstream" });
  }
  if (mode === "missing") services.pop();
  return {
    services, checkedAt: new Date(Date.now() - (mode === "stale" ? 60000 : 0)).toISOString(),
    status: mode === "alert" ? "failed" : "healthy",
    users: mode === "no-count" ? null : { registered: 120, online: 90, offline: 30 },
  };
}

async function checkCardHover(page, grid, out) {
  await page.emulateMedia({ reducedMotion: "no-preference" });
  const card = grid.locator('[data-role="gateway"]');
  const next = grid.locator('[data-role="identity"]');
  const settledBox = async () => {
    // 登录后的鼠标可能落在相邻卡片上，等整个网格的过渡结束再测量。
    await grid.evaluate(async element => {
      await Promise.all(element.getAnimations({ subtree: true }).map(animation => animation.finished));
    });
    return card.boundingBox();
  };
  await page.mouse.move(0, 0);
  const original = await settledBox();
  const neighbor = await next.boundingBox();
  assert.ok(original.width >= 300 && original.height >= 180);
  assert.ok(await card.locator("p").first().evaluate(p => parseFloat(getComputedStyle(p).fontSize) >= 15));
  await card.hover();
  const enlarged = await settledBox();
  assert.ok(enlarged.width > original.width && enlarged.height > original.height);
  assert.ok(enlarged.x + enlarged.width <= neighbor.x);
  assert.deepEqual(await next.boundingBox(), neighbor);
  if (out) await page.screenshot({ path: path.join(out, "Admin-Workbench-Hover.png"), fullPage: true });
  await page.mouse.move(0, 0);
  assert.deepEqual(await settledBox(), original);
  await page.emulateMedia({ reducedMotion: "reduce" });
  await card.hover();
  assert.deepEqual(await settledBox(), original);
  await page.mouse.move(0, 0);
  await page.emulateMedia({ reducedMotion: "no-preference" });
}

async function checkRegistrations(page, out) {
  const people = Array.from({ length: 120 }, (_, index) => ({
    id: "025d0142-3652-4687-8fa0-" + String(index + 1).padStart(12, "0"),
    username: "member" + (index + 1),
    displayName: ["徐晓晴", "陆嘉明", "Ana García", "林远航", "夏茗", "송민준", "Tenzin", "Sara"][index] ?? "成员 " + (index + 1),
    registeredAt: new Date(Date.UTC(2026, 11, 19, 1, 30) - index * 7_129_000).toISOString(),
    online: index % 4 !== 1,
  }));
  let mode = "ready";
  let delayed;
  const pending = new Promise(resolve => { delayed = resolve; });
  await page.route("**/api/admin/users/registered?*", async route => {
    const params = new URL(route.request().url()).searchParams;
    const keyword = params.get("q").replace(/^@/, "").toLowerCase();
    assert.equal(route.request().method(), "GET");
    assert.equal(params.get("limit"), "20");
    const offset = (Number(params.get("page")) - 1) * 20;
    const all = people.filter(person => person.username.includes(keyword) || person.id.includes(keyword));
    if (keyword === "member111") await pending;
    if (mode === "failed") return route.fulfill({ status: 503, json: { error: { code: "UNAVAILABLE" } } });
    if (mode === "empty") return route.fulfill({ json: { items: [], total: 0 } });
    if (mode === "invalid") return route.fulfill({ json: { items: [{}], total: 1 } });
    const items = all.slice(offset, offset + 20);
    return route.fulfill({ json: { items, total: all.length } });
  });

  const chart = page.locator(".desk-counts");
  const panel = page.locator(".registration-panel");
  const rows = panel.locator("tbody tr");
  const search = panel.getByRole("searchbox");
  const refresh = page.locator(".desk-header button");
  const preferences = page.locator(".admin-entry-tools select");
  const initialTheme = await preferences.first().inputValue();
  const first = () => rows.first().getByText("@member1", { exact: true }).waitFor();
  await page.locator(".desk-search input").fill("消息服务");
  await chart.locator(".desk-ring strong").click();
  await first();
  assert.equal(new URL(page.url()).hash, "#admin-section-workbench/registered");
  assert.equal(await page.locator(".admin-sidebar a").first().getAttribute("aria-current"), "page");
  assert.equal(await search.inputValue(), "");
  assert.equal(await rows.count(), 20);
  assert.equal(await panel.getByText("共 120 人").count(), 1);
  assert.match(await rows.first().innerText(), /徐晓晴[\s\S]*@member1[\s\S]*000000000001[\s\S]*在线/);
  assert.equal(await rows.first().locator("time").getAttribute("datetime"), people[0].registeredAt);
  assert.equal(await rows.nth(1).locator("strong").innerText(), "离线");
  assert.ok(await panel.getByRole("button", { name: "上一页" }).isDisabled());
  if (out) await page.screenshot({ path: path.join(out, "Admin-Registrations.png") });
  await panel.getByRole("button", { name: "下一页" }).click();
  await rows.first().getByText("@member21", { exact: true }).waitFor();
  await panel.getByRole("button", { name: "上一页" }).click();
  await first();
  await panel.getByRole("button", { name: "下一页" }).click();
  await rows.first().getByText("@member21", { exact: true }).waitFor();
  await search.fill("  @MEMBER112  ");
  await search.press("Enter");
  await rows.first().getByText("@member112", { exact: true }).waitFor();
  assert.equal(await rows.count(), 1);
  assert.equal(await panel.getByText("共 1 人").count(), 1);
  assert.ok(!page.url().toLowerCase().includes("member112"));
  const started = page.waitForRequest(request => new URL(request.url()).searchParams.get("q") === "member111");
  await search.fill("member111");
  await started;
  await search.fill(people[115].id);
  await rows.first().getByText("@member116", { exact: true }).waitFor();
  delayed();
  for (const width of [1440, 390, 320]) {
    await page.setViewportSize({ width, height: 840 });
    await preferences.first().selectOption(width === 390 ? "dark" : "light");
    for (const language of ["zh-CN", "zh-TW", "bo", "en", "ja", "fr", "es", "de", "ru", "ko"]) {
      await preferences.last().selectOption(language);
      assert.equal(await search.inputValue(), people[115].id);
      assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1), width + " " + language);
      assert.equal(await panel.getByText("@member116", { exact: true }).count(), 1);
      assert.doesNotMatch(await page.locator(".admin-desk").innerText(), /desk[A-Z]/);
    }
    await preferences.last().selectOption("zh-CN");
    if (out && width === 390) await page.screenshot({ path: path.join(out, "Admin-Registrations-Narrow.png") });
  }
  await preferences.first().selectOption(initialTheme);
  await search.fill("找不到此人");
  await panel.getByText("未找到匹配项").waitFor();
  await panel.locator(".desk-search button").click();
  await first();
  assert.equal(await search.inputValue(), "");
  mode = "empty";
  await refresh.click();
  await panel.getByText("暂无注册用户").waitFor();
  mode = "failed";
  await panel.getByRole("button", { name: "重新加载" }).click();
  await panel.getByRole("alert").waitFor();
  assert.equal(await rows.count(), 0);
  mode = "invalid";
  const malformed = page.waitForResponse(response => new URL(response.url()).pathname === "/api/admin/users/registered");
  await panel.getByRole("button", { name: "重试" }).click();
  await malformed;
  await panel.getByRole("alert").waitFor();
  mode = "ready";
  await panel.getByRole("button", { name: "重试" }).click();
  await first();
  await page.goBack();
  await chart.waitFor();
  assert.equal(await page.locator(".desk-search input").inputValue(), "消息服务");
  assert.ok(await chart.evaluate(link => document.activeElement === link));
  await chart.press("Enter");
  await first();
  await page.locator(".registration-title a").click();
  await chart.locator(".desk-ring").waitFor();
  // Verify a real touch event on the narrow chart legend, without changing
  // the pointer type of the earlier desktop hover checks.
  const cdp = await page.context().newCDPSession(page);
  try {
    await cdp.send("Emulation.setTouchEmulationEnabled", { enabled: true });
    const legend = chart.locator("dt").first();
    await legend.scrollIntoViewIfNeeded();
    const box = await legend.boundingBox();
    await cdp.send("Input.dispatchTouchEvent", {
      type: "touchStart", touchPoints: [{ x: box.x + box.width / 2, y: box.y + box.height / 2 }],
    });
    await cdp.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
    await first();
    await page.locator(".admin-sidebar a").first().click();
    await chart.waitFor();
  } finally {
    await cdp.send("Emulation.setTouchEmulationEnabled", { enabled: false });
    await cdp.detach();
  }
  await page.setViewportSize({ width: 1280, height: 900 });
}

async function installWorkbench(page, out) {
  let mode = "alert", requests = 0;
  await page.route("**/api/admin/monitor", route => {
    requests++;
    return mode === "down" ? route.abort("failed") : route.fulfill({ json: snapshot(mode) });
  });
  return async () => {
    const first = page.locator(".admin-sidebar a").first();
    const grid = page.locator(".desk-grid");
    const search = page.locator(".desk-search input");
    await grid.locator('[data-role="sync"][data-health="failed"]').waitFor();
    assert.equal(await first.innerText(), "工作台");
    assert.equal(await grid.locator("article").count(), 10);
    assert.match(await grid.locator('[data-role="message"]').innerText(), /超载[\s\S]*连接池繁忙/);
    assert.match(await page.locator(".desk-counts").innerText(), /120[\s\S]*90[\s\S]*75%[\s\S]*30[\s\S]*25%/);
    await page.setViewportSize({ width: 2114, height: 1080 });
    await page.evaluate(() => { window.scrollTo(0, 0); return document.fonts.ready.then(() => true); });
    await checkCardHover(page, grid, out);
    await page.setViewportSize({ width: 1440, height: 900 });
    if (out) await page.screenshot({ path: path.join(out, "Admin-Workbench-Alerts.png"), fullPage: true });
    await page.locator(".desk-toolbar button").last().click();
    assert.equal(await grid.locator("article").count(), 2);
    await page.locator(".desk-toolbar button").first().click();
    await search.fill("消息服务");
    assert.equal(await grid.locator("article").count(), 1);
    await search.fill("找不到的内容");
    assert.equal(await grid.locator("article").count(), 0);
    await page.locator(".desk-search button").click();
    const checkSidebar = async () => {
      const toggle = await page.locator(".admin-menu-toggle").boundingBox();
      const avatar = await page.locator(".admin-account-avatar").boundingBox();
      assert.ok(toggle.y + toggle.height <= avatar.y);
      assert.ok(avatar.y + avatar.height <= page.viewportSize().height);
    };
    await checkSidebar();
    await page.getByRole("button", { name: "收起菜单" }).click();
    assert.ok((await page.locator(".admin-sidebar").boundingBox()).width < 100);
    await checkSidebar();
    assert.equal(await first.getAttribute("aria-current"), "page");
    await page.getByRole("button", { name: "展开菜单" }).click();
    for (const width of [1440, 390, 320]) {
      await page.setViewportSize({ width, height: 900 });
      for (const lang of ["zh-CN", "zh-TW", "bo", "en", "ja", "fr", "es", "de", "ru", "ko"]) {
        await page.locator(".admin-entry-tools select").last().selectOption(lang);
        assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1), width + " " + lang);
      }
    }
    await page.locator(".admin-entry-tools select").last().selectOption("zh-CN");
    const lastCard = grid.locator("article").last();
    await lastCard.scrollIntoViewIfNeeded();
    const lastBox = await lastCard.boundingBox();
    assert.ok(lastBox.y >= 0 && lastBox.y + lastBox.height <= page.viewportSize().height);
    await page.evaluate(() => window.scrollTo(0, 0));
    await page.setViewportSize({ width: 1280, height: 900 });
    const refresh = page.locator(".desk-actions button");
    for (const scenario of ["down", "stale", "missing", "no-count"]) {
      mode = scenario;
      const pending = page.waitForRequest("**/api/admin/monitor");
      await refresh.click();
      await pending;
      await page.locator(".desk-actions button:enabled").waitFor();
      assert.equal(await grid.locator('[data-health="unknown"]').count(), mode === "no-count" ? 0 : 10);
      assert.equal(await page.locator(".desk-ring").count(), 0);
    }
    mode = "healthy";
    const previous = requests;
    await page.locator(".desk-ring").waitFor({ timeout: 8000 });
    assert.ok(requests > previous);
    assert.equal(await grid.locator('[data-health="healthy"]').count(), 10);
    await checkRegistrations(page, out);
    await search.fill("账号状态");
    await page.locator(".desk-links a").click();
    await page.locator(".admin-workspace-section").first().waitFor();
    assert.equal(new URL(page.url()).hash, "#admin-section-accounts");
  };
}
module.exports = { installWorkbench };
