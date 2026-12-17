import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { createRequire } from "node:module";
import { translations } from "../../../代码/项目官网/translations.js";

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
    ['[aria-labelledby="jobsim-kits"] .protocol', 4], [".hero-entries a", 3],
  ]) assert.equal(await page.locator(selector).count(), count, selector);
  assert.equal(compact(await page.locator(".database-list").textContent()), compact(source(".database-list").text()));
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

async function checkCharts(page) {
  for (const [name, selector] of [["deployment", "#deployment-system"], ["architecture", "#architecture-topic"]]) {
    const chart = page.locator("#" + name + "-chart");
    await chart.scrollIntoViewIfNeeded();
    const options = values(selector + " option", "value");
    assert.equal(options.length, name === "deployment" ? 6 : 3);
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
  await page.setViewportSize({ width: 1440, height: 900 });
  await checkCharts(page);
  const questions = page.locator(".faq-list details");
  assert.equal(await questions.count(), 5);
  for (const question of await questions.all()) {
    await question.locator("summary").click();
    assert.ok(await question.locator("p").first().isVisible());
  }
  assert.deepEqual(errors, []);
  console.log(`通过 · ${keys.size} 项正文翻译键、官网链接、无 WebGL 回退、键盘换页、1 像素横拖、十语四主题、三档视口、九张图、五项 FAQ`);
} finally {
  await browser.close();
}
