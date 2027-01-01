// Created by Jobs on 2026年12月23日，星期三.
// 仅由 Go 隔离测试启动。临时回环桥转交真实身份、控制与消息处理器。
const assert = require("node:assert/strict");

module.exports = async function checkPostgres(page, origin, actor) {
  const target = process.env.JOBS_IM_TEST_URL;
  const proof = process.env.JOBS_IM_TEST_PROOF;
  assert.match(target, /^http:\/\/127\.0\.0\.1:\d+$/);
  assert.ok(proof);
  const writes = [];
  await page.route("**/*", async route => {
    const request = route.request(), url = new URL(request.url());
    if (url.origin !== origin) return route.abort();
    if (!url.pathname.startsWith("/api/")) return route.continue();
    if (url.pathname === "/api/auth/csrf") return route.fulfill({ json: { csrfToken: "fixture" } });
    const response = await fetch(target + url.pathname + url.search, {
      method: request.method(), redirect: "error",
      headers: { "Content-Type": "application/json", "X-JobsIM-Test-Proof": proof },
      body: request.postData() ?? undefined,
    });
    if (request.method() !== "GET") writes.push([url.pathname, response.status]);
    await route.fulfill({ status: response.status, body: await response.text(), contentType: "application/json" });
  });
  await page.goto(origin + "/#admin-section-capabilities");
  await page.getByRole("button", { name: "免费会员管理" }).click();
  const editor = page.locator(".membership-admin");
  const level = editor.locator(".membership-level").nth(1);
  await level.locator("input[type=checkbox]").first().check();
  await level.locator("input[type=number]").first().fill("165");
  await editor.locator(".membership-add input").fill(actor);
  await editor.locator(".membership-add button").click();
  await editor.locator(".membership-assignment select").selectOption("3");
  await editor.locator("fieldset > button[type=submit]").click();
  await editor.locator(".membership-review button").click();
  await editor.locator(".membership-notice").waitFor();
  await editor.locator("select[name=maxLevel]").waitFor();
  assert.deepEqual(writes, [
    ["/api/admin/membership/preview", 200], ["/api/auth/step-up", 200], ["/api/admin/membership", 200],
  ]);
  const status = await page.evaluate(async () => (await fetch("/api/me/membership")).json());
  assert.equal(status.level, 3);
  assert.equal(status.search, 165);
  const sizes = await page.evaluate(async () => {
    const pages = [];
    for (const limit of [165, 166, 100]) {
      const response = await fetch("/api/search?q=test&limit=" + limit);
      const { items } = await response.json();
      pages.push([response.status, items?.length ?? 0, items?.every(item => item.text === "test") ?? false]);
    }
    return pages;
  });
  assert.deepEqual(sizes, [[200, 165, true], [403, 0, false], [200, 100, true]]);
};
