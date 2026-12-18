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
    await search.fill("账号状态");
    await page.locator(".desk-links a").click();
    await page.locator(".admin-workspace-section").first().waitFor();
    assert.equal(new URL(page.url()).hash, "#admin-section-accounts");
  };
}
module.exports = { installWorkbench };
