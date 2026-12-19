import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { createRequire } from "node:module";
import { diagramLabels, serviceCatalog, translations } from "../../../代码/项目官网/translations.js";

const site = new URL("../../../代码/项目官网/", import.meta.url);
const require = createRequire(new URL("package.json", site));
const { chromium } = require("playwright-core");
const { load } = require("cheerio");
const source = load(readFileSync(new URL("index.html", site), "utf8"));
const values = (selector, attribute) => source(selector).map((_, el) => source(el).attr(attribute)).get();
const keys = new Set(values("main [data-i18n]", "data-i18n"));
const compact = text => text.replace(/\s+/gu, "");
const entry = new URL("Dist/index.html", site);

async function checkContent(page) {
  const links = await page.locator("a[href]").evaluateAll(nodes => nodes.map(a => a.getAttribute("href")));
  for (const href of values("a[href]", "href")) {
    assert.ok(links.includes(href), "缺少官网链接 " + href);
  }
  for (const hash of new Set(links.filter(link => link.startsWith("#")))) {
    assert.equal(await page.locator(hash).count(), 1, "找不到唯一锚点 " + hash);
  }
  for (const [selector, count] of [
    [".characteristics article", 4], [".edition", 3], [".edition-badge-planned", 2],
    ['[aria-labelledby="communication"] .protocol', 4], [".database-list .protocol", 6],
    ['[aria-labelledby="jobs-mobile-db"] .protocol', 3], ['[aria-labelledby="jobsim-kits"] .protocol', 5],
    [".hero-entries a", 3],
  ]) assert.equal(await page.locator(selector).count(), count, selector);
  assert.equal(compact(await page.locator(".database-list").textContent()), compact(source(".database-list").text()));
  const desktop = await page.locator(".databases .edition-heading").innerText();
  for (const detail of ["MacOS 14+", "SwiftUI", "AppKit", "WindowsOS", "C#", ".NET 11", "WPF", "win-x64"]) {
    assert.ok(desktop.includes(detail), "缺少桌面试用版说明 " + detail);
  }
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
  for (const [index, key] of ["selfHosted", "teamwork", "continuity"].entries()) {
    assert.equal(await current(), String(index));
    assert.ok(await poster.isVisible());
    const story = translations["zh-CN"].hero[key];
    assert.equal(compact(await page.locator("#title").textContent()), compact(story.headline));
    assert.equal(compact(await page.locator(".hero-intro").textContent()), compact(story.intro));
    await page.keyboard.press("ArrowRight");
  }
  assert.equal(await current(), "0");
  await page.keyboard.press("ArrowLeft");
  assert.equal(await current(), "2");

  const box = await page.locator("#title").boundingBox();
  const x = Math.round(box.x + box.width / 3);
  const y = Math.round(box.y + box.height / 2);
  for (const [dx, dy, expected] of [[0, 0, "2"], [0, 9, "2"], [-1, 0, "0"], [1, 0, "2"]]) {
    await page.mouse.move(x, y);
    await page.mouse.down();
    await page.mouse.move(x + dx, y + dy);
    await page.mouse.up();
    assert.equal(await current(), expected, `文案拖动 ${dx}, ${dy}`);
  }
}

async function checkPreferences(page) {
  for (const theme of ["light", "dark", "system", "glass"]) {
    await page.selectOption("#theme-choice", theme);
    if (theme === "system" || theme === "glass") {
      await page.emulateMedia({ colorScheme: "dark" });
      await page.locator('html[data-theme="dark"]').waitFor();
      await page.emulateMedia({ colorScheme: "light" });
      await page.locator('html[data-theme="light"]').waitFor();
    }
    assert.equal(await page.getAttribute("html", "data-theme"), theme === "dark" ? "dark" : "light");
  }
  for (const width of [1440, 390, 320]) {
    await page.setViewportSize({ width, height: 840 });
    for (const [language, labels] of Object.entries(translations)) {
      await page.selectOption("#language-choice", language);
      assert.equal(await page.getAttribute("html", "lang"), language);
      const text = await page.locator("main [data-i18n]").evaluateAll(nodes =>
        Object.fromEntries(nodes.map(el => [el.dataset.i18n, el.textContent])));
      for (const key of keys) assert.equal(text[key], labels[key], language + " · " + key);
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
  assert.equal(await page.inputValue("#theme-choice"), "glass");
  await page.selectOption("#language-choice", "system");
  assert.equal(await page.getAttribute("html", "lang"), "zh-CN");
}

async function checkProducts(page) {
  const products = page.locator("#products");
  const clients = products.locator(".product-platforms a");
  const platforms = ["iOS", "Android", "HarmonyOS", "MacOS", "WindowsOS", "Web", "CLI"];
  assert.deepEqual(await clients.allTextContents(), platforms);
  for (const [index, platform] of platforms.entries()) {
    const file = "代码/项目代码/项目代码/" + platform + "/README.md";
    const href = await clients.nth(index).getAttribute("href");
    assert.equal(decodeURI(href), "https://github.com/JobsKits/JobsIM/blob/main/" + file);
    assert.ok(readFileSync(new URL("../../" + file, site), "utf8").trim(), file);
  }
  assert.equal(await products.locator(".product-preview").textContent(), "试用版");
  assert.equal(await products.locator(".product-tools a").count(), 4);
  const nav = page.locator('.sections a[href="#products"]');
  for (const width of [1440, 390]) {
    await page.setViewportSize({ width, height: 840 });
    if (width === 390) await page.locator(".menu-toggle").click();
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
    assert.equal(await nav.textContent(), labels.products);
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
  const embedded = page.locator('section[aria-labelledby="jobs-mobile-db"] #mobile-db-chart');
  const inline = page.locator('#mobile-db-chart[aria-busy="false"] svg[aria-label^="JobsMobileDB"]');
  const labels = svg => svg.locator(".nodeLabel, .edgeLabel").allTextContents();
  const width = svg => svg.evaluate(node => node.getBoundingClientRect().width);
  await topic.selectOption("modules");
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
  for (const key of keys) {
    if (!/^(product|seeProducts|basicOperations|mobileDb|kitsTimeLimit|featureKitsBody|featureClientsBody|databasesIntro|databaseDesktop|architectureIntro)/.test(key)) continue;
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
  await checkPreferences(page);
  await checkProducts(page);
  await page.setViewportSize({ width: 1440, height: 900 });
  await checkCharts(page);
  await checkMobileDb(page);
  await checkStaticCopy(browser);
  const questions = page.locator(".faq-list details");
  assert.equal(await questions.count(), 5);
  for (const question of await questions.all()) {
    await question.locator("summary").click();
    assert.ok(await question.locator("p").first().isVisible());
  }
  assert.deepEqual(errors, []);
  console.log(`通过 · ${keys.size} 项正文翻译键、七端产品线与导航、官网链接、无 WebGL 回退、键盘换页、1 像素横拖、十语四主题、四档视口、十张图、JobsMobileDB 直达与静态文案、五项 FAQ`);
} finally {
  await browser.close();
}
