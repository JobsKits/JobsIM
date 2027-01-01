import assert from "node:assert/strict";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";
import { readdirSync, readFileSync, statSync } from "node:fs";
import { join, relative, resolve, sep } from "node:path";
import { translations } from "../../../.官网/translations.js";

const site = new URL("../../../.官网/", import.meta.url);
const { chromium } = createRequire(new URL("package.json", site))("playwright-core");
const web = process.env.JOBSIM_TEST_WEB_DIST;
const root = web ? resolve(web) : fileURLToPath(new URL("../Build/Pages/", site));
const files = new Set(readdirSync(root, { recursive: true, withFileTypes: true })
  .filter(entry => entry.isFile())
  .map(entry => relative(root, join(entry.parentPath, entry.name)).split(sep).join("/")));
const origin = web ? "https://gateway.invalid/website/" : "https://jobskits.github.io/JobsIM/";
const base = web ? "https://gateway.invalid/" : origin;
const home = web ? "/website/" : origin;
const mode = web && files.has("frontend-build.json")
  ? JSON.parse(readFileSync(join(root, "frontend-build.json"), "utf8")).mode : null;
assert.ok([null, "debug", "online"].includes(mode));

async function openSite(source, selector, name) {
  const original = source.url();
  const route = name === "JobsIM" ? "" : name + "/";
  const link = source.locator(selector + ' a[href="' + home + route + '"]');
  assert.equal(await link.count(), 1);
  assert.equal(await link.getAttribute("target"), "_blank");
  assert.match(await link.getAttribute("rel"), /\bnoopener\b/);
  const [tab] = await Promise.all([source.waitForEvent("popup"), link.click()]);
  await tab.waitForURL(origin + route);
  assert.equal(await tab.evaluate(() => window.opener === null), true);
  assert.match(await tab.title(), new RegExp(name));
  assert.equal(source.url(), original);
  return tab;
}

async function messageTimes(page, count) {
  const times = await page.locator(".messages .message").evaluateAll(rows => rows.map(row => {
    const time = row.querySelector("time");
    return time?.dateTime && time.textContent.trim() && time.title && time.offsetWidth ? time.dateTime : null;
  }));
  assert.equal(times.length, count);
  assert.ok(times.every(time => time && Number.isFinite(Date.parse(time))));
  assert.deepEqual(times, [...times].sort());
  return times;
}

async function checkPageJumps(page) {
  const jumps = page.locator(".page-jump");
  const up = jumps.locator('[href="#page-top"]');
  const down = jumps.locator('[href="#page-bottom"]');
  await page.evaluate(() => window.scrollTo({ top: innerHeight, behavior: "instant" }));
  await up.waitFor();
  await down.waitFor();
  const box = await jumps.boundingBox();
  const viewport = page.viewportSize();
  const header = await page.locator(".masthead").boundingBox();
  const right = viewport.width - box.x - box.width;
  assert.ok(right >= 0 && right < 28 && box.y >= header.height && box.y < header.height + 20,
    `首尾锚点应在顶栏右下方，右边距 ${right}，顶部 ${box.y}，顶栏高 ${header.height}`);
  if (web) assert.ok(await page.locator("[data-website-contact]").isVisible());
  await down.press("Enter");
  assert.ok(await page.evaluate(() => Math.abs(scrollY + innerHeight - document.scrollingElement.scrollHeight) <= 1));
  assert.ok(await down.isHidden() && await up.isVisible());
  await up.click();
  assert.equal(await page.evaluate(() => scrollY), 0);
  assert.ok(await up.isHidden() && await down.isVisible());
}

async function checkKitNavigation(page) {
  const menu = page.locator(".menu-toggle");
  const links = page.locator('#sections a[href^="#"]');
  const jumps = page.locator(".page-jump");
  for (const width of [1440, 390, 320]) {
    await page.setViewportSize({ width, height: 840 });
    assert.deepEqual(await links.allTextContents(), await page.locator("main h2").allTextContents());
    for (const link of await links.all()) {
      if (width <= 1120) {
        await menu.waitFor();
        await menu.press("Enter");
        await link.waitFor();
      }
      const hash = await link.getAttribute("href");
      await link.click();
      await page.waitForURL(url => url.hash === hash);
      await page.locator('#sections [aria-current="location"][href="' + hash + '"]').waitFor({ state: "attached" });
      assert.ok(await page.locator(hash + " h2").first().evaluate(title => {
        const rect = title.getBoundingClientRect();
        return rect.top >= document.querySelector("header").getBoundingClientRect().bottom &&
          rect.bottom <= innerHeight;
      }), width + "px " + hash);
      assert.equal(await menu.getAttribute("aria-expanded"), "false");
    }
    await jumps.locator('a[href="#top"]').click();
    await page.waitForFunction(() => scrollY <= 1);
    await jumps.locator('a[href="#top"]').waitFor({ state: "hidden" });
    await jumps.locator('a[href="#bottom"]').waitFor();
    await jumps.locator('a[href="#bottom"]').press("Enter");
    await page.waitForFunction(() => scrollY + innerHeight >= document.scrollingElement.scrollHeight - 1);
    await jumps.locator('a[href="#bottom"]').waitFor({ state: "hidden" });
    await jumps.locator('a[href="#top"]').waitFor();
    await jumps.locator('a[href="#top"]').press("Enter");
    await page.waitForFunction(() => scrollY <= 1);
  }
  await page.setViewportSize({ width: 1440, height: 9000 });
  await jumps.waitFor({ state: "hidden" });
  await page.setViewportSize({ width: 1440, height: 900 });
  await jumps.waitFor();
}

const browser = await chromium.launch({
  ...(process.env.BROWSER_EXECUTABLE ? { executablePath: process.env.BROWSER_EXECUTABLE } : { channel: "chrome" }),
  args: ["--disable-webgl"],
});
try {
  const context = await browser.newContext({ locale: "zh-CN", reducedMotion: "reduce" });
  const errors = [];
  context.on("weberror", event => errors.push(event.error().message));
  const page = await context.newPage();
  // 新标签页的首个请求也必须来自本轮构建。
  await context.route("**/*", route => {
    const url = route.request().url();
    const path = url.slice(base.length);
    if (web && url.startsWith(base) && ["", "admin/", "website/"].includes(path) && route.request().method() === "HEAD") {
      const entry = path === "website/" ? "website/index.html" : "index.html";
      return route.fulfill({ status: files.has(entry) ? 200 : 404, contentType: "text/html" });
    }
    if (web && /^website\/entry-qr\/(website|client|admin)\.svg$/.test(path)) {
      return route.fulfill({ status: 404 });
    }
    const file = !path || path.endsWith("/") ? path + "index.html" : path;
    if (!url.startsWith(base) || !files.has(file) || route.request().method() !== "GET") {
      errors.push(url);
      return route.abort();
    }
    return route.fulfill({ path: join(root, file) });
  });
  await page.setViewportSize({ width: 1440, height: 900 });
  await page.goto(origin);
  const themes = ["system", "light", "dark"];
  const options = nodes => nodes.map(option => option.value);
  assert.deepEqual(await page.locator("#theme-choice option").evaluateAll(options), themes);
  assert.equal(await page.locator(".hero-entries, .hero-qr-preview, [data-website-contact]").count(), web ? 3 : 0);
  assert.equal(await page.locator("#products .product-platforms a").count(), 7);
  assert.equal(await page.locator("#engineering-score .score-total").textContent(), "75/100");
  const modeEntry = page.locator('.story-tools a[href="#deployment"]');
  await modeEntry.click();
  await page.waitForURL(origin + "#deployment");
  assert.deepEqual(await page.locator("[data-instance-mode]:visible").evaluateAll(
    nodes => nodes.map(el => el.dataset.instanceMode)), mode ? [mode, mode] : []);
  await page.locator('.sections button[aria-controls="product-links"]').click();
  await page.locator('.sections a[href="#products"]').click();
  await page.waitForURL(origin + "#products");
  for (const chart of ["mobile-db", "deployment", "architecture"]) {
    await page.locator("#" + chart + "-chart").scrollIntoViewIfNeeded();
    await page.locator("#" + chart + '-chart[aria-busy="false"] svg').first().waitFor();
  }
  for (const width of [1440, 390, 320]) {
    await page.setViewportSize({ width, height: 900 });
    await page.emulateMedia({ reducedMotion: "no-preference" });
    await checkPageJumps(page);
    await page.emulateMedia({ reducedMotion: "reduce" });
    await page.locator('.hero-copy [data-slide="1"]').click();
    await page.locator('.hero[data-story="1"] #databases:not([inert])').waitFor();
    for (const lang of ["zh-CN", "en", "bo"]) {
      await page.selectOption("#language-choice", lang);
      assert.equal(await page.getAttribute("html", "lang"), lang);
      const labels = translations[lang];
      assert.equal(await modeEntry.innerText(), mode ? labels[mode + "Mode"] : labels.compareModes);
      if (mode) {
        const badge = page.locator(".deployment-modes [data-instance-mode]:visible");
        assert.equal(await badge.innerText(), labels.currentInstance);
        if (width <= 900) assert.ok(await badge.evaluate(el =>
          el.closest("article").offsetTop === el.closest(".deployment-modes").offsetTop));
      }
      assert.deepEqual(await page.locator("#editions .edition-badge").allTextContents(),
        ["HOT", labels.developing, labels.planned]);
      assert.deepEqual(await page.locator('[data-edition="standard"] ul:first-of-type li').allTextContents(),
        [labels.standardDevices, labels.standardMembership]);
      const badges = page.locator("#databases .platform-badges li");
      assert.deepEqual(await badges.locator("strong").allTextContents(),
        ["iOS", "Android", "HarmonyOS", "CLI", labels.databaseServer, "MacOS", "WindowsOS"]);
      await badges.last().scrollIntoViewIfNeeded();
      assert.ok(await badges.evaluateAll(items => items.every(item => {
        const bounds = item.getBoundingClientRect();
        const [label, value] = item.children;
        const previous = item.previousElementSibling?.getBoundingClientRect();
        const range = document.createRange();
        for (const token of value.textContent.matchAll(/[^\s·]+/gu)) {
          range.setStart(value.firstChild, token.index);
          range.setEnd(value.firstChild, token.index + token[0].length);
          if (range.getClientRects().length > 1) return false;
        }
        return (!previous || previous.bottom <= bounds.top) &&
          label.querySelector('svg[aria-hidden="true"]')?.getBoundingClientRect().width > 0 &&
          bounds.left >= 0 && bounds.right <= innerWidth && item.scrollWidth <= item.clientWidth + 1 &&
          label.scrollWidth <= label.clientWidth + 1 && value.scrollWidth <= value.clientWidth + 1 &&
          value.scrollHeight <= value.clientHeight + 1 &&
          getComputedStyle(label).backgroundColor !== getComputedStyle(value).backgroundColor;
      })), "平台未独占一行、框架名断开、内容裁切或缺少双色分段 " + width + " " + lang);
      if (process.env.BADGE_PREVIEW && lang === "zh-CN" && width === 1440) {
        // 仅截图时展开滚动区，保留实际的栏宽和换行。
        const height = await page.locator(".database-scroll").evaluate(el => el.scrollHeight);
        const style = await page.addStyleTag({ content: `.hero .stories { height:${height + 120}px }` });
        await page.locator(".platform-badges").screenshot({ path: process.env.BADGE_PREVIEW });
        await style.evaluate(el => el.remove());
      }
    }
  }
  const main = page;
  await main.setViewportSize({ width: 1440, height: 900 });
  for (const name of ["JobsIMKits", "JobsMobileDB"]) {
    const titleTab = await openSite(main, "#middleware h3", name);
    await titleTab.close();
    const page = await openSite(main, ".product-tools", name);
    await page.reload();
    assert.match(await page.title(), new RegExp(name));
    const regression = page.locator("#test-report");
    assert.ok(await regression.isVisible(), name + " regression report");
    assert.match(await regression.locator("time").getAttribute("datetime"), /^\d{4}-\d{2}-\d{2}$/);
    assert.ok(await regression.locator("tbody tr").count() >= 4);
    const score = page.locator("#engineering-score");
    assert.equal(await page.locator(name === "JobsIMKits" ? '.hero a[href="#test-report"]' : 'header a[href="#test-report"]').count(), 1);
    const scoreEntry = name === "JobsMobileDB" ? page.locator("header") : regression;
    assert.equal(await scoreEntry.locator('a[href="#engineering-score"]').count(), 1);
    assert.equal(await score.locator('a[href="#test-report"]').count(), 1);
    assert.equal(await score.locator("button[data-help]").count(), 6);
    const points = await score.locator(".score-points").allTextContents();
    const rows = points.map(text => text.match(/^\s*([\d.]+)\s*\/\s*(\d+)/));
    assert.equal(rows.length, 5);
    assert.ok(rows.every(row => row && Number(row[1]) <= Number(row[2])));
    assert.equal(rows.reduce((sum, row) => sum + Number(row[2]), 0), 100);
    const total = rows.reduce((sum, row) => sum + Number(row[1]), 0);
    assert.equal(total, name === "JobsIMKits" ? 96 : 96.5);
    assert.equal(Number(await score.locator(".score-total").textContent()), total);
    assert.equal(await regression.locator('a[href*="/README.md"]').count(), 1);
    assert.doesNotMatch(await regression.innerText(), /升级前|升级后|0\.1\.0-dev/);
    assert.doesNotMatch(await page.locator("body").innerText(), /0\.1\.0-dev/);
    const help = regression.locator("button[data-help]");
    assert.ok(await help.count() >= await regression.locator("tbody tr").count());
    assert.ok(await help.evaluateAll(buttons => buttons.every(button => {
      const tip = document.getElementById(button.getAttribute("aria-describedby"));
      return button.textContent === "?" && button.getAttribute("aria-label") &&
        tip?.getAttribute("role") === "tooltip" && tip.textContent.trim().length > 4;
    })));
    const topics = name === "JobsMobileDB"
      ? ["normalHelp", "continuousHelp", "commitHelp", "largeScanHelp", "retryOpenHelp", "overloadHelp", "deadlineHelp",
         "phoneP50Help", "phoneSmallHelp", "phoneSmallTimeoutHelp", "phoneSmallLateHelp",
         "probeTasksHelp", "probeOnTimeHelp", "probeLateHelp", "probeTimeoutHelp"]
      : ["testServerHelp", "testHostHelp"];
    for (const key of topics) {
      assert.equal(await regression.locator('[data-help="' + key + '"]').count(), 1, key);
    }
    const topic = name === "JobsIMKits" ? "testStatusHelp" : "parallelHelp";
    const explain = regression.locator('[data-help="' + topic + '"]');
    const tip = page.locator('[role="tooltip"]:visible');
    await explain.hover();
    await tip.waitFor();
    assert.ok(await explain.evaluate(node => {
      const style = getComputedStyle(node);
      return node.offsetWidth - 2 * parseFloat(style.borderWidth) <= 12;
    }), "Keep the blue indicator smaller than the text");
    if (name === "JobsMobileDB") assert.match(await tip.textContent(), /32.*64/);
    await explain.click();
    await page.mouse.move(2, 2);
    await tip.waitFor({state: "hidden", timeout: 1500});
    await explain.hover();
    await tip.waitFor();
    await page.keyboard.press("Escape");
    assert.equal(await tip.count(), 0);
    // Keep the pointer off the table while Tab scrolls the next control into view.
    await page.mouse.move(2, 2);
    await explain.press("Tab");
    await page.keyboard.press("Shift+Tab");
    assert.equal(await tip.count(), 1);
    assert.equal(await explain.getAttribute("aria-expanded"), "true");
    await page.keyboard.press("Escape");
    assert.equal(await tip.count(), 0);
    const other = name === "JobsIMKits" ? "JobsMobileDB" : "JobsIMKits";
    for (const link of await page.locator('a[href^="https://github.com/JobsKits/JobsIM/"]').evaluateAll(nodes => nodes.map(a => a.href))) {
      const [, type, file] = new URL(link).pathname.match(/^\/JobsKits\/JobsIM\/(blob|tree)\/main\/(.+)$/);
      const source = statSync(new URL("../" + file, site));
      assert.ok(type === "blob" ? source.isFile() : source.isDirectory(), link);
    }
    if (name === "JobsIMKits") {
      await checkKitNavigation(page);
      const message = page.locator("form input");
      const sampleTimes = await messageTimes(page, 3);
      await message.fill("local <img> test");
      const before = Date.now();
      await message.press("Enter");
      assert.equal(await page.locator(".messages p.mine").textContent(), "local <img> test");
      const directTimes = await messageTimes(page, 4);
      assert.deepEqual(directTimes.slice(0, 3), sampleTimes);
      assert.ok(Date.parse(directTimes[3]) >= before && Date.parse(directTimes[3]) <= Date.now());
      await page.locator('[data-mode="group"]').click();
      assert.equal(await page.locator(".messages p.mine").count(), 0);
      assert.match(await page.locator("#start code").innerText(), /ChatRoom\.js/);
      await messageTimes(page, 3);
      await message.fill("room");
      await message.press("Enter");
      const groupTimes = await messageTimes(page, 4);
      await message.fill("draft");
      await page.locator('[data-mode="direct"]').click();
      assert.equal(await message.inputValue(), "");
      assert.equal(await page.locator(".messages p.mine").count(), 1);
      assert.deepEqual(await messageTimes(page, 4), directTimes);
      await page.locator('[data-mode="group"]').click();
      assert.equal(await message.inputValue(), "draft");
      await page.selectOption("#language", "en");
      assert.deepEqual(await messageTimes(page, 4), groupTimes);
      await page.locator('.platforms a[href="#host-voice"]').click();
      await page.waitForURL(origin + name + "/#host-voice");
      assert.equal(await page.locator('a[href*="github.com"][href$="#host-voice"]').count(), 0);
      const voice = page.locator("#host-voice");
      assert.equal(await voice.locator("li").count(), 3);
      assert.match(await voice.locator("code").innerText(), /DirectChat\.js[\s\S]*voiceCall[\s\S]*hostChat\(/);
      assert.equal(await message.inputValue(), "draft");
      await page.reload();
      assert.equal(await page.locator(".messages p.mine").count(), 0);
      for (const width of [1440, 390, 320]) {
        await page.setViewportSize({ width, height: 920 });
        for (const locale of ["zh-Hans", "zh-Hant", "bo", "en", "ja", "fr", "es", "de", "ru", "ko"]) {
          await page.selectOption("#language", locale);
          assert.equal(await page.getAttribute("html", "lang"), locale);
          assert.ok(await voice.locator("code").isVisible());
          assert.ok(await voice.locator("li").evaluateAll(items => items.every(item => item.innerText.trim())));
          assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth),
            "JobsIMKits overflow " + width + " " + locale);
        }
      }
      await page.selectOption("#language", "zh-Hans");
      assert.deepEqual(await page.locator("#theme option").evaluateAll(options), themes);
      for (const theme of ["light", "dark", "system"]) {
        await page.selectOption("#theme", theme);
        assert.equal(await page.getAttribute("html", "data-theme"), theme);
      }
      await page.emulateMedia({ colorScheme: "dark" });
      await page.locator("html[data-dark]").waitFor();
      await page.emulateMedia({ colorScheme: "light" });
      await page.locator("html:not([data-dark])").waitFor();
    } else {
      await page.locator(".refresh:enabled").waitFor();
      for (const [index, theme] of themes.entries()) {
        await page.locator("#theme").click();
        const choices = page.locator("#choices button");
        assert.equal(await choices.count(), themes.length);
        await choices.nth(index).click();
        assert.equal(await page.getAttribute("html", "data-theme"), theme);
      }
      assert.equal(await page.locator(".sources a").count(), 3);
      await page.locator('[data-layer="2"]').click();
      assert.equal(await page.getAttribute('[data-layer="2"]', "aria-pressed"), "true");
    }
    for (const width of [1440, 390, 320]) {
      await page.setViewportSize({ width, height: 920 });
      assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), name + " overflow " + width);
      if (process.env.SITE_PREVIEW && width !== 320) {
        await page.evaluate(() => window.scrollTo(0, 0));
        await page.evaluate(() => document.fonts.ready.then(() => null));
        await page.screenshot({
          path: process.env.SITE_PREVIEW + "/" + name + "-" + width + ".png",
          clip: { x: 0, y: 0, width, height: 820 },
        });
      }
    }
    const otherTab = await openSite(page, "footer", other);
    await otherTab.close();
    const homeTab = await openSite(page, "footer", "JobsIM");
    await homeTab.close();
    await page.close();
  }
  assert.deepEqual(errors, []);
  console.log(home + " · 3 sites, 3 themes, 8 new tabs, message times, inline voice example, 7 clients, 3 diagrams, 7 badges, 3 widths, no external assets");
} finally {
  await browser.close();
}
