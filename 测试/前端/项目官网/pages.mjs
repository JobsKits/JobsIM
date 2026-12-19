import assert from "node:assert/strict";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";
import { readdirSync } from "node:fs";

const site = new URL("../../../代码/项目官网/", import.meta.url);
const { chromium } = createRequire(new URL("package.json", site))("playwright-core");
const root = new URL("Build/Pages/", site);
const files = new Set(readdirSync(root));
const origin = "https://jobskits.github.io/JobsIM/";
const browser = await chromium.launch({
  ...(process.env.BROWSER_EXECUTABLE ? { executablePath: process.env.BROWSER_EXECUTABLE } : { channel: "chrome" }),
  args: ["--disable-webgl"],
});
try {
  const page = await browser.newPage({ locale: "zh-CN", reducedMotion: "reduce" });
  const errors = [];
  page.on("pageerror", error => errors.push(error.message));
  // 拦截所有请求，确保无论线上是否已发布，检查对象都是本轮构建。
  await page.route("**/*", route => {
    const url = route.request().url();
    const file = url.slice(origin.length) || "index.html";
    if (!url.startsWith(origin) || !files.has(file) || route.request().method() !== "GET") {
      errors.push(url);
      return route.abort();
    }
    return route.fulfill({ path: fileURLToPath(new URL(file, root)) });
  });
  await page.setViewportSize({ width: 1440, height: 900 });
  await page.goto(origin);
  assert.equal(await page.locator(".hero-entries, .hero-qr-preview, [data-website-contact]").count(), 0);
  assert.equal(await page.locator("#products .product-platforms a").count(), 7);
  await page.locator('.sections a[href="#products"]').click();
  await page.waitForURL(origin + "#products");
  for (const chart of ["deployment", "architecture"]) {
    await page.locator("#" + chart + "-chart").scrollIntoViewIfNeeded();
    await page.locator("#" + chart + '-chart[aria-busy="false"] svg').first().waitFor();
  }
  for (const width of [1440, 390, 320]) {
    await page.setViewportSize({ width, height: 900 });
    for (const lang of ["zh-CN", "en", "bo"]) {
      await page.selectOption("#language-choice", lang);
      assert.equal(await page.getAttribute("html", "lang"), lang);
      const badges = page.locator(".desktop-badges li");
      assert.deepEqual(await badges.locator("strong").allTextContents().then(a => a.map(s => s.trim())), ["MacOS 14+", "WindowsOS"]);
      assert.ok(await badges.evaluateAll(items => items.every(item => {
        const bounds = item.getBoundingClientRect();
        const value = item.querySelector("span");
        return bounds.left >= 0 && bounds.right <= innerWidth && item.scrollWidth <= item.clientWidth + 1 &&
          value.scrollWidth <= value.clientWidth + 1 &&
          getComputedStyle(item).backgroundColor !== getComputedStyle(value).backgroundColor;
      })), "徽标超宽或缺少双色分段 " + width + " " + lang);
      if (process.env.BADGE_PREVIEW && lang === "zh-CN" && width === 1440) {
        await page.locator(".databases .edition-heading").screenshot({ path: process.env.BADGE_PREVIEW });
      }
    }
  }
  assert.deepEqual(errors, []);
  console.log("Pages /JobsIM/ · 7 clients, 2 diagrams, 2 badges, 3 widths, no backend or external assets");
} finally {
  await browser.close();
}
