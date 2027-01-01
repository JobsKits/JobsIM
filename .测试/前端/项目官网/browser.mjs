import assert from "node:assert/strict";
import { readFileSync, existsSync } from "node:fs";
import { createRequire } from "node:module";
import { diagramLabels, serviceCatalog, translations } from "../../../.官网/translations.js";

const site = new URL("../../../.官网/", import.meta.url);
const require = createRequire(new URL("package.json", site));
const { chromium } = require("playwright-core");
const { load } = require("cheerio");
const source = load(readFileSync(new URL("index.html", site), "utf8"));
const values = (selector, attribute) => source(selector).map((_, el) => source(el).attr(attribute)).get();
const keys = new Set(values("main [data-i18n]", "data-i18n"));
const compact = text => text.replace(/\s+/gu, "");
const entry = new URL("index.html", site);

for (const old of ["Dist", "Build/Pages"]) {
  assert.ok(!existsSync(new URL(old, site)), "官网不应存放构建目录 " + old);
}

async function checkContent(page) {
  const links = await page.locator("a[href]").evaluateAll(nodes => nodes.map(a => a.getAttribute("href")));
  for (const href of values("a[href]", "href")) {
    assert.ok(links.includes(href), "缺少官网链接 " + href);
  }
  for (const hash of new Set(links.filter(link => link.startsWith("#")))) {
    assert.equal(await page.locator(hash).count(), 1, "找不到唯一锚点 " + hash);
  }
  for (const [selector, count] of [
    [".characteristics article", 4], [".edition", 3], [".edition-badge-planned", 1],
    ['#communication .protocol', 5], [".hero-copy #databases .database-list .protocol", 6],
    ["#products #demo h3#demo-title", 1], ["#products #editions h3#editions-title", 1],
    ["#middleware h2#middleware-title", 1], ["#middleware #jobs-mobile-db h3#jobs-mobile-db-title", 1],
    ["#middleware #jobsim-kits h3#jobsim-kits-title", 1],
    ['#jobs-mobile-db .protocol', 3], ['#jobsim-kits .protocol', 5],
    [".hero-entries a", 3],
  ]) assert.equal(await page.locator(selector).count(), count, selector);
  assert.equal(compact(await page.locator(".database-list").textContent()), compact(source(".database-list").text()));
  const services = source(".service-catalog");
  assert.equal(services.find("[data-service-role]").length, 10);
  assert.doesNotMatch(services.text(), /\d{4}|端口|localhost/i);
  for (const [key, [name, body]] of Object.entries(serviceCatalog["zh-CN"])) {
    const item = services.find('[data-service-role="' + key + '"]');
    assert.equal(item.find("dt span").text(), name);
    assert.equal(item.find("dd").text(), body);
  }
  assert.equal(await page.locator(".hero-entries").isVisible(), false);
  const contact = page.locator("[data-website-contact]");
  const icon = contact.locator("svg[data-jobsim-support]");
  assert.equal(await icon.getAttribute("aria-hidden"), "true");
  assert.equal(await icon.locator("circle").getAttribute("fill"), "#407FE2");
  assert.equal(await icon.locator("rect").count(), 3);
  assert.ok((await icon.boundingBox()).width >= 44);
  await contact.click();
  await page.locator(".website-contact-notice").waitFor();
  await page.keyboard.press("Escape");
  await page.locator(".website-contact-dialog").waitFor({ state: "hidden" });

  const copy = page.locator(".hero-copy");
  await copy.focus();
  assert.equal(await page.locator(".story-bar,.hero-controls,.motion,.landscape,.orbit-hint").count(), 0);
  const current = () => page.getAttribute(".hero", "data-story");
  const poster = page.locator(".hero-poster");
  await poster.waitFor();
  assert.equal(await poster.getAttribute("src"), "./Globe.svg");
  await poster.evaluate(image => image.decode());
  const story = translations["zh-CN"].hero.continuity;
  assert.equal(await current(), "0");
  assert.equal(compact(await page.locator("#title").textContent()), compact(story.headline));
  assert.equal(compact(await page.locator(".hero-intro").textContent()), compact(story.intro));
  const db = page.locator("#databases");
  const first = page.locator("#title");
  const checkSlide = async index => {
    assert.equal(await current(), String(index));
    assert.equal(await copy.locator('[data-slide][aria-pressed="true"]').getAttribute("data-slide"), String(index));
    assert.ok(await poster.isVisible());
    const [visible, hidden] = index === 0 ? [first, db] : [db, first];
    assert.ok(await hidden.evaluate(node => !!node.closest("[inert]")));
    assert.ok(await visible.evaluate(node => !node.closest("[inert]")));
    await page.waitForFunction(selector => {
      const item = document.querySelector(selector).getBoundingClientRect();
      const frame = document.querySelector(".hero-copy").getBoundingClientRect();
      return item.width > 0 && item.left >= frame.left - 1 && item.right <= frame.right + 1;
    }, index ? "#databases" : "#title");
  };
  await checkSlide(0);
  await copy.press("ArrowRight");
  await checkSlide(1);
  const badges = db.locator(".platform-badges li");
  const modules = await badges.evaluateAll(items => Object.fromEntries(items.map(item =>
    [item.dataset.platform, item.lastElementChild.textContent.split(/\s*·\s*/)])));
  assert.equal(Object.hasOwn(modules, "Web"), false);
  assert.equal(await db.locator(".database-list .protocol").filter({ hasText: "Web / H5" }).locator("summary").textContent(), "IndexedDB");
  for (const [platform, names] of Object.entries({
    iOS: ["UIKit", "CallKit", "PushKit", "WebKit", "Network"],
    Android: ["android.media", "android.webkit"],
    HarmonyOS: ["@kit.ArkWeb", "@kit.ScanKit"],
    CLI: ["net/http", "database/sql"],
    Server: ["net/http", "net/http/httputil"],
    MacOS: ["SwiftUI", "AppKit"],
    WindowsOS: ["System.Windows", "System.Net.Http"],
  })) {
    const imports = modules[platform];
    assert.ok(names.every(name => imports.includes(name)), platform + " 缺少框架");
    assert.equal(new Set(imports).size, imports.length);
    assert.ok(imports.every(name => /^@?[A-Za-z][\w./]*$/.test(name) &&
      !/^(Swift|TypeScript|Kotlin|ArkTS|Go|React|SQLite|PostgreSQL)(\/|$)/.test(name)), platform);
  }
  // 徽标内横拖应选中文字，不能触发轮播换页。
  const stack = db.locator('[data-platform="iOS"] > span');
  await stack.scrollIntoViewIfNeeded();
  const { x, y, width, height } = await stack.evaluate(node => {
    const range = document.createRange();
    const start = node.textContent.indexOf("CallKit");
    range.setStart(node.firstChild, start);
    range.setEnd(node.firstChild, start + "CallKit".length);
    return range.getBoundingClientRect().toJSON();
  });
  await page.mouse.move(x + 1, y + height / 2);
  await page.mouse.down();
  await page.mouse.move(x + width - 1, y + height / 2, { steps: 5 });
  await page.mouse.up();
  assert.equal(await page.evaluate(() => getSelection().toString().trim()), "CallKit");
  await checkSlide(1);
  await copy.press("ArrowRight");
  await checkSlide(0);
  await copy.press("ArrowLeft");
  await checkSlide(1);
  await copy.press("ArrowLeft");
  await checkSlide(0);

  for (const [dx, dy, expected] of [[0, 0, 0], [0, 9, 0], [-1, 0, 1], [1, 0, 0]]) {
    const box = await page.locator(await current() === "0" ? "#title" : "#databases-title").boundingBox();
    const x = Math.round(box.x + box.width / 3);
    const y = Math.round(box.y + box.height / 2);
    await page.mouse.move(x, y);
    await page.mouse.down();
    await page.mouse.move(x + dx, y + dy);
    await page.mouse.up();
    await checkSlide(expected);
  }

  await copy.locator('[data-slide="1"]').click();
  await checkSlide(1);
  const details = db.locator(".database-list details");
  assert.equal(await details.count(), 6);
  for (const row of await details.all()) {
    const open = await row.evaluate(el => el.open);
    await row.locator("summary").press("Enter");
    assert.equal(await row.evaluate(el => el.open), !open);
    await row.locator("summary").press("Space");
    assert.equal(await row.evaluate(el => el.open), open);
  }
  await copy.locator('[data-slide="0"]').click();
  await checkSlide(0);
  for (const entry of [".story-tools", "#feature-deploy"]) {
    await page.locator(entry + ' a[href="#deployment"]').press("Enter");
    await page.waitForURL(url => url.hash === "#deployment");
    assert.ok(await page.locator(".deployment-modes").evaluate(el => {
      const rect = el.getBoundingClientRect();
      return rect.top >= document.querySelector(".masthead").getBoundingClientRect().bottom && rect.top < innerHeight;
    }));
    await page.locator('.sections a[href="#page-top"]').click();
  }
  await page.locator('#features a[href="#databases"]').click();
  await page.waitForURL(url => url.hash === "#databases");
  await checkSlide(1);
  await page.reload();
  await page.locator('.hero[data-story="1"]').waitFor();
  await checkSlide(1);
  await page.locator('.sections a[href="#page-top"]').click();
  await checkSlide(0);
}

async function checkEditions(page) {
  const columns = page.locator("#editions [data-edition]");
  assert.deepEqual(await columns.evaluateAll(nodes => nodes.map(node => node.dataset.edition)),
    ["basic", "standard", "advanced"]);
  assert.deepEqual(await columns.locator(".edition-badge").allTextContents(), ["HOT", "开发中", "规划中..."]);
  for (const state of ["developing", "planned"]) {
    const badge = columns.locator(".edition-badge-" + state);
    assert.deepEqual(await badge.evaluate(node => [getComputedStyle(node).backgroundColor,
      getComputedStyle(node, "::after").backgroundColor]), ["rgb(255, 255, 255)", "rgb(255, 255, 255)"]);
  }
  assert.match(await page.locator('[data-i18n="editionsBody"]').innerText(), /标准版继承基础版，进阶版继承标准版/);
  assert.match(await columns.first().innerText(), /收尾测试/);
  const standard = columns.nth(1).locator("ul");
  assert.deepEqual(await standard.first().locator("li").evaluateAll(items => items.map(item => item.dataset.i18n)),
    ["standardDevices", "standardMembership"]);
  assert.equal(await standard.last().locator('[data-i18n="standardShare"], [data-i18n="standardControl"]').count(), 2);
  assert.match(await standard.last().innerText(), /远程控制需另行授权/);
  assert.match(await columns.first().innerText(), /单聊和群聊.*端到端加密/);
  assert.doesNotMatch(await columns.last().innerText(), /端到端加密/);
  assert.equal(await columns.first().locator('[data-i18n="basicE2ee"]').getAttribute("href"), "#e2ee");
  assert.match(await page.locator("#e2ee").innerText(), /HTTPS \/ WSS.*服务器.*正文/);
  assert.match(await page.locator("#e2ee").innerText(), /基础版与标准版.*停发.*明文/);
}

async function checkEngineeringScore(page) {
  const score = page.locator("#engineering-score");
  await page.locator('#features a[href="#engineering-score"]').click();
  assert.equal(new URL(page.url()).hash, "#engineering-score");
  const sections = await score.locator("details").all();
  assert.equal(sections.length, 5);
  const subtotals = [];
  for (const section of sections) {
    const summary = section.locator("summary");
    const list = section.locator("ul");
    const opened = await list.isVisible();
    await summary.press("Enter");
    assert.equal(await list.isVisible(), !opened);
    if (opened) await summary.press("Space");
    assert.ok(await list.isVisible());
    const values = (await list.locator("li b").allTextContents()).map(Number);
    assert.equal(values.length, 4);
    assert.ok(values.every(value => value === 0 || value === 5));
    const subtotal = values.reduce((sum, value) => sum + value, 0);
    assert.equal(await section.locator(".score-value").textContent(), subtotal + "/20");
    assert.equal(await section.locator(".score-bars i:not(.pending)").count(), subtotal / 5);
    const highlights = await section.locator("summary mark.score-gap").allTextContents();
    assert.deepEqual(highlights, subtotal < 20 ? [String(subtotal)] : [], "只突出未满分项的实得分");
    assert.equal(await list.locator("mark.score-gap").count(), values.filter(value => !value).length);
    assert.equal(await list.locator("li:not(.pending) mark").count(), 0);
    subtotals.push(subtotal);
  }
  const total = subtotals.reduce((sum, points) => sum + points, 0);
  assert.equal(await score.locator(".score-total").textContent(), total + "/100");
  assert.equal(await score.locator(".score-formula").count(), 0);
  assert.ok(!compact(await score.textContent()).includes(subtotals.join("+") + "=" + total));
  assert.ok((await page.locator('#features a[href="#engineering-score"]').textContent()).endsWith(total + "/100"));
}

async function checkPreferences(page) {
  const themes = ["system", "light", "dark"];
  assert.deepEqual(values("#theme-choice option", "value"), themes);
  assert.equal(await page.inputValue("#theme-choice"), "dark");
  await page.evaluate(() => localStorage.setItem("jobsim.website.theme-choice", "glass"));
  await page.reload();
  assert.equal(await page.inputValue("#theme-choice"), "system");
  assert.equal(await page.evaluate(() => localStorage.getItem("jobsim.website.theme-choice")), "system");
  for (const theme of ["light", "dark", "system"]) {
    await page.selectOption("#theme-choice", theme);
    await page.reload();
    assert.equal(await page.inputValue("#theme-choice"), theme);
    for (const colorScheme of ["dark", "light"]) {
      await page.emulateMedia({ colorScheme });
      const expected = theme === "system" ? colorScheme : theme;
      await page.locator('html[data-theme="' + expected + '"]').waitFor();
    }
  }
  for (const width of [1440, 390, 320]) {
    await page.setViewportSize({ width, height: 840 });
    for (const [language, labels] of Object.entries(translations)) {
      await page.selectOption("#language-choice", language);
      assert.equal(await page.getAttribute("html", "lang"), language);
      assert.deepEqual(await page.locator("#theme-choice option").allTextContents(), themes.map(key => labels[key]));
      const text = await page.locator("main [data-i18n]").evaluateAll(nodes =>
        Object.fromEntries(nodes.map(el => [el.dataset.i18n, el.textContent])));
      for (const key of keys) assert.equal(text[key], labels[key], language + " · " + key);
      assert.match(text.e2eeBody,/HTTPS \/ WSS.*E2EE/);
      assert.match(text.e2eeScope,/E2EE.*HTTPS \/ WSS/);
      assert.ok(text.faqDeviceBody && text.faqDevice && text.basicE2ee);
      assert.ok(await page.locator("#e2ee").evaluate(el=>el.scrollWidth<=el.clientWidth+1));
      const modes = page.locator(".deployment-modes article");
      assert.deepEqual(await modes.locator("h3").allInnerTexts(), [labels.debugMode, labels.onlineMode]);
      const [local, online] = await modes.evaluateAll(nodes => nodes.map(node => node.getBoundingClientRect().toJSON()));
      assert.ok(width > 900 ? local.top === online.top && local.right < online.left : local.bottom < online.top,
        language + " · " + width + "px 部署模式布局异常");
      assert.match(text.debugAccess, /Cloudflare Tunnel/);
      assert.equal(text.debugPassword, text.onlinePassword.replace("15", "4"));
      assert.match(text.onlinePassword, /15/);
      const editions = page.locator("#editions [data-edition]");
      assert.deepEqual(await editions.locator(".edition-badge").allTextContents(), ["HOT", labels.developing, labels.planned]);
      const fits = await editions.evaluateAll(nodes => nodes.every((node, i) => {
        const rect = node.getBoundingClientRect();
        if (!rect.width || !rect.height || node.scrollWidth > node.clientWidth + 1) return false;
        if (!i) return true;
        const previous = nodes[i - 1].getBoundingClientRect();
        return innerWidth > 960 ? previous.right < rect.left && previous.top === rect.top : previous.bottom <= rect.top;
      }));
      assert.ok(fits, language + " · " + width + "px 版本分栏或换行异常");
      assert.ok(text.databaseDesktop?.trim(), language + " · databaseDesktop");
      for (const platform of ["MacOS", "WindowsOS"]) {
        assert.ok(text.featureClientsBody.includes(platform) && labels.hero.continuity.intro.includes(platform), language + " · " + platform);
      }
      const services = await page.locator("[data-service-role]").evaluateAll(nodes => Object.fromEntries(
        nodes.map(node => [node.dataset.serviceRole, [node.querySelector("dt span").textContent, node.querySelector("dd").textContent]])));
      assert.deepEqual(services, serviceCatalog[language]);
      const overflow = await page.evaluate(() => document.documentElement.scrollWidth - innerWidth);
      assert.ok(overflow <= 1, `${width}px / ${language} 横向溢出 ${overflow}px`);
    }
  }
  await page.selectOption("#language-choice", "en");
  await page.reload();
  assert.equal(await page.getAttribute("html", "lang"), "en");
  assert.equal(await page.inputValue("#theme-choice"), "system");
  await page.selectOption("#language-choice", "system");
  assert.equal(await page.getAttribute("html", "lang"), "zh-CN");
}

async function checkStickyTitles(page) {
  const failures = await page.evaluate(() => {
    const masthead = document.querySelector(".masthead");
    const features = document.querySelector(".features-title");
    const jumps = document.querySelector(".page-jump");
    const failures = [];
    const move = top => window.scrollTo({ top, behavior: "instant" });
    const limit = document.scrollingElement.scrollHeight - innerHeight;
    for (const title of document.querySelectorAll("main > section:not(.hero) h2:not(#middleware-title), #features h3, #demo-title, #editions-title, #jobs-mobile-db-title, #jobsim-kits-title, #jobs-email-verification-title")) {
      move(0);
      const group = title.closest("section, article, .products");
      const inset = masthead.offsetHeight + (group.matches("article") ? features.offsetHeight : 0);
      const start = title.getBoundingClientRect().top - inset;
      const end = group.getBoundingClientRect().bottom - inset;
      // 最后一组有时整组就能看完，只有可滚动到的位置才检查吸顶。
      if (limit <= start + 1) continue;
      move(Math.min(start + 60, limit));
      const rect = title.getBoundingClientRect();
      if (Math.abs(masthead.getBoundingClientRect().top) > 1 || Math.abs(rect.top - inset) > 2 ||
          rect.right > jumps.getBoundingClientRect().left + 1) failures.push((title.id || group.id) + " 吸顶或避让");
      if (end > limit) continue;
      move(end);
      if (title.getBoundingClientRect().bottom > inset + 2) failures.push(group.id + " 组末退出");
    }
    move(0);
    return failures;
  });
  assert.deepEqual(failures, []);
}

async function openNavigation(page, submenu) {
  if (await page.locator("#main-sections").isHidden()) await page.locator(".menu-toggle").click();
  if (!submenu) return;
  const trigger = page.locator(`#main-sections button[aria-controls="${submenu}"]`);
  await trigger.click();
  assert.equal(await trigger.getAttribute("aria-expanded"), "true");
  assert.ok(await page.locator("#" + submenu).isVisible());
}

async function checkNavigation(page) {
  const nav = page.locator("#main-sections");
  const links = nav.locator('a:not([href="#page-top"])');
  const products = nav.locator('button[aria-controls="product-links"]');
  const middleware = nav.locator('button[aria-controls="middleware-links"]');
  assert.equal(await nav.locator(':scope > a[href="#features"]').count(), 1);
  assert.equal(await nav.locator('#feature-links, a[href^="#feature-"], a[href="#databases"]').count(), 0);
  assert.deepEqual(await nav.locator("#product-links a").evaluateAll(items => items.map(a => a.hash)),
    ["#products", "#demo", "#editions"]);
  assert.deepEqual(await nav.locator("#middleware-links a").evaluateAll(items => items.map(a => a.hash)),
    ["#jobs-mobile-db", "#jobsim-kits", "#jobs-email-verification"]);
  for (const width of [1440, 390, 320]) {
    await page.setViewportSize({ width, height: 840 });
    for (const [language, labels] of Object.entries(translations)) {
      await page.selectOption("#language-choice", language);
      const expected = await page.locator("main > section:not(.hero), #products section[id], #middleware section[id]")
        .evaluateAll((nodes, overview) => nodes.flatMap(node => {
          if (node.id === "middleware") return [];
          const title = node.querySelector("h2,h3");
          return [["#" + node.id, node.id === "products" ? overview : title.textContent.trim()]];
        }), labels.productOverview);
      assert.equal((await products.textContent()).trim(), labels.products);
      assert.equal((await middleware.textContent()).trim(), labels.middleware);
      assert.deepEqual(await links.evaluateAll(nodes => nodes.map(a => [a.hash, a.textContent.trim()])), expected,
        width + "px · " + language + " 标题、顺序或目标与导航不一致");
    }
    await page.selectOption("#language-choice", "system");
    await openNavigation(page, "product-links");
    await middleware.click();
    assert.equal(await products.getAttribute("aria-expanded"), "false");
    assert.equal(await middleware.getAttribute("aria-expanded"), "true");
    await page.keyboard.press("Escape");
    assert.ok(await nav.locator("#middleware-links").isHidden());
    assert.ok(await middleware.evaluate(button => document.activeElement === button));
    await products.press("ArrowDown");
    assert.equal(await page.evaluate(() => document.activeElement.hash), "#products");
    await page.keyboard.press("Escape");
    assert.ok(await products.evaluate(button => document.activeElement === button));
    for (const link of await links.all()) {
      const hash = await link.getAttribute("href");
      const submenu = await link.evaluate(a => a.closest("#product-links,#middleware-links")?.id);
      await openNavigation(page, submenu);
      await link.click();
      await page.waitForURL(url => url.hash === hash);
      await page.waitForFunction(hash => {
        const target = document.querySelector(hash);
        const rect = target.querySelector("h2,h3").getBoundingClientRect();
        return document.querySelector("#main-sections a[aria-current]")?.hash === hash &&
          rect.top >= document.querySelector(".masthead").offsetHeight - 1 && rect.bottom <= innerHeight;
      }, hash, { timeout: 5000 });
      if (submenu) {
        assert.ok(await nav.locator("#" + submenu).isHidden());
        assert.equal(await nav.locator(`button.is-current[aria-controls="${submenu}"]`).count(), 1);
      }
      if (width < 1271) assert.ok(await nav.isHidden());
    }
    await checkStickyTitles(page);
  }
  await page.goto(entry.href + "#communication");
  await page.reload();
  await nav.locator('a[href="#communication"][aria-current]').waitFor({ state: "attached" });
}

async function checkProducts(page) {
  const products = page.locator("#products");
  const clients = products.locator(".product-platforms a");
  const platforms = ["iOS", "Android", "HarmonyOS", "MacOS", "WindowsOS", "Web", "CLI"];
  assert.deepEqual(await clients.allTextContents(), platforms);
  for (const [index, platform] of platforms.entries()) {
    const folder = platform === "CLI" ? "CLI端代码"
      : (["iOS", "Android", "HarmonyOS"].includes(platform) ? "移动端代码/" : "PC／Web端代码/") + platform;
    const file = "项目代码/大前端代码/" + folder + "/README.md";
    const href = await clients.nth(index).getAttribute("href");
    assert.equal(decodeURI(href), "https://github.com/JobsKits/JobsIM/blob/main/" + file);
    assert.ok(readFileSync(new URL("../" + file, site), "utf8").trim(), file);
  }
  assert.equal(await products.locator(".product-preview").textContent(), "试用版");
  assert.equal(await products.locator(".product-tools a").count(), 5);
  for (const selector of [".product-tools", "#jobs-email-verification h3"]) {
    const link = page.locator(selector + ' a[href="https://jobs-email-verification-site.pages.dev/"]');
    assert.equal(await link.getAttribute("target"), "_blank");
    assert.equal(await link.getAttribute("rel"), "noopener");
  }
  assert.equal(await page.locator("#jobs-email-verification .protocol").count(), 3);
  const nav = page.locator('.sections a[href="#products"]');
  for (const width of [1440, 390]) {
    await page.setViewportSize({ width, height: 840 });
    await openNavigation(page, "product-links");
    await nav.click();
    await page.locator('.sections a[href="#products"][aria-current="location"]').waitFor({ state: "attached" });
    assert.equal(new URL(page.url()).hash, "#products");
    assert.ok(await products.evaluate(el => {
      const first = el.querySelector("dt").getBoundingClientRect();
      return first.top >= document.querySelector(".masthead").getBoundingClientRect().bottom && first.bottom <= innerHeight;
    }), "产品线第一项被遮挡");
    if (width === 390) assert.equal(await page.locator(".sections").isVisible(), false);
  }
  await page.setViewportSize({ width: 1271, height: 840 });
  for (const [language, labels] of Object.entries(translations)) {
    await page.selectOption("#language-choice", language);
    assert.equal((await nav.textContent()).trim(), labels.productOverview);
    assert.ok(await page.locator(".masthead").evaluate(el => {
      const rect = selector => el.querySelector(selector).getBoundingClientRect();
      return rect(".brand").right <= rect(".sections").left && rect(".sections").right <= rect(".header-controls").left
        && rect(".brand").height <= rect(".brand img").height + 1;
    }), language + " 页头导航挤压品牌或控件");
  }
  await page.selectOption("#language-choice", "system");
  await page.locator('.sections a[href="#features"]').click();
  await page.locator('.characteristics a[href="#products"]').press("Enter");
  assert.equal(new URL(page.url()).hash, "#products");
  await page.reload();
  await page.locator('#products .product-platforms a').first().waitFor();
  assert.equal(await page.getAttribute(".sections a[aria-current]", "href"), "#products");
}

async function checkCharts(page) {
  for (const [name, selector] of [["deployment", "#deployment-system"], ["architecture", "#architecture-topic"]]) {
    const chart = page.locator("#" + name + "-chart");
    await chart.scrollIntoViewIfNeeded();
    const options = values(selector + " option", "value");
    assert.equal(options.length, name === "deployment" ? 6 : 4);
    for (const option of options) {
      await page.selectOption(selector, option);
      await page.waitForFunction(({ name, selector }) => {
        const chart = document.querySelector("#" + name + "-chart");
        const label = document.querySelector(selector).selectedOptions[0].textContent;
        return chart.getAttribute("aria-busy") === "false" &&
          chart.querySelector("svg")?.getAttribute("aria-label")?.startsWith(label);
      }, { name, selector });
      if (name === "deployment") {
        assert.ok((await page.getAttribute("#deployment-readme", "href")).endsWith("/" + option + "/README.md#deployment-flow"));
      } else {
        const anchor = option === "mobile-db" ? "#jobs-mobile-db-architecture" : "#flows";
        assert.ok((await page.getAttribute("#architecture-readme", "href")).endsWith("/README.md" + anchor));
        if (option === "modules") {
          const labels = await chart.locator("svg .nodeLabel").allTextContents();
          for (const platform of ["MacOS", "WindowsOS"]) {
            assert.ok(labels.some(label => label.includes(platform)), "架构图缺少 " + platform);
          }
        }
        if (option === "mobile-db") assert.equal(new URL(page.url()).hash, anchor);
      }
    }
    const width = () => chart.locator("svg").first().evaluate(svg => svg.getBoundingClientRect().width);
    const start = await width();
    await chart.press("=");
    assert.ok(await width() > start, name + " 未放大");
    await chart.press("0");
    assert.ok(Math.abs(await width() - start) < 1, name + " 未复位");
  }
}

async function checkMobileDb(page) {
  const topic = page.locator("#architecture-topic");
  const graph = page.locator('#architecture-chart[aria-busy="false"] svg[aria-label^="JobsMobileDB"]');
  const embedded = page.locator('section#jobs-mobile-db #mobile-db-chart');
  const inline = page.locator('#mobile-db-chart[aria-busy="false"] svg[aria-label^="JobsMobileDB"]');
  const labels = svg => svg.locator(".nodeLabel, .edgeLabel").allTextContents();
  const width = svg => svg.evaluate(node => node.getBoundingClientRect().width);
  await topic.selectOption("modules");
  await openNavigation(page, "middleware-links");
  await page.locator('.sections a[href="#jobs-mobile-db"]').click();
  await inline.waitFor();
  assert.equal(new URL(page.url()).hash, "#jobs-mobile-db");
  assert.equal(await topic.inputValue(), "modules");
  assert.equal(await inline.locator(".node").count(), 10);
  assert.ok((await page.getAttribute("#mobile-db-readme", "href")).endsWith("/README.md#jobs-mobile-db-architecture"));
  for (const size of [320, 390, 1440]) {
    await page.setViewportSize({ width: size, height: 900 });
    await page.locator("#jobs-mobile-db").evaluate(el => el.scrollIntoView({ block: "start", behavior: "instant" }));
    await page.waitForFunction(() => {
      const chart = document.querySelector("#mobile-db-chart");
      const box = chart.getBoundingClientRect();
      const drawing = chart.querySelector("svg").getBoundingClientRect();
      return box.left >= 0 && box.right <= innerWidth && box.top >= 0 && box.bottom <= innerHeight &&
        drawing.width <= chart.clientWidth + 1 && drawing.height <= chart.clientHeight + 1;
    });
  }
  await page.locator('[data-i18n="mobileDbChart"]').click();
  await graph.waitFor();
  assert.equal(new URL(page.url()).hash, "#jobs-mobile-db-architecture");
  assert.equal(await page.getAttribute(".sections a[aria-current]", "href"), "#jobs-mobile-db");
  assert.notEqual(await inline.getAttribute("id"), await graph.getAttribute("id"));
  const original = await width(inline);
  const full = await width(graph);
  await embedded.press("=");
  assert.ok(await width(inline) > original);
  assert.equal(await width(graph), full);
  await embedded.press("0");
  assert.ok(Math.abs(await width(inline) - original) < 1);
  await page.setViewportSize({ width: 390, height: 840 });
  await page.reload();
  await graph.waitFor();
  assert.equal(await topic.inputValue(), "mobile-db");
  await embedded.scrollIntoViewIfNeeded();
  for (const language of Object.keys(translations)) {
    await page.selectOption("#language-choice", language);
    await graph.waitFor();
    await inline.waitFor();
    const graphLabels = await labels(graph);
    assert.deepEqual(await labels(inline), graphLabels, language + " 板块图示与内部架构不一致");
    const text = compact(graphLabels.join(""));
    for (const key of ["JobsMobileDB", "WebAssembly", "SQLite 事务", "业务记录", "待同步任务", "操作回执", "按操作 ID 核对"]) {
      const label = diagramLabels[language]?.[key] ?? key;
      assert.ok(text.includes(compact(label)), language + " · " + label);
    }
  }
  await page.selectOption("#language-choice", "system");
  await topic.selectOption("send");
  assert.equal(new URL(page.url()).hash, "#architecture");
  await page.locator('#architecture-chart[aria-busy="false"] svg[aria-label^="消息发送"]').waitFor();
}

async function checkStaticCopy(browser) {
  const page = await browser.newPage({ javaScriptEnabled: false, offline: true });
  await page.goto(entry.href);
  assert.equal(await page.locator("[data-instance-mode]:visible").count(), 0);
  assert.equal(await page.locator(".story-tools a").innerText(), translations["zh-CN"].compareModes);
  for (const key of keys) {
    if (!/^(e2ee|faqDevice|deploymentIntro|compareModes|currentInstance|debug|online|mode|score|product|seeProducts|editions|basic|standard|advanced|developing|planned|mobileDb|kitsTimeLimit|featureKitsBody|featureClientsBody|databasesIntro|databaseDesktop|architectureIntro)/.test(key)) continue;
    for (const text of await page.locator('[data-i18n="' + key + '"]').allTextContents()) {
      assert.equal(text, translations["zh-CN"][key], key);
    }
  }
  await page.close();
}

const browser = await chromium.launch({
  ...(process.env.BROWSER_EXECUTABLE ? { executablePath: process.env.BROWSER_EXECUTABLE } : { channel: "chrome" }),
  args: ["--disable-webgl"],
});
try {
  const page = await browser.newPage({ locale: "zh-CN", reducedMotion: "reduce", offline: true });
  const errors = [];
  page.on("pageerror", error => errors.push(error.message));
  await page.goto(entry.href);
  await page.locator('.hero[data-story="0"]').waitFor();
  assert.equal(await page.evaluate(() => !!document.createElement("canvas").getContext("webgl2")), false);
  assert.equal(await page.locator(".stage").isVisible(), false);
  await checkContent(page);
  await checkEditions(page);
  await checkEngineeringScore(page);
  await checkPreferences(page);
  await checkNavigation(page);
  await checkProducts(page);
  await page.setViewportSize({ width: 1440, height: 900 });
  await checkCharts(page);
  await checkMobileDb(page);
  await checkStaticCopy(browser);
  const questions = page.locator(".faq-list details");
  assert.equal(await questions.count(), 6);
  for (const question of await questions.all()) {
    await question.locator("summary").click();
    assert.ok(await question.locator("p").first().isVisible());
  }
  assert.deepEqual(errors, []);
  console.log(`通过 · ${keys.size} 项正文翻译键、部署模式对照与跳转、工程自评逐项计分与高亮、七端产品线与中间件分组跳转、分组吸顶与组末退出、官网链接、无 WebGL 回退、首屏双页轮播和数据库深链、键盘换页、1 像素横拖、十语三主题与旧偏好迁移、四档视口、十张图、JobsMobileDB 直达与静态文案、六项 FAQ`);
} finally {
  await browser.close();
}
