import assert from "node:assert/strict";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";
import { join, resolve } from "node:path";
import { readFileSync, readdirSync } from "node:fs";

const site = new URL("../../../../官网/", import.meta.url);
const { chromium } = createRequire(new URL("package.json", site))("playwright-core");
const web = process.env.JOBSIM_TEST_WEB_DIST;
const root = web ? resolve(web, "website") : fileURLToPath(new URL("../Build/Pages/", site));
const origin = web ? "https://gateway.invalid/website/" : "https://jobskits.github.io/JobsIM/";
const entry = new URL("index.html", site).href;
const stages = ["basic", "standard", "advanced"];
const marker = "JobsIM-42-本地";
const action = (scope, name) => scope.locator(`[data-action="${name}"]`);
const form = (demo, name) => demo.locator(`[data-side="${name}"] .im-editor`);
const submit = (demo, name) => demo.locator(`[data-side="${name}"] button[type=submit]`);
const terminals = ["phone", "pc", "web"];
const modes = ["macos", "windowsos", "cli"];
const image = {
  name: "小图.png", mimeType: "image/png",
  buffer: Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=", "base64"),
};

async function checkControls(demo) {
  const buttons = demo.locator(".demo-view button:visible");
  assert.deepEqual(await buttons.evaluateAll(nodes => nodes.map(n => n.dataset.action)), terminals);
  const pc = await action(demo, "pc").getAttribute("aria-pressed") === "true";
  assert.deepEqual(await demo.locator(".demo-pc button:visible").evaluateAll(nodes => nodes.map(n => n.dataset.action)), pc ? modes : []);
  assert.equal(await demo.locator('.im-suggest, [data-action="quick"], [data-platform], .im-pane .im-head select, .im-island select').count(), 0);
}

async function checkPrefill(device, account) {
  const login = device.locator('form[data-auth="login"]');
  assert.ok(await login.isVisible());
  assert.equal(await action(device, "auth-skip").count(), 0);
  assert.equal(await device.locator(".im-feed, .im-editor").count(), 0);
  assert.equal(await login.locator('[name="username"]').inputValue(), account);
  const password = login.locator('[name="password"]');
  assert.equal(await password.getAttribute("type"), "password");
  assert.ok((await password.inputValue()).length >= 15);
  if (account === "lin") await checkStatusBar(device);
  return login;
}

async function checkStatusBar(phone) {
  assert.ok(await phone.evaluate(screen => {
    const auth = screen.querySelector(".im-auth"), status = screen.querySelector(".im-island");
    return getComputedStyle(auth).backgroundImage !== "none"
      && Math.abs(auth.getBoundingClientRect().top - status.getBoundingClientRect().top) <= 1
      && getComputedStyle(status).backgroundColor === "rgba(0, 0, 0, 0)";
  }), "移动端认证页的背景图应延伸到透明状态栏");
}

async function enterChat(device, side) {
  const login = await checkPrefill(device, side === "phone" ? "lin" : "alex");
  await login.locator("button[type=submit]").click();
  assert.ok(await login.isHidden());
  if (side === "phone") await action(device, "chat").click();
  assert.ok(await form(device, side).isVisible());
}

async function checkPersonalCenter(phone) {
  await action(phone.locator(".im-tabs"), "profile").click();
  const center = phone.locator(".im-personal");
  const row = key => center.locator(`[data-profile-action="${key}"]`);
  assert.ok(await center.isVisible() && await row("avatar").isVisible());
  await row("avatar").click();
  await row("camera").click();
  assert.match(await center.getByRole("alertdialog").innerText(), /无法使用相机/);
  await row("cancel").click();
  await row("avatar").click();
  await center.locator("[data-avatar-file]").setInputFiles(image);
  const avatar = await row("avatar").locator('img[src^="blob:"]').getAttribute("src");
  await checkBlob(phone.page(), avatar, true);
  await row("profile").click();
  await center.locator('[data-personal="nickname"]').fill("Lin_42");
  await row("back").click();
  assert.match(await center.locator(".personal-identity").innerText(), /Lin_42/);
  for (const key of ["saved", "settings"]) {
    await row(key).click();
    await row("back").click();
  }
  await row("switchAccount").click();
  await row("current").click();
  await row("logout").click();
  const confirm = center.getByRole("alertdialog");
  assert.ok(await confirm.isVisible());
  await row("cancel").click();
  assert.ok(await confirm.isHidden());
  await row("logout").click();
  await action(confirm, "auth-login").click();
  await checkBlob(phone.page(), avatar, false);
  await checkPrefill(phone, "lin");
}

async function checkAuthEntrance(phone, reduced) {
  await phone.locator(".auth-enter").waitFor();
  const animations = await phone.locator(".auth-panel").evaluate(panel =>
    [panel, panel.querySelector("img")].map(node => getComputedStyle(node).animationName));
  assert.deepEqual(animations, reduced ? ["none", "none"] : ["im-auth-pop", "im-auth-flight"]);
  assert.ok(await phone.locator(".auth-note").evaluate(note =>
    note.textContent === "仅本页模拟，不保存。请勿输入真实账号或密码。" &&
    note.clientHeight <= Math.ceil(parseFloat(getComputedStyle(note).lineHeight)) &&
    note.scrollWidth <= note.clientWidth + 1), "演示提示应完整显示一行");
}

async function checkAuthSettings(phone) {
  const page = phone.page();
  const theme = await page.getAttribute("html", "data-theme");
  const gear = phone.locator(".auth-gear"), panel = phone.locator(".auth-settings");
  const select = key => panel.locator(`[data-auth-pref="${key}"]`);
  const username = phone.locator('input[name="username"]');
  await username.fill("Draft_42");
  await gear.click();
  assert.ok(await phone.locator(".auth-panel").isHidden());
  await select("theme").selectOption(theme === "light" ? "dark" : "light");
  await select("font").selectOption("large");
  await select("language").selectOption("en");
  assert.equal(await panel.locator("strong").innerText(), "Settings");
  await select("language").press("Escape");
  assert.ok(await gear.evaluate(el => document.activeElement === el));
  assert.equal(await username.inputValue(), "Draft_42");
  assert.equal(await phone.locator(".im-auth").getAttribute("data-font"), "large");
  assert.equal(await page.getAttribute("html", "data-theme"), theme);
  assert.equal(await page.getAttribute("html", "lang"), "zh-CN");
  await gear.click();
  await select("theme").selectOption(theme);
  await select("language").selectOption("zh-CN");
  await select("font").selectOption("standard");
  await panel.locator("button").click();
  await username.fill("lin");
}

async function checkAccount(phone) {
  const auth = mode => phone.locator(`form[data-auth="${mode}"]`);
  const login = auth("login"), register = auth("register"), forgot = auth("forgot");
  const account = "Demo_42", password = "demo-password-only-42";
  const fill = async (panel, values) => {
    for (const [name, value] of Object.entries(values)) await panel.locator(`input[name="${name}"]`).fill(value);
    await panel.locator("button[type=submit]").click();
  };
  const visibility = login.locator('[data-auth-action="visibility"]');
  await visibility.click();
  assert.equal(await login.locator('[name="password"]').getAttribute("type"), "text");
  await visibility.click();
  await checkPrefill(phone, "lin");
  await action(phone, "auth-register").click();
  await checkAuthEntrance(phone, false);
  await checkStatusBar(phone);
  assert.equal(await register.locator('[name="password"]').inputValue(), "");
  await fill(register, { username: account, password, confirm: password + "x" });
  assert.ok(await phone.locator("[role=alert]").isVisible());
  await fill(register, { username: account, password, confirm: password });
  await checkPrefill(phone, "lin");
  assert.match(await login.locator("[role=status]").innerText(), /注册.*模拟完成/);
  await action(phone, "auth-forgot").click();
  await checkStatusBar(phone);
  assert.equal(await forgot.locator('[name="code"]').count(), 0);
  assert.doesNotMatch(await forgot.innerText(), /恢复码|DEMO-42/);
  assert.equal(await forgot.locator('[name="password"]').inputValue(), "");
  await fill(forgot, { username: account, password, confirm: password + "x" });
  assert.ok(await phone.locator("[role=alert]").isVisible());
  await fill(forgot, { username: account, password, confirm: password });
  await checkPrefill(phone, "lin");
  assert.match(await login.locator("[role=status]").innerText(), /找回密码.*模拟完成/);
  await fill(login, { username: "x", password });
  assert.ok(await phone.locator("[role=alert]").isVisible());
  await fill(login, { username: account, password });
  assert.ok(await login.isHidden());
  const persisted = await phone.page().evaluate(() => JSON.stringify([localStorage, sessionStorage, document.cookie]));
  assert.ok(!persisted.includes(account) && !persisted.includes(password));
  await action(phone, "chat").click();
  assert.ok(await form(phone, "phone").isVisible());
}

async function checkManualInput(demo) {
  await checkControls(demo);
  const phone = form(demo, "phone");
  const desk = form(demo, "desk");
  const cli = form(demo, "cli");
  const count = () => demo.locator('[data-end="phone"] .im-bubble').count();
  assert.equal(await count(), 0);
  for (const side of ["phone", "desk"]) {
    const input = form(demo, side);
    const button = submit(demo, side);
    assert.equal(await input.inputValue(), "");
    assert.ok(await button.isDisabled());
    if (side === "phone") assert.ok(await button.isHidden());
    await input.fill("   ");
    assert.ok(await button.isDisabled());
    await input.press("Enter");
    await input.fill(side + " 草稿");
    assert.ok(await button.isEnabled() && await button.isVisible());
  }
  await action(demo, "pc").click();
  await checkControls(demo);
  assert.equal(await action(demo, "macos").getAttribute("aria-pressed"), "true");
  assert.deepEqual((await demo.locator(".demo-pc button").allTextContents()).map(text => text.trim()),
    ["MacOS", "WindowsOS", "CLI"]);
  await action(demo, "cli").click();
  assert.equal(await cli.inputValue(), "");
  assert.ok(await submit(demo, "cli").isDisabled());
  await cli.fill("send 42 草稿");
  const commands = demo.locator(".im-command button");
  assert.deepEqual((await commands.allTextContents()).map(text => text.trim()),
    ["conversations", "history 42", "sync 42", "outbox"]);
  for (const cmd of await commands.all()) {
    await cmd.click();
    assert.equal(await cli.inputValue(), "send 42 草稿");
    assert.equal(await count(), 0);
  }
  for (const id of ["macos", "windowsos", "phone", "pc", "web", "pc", "cli", "web"]) {
    await action(demo, id).click();
    assert.equal(await action(demo, id).getAttribute("aria-pressed"), "true");
    if (id === "pc") assert.equal(await action(demo, "windowsos").getAttribute("aria-pressed"), "true");
    assert.equal(await phone.inputValue(), "phone 草稿");
    if (id === "cli") {
      assert.equal(await cli.inputValue(), "send 42 草稿");
      await cli.fill("");
    } else {
      if (id === "web" && await demo.locator(".im-panel").isVisible()) {
        await action(demo.locator('[data-end="desk"]'), "messages").click();
      }
      assert.equal(await desk.inputValue(), "desk 草稿");
      assert.equal(await demo.locator('[data-end="desk"] .im-bubble').count(), 0);
    }
    assert.equal(await count(), 0);
    await checkControls(demo);
  }
  await phone.fill("");
  await desk.fill("");
}

async function checkScroll(page, demo, send) {
  const selector = '#demo [data-end="phone"] .im-feed';
  const feed = demo.locator('[data-end="phone"] .im-feed');
  const atBottom = async () => {
    await page.waitForFunction(path => {
      const box = document.querySelector(path);
      return box && box.scrollHeight - box.clientHeight - box.scrollTop <= 2;
    }, selector);
    const gap = await feed.evaluate(el => {
      const last = [...el.querySelectorAll(".im-bubble")].at(-1);
      return el.getBoundingClientRect().bottom - last.getBoundingClientRect().bottom;
    });
    assert.ok(gap >= 4 && gap < 80, "最后一条消息应完整可见，底部保留适量间距");
  };
  for (let i = 1; i <= 12; i++) await send("phone", "滚动测试 " + i);
  assert.ok(await feed.evaluate(el => el.scrollHeight > el.clientHeight * 2));
  await atBottom();
  const scrollToStart = async () => {
    await feed.hover();
    await page.mouse.wheel(0, -3000);
    await page.waitForFunction(path => document.querySelector(path).scrollTop <= 1, selector);
  };
  await scrollToStart();
  await page.mouse.wheel(0, 3000);
  await atBottom();
  await scrollToStart();
  // Chrome 默认隐藏滚动条，回归时需要真实命中滑块。
  const rect = await feed.boundingBox();
  const thumb = await feed.evaluate(el => el.clientHeight ** 2 / el.scrollHeight);
  const x = rect.x + rect.width - 5;
  await page.mouse.move(x, rect.y + thumb / 2);
  await page.mouse.down();
  await page.mouse.move(x, rect.y + rect.height - 4, { steps: 16 });
  await page.mouse.up();
  await atBottom();
  await scrollToStart();
  await demo.locator('[data-end="phone"] .im-latest').click();
  await atBottom();
  await scrollToStart();
  const offset = await feed.evaluate(el => {
    el.scrollTop = 72;
    return el.scrollTop;
  });
  await send("desk", "读历史时来信");
  assert.equal(await feed.locator(".im-bubble").last().getByText("读历史时来信").count(), 1);
  assert.ok(Math.abs(await feed.evaluate(el => el.scrollTop) - offset) <= 1, "来信不应打断阅读");
  await send("phone", "手动回复后回到底部");
  await atBottom();
}

async function checkBlob(page, url, readable) {
  assert.match(url, /^blob:/);
  const accessible = await page.evaluate(path => fetch(path).then(response => response.ok, () => false), url);
  assert.equal(accessible, readable, readable ? "附件应可在本页访问" : "附件地址应已释放");
}

async function checkMedia(demo) {
  const phone = demo.locator('[data-end="phone"]'), desk = demo.locator('[data-end="desk"]');
  const media = (scope, name) => scope.locator(`[data-media-action="${name}"]`);
  const before = await phone.locator(".im-bubble").count();
  const upload = phone.locator('[data-media-input="image"]');
  await upload.setInputFiles(image);
  assert.ok(await phone.locator(".im-attachment-draft img").isVisible());
  const cancelled = await phone.locator(".im-attachment-draft img").getAttribute("src");
  await checkBlob(demo.page(), cancelled, true);
  assert.equal(await phone.locator(".im-bubble").count(), before);
  await media(phone, "cancel").click();
  assert.equal(await phone.locator(".im-attachment-draft").count(), 0);
  await checkBlob(demo.page(), cancelled, false);
  await upload.setInputFiles(image);
  assert.equal(await desk.locator("[data-media-kind=image]").count(), 0);
  await submit(demo, "phone").click();
  const received = desk.locator(".im-bubble [data-media-kind=image] img");
  await received.evaluate(img => img.decode());
  await received.click();
  assert.ok(await demo.page().locator(".im-media-dialog[open]").isVisible());
  await media(demo.page().locator(".im-media-dialog[open]"), "close").click();
  const file = { name: "本地附件.txt", mimeType: "text/plain", buffer: Buffer.from(marker) };
  const network = action(demo, "network");
  await network.click();
  await desk.locator('[data-media-input="file"]').setInputFiles(file);
  assert.ok(await desk.locator(".im-attachment-draft").isVisible());
  assert.equal(await phone.locator("[data-media-kind=file]").count(), 0);
  await submit(demo, "desk").click();
  assert.equal(await desk.locator("[data-media-kind=file]").count(), 1);
  assert.equal(await phone.locator("[data-media-kind=file]").count(), 0);
  await network.click();
  assert.equal(await phone.locator(".im-bubble [data-media-kind=file] a[download]").getAttribute("download"), file.name);
  await network.click();
  await network.click();
  assert.equal(await phone.locator("[data-media-kind=file]").count(), 1);
  await media(phone, "more").click();
  await media(phone, "card").click();
  assert.ok(await phone.locator(".im-attachment-draft").isVisible());
  await submit(demo, "phone").click();
  assert.equal(await desk.locator(".im-bubble [data-media-kind=card]").count(), 1);
  await media(phone, "emoji").click();
  await phone.locator('[data-media-action="insert"]:visible').first().click();
  const emoji = await form(demo, "phone").inputValue();
  assert.ok(emoji.length > 0);
  assert.equal(await phone.locator(".im-bubble").count(), before + 3);
  await submit(demo, "phone").click();
  assert.ok((await desk.locator(".im-bubble").last().textContent()).includes(emoji));

  const location = "图书馆东门";
  await media(phone, "more").click();
  await media(phone, "location").click();
  const place = phone.locator("input[data-media-location]");
  assert.equal(await place.inputValue(), "");
  await place.fill(location);
  await media(phone, "add-location").click();
  assert.ok((await phone.locator(".im-attachment-draft").textContent()).includes(location));
  assert.equal(await form(demo, "phone").inputValue(), "");
  assert.equal(await desk.locator("[data-media-kind=location]").count(), 0);
  await submit(demo, "phone").click();
  assert.ok((await desk.locator("[data-media-kind=location]").textContent()).includes(location));

  // 使用工程已有短样本核对浏览器元数据，不自动播放。
  const urls = [];
  for (const [kind, ext, asset] of [
    ["audio", "wav", "../代码/项目代码/项目代码/iOS/JobsIM/Resource/chat-send-whoosh.wav"],
    ["video", "mp4", "../测试/前端/Android/InstrumentationAssets/avatar-with-audio.mp4"],
  ]) {
    const name = `本地样本.${ext}`;
    const input = phone.locator(`[data-media-input="${kind}"]`);
    await input.setInputFiles({ name, mimeType: kind + "/" + ext, buffer: readFileSync(new URL(asset, site)) });
    assert.ok((await phone.locator(".im-attachment-draft").textContent()).includes(name));
    const bubble = desk.locator(`.im-bubble [data-media-kind="${kind}"]`);
    assert.equal(await bubble.count(), 0);
    await submit(demo, "phone").click();
    const player = bubble.locator(kind);
    assert.ok(await player.evaluate(el => el.controls && el.preload === "metadata" && !el.autoplay && el.paused));
    await demo.page().waitForFunction(media => media.readyState >= 1 || media.error, await player.elementHandle());
    assert.ok(await player.evaluate(el => !el.error && el.duration > 0 && Number.isFinite(el.duration)), kind);
    const url = await player.getAttribute("src");
    assert.equal(await bubble.locator("a[download]").getAttribute("download"), name);
    assert.equal(await bubble.locator("a[download]").getAttribute("href"), url);
    await checkBlob(demo.page(), url, true);
    urls.push(url);
  }
  return urls;
}

async function checkExpiringImage(demo) {
  const phone = demo.locator('[data-end="phone"]'), desk = demo.locator('[data-end="desk"]');
  const name = "限时图片.png";
  await phone.locator('[data-media-input="image"]').setInputFiles({ ...image, name });
  await submit(demo, "phone").click();
  const src = await phone.locator("[data-media-kind=image] img").getAttribute("src");
  await checkBlob(demo.page(), src, true);
  const hidden = async scope => {
    assert.equal(await scope.locator("[data-media-kind=image]").count(), 0);
    const html = await scope.innerHTML();
    assert.ok(!html.includes(name) && !html.includes(src), "未查看或已过期的附件不能暴露文件名和地址");
  };
  await hidden(desk);
  await action(desk, "reveal").last().click();
  const revealed = desk.locator("[data-media-kind=image] img");
  assert.equal(await revealed.getAttribute("src"), src);
  await revealed.click();
  assert.ok(await demo.page().locator(".im-media-dialog[open]").isVisible());
  await desk.locator("[data-until]").waitFor({ state: "detached", timeout: 7000 });
  assert.equal(await demo.page().locator(".im-media-dialog").count(), 0);
  await hidden(demo);
  await checkBlob(demo.page(), src, false);
  await action(demo, "pc").click();
  await action(demo, "cli").click();
  await desk.locator('[data-cmd="1"]').click();
  assert.ok(!(await desk.locator(".im-output").textContent()).includes(name));
}

// 仅提供本轮静态站和自托管入口探测。业务请求、跨站请求和套接字均使测试失败。
async function intercept(context, url, errors) {
  const assets = new Set(readdirSync(root, { withFileTypes: true }).filter(f => f.isFile()).map(f => f.name));
  context.on("weberror", event => errors.push(event.error().message));
  await context.routeWebSocket("**/*", socket => {
    errors.push(socket.url());
    return socket.close();
  });
  await context.route("**/*", route => {
    const request = route.request();
    const path = request.url(), method = request.method();
    if (url === entry && method === "GET" && path.startsWith(site.href)) return route.continue();
    if (web && method === "HEAD" && /^https:\/\/gateway\.invalid\/(admin\/|website\/)?$/.test(path)) {
      return route.fulfill({ status: 200, contentType: "text/html" });
    }
    if (web && method === "GET" && path.startsWith(origin + "entry-qr/")) return route.fulfill({ status: 404 });
    if (web && method === "GET" && /^https:\/\/gateway\.invalid\/(Logo\.svg|JobsIMHostChat\.js)$/.test(path)) {
      return route.fulfill({ path: join(root, "..", new URL(path).pathname.slice(1)) });
    }
    if (url === origin && method === "GET" && path.startsWith(origin)) {
      const file = path.slice(origin.length) || "index.html";
      if (assets.has(file)) return route.fulfill({ path: join(root, file) });
    }
    errors.push(method + " " + path);
    return route.abort();
  });
}

async function parkCurrent(page,phone) {
  const sheet=phone.locator(".im-chat-sheet");
  await sheet.scrollIntoViewIfNeeded();
  const bounds=await sheet.boundingBox();
  await page.mouse.move(bounds.x+5,bounds.y+bounds.height*.43);
  await page.mouse.down();
  await page.mouse.move(bounds.x+bounds.width*.90,bounds.y+bounds.height*.43,{steps:10});
  await sheet.waitFor({state:"detached"});
  await page.mouse.up();
  await action(phone,"resume").waitFor();
}

async function checkParkedRooms(page,demo,send) {
  const phone=demo.locator('[data-end="phone"]'), desk=demo.locator('[data-end="desk"]');
  const panel=phone.locator(".im-park-panel"), bubble=action(phone,"resume");
  const row=id=>panel.locator(`[data-action="resume-item"][data-room="${id}"]`);
  await action(phone,"chat").click();
  await form(demo,"phone").fill("单聊草稿");
  await form(demo,"desk").fill("对端单聊草稿");
  await parkCurrent(page,phone);
  await action(phone,"group").click();
  assert.ok(await action(phone,"chat").isHidden());
  await action(phone,"all").click();
  await action(phone,"group-chat").click();
  assert.equal(await form(demo,"phone").inputValue(),"");
  assert.equal(await phone.locator(".im-bubble").count(),0);
  await send("phone","群内互动");
  assert.doesNotMatch(await desk.locator(".im-history").textContent(),/群内互动/);
  assert.equal(await action(desk,"group-chat").locator(".demo-count").textContent(),"1");
  await action(desk,"group-chat").click();
  assert.equal(await form(demo,"desk").inputValue(),"");
  assert.match(await desk.locator(".im-history").textContent(),/群内互动/);
  await send("desk","群内回复");
  assert.match(await phone.locator(".im-history").textContent(),/群内回复/);
  await form(demo,"phone").fill("群草稿");
  await parkCurrent(page,phone);
  await bubble.click();
  assert.equal(await action(panel,"resume-item").count(),2);
  await page.keyboard.press("Escape");
  assert.ok(await panel.isHidden());
  await bubble.click();
  const bounds=await row("group").boundingBox();
  const y=bounds.y+bounds.height*.5;
  await page.mouse.move(bounds.x+bounds.width*.87,y);
  await page.mouse.down();
  await page.mouse.move(bounds.x+bounds.width*.1,y,{steps:8});
  await page.mouse.up();
  assert.ok(await panel.isHidden() && await form(demo,"phone").isHidden());
  await bubble.click({button:"right"});
  assert.equal(await action(panel,"resume-item").count(),1);
  assert.ok(await row("direct").isVisible());
  await action(panel,"close-parking").click();
  await action(phone,"group-chat").click();
  assert.equal(await form(demo,"phone").inputValue(),"群草稿");
  assert.match(await phone.locator(".im-history").textContent(),/群内回复/);
  await parkCurrent(page,phone);
  await bubble.click();
  await row("direct").click();
  assert.equal(await form(demo,"phone").inputValue(),"单聊草稿");
  await form(demo,"phone").fill("");
  await action(desk,"messages").click();
  assert.equal(await form(demo,"desk").inputValue(),"对端单聊草稿");
  await form(demo,"desk").fill("");
  for (const device of [phone,desk]) assert.doesNotMatch(await device.locator(".im-history").textContent(),/群内互动|群内回复/);
  await parkCurrent(page,phone);
  await bubble.click();
  await action(panel,"clear-parking").click();
  assert.equal(await bubble.count(),0);

  await action(phone,"group-chat").click();
  await parkCurrent(page,phone);
  await action(phone,"profile").click();
  await phone.locator('[data-profile-action="logout"]').click();
  await action(phone.getByRole("alertdialog"),"auth-login").click();
  await enterChat(phone,"phone");
  await action(phone,"back").click();
  assert.equal(await bubble.count(),0);
  await action(phone,"group-chat").click();
  assert.equal(await form(demo,"phone").inputValue(),"");
  await action(phone,"back").click();
}

async function desktop(page, demo) {
  const phone = demo.locator('[data-end="phone"]');
  const desk = demo.locator('[data-end="desk"]');
  const messages = (scope, text) => scope.locator(".im-bubble").filter({ hasText: text }).count();
  const send = async (side, body) => {
    const input = form(demo, side);
    await input.fill(body);
    await input.press("Enter");
    assert.equal(await input.inputValue(), "");
  };
  const choose = async phase => {
    await page.locator(`#editions [data-try="${phase}"]`).click();
    await page.waitForURL(url => url.hash === "#demo");
    assert.equal(await demo.locator('[data-phase][aria-pressed="true"]').getAttribute("data-phase"), phase);
  };
  await demo.locator(".demo-stage.has-model canvas").waitFor();
  await page.waitForFunction(() => document.querySelector("#demo canvas").width > 300);
  assert.ok(await phone.isVisible() && await desk.isVisible());
  assert.deepEqual((await demo.locator(".demo-view button").allTextContents()).map(text => text.trim()),
    ["移动端", "PC 端", "Web 端"]);
  assert.equal(await desk.getAttribute("data-channel"), "macos");
  await checkPrefill(desk, "alex");
  await action(desk, "auth-register").click();
  assert.equal(await desk.locator('[name="username"]').inputValue(), "");
  await action(desk, "auth-login").click();
  await action(desk, "auth-forgot").click();
  assert.equal(await desk.locator('[name="code"]').count(), 0);
  await desk.locator('[name="username"]').fill("Alex_42");
  await enterChat(phone, "phone");
  assert.equal(await desk.locator('[name="username"]').inputValue(), "Alex_42");
  await action(desk, "auth-login").click();
  await action(phone, "back").press("Enter");
  await checkPersonalCenter(phone);
  await checkAccount(phone);
  // 手机登录、退出及找回密码都不能替 PC 登录。
  await enterChat(desk, "desk");
  await checkManualInput(demo);
  // 地球与纸飞机共享命中区域，拖动、点击和键盘激活都应保留草稿与会话。
  const plane = action(demo, "fly");
  await form(demo, "phone").fill("手机草稿");
  await form(demo, "desk").fill("Web 草稿");
  const unchanged = async () => {
    assert.equal(await phone.locator(".im-bubble").count(), 0);
    assert.equal(await desk.locator(".im-bubble").count(), 0);
    assert.equal(await form(demo, "phone").inputValue(), "手机草稿");
    assert.equal(await form(demo, "desk").inputValue(), "Web 草稿");
  };
  await plane.hover();
  const box = await plane.boundingBox();
  await page.mouse.down();
  await page.mouse.move(box.x + box.width / 2 + 22, box.y + box.height / 2, { steps: 4 });
  await page.mouse.up();
  await unchanged();
  await plane.click();
  await unchanged();
  await plane.press("Enter");
  await unchanged();
  await action(phone, "back").press("Enter");
  await action(phone, "contacts").click();
  const search=phone.getByRole("searchbox");
  assert.match(await search.getAttribute("placeholder"), /搜索/);
  await search.fill("nobody");
  assert.ok(await action(phone, "chat").isHidden());
  await search.fill("alex");
  await action(phone, "chat").click();
  assert.equal(await form(demo, "phone").inputValue(), "手机草稿");
  const editor = form(demo, "desk");
  await action(demo, "pc").click();
  await action(demo, "macos").click();
  assert.match(await desk.getByRole("searchbox").getAttribute("placeholder"), /搜索/);
  await editor.fill("MacOS 回信");
  await editor.press("End");
  await editor.press("Enter");
  assert.equal(await editor.inputValue(), "MacOS 回信\n");
  assert.equal(await messages(phone, "MacOS 回信"), 0);
  await action(demo, "web").click();
  assert.equal(await form(demo, "desk").inputValue(), "MacOS 回信\n");
  await action(demo, "pc").click();
  assert.equal(await action(demo, "macos").getAttribute("aria-pressed"), "true");
  await editor.press("Meta+Enter");
  assert.equal(await messages(phone, "MacOS 回信"), 1);
  await action(demo, "windowsos").click();
  await editor.fill("WindowsOS 回信");
  await editor.press("End");
  await editor.press("Shift+Enter");
  assert.equal(await editor.inputValue(), "WindowsOS 回信\n");
  assert.equal(await messages(phone, "WindowsOS 回信"), 0);
  await editor.press("Enter");
  assert.equal(await messages(phone, "WindowsOS 回信"), 1);
  await action(demo, "web").click();
  assert.ok(await form(demo, "desk").isVisible());

  const body = marker + ' <b id="injected">& "hi"</b>';
  await send("phone", body);
  assert.equal(await messages(desk, body), 1);
  await send("desk", "Web 回信");
  assert.equal(await messages(phone, "Web 回信"), 1);
  const network = action(demo, "network");
  await network.click();
  await send("phone", "待发测试");
  assert.equal(await messages(phone, "待发测试"), 1);
  assert.equal(await messages(desk, "待发测试"), 0);
  await network.click();
  assert.equal(await messages(desk, "待发测试"), 1);
  await network.click();
  await network.click();
  assert.equal(await messages(desk, "待发测试"), 1);

  await action(demo, "pc").press("Enter");
  await action(demo, "cli").press("Enter");
  const cliInput = form(demo, "cli");
  const cliPrompt = desk.locator(".im-terminal code");
  const log = desk.locator(".im-output");
  assert.equal(await cliPrompt.textContent(), "alex>");
  await send("cli", "help");
  const info = log.locator('[data-line="info"]').last();
  assert.match(await info.textContent(), /chat 42/);
  assert.ok(await info.evaluate(node => {
    const [r,g,b] = getComputedStyle(node).color.match(/\d+/g).map(Number);
    return g > r && g > b;
  }));
  await send("cli", "无效命令");
  const error = log.locator('[data-line="error"]').last();
  assert.match(await error.textContent(), /命令无法识别/);
  assert.ok(await error.evaluate(node => {
    const [r,g,b] = getComputedStyle(node).color.match(/\d+/g).map(Number);
    return r > g && r > b;
  }));
  await cliInput.fill("send 42 临时草稿");
  await cliInput.press("ArrowUp");
  assert.equal(await cliInput.inputValue(), "help");
  await cliInput.press("ArrowDown");
  assert.equal(await cliInput.inputValue(), "send 42 临时草稿");
  await send("cli", "chat 42");
  assert.equal(await cliPrompt.textContent(), "alex/chat>");
  await cliInput.fill("先写一半");
  await send("phone", "主动送达 CLI");
  assert.equal(await log.locator("p").filter({hasText:"主动送达 CLI"}).count(), 1);
  assert.equal(await cliInput.inputValue(), "先写一半");
  await send("cli", "终端直接回复");
  assert.equal(await messages(phone, "终端直接回复"), 1);
  await cliInput.press("ArrowUp");
  assert.ok(!(await cliInput.inputValue()).includes("终端直接回复"));
  await send("cli", "/back");
  assert.equal(await cliPrompt.textContent(), "alex>");
  await send("cli", "history 42");
  assert.ok((await desk.locator(".im-output").textContent()).includes(body));
  assert.equal(await demo.locator("#injected").count(), 0);
  await send("cli", "send 42 CLI 回信");
  assert.doesNotMatch(await log.locator("p").last().textContent(), /OK|confirmed|clientMsgId/);
  assert.equal(await messages(phone, "CLI 回信"), 1);
  await action(demo, "web").click();
  assert.equal(await messages(desk, "CLI 回信"), 1);
  const bubble = phone.locator(".im-body").last();
  await bubble.click({ button: "right" });
  const originalBody = await bubble.elementHandle();
  await action(phone, "bookmark").click();
  assert.ok(await originalBody.evaluate(node => node.isConnected));
  await bubble.click({ button: "right" });
  assert.match(await action(phone, "bookmark").textContent(), /取消收藏/);
  await action(phone, "bookmark").click();
  assert.ok(await originalBody.evaluate(node => node.isConnected));
  await bubble.click({ button: "right" });
  await action(phone, "pin").click();
  assert.ok((await phone.locator(".im-pin").textContent()).includes("CLI 回信"));
  await action(phone, "unpin").click();
  await bubble.press("Enter");
  await action(phone, "reply").click();
  assert.equal(await form(demo,"phone").inputValue(), "");
  await send("phone","引用回复");
  assert.ok((await desk.locator("blockquote").textContent()).includes("CLI 回信"));
  await action(phone,"back").click();
  await action(phone,"messages").click();
  await action(phone,"chat").click();
  await parkCurrent(page,phone);
  await send("desk","挂起期间来信");
  assert.equal(await phone.locator(".im-row .demo-count").textContent(),"1");
  await action(phone,"profile").click();
  await action(phone,"resume").click();
  assert.equal(await messages(phone,"挂起期间来信"),1);
  await action(phone,"back").click();
  assert.equal(await phone.locator(".demo-count,.im-parked").count(),0);
  assert.doesNotMatch(await action(phone,"unread").textContent(),/1/);
  assert.doesNotMatch(await action(phone,"messages").textContent(),/1/);
  await checkParkedRooms(page,demo,send);
  await action(phone,"chat").click();
  await checkScroll(page, demo, send);
  const mediaURLs = await checkMedia(demo);

  await choose("standard");
  await enterChat(phone, "phone");
  assert.equal(await messages(phone, marker), 0);
  for (const key of ["camera", "mic", "speaker"]) await desk.locator(`[data-pref="${key}"]`).selectOption("1");
  assert.equal(await desk.locator(".im-call").getAttribute("data-usb"), "1");
  await action(desk, "weak").click();
  assert.equal(await action(desk, "weak").getAttribute("aria-pressed"), "true");
  await action(desk, "favorites").click();
  await desk.locator('[data-pref="size"]').selectOption("100");
  assert.equal(await desk.locator("ol li").count(), 100);
  await action(desk, "next").click();
  assert.equal(await desk.locator("ol li").count(), 60);
  assert.ok(await action(desk, "next").isDisabled());
  await action(desk, "prev").click();
  assert.ok(await action(desk, "prev").isDisabled());
  await action(desk, "messages").click();
  await action(demo, "pc").click();
  await enterChat(desk, "desk");
  await action(demo, "web").click();
  await checkManualInput(demo);
  await send("desk", "标准版回信");
  assert.equal(await messages(phone, "标准版回信"), 1);

  await choose("advanced");
  await enterChat(phone, "phone");
  assert.match(await demo.locator("#demo-guide").textContent(), /规划.*5/);
  await action(demo, "pc").click();
  await enterChat(desk, "desk");
  await action(demo, "web").click();
  await checkManualInput(demo);
  const secret = "限时预览 " + marker;
  await send("phone", secret);
  assert.equal(await messages(desk, secret), 0);
  await action(desk, "reveal").last().click();
  assert.equal(await messages(desk, secret), 1);
  const remaining = await desk.locator("[data-until]").evaluate(el => +el.dataset.until - Date.now());
  assert.ok(remaining > 3500 && remaining <= 5000, "限时预览应持续五秒");
  await choose("basic");
  assert.equal(await messages(desk, body), 1);
  assert.equal(await messages(phone, secret), 0);
  await demo.locator('[data-phase="advanced"]').press("Space");
  await desk.locator("[data-until]").waitFor({ state: "detached", timeout: 7000 });
  for (const end of [phone, desk]) {
    assert.equal(await messages(end, secret), 0);
    assert.equal(await messages(end, "已过期"), 1);
  }
  await checkExpiringImage(demo);
  await demo.locator('[data-phase="basic"]').click();
  for (const url of mediaURLs) await checkBlob(page, url, true);
  await parkCurrent(page,phone);
  await action(demo, "reset").click();
  for (const url of mediaURLs) await checkBlob(page, url, false);
  assert.equal(await demo.locator(".im-bubble").count(), 0);
  assert.equal(await messages(phone, marker), 0);
  await checkPrefill(desk, "alex");
  await enterChat(phone, "phone");
  assert.equal(await action(phone,"resume").count(),0);
  await page.setViewportSize({ width: 390, height: 844 });
  await action(demo, "web").click();
  assert.ok(await phone.isHidden() && await desk.isVisible());
  await plane.press("Enter");
  assert.equal(await demo.locator(".demo-count").count(), 0);
  await send("desk", "窄屏回信");
  assert.equal(await action(demo, "phone").locator(".demo-count").textContent(), "1");
  await action(demo, "phone").click();
  assert.ok(await phone.isVisible() && await desk.isHidden());
  assert.equal(await messages(phone, "窄屏回信"), 1);
  assert.equal(await demo.locator(".demo-count").count(), 0);
}

async function narrow(page, demo) {
  assert.equal(await demo.locator(".has-model").count(), 0);
  assert.ok(await demo.locator("canvas").evaluate(canvas => !canvas.getContext("webgl2")));
  const phone = demo.locator('[data-end="phone"]'), desk = demo.locator('[data-end="desk"]');
  const languages = await page.locator("#language-choice option[lang]").evaluateAll(nodes => nodes.map(n => n.value));
  assert.equal(languages.length, 10);
  for (const lang of languages) {
    await page.selectOption("#language-choice", lang);
    const login = await checkPrefill(phone, "lin");
    assert.doesNotMatch(await login.innerText(), /undefined/);
    assert.ok(await login.evaluate(el => el.scrollWidth <= el.clientWidth + 1), "登录表单溢出 " + lang);
  }
  await page.selectOption("#language-choice", "zh-CN");
  await enterChat(phone, "phone");
  await parkCurrent(page,phone);
  const bubble=action(phone,"resume");
  const b=await bubble.boundingBox();
  const cdp=await page.context().newCDPSession(page);
  // A long press may emit a click at the same coordinates on the newly mounted row.
  await cdp.send("Input.dispatchTouchEvent",{type:"touchStart",touchPoints:[{x:b.x+b.width/2,y:b.y+b.height/2}]});
  await phone.locator(".im-park-panel").waitFor();
  await cdp.send("Input.dispatchTouchEvent",{type:"touchEnd",touchPoints:[]});
  await cdp.detach();
  await action(phone,"resume-item").tap();
  const input = form(demo, "phone");
  await input.fill(marker);
  const labels = new Set();
  for (const lang of languages) {
    await page.selectOption("#language-choice", lang);
    assert.equal(await page.getAttribute("html", "lang"), lang);
    labels.add(await demo.locator("#demo-guide").textContent());
    await checkControls(demo);
    assert.ok(await demo.evaluate(el => el.scrollWidth <= el.clientWidth + 1), "窄屏溢出 " + lang);
    assert.doesNotMatch(await demo.innerText(), /undefined/);
  }
  assert.equal(labels.size, 10);
  await page.selectOption("#language-choice", "zh-CN");
  for (const theme of ["dark", "light", "system"]) {
    await page.selectOption("#theme-choice", theme);
    await page.emulateMedia({ colorScheme: "light" });
    assert.equal(await page.getAttribute("html", "data-theme"), theme === "system" ? "light" : theme);
  }
  await page.emulateMedia({ colorScheme: "dark" });
  await page.locator('html[data-theme="dark"]').waitFor();
  assert.equal(await input.inputValue(), marker);
  await submit(demo, "phone").tap();
  assert.equal(await action(demo, "pc").locator(".demo-count").textContent(), "1");
  await action(demo, "pc").tap();
  await checkPrefill(desk, "alex");
  assert.ok(!(await desk.innerText()).includes(marker));
  await action(demo, "windowsos").tap();
  const login = await checkPrefill(desk, "alex");
  await login.locator("button[type=submit]").tap();
  assert.ok((await desk.locator(".im-feed").textContent()).includes(marker));
  await action(demo, "macos").tap();
  assert.ok(await form(desk, "desk").isVisible());
  await action(demo, "web").tap();
  assert.equal(await demo.locator(".demo-count").count(), 0);
  assert.ok(await input.isHidden());
  assert.ok((await demo.locator('[data-end="desk"] .im-feed').textContent()).includes(marker));
  await action(demo, "pc").tap();
  await checkControls(demo);
  await action(demo, "cli").tap();
  await demo.locator('[data-cmd="1"]').tap();
  assert.ok((await demo.locator(".im-output").textContent()).includes(marker));
  for (const [last, next] of [["pc", "web"], ["web", "pc"], ["pc", "pc"]]) {
    await action(demo, "phone").tap();
    await checkControls(demo);
    await input.fill("发往 " + last);
    await submit(demo, "phone").tap();
    assert.equal(await demo.locator(".demo-count").count(), 1);
    assert.equal(await action(demo, last).locator(".demo-count").textContent(), "1");
    await action(demo, next).tap();
    await checkControls(demo);
    if (next === "pc") assert.equal(await action(demo, "cli").getAttribute("aria-pressed"), "true");
    assert.equal(await demo.locator(".demo-count").count(), 0);
    assert.ok(await input.isHidden());
  }
  for (const phase of stages) {
    await demo.locator(`[data-phase="${phase}"]`).tap();
    await checkControls(demo);
    assert.equal(await demo.locator("[data-end]:visible").count(), 1);
    assert.equal(await demo.locator('[data-phase][aria-pressed="true"]').getAttribute("data-phase"), phase);
    await action(demo, "phone").tap();
    if (phase !== "basic") await enterChat(phone, "phone");
    assert.ok(await input.isVisible());
  }
}

async function check(browser, url, touch) {
  const context = await browser.newContext({
    locale: "zh-CN", reducedMotion: touch ? "reduce" : "no-preference",
    viewport: { width: touch ? 375 : 1440, height: 900 }, hasTouch: touch, serviceWorkers: "block",
  });
  const errors = [];
  try {
    await intercept(context, url, errors);
    const page = await context.newPage();
    page.setDefaultTimeout(7000);
    await page.goto(url);
    await page.locator('.hero a[href="#demo"]').click();
    const demo = page.locator("#demo");
    await demo.locator(".demo-live").waitFor();
    await checkAuthEntrance(demo.locator('[data-end="phone"]'), touch);
    if (!touch) await checkAuthSettings(demo.locator('[data-end="phone"]'));
    if (touch) await narrow(page, demo);
    else await desktop(page, demo);
    await demo.locator('[data-phase="basic"]').click();
    await action(demo, "phone").click();
    const input = form(demo, "phone");
    await input.fill(marker);
    await input.press("Enter");
    assert.ok((await demo.locator('[data-end="phone"] .im-feed').textContent()).includes(marker));
    assert.deepEqual(await page.evaluate(async text => [
      JSON.stringify([localStorage, sessionStorage, document.cookie]).includes(text),
      (await indexedDB.databases()).length,
    ], marker), [false, 0]);
    await page.reload();
    await demo.locator(".demo-live").waitFor();
    assert.ok(!(await demo.textContent()).includes(marker));
    await checkPrefill(demo.locator('[data-end="phone"]'), "lin");
    await action(demo, "pc").click();
    await checkPrefill(demo.locator('[data-end="desk"]'), "alex");
    assert.deepEqual(errors, []);
    console.log("通过", url === entry ? "离线" : web ? "自托管" : "Pages", touch ? "触控与无 WebGL 回退" : "三维与三期交互");
  } finally {
    await context.close();
  }
}

for (const touch of [false, true]) {
  const browser = await chromium.launch({
    ...(process.env.BROWSER_EXECUTABLE ? { executablePath: process.env.BROWSER_EXECUTABLE } : { channel: "chrome" }),
    ignoreDefaultArgs: ["--hide-scrollbars"],
    args: [touch ? "--disable-webgl" : "--enable-unsafe-swiftshader"],
  });
  try {
    if (!web && !touch) await check(browser, entry, false);
    await check(browser, origin, touch);
  } finally {
    await browser.close();
  }
}
