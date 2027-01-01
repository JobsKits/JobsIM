import assert from "node:assert/strict";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { gatewayHome } from "../../../.官网/component-sites.mjs";

const site = new URL("../../../.官网/", import.meta.url);
const require = createRequire(new URL("package.json", site));
const { chromium } = require("playwright-core");
const browser = await chromium.launch({
  ...(process.env.BROWSER_EXECUTABLE ? { executablePath: process.env.BROWSER_EXECUTABLE } : { channel: "chrome" }),
  args: ["--enable-unsafe-swiftshader"],
});

async function checkGlobe(page) {
  await page.goto(new URL("index.html", site).href);
  const earth = page.locator("#earth");
  const copy = page.locator(".hero-copy");
  await earth.waitFor({ timeout: 6000 });
  const poster = page.locator(".hero-poster");
  assert.equal(await poster.isVisible(), false);
  assert.equal(await page.locator(".story-bar,.hero-controls,.motion,.landscape,.orbit-hint").count(), 0);
  const image = async () => createHash("sha256").update(await earth.screenshot()).digest("hex");
  await earth.focus();
  const start = await image();
  await earth.press("ArrowLeft");
  assert.notEqual(await image(), start);
  await earth.press("Home");
  assert.equal(await image(), start);

  const { x, y, width, height } = await earth.boundingBox();
  await page.mouse.move(x + width * .51, y + height / 2);
  assert.equal(await image(), start, "减少动效时鼠标进入不应改变地球画面");
  await page.mouse.down();
  await page.mouse.move(x + width * .76, y + height / 2, { steps: 4 });
  await page.mouse.up();
  assert.notEqual(await image(), start);
  assert.equal(await page.locator(".hero").getAttribute("data-story"), "0");

  // 上下文恢复时让鼠标停在画布外，避免触发单独的悬停飞行。
  await page.mouse.move(1, 1);
  await earth.evaluate(c => {
    window.loss = c.getContext("webgl2").getExtension("WEBGL_lose_context");
    window.loss.loseContext();
  });
  await poster.waitFor();
  await poster.evaluate(image => image.decode());
  assert.equal(await earth.isVisible(), false);
  await copy.press("ArrowRight");
  await page.evaluate(() => window.loss.restoreContext());
  await earth.waitFor();
  assert.equal(await poster.isVisible(), false);
  assert.equal(await page.locator(".hero").getAttribute("data-story"), "1");

  await page.emulateMedia({ reducedMotion: "no-preference" });
  await copy.press("Space");
  await page.locator(".hero[data-paused]").waitFor();
  await earth.focus();
  await page.waitForTimeout(500);
  const paused = await image();
  assert.equal(await image(), paused);
  await earth.click();
  await page.waitForTimeout(260);
  assert.notEqual(await image(), paused);
  await copy.press("Space");
  assert.equal(await page.getAttribute(".hero", "data-paused"), null);
  // 第二张含可聚焦控件，焦点和鼠标都移出文案后才恢复两张轮播。
  await page.mouse.move(1, 1);
  await earth.focus();
  await page.locator('.hero[data-story="0"]').waitFor({ timeout: 11000 });
}

async function checkDevices(page) {
  const art = page.locator(".product-devices");
  await art.scrollIntoViewIfNeeded();
  await art.hover();
  await page.locator(".product-devices.animating canvas").waitFor();
  const image = async () => createHash("sha256").update(await art.screenshot()).digest("hex");
  await page.waitForTimeout(350);
  const first = await image();
  await page.waitForTimeout(420);
  assert.notEqual(first, await image());
  assert.ok(await art.locator("canvas").evaluate(canvas => !!canvas.getContext("webgl2")));
  await page.mouse.move(1,1);
  await page.locator(".product-devices.animating").waitFor({state:"detached"});
  await art.focus();
  await page.locator(".product-devices.animating").waitFor();
  await page.emulateMedia({ reducedMotion:"reduce" });
  await page.waitForFunction(() => !document.querySelector(".product-devices.animating"));
  await art.hover();
  assert.equal(await page.locator(".product-devices.animating").count(), 0);
  await page.emulateMedia({ reducedMotion:"no-preference" });
}

async function checkOrbit() {
  const page = await browser.newPage({ locale: "zh-CN", viewport: { width: 1280, height: 720 }, reducedMotion: "no-preference" });
  try {
    await page.clock.install({ time: new Date("2026-01-01T10:00:00Z") });
    await page.clock.pauseAt(new Date("2026-01-01T10:01:00Z"));
    await page.goto(new URL("index.html", site).href);
    await page.clock.runFor(32);
    const { x, y, width, height } = await page.locator("#earth").boundingBox();
    // Sample the opaque wing only. The globe beneath it keeps turning after landing.
    const wing = () => page.screenshot({ clip: { x: x + width * .66, y: y + height * .31, width: 10, height: 10 } });
    const parked = await wing();
    const enter = () => page.mouse.move(x + width * .65, y + height * .5);
    await enter();
    await page.clock.fastForward(600);
    assert.notDeepEqual(await wing(), parked, "鼠标进入时应自动放飞");
    await page.mouse.move(x + width * .72, y + height * .44);
    await page.clock.fastForward(1650);
    assert.deepEqual(await wing(), parked, "区域内移动不重启，绕行后回到原位");
    await page.clock.fastForward(800);
    assert.deepEqual(await wing(), parked, "鼠标停留不应循环");
    await page.mouse.move(0, 0);
    await enter();
    await page.clock.fastForward(600);
    assert.notDeepEqual(await wing(), parked, "移出后重新进入应再次放飞");
  } finally {
    await page.close();
  }
}

// All traffic stays inside Playwright. Placeholder SVGs exercise the loading states only.
async function checkHost(page) {
  const messages = [];
  const requests = new Set();
  await page.route("**/*", async route => {
    const url = new URL(route.request().url());
    const path = url.pathname;
    if (url.origin !== "https://jobsim.test") return route.abort();
    if (path.startsWith("/website/entry-qr/")) {
      requests.add(path);
      return route.fulfill({ path: fileURLToPath(new URL("Logo.svg", site)), contentType: "image/svg+xml" });
    }
    if (path === "/website/index.html") {
      const html = readFileSync(new URL("index.html", site), "utf8");
      return route.fulfill({ body: gatewayHome(html), contentType: "text/html" });
    }
    if (path === "/Logo.svg") return route.fulfill({ path: fileURLToPath(new URL("Logo.svg", site)) });
    if (path === "/JobsIMHostChat.js") {
      const widget = new URL("../项目代码/项目依赖/JobsIMKits/项目代码/Web/JobsIMHostChat.js", site);
      return route.fulfill({ path: fileURLToPath(widget) });
    }
    if (/^\/website\/[\w.-]+$/.test(path)) {
      return route.fulfill({ path: fileURLToPath(new URL(path.slice("/website/".length), site)) });
    }
    if (["/","/admin/","/website/"].includes(path)) return route.fulfill({ contentType:"text/html", body:"" });
    if (path === "/api/website-contact") return route.fulfill({ json: { id: "example" } });
    if (path === "/api/website-contact/history") return route.fulfill({ json: { items: messages } });
    if (path === "/api/website-contact/messages") {
      const msg = { ...route.request().postDataJSON(), own: true, id: "example-message" };
      messages.push(msg);
      return route.fulfill({ json: msg });
    }
    return route.abort();
  });
  await page.emulateMedia({ reducedMotion: "reduce" });
  await page.goto("https://jobsim.test/website/index.html");
  const entries = page.locator(".hero-entries");
  await entries.waitFor();
  assert.deepEqual(requests, new Set(["website", "admin", "client"].map(key => `/website/entry-qr/${key}.svg`)));
  const cards = entries.locator("a");
  const preview = page.locator(".hero-qr-preview:popover-open");
  async function checkPreview(card) {
    await preview.waitFor();
    const [anchor, box] = await Promise.all([card.boundingBox(), preview.boundingBox()]);
    assert.equal(await preview.getAttribute("data-side"), "above");
    assert.ok(box.y + box.height <= anchor.y && box.width > anchor.width, "大图应在当前二维码上方");
    const {width} = page.viewportSize();
    assert.ok(box.x >= 0 && box.x + box.width <= width, "二维码不越出屏幕");
    const center = anchor.x + anchor.width / 2;
    if (center >= box.width / 2 + 10 && center <= width - box.width / 2 - 10) {
      assert.ok(Math.abs(box.x + box.width / 2 - center) < 1, "空间足够时应对齐二维码中心");
    }
  }
  async function entryLayout() {
    return cards.evaluateAll(async links => {
      const codes = links.map(link => link.querySelector("img"));
      await Promise.all(codes.flatMap(img => img.getAnimations().map(animation => animation.finished)));
      return links.map((link, i) => ({
        width: codes[i].getBoundingClientRect().width,
        label: link.querySelector("span").getBoundingClientRect().toJSON(),
      }));
    });
  }
  await page.mouse.move(1, 1);
  const rest = await entryLayout();
  assert.equal(rest.length, 3);
  for (let index = 0; index < 3; index++) {
    await cards.nth(index).hover();
    await checkPreview(cards.nth(index));
    const enlarged = await entryLayout();
    for (const [i, card] of enlarged.entries()) {
      assert.deepEqual(card.label, rest[i].label);
      if (i === index) assert.ok(card.width > rest[i].width && card.width <= rest[i].width * 1.12);
      else assert.equal(card.width, rest[i].width);
    }
    if (index === 2) await page.keyboard.press("Escape");
    await page.mouse.move(1, 1);
    await page.locator(".hero-qr-preview").waitFor({ state: "hidden" });
    assert.deepEqual(await entryLayout(), rest);
  }
  await cards.first().focus();
  await page.keyboard.press("Tab");
  await page.keyboard.press("Shift+Tab");
  await checkPreview(cards.first());
  await page.keyboard.press("Escape");
  await preview.waitFor({ state: "hidden" });
  const trigger = page.locator("[data-website-contact]");
  await trigger.click();
  const input = page.locator(".website-contact-kit textarea");
  await input.fill("本地回归");
  await page.keyboard.press("Escape");
  await trigger.click();
  assert.equal(await input.inputValue(), "本地回归");
  await page.locator(".website-contact-kit .send").click();
  await page.locator(".website-contact-kit .message.own").first().waitFor();
  await page.keyboard.press("Escape");
  assert.equal(messages[0]?.text, "本地回归");
  for (const width of [390, 320]) {
    await page.setViewportSize({ width, height: 844 });
    await page.locator(".menu-toggle").click();
    await page.locator(".sections.is-open").waitFor();
    await page.keyboard.press("Escape");
    await page.locator(".sections").waitFor({ state: "hidden" });
    assert.ok(await page.evaluate(() => document.documentElement.scrollWidth === innerWidth));
    const group = await entries.boundingBox();
    const stage = await page.locator(".stage").boundingBox();
    assert.ok(group.y > stage.y + stage.height);
    await page.locator(".hero-copy").press("ArrowRight");
    assert.equal(await page.getAttribute(".hero", "data-story"), "1");
    await page.keyboard.press("ArrowLeft");
    assert.equal(await page.getAttribute(".hero", "data-story"), "0");
    await entries.evaluate(node => node.scrollIntoView({ block:"end", behavior:"instant" }));
    await cards.first().hover();
    await checkPreview(cards.first());
    await page.mouse.move(1, 1);
    await preview.waitFor({ state: "hidden" });
  }
}
try {
  const page = await browser.newPage({ locale:"zh-CN", viewport:{width:1440,height:900}, reducedMotion:"reduce" });
  page.setDefaultTimeout(6000);
  const errors = [];
  page.on("pageerror", error => errors.push(error.message));
  await checkGlobe(page);
  await checkDevices(page);
  await checkOrbit();
  console.log("通过 · 地球拖动、按键、复位、WebGL 上下文恢复、空格暂停与恢复、悬停单圈归位、重入重播与定时切换");
  await checkHost(page);
  assert.deepEqual(errors, []);
  console.log("通过 · 浏览器内模拟 HTTPS 入口、二维码悬停放大与复原、大图预览、咨询及移动导航");
} finally {
  await browser.close();
}
