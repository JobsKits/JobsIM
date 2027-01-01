import assert from "node:assert/strict";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";
import { join, resolve } from "node:path";
import { readFileSync, readdirSync } from "node:fs";

const site = new URL("../../../../.官网/", import.meta.url);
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
  for (const locale of ["fr","zh-CN"]) {
    await page.selectOption("#language-choice",locale);
    await phone.locator('.im-auth[lang="'+locale+'"]').waitFor();
    assert.equal(await username.inputValue(), "Draft_42");
  }
  await gear.click();
  assert.ok(await phone.locator(".auth-panel").isHidden());
  assert.equal(await panel.locator('select[data-auth-pref="theme"]').count(),0);
  const before=await panel.evaluate(node=>getComputedStyle(node).backgroundColor);
  await select("theme").click();
  assert.notEqual(await panel.evaluate(node=>getComputedStyle(node).backgroundColor),before);
  assert.equal(await select("theme").getAttribute("aria-checked"),String(theme==="light"));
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
  await select("theme").click();
  assert.equal(await panel.evaluate(node=>getComputedStyle(node).backgroundColor),before);
  await select("language").selectOption("zh-CN");
  await select("font").selectOption("standard");
  await panel.locator('[data-auth-action="back"]').click();
  await username.fill("lin");
}

async function checkMobileTheme(demo) {
  const phone = demo.locator('[data-end="phone"]');
  const desk = demo.locator('[data-end="desk"]');
  const site = await phone.page().getAttribute("html","data-theme");
  const theme = site==="dark" ? "light" : "dark";
  const palette = node => node.evaluate(el=>{
    const css=getComputedStyle(el);
    return [css.colorScheme,css.getPropertyValue("--ui"),css.getPropertyValue("--text")];
  });
  const desktop = await palette(desk);
  const toggle = phone.locator('[data-auth-action="theme"]');
  await phone.locator(".auth-gear").click();
  await phone.locator('[data-auth-pref="language"]').selectOption("en");
  await toggle.click();
  const label=await toggle.locator("span").innerText();
  const selected=await palette(phone);
  assert.equal(selected[0],theme);
  await phone.locator('[data-auth-action="back"]').click();
  await (await checkPrefill(phone,"lin")).locator("button[type=submit]").click();
  assert.deepEqual(await palette(phone),selected);
  assert.deepEqual(await palette(desk),desktop);
  const heading=phone.locator(".im-head strong");
  assert.equal(await heading.innerText(),"Messages");
  for (const locale of ["ja","zh-CN"]) {
    await phone.page().selectOption("#language-choice",locale);
    await desk.locator('.im-auth[lang="'+locale+'"]').waitFor();
    assert.equal(await heading.innerText(),"Messages");
    assert.deepEqual(await palette(phone),selected);
  }
  await action(phone,"group-chat").click();
  assert.match(await phone.locator(".im-editor").getAttribute("placeholder"), /message/i);
  assert.match(await heading.innerText(),/Group/);
  await action(phone,"info").click();
  const leave=phone.locator('[data-group-action="leave"]');
  await leave.hover();
  const colors=await leave.evaluate(el=>[getComputedStyle(el).color,getComputedStyle(el).backgroundColor]);
  assert.deepEqual(colors,["rgb(180, 35, 50)", "rgb(255, 255, 255)"]);
  await action(phone,"back").click();
  await action(phone,"back").click();
  await action(phone,"profile").click();
  const row=key=>phone.locator(`[data-profile-action="${key}"]`);
  await row("settings").click();
  assert.equal(await heading.innerText(),"Settings");
  assert.equal(await phone.locator(".personal-fact").nth(1).locator("span").last().innerText(),"English");
  assert.equal(await phone.locator(".personal-fact").first().locator("span").last().innerText(),label);
  await row("back").click();
  await row("logout").click();
  await action(phone.getByRole("alertdialog"),"auth-login").click();
  await checkPrefill(phone,"lin");
  assert.deepEqual(await palette(phone),selected);
  await phone.locator(".auth-gear").click();
  assert.equal(await toggle.getAttribute("aria-checked"),String(theme==="dark"));
  assert.equal(await phone.locator('[data-auth-pref="language"]').inputValue(),"en");
  await demo.locator('[data-phase="standard"]').click();
  assert.equal((await palette(phone))[0],site);
  await demo.locator('[data-phase="basic"]').click();
  assert.deepEqual(await palette(phone),selected);
  await action(demo,"reset").click();
  assert.equal(await phone.locator(".im-auth").getAttribute("lang"),"zh-CN");
  assert.equal((await palette(phone))[0],site);
  assert.deepEqual(await palette(desk),desktop);
}

async function checkVerification(page, demo, touch) {
  const phone = demo.locator('[data-end="phone"]');
  const press = node => touch ? node.tap() : node.press("Enter");
  const toggle = action(demo,"mail-toggle");
  const local = phone.locator('[name="prefix"]');
  const domain = phone.locator('[name="domain"]');
  const code = phone.locator('[name="code"]');
  const mail = key => phone.locator('[data-mail-action="' + key + '"]');
  const status = phone.locator("[data-mail-status]");
  const pair = async password => {
    await phone.locator('[name="password"]').fill(password);
    await phone.locator('[name="confirm"]').fill(password);
  };
  const validate = async () => {
    await press(mail("send"));
    const value = await phone.locator(".demo-code bdi").innerText();
    assert.match(value,/^\d{6}$/);
    await code.fill("000000");
    await press(mail("check"));
    assert.match(await status.innerText(), /无效/);
    await code.fill(value);
    await press(mail("check"));
    assert.match(await status.innerText(), /已验证/);
  };
  for (const phase of stages) {
    await demo.locator('[data-phase="' + phase + '"]').click();
    await action(demo,"phone").click();
    await phone.locator('[name=password]').focus();
    await phone.locator("[data-auth-action=visibility]").click({trial:true});
    assert.ok(await phone.locator("[data-auth-action=visibility] svg").evaluate(eye=>{
      const clear=eye.parentNode.previousElementSibling.querySelector("svg");
      const gap=eye.getBoundingClientRect().left - clear.getBoundingClientRect().right;
      return gap>=0 && gap<=10;
    }),"清除和眼睛靠近且不重叠");
    await press(action(phone, "auth-register"));
    assert.equal(await phone.locator(".demo-mail").count(), 0);
    assert.equal(await phone.locator("[name=confirm]").getAttribute("placeholder"),"密码二次确认");
    assert.equal(await phone.locator("[data-demo-refresh]").count(),0);
    assert.ok(await phone.locator(".demo-prefix").first().isVisible());
    const captcha = action(demo,"captcha-toggle");
    const sms = action(demo,"sms-toggle");
    await press(captcha);
    const image=phone.locator("[data-demo-refresh]");
    const imageCode=phone.locator("[name=imageCode]");
    const digitsOnScreen=async ()=>(await image.locator("text").allTextContents()).join("");
    const warning=phone.locator("[data-demo-error]");
    assert.equal(await imageCode.getAttribute("placeholder"),"验证码");
    await image.click({trial:true});
    assert.ok(await image.evaluate(button=>{
      const ratio=button.offsetWidth/button.parentElement.offsetWidth;
      const svg=button.querySelector("svg");
      const ttl=Number(button.dataset.expires)-Date.now();
      return ttl>170000 && ttl<=180000 && ratio>.395 && ratio<.425 &&
        svg.clientWidth>=65 && svg.clientHeight>=22 &&
        [...svg.querySelectorAll("text")].every(digit=>digit.getBoundingClientRect().height>10);
    }),"图形码可见，宽度约四成，有效期三分钟");
    await phone.locator('[name="username"]').fill("lin");
    assert.ok(await phone.locator(".demo-prefix").first().isHidden());
    await pair("123");
    await phone.locator('[name="confirm"]').blur();
    assert.match(await phone.locator('[data-error="password"]').innerText(), /4～128/);
    await pair("1234");
    const first=await digitsOnScreen();
    await imageCode.fill(first);
    await press(image);
    const second=await digitsOnScreen();
    assert.notEqual(second,first);
    assert.equal(await imageCode.inputValue(),"");
    assert.ok(await warning.isHidden());
    await imageCode.fill(second);
    const password=phone.locator("[name=password]");
    await password.focus();
    // 用临近到期的页面恢复来验证实际定时器，不让回归等待三分钟。
    await image.evaluate(button=>{
      button.dataset.expires=String(Date.now()+100);
      window.dispatchEvent(new Event("pageshow"));
    });
    await page.waitForFunction(old=>document.querySelector('[data-end=phone] [data-demo-refresh]').textContent.trim()!==old,second);
    assert.equal(await imageCode.inputValue(),"");
    assert.ok(await warning.isHidden());
    assert.ok(await password.evaluate(input=>document.activeElement===input));
    assert.equal(await password.inputValue(),"1234");
    const third=await digitsOnScreen();
    await imageCode.fill(third);
    await image.evaluate(button=>button.dataset.expires="0");
    await press(phone.locator("[type=submit]"));
    assert.notEqual(await digitsOnScreen(),third);
    assert.ok(await warning.isHidden());
    await press(phone.locator("[type=submit]"));
    assert.ok(await warning.isVisible());
    assert.doesNotMatch(await warning.innerText(),/过期|失效/);
    const digits = await digitsOnScreen();
    assert.match(digits,/^\d{5}$/);
    await phone.locator("[name=imageCode]").fill(digits);
    await press(phone.locator("[type=submit]"));
    assert.ok(await phone.locator('form[data-auth="prompt"]').isVisible());
    await press(action(phone,"auth-link"));
    await press(phone.locator("[data-link-help]"));
    assert.ok(await phone.locator(".demo-binding [role=note]").isVisible());
    await press(phone.locator("[data-link-help]"));
    if (phase==="basic" && touch) {
      for (const locale of await page.locator("#language-choice option[lang]").evaluateAll(nodes => nodes.map(n=>n.value))) {
        await page.selectOption("#language-choice",locale);
        assert.ok(await phone.locator(".demo-mail").evaluate(n =>
          !n.textContent.includes("undefined") && n.scrollWidth<=n.clientWidth+1 &&
          n.querySelector(".demo-address span").textContent==="@" && n.querySelectorAll(".demo-address input").length===2),locale);
      }
      await page.selectOption("#language-choice","zh-CN");
    }
    await press(sms);
    await press(toggle);
    assert.ok(await local.isHidden());
    const simulated = phone.locator("[data-sms]");
    const countryList = page.locator("dialog.calling-picker[open]");
    const region = simulated.locator(".contact-number button");
    assert.equal(await region.getAttribute("data-iso"),"CN");
    if (phase==="basic" && touch) {
      const languages = await page.locator("#language-choice option[lang]").evaluateAll(nodes => nodes.map(n=>n.value));
      for (const lang of languages) {
        await page.selectOption("#language-choice",lang);
        await press(region);
        assert.equal(await countryList.getAttribute("lang"),lang);
        assert.ok(await countryList.evaluate(el => el.scrollWidth <= el.clientWidth + 1 && !el.textContent.includes("undefined")));
        await countryList.getByRole("searchbox").fill("+86");
        await press(countryList.locator("[data-iso=CN]"));
      }
      await page.selectOption("#language-choice","zh-CN");
    }
    await press(region);
    assert.equal(await countryList.locator("li").count(),245);
    await countryList.getByRole("searchbox").fill("+44");
    await press(countryList.locator("[data-iso=GB]"));
    assert.equal(await region.getAttribute("data-iso"),"GB");
    await simulated.locator("[name=phone]").fill("1234567");
    await press(simulated.locator("[data-sms-send]"));
    assert.ok(await simulated.locator("[data-sms-send]").isDisabled());
    await simulated.locator("[name=smsCode]").fill("任意字符!");
    await press(simulated.locator("[data-sms-check]"));
    assert.match(await simulated.innerText(), /号码已保存，未验证/);
    assert.doesNotMatch(await demo.innerText(), /尚未接入|暂未开通|短信不可用|短信验证暂未接入/);
    await press(region);
    await countryList.getByRole("searchbox").fill("中国");
    await press(countryList.locator("[data-iso=CN]"));
    assert.equal(await region.getAttribute("data-iso"),"CN");
    assert.ok(await simulated.locator("[data-sms-send]").isDisabled());
    assert.equal(await simulated.locator("[role=status]").innerText(),"");
    await press(toggle);
    await press(sms);
    await local.fill("maildemo");
    await domain.fill("example.com");
    await validate();
    await press(action(phone,"auth-login"));
    await press(captcha);
    await press(action(phone,"auth-forgot"));
    assert.match(await phone.locator("form").innerText(), /m\*{7}@example\.com/);
    assert.ok(await phone.locator('[name="password"]').isHidden());
    await local.fill("wrong");
    await domain.fill("example.com");
    await press(mail("send"));
    assert.ok(await code.isHidden());
    assert.match(await status.innerText(),/不匹配/);
    await local.fill("maildemo");
    await validate();
    await pair("e\u0301ab");
    await press(phone.locator("[type=submit]"));
    assert.match(await phone.locator('[data-error="password"]').innerText(), /4～128/);
    await pair("新a7!");
    await press(phone.locator("[type=submit]"));
    await press(toggle);
    await press(sms);
    await phone.locator("[name=username]").fill("");
    assert.ok(await phone.locator("[type=submit]").isDisabled());
    await press(action(phone,"auth-forgot"));
    assert.ok(await phone.locator(".demo-support").isVisible());
    await press(sms);
    await press(action(phone,"auth-login"));
    await press(toggle);
    await press(phone.locator("[type=submit]"));
    await press(action(phone,"profile"));
    const row = key => phone.locator('[data-profile-action="'+key+'"]');
    await press(row("profile"));
    assert.match(await status.innerText(), /已验证/);
    assert.equal(await phone.locator('[name="tel"]').inputValue(), "1234567");
    assert.equal(await phone.locator(".contact-number button").getAttribute("data-iso"),"GB");
    assert.doesNotMatch(await phone.locator(".demo-mail").innerText(), /尚未接入|暂未开通|短信不可用|短信验证暂未接入/);
    await local.fill("replace");
    await phone.locator('[name="tel"]').fill("+1 (202) 555-0111");
    assert.equal(await phone.locator('[name="tel"]').inputValue(),"2025550111");
    assert.equal(await phone.locator(".contact-number button").getAttribute("data-iso"),"US");
    await press(mail("save"));
    assert.doesNotMatch(await status.innerText(), /已验证/);
    await validate();
    await local.fill("");
    await domain.fill("");
    await phone.locator('[name="tel"]').fill("");
    await press(mail("save"));
    await press(row("back"));
    await press(row("profile"));
    assert.equal(await local.inputValue(), "");
    assert.equal(await phone.locator('[name="tel"]').inputValue(), "");
    await press(row("back"));
    await press(row("settings"));
    await press(action(phone,"auth-change"));
    assert.equal(await phone.locator("form input").count(),2);
    await pair("e\u0301ab");
    await press(phone.locator("[type=submit]"));
    assert.match(await phone.locator('[data-error="password"]').innerText(), /4～128/);
    await pair("改b8!");
    await press(phone.locator("[type=submit]"));
    await checkPrefill(phone,"lin");
  }
  await action(demo, "reset").click();
  await demo.locator('[data-phase="basic"]').click();
}

async function checkAccount(phone) {
  const auth = mode => phone.locator(`form[data-auth="${mode}"]`);
  const login = auth("login"), register = auth("register"), support = auth("support");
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
  const firstSecret=register.locator('[name="password"]');
  const secondSecret=register.locator('[name="confirm"]');
  const confirmWarning=register.locator('[data-error="confirm"]');
  for (const [value,rule] of [["bad", /4～128/], ["PasswordPASSWORD", /常见/]]) {
    await firstSecret.fill(value);
    await secondSecret.fill(value);
    await secondSecret.blur();
    assert.match(await confirmWarning.innerText(),rule);
    assert.equal(await register.locator('[aria-invalid=true]').count(),2);
    await secondSecret.focus();
    await secondSecret.locator("..").locator('[data-auth-action="clear"]').click();
    assert.ok(await confirmWarning.isHidden());
    assert.equal(await secondSecret.getAttribute("aria-invalid"),null);
    await secondSecret.fill("x");
    await secondSecret.blur();
    assert.match(await confirmWarning.innerText(),/不一致/);
    await secondSecret.fill("");
    assert.ok(await confirmWarning.isHidden());
  }
  await register.locator('[name="password"]').fill("PasswordPASSWORD");
  await register.locator('[name="confirm"]').focus();
  assert.match(await register.locator('[data-error="password"]').innerText(), /常见/);
  await register.locator('[name="password"]').fill("e\u0301ab");
  await register.locator('[name="confirm"]').focus();
  assert.match(await register.locator('[data-error="password"]').innerText(), /4～128/);
  await register.locator('[name="password"]').focus();
  await register.locator('[data-auth-action="clear"]:visible').click();
  assert.equal(await register.locator('[aria-invalid=true]').count(),0);
  await fill(register, { username: account, password:"bad", confirm:"bad" });
  assert.equal(await register.locator('[role=alert]:visible').count(),2);
  await fill(register, { username: account, password, confirm: password + "x" });
  assert.ok(await register.locator('[data-error="confirm"]').isVisible());
  await fill(register, { username: account, password, confirm: password });
  await action(phone,"auth-login").click();
  await checkPrefill(phone, "lin");
  assert.match(await login.locator("[role=status]").innerText(), /注册.*模拟完成/);
  await action(phone, "auth-forgot").click();
  await checkStatusBar(phone);
  assert.equal(await support.locator('[name="password"]').count(),0);
  for (const index of [0,1]) {
    await support.locator("select").selectOption({index});
    await support.locator('[name="support"]').fill("test-"+index);
    await support.locator("[type=submit]").click();
  }
  assert.deepEqual(await support.locator('[role=log] p').allTextContents(),["用户 · test-0","模拟后台 · test-1"]);
  await action(phone,"auth-login").click();
  await fill(login, { username: "x", password });
  assert.ok(await phone.locator("[role=alert]:visible").isVisible());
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
  const latest=demo.locator('[data-end="phone"] .im-latest');
  assert.match(await latest.getAttribute("aria-label"), /有 1 条新消息/);
  await send("desk","第二条来信");
  assert.match(await latest.getAttribute("aria-label"), /有 2 条新消息/);
  assert.ok(Math.abs(await feed.evaluate(el => el.scrollTop) - offset) <= 1);
  await latest.press("Enter");
  await atBottom();
  assert.ok(await latest.isHidden());
  await scrollToStart();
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
  await demo.locator('.demo-stage[data-sync="ready"]').waitFor();
  assert.equal(await phone.locator(".im-bubble [data-media-kind=file] a[download]").getAttribute("download"), file.name);
  await network.click();
  await network.click();
  await demo.locator('.demo-stage[data-sync="ready"]').waitFor();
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
    ["audio", "wav", "../项目代码/大前端代码/移动端代码/iOS/JobsIM/Resource/chat-send-whoosh.wav"],
    ["video", "mp4", "../.测试/前端/Android/InstrumentationAssets/avatar-with-audio.mp4"],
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

async function checkChatPicker(demo,send) {
  await action(demo,"pc").click();
  await action(demo,"cli").click();
  const desk=demo.locator('[data-end="desk"]');
  const direct=desk.locator('[data-chat="direct"]');
  await send("cli","chat");
  assert.match(await direct.textContent(),/新建会话.*@lin/);
  await action(desk,"cancel-cli").click();
  await send("cli","conversations");
  assert.doesNotMatch(await desk.locator(".im-output p").last().textContent(),/42|Lin/);
  await send("cli","chat");
  await direct.click();
  assert.equal(await desk.locator("code").textContent(),"alex/chat>");
  await send("cli","/back");
  await send("cli","chat");
  assert.match(await direct.textContent(),/42.*Lin/);
  await send("cli","2");
  assert.match(await desk.locator(".im-output p").last().textContent(),/43.*JobsIM/);
  await send("cli","/back");
  await action(demo,"macos").click();
}

async function checkGroupDetails(phone) {
  const control=name=>phone.locator(`[data-group-action="${name}"]`);
  const person=(name,user)=>phone.locator(`[data-group-action="${name}"][data-person="${user}"]`);
  await action(phone,"info").click();
  assert.match(await person("profile","Lin").innerText(),/群主/);
  const page=phone.page(), bubble=action(phone,"resume");
  const report=control("report");
  await report.scrollIntoViewIfNeeded();
  const bounds=await phone.boundingBox(), target=await report.boundingBox();
  for (const fraction of [.25,.75]) {
    await bubble.hover();
    await page.mouse.down();
    await page.mouse.move(bounds.x+bounds.width*fraction,target.y+target.height/2,{steps:6});
    await page.mouse.up();
    assert.ok(await report.evaluate(node=>{
      const text=document.createRange();
      text.selectNodeContents(node.firstChild);
      const r=text.getBoundingClientRect();
      return node.contains(document.elementFromPoint(r.left+7,r.top+8));
    }),"两侧吸边后仍能点击举报警灯");
  }
  assert.ok(await control("leave").evaluate(node=>getComputedStyle(node).color!==getComputedStyle(node).backgroundColor));
  assert.ok(await control("remove").locator(".im-remove-disc").evaluate(node=>node.offsetWidth===40 && node.offsetWidth===node.offsetHeight && getComputedStyle(node).borderRadius==="50%"));
  await control("remove").click();
  await person("select","Maya").click();
  await control("back").click();
  assert.ok(await person("profile","Maya").isVisible());
  await control("admins").click();
  const search=phone.getByRole("searchbox");
  await search.fill("alex");
  assert.ok(await person("admin","Maya").isHidden());
  await phone.locator(".im-head strong").click();
  assert.ok(await search.evaluate(field=>field!==document.activeElement));
  await person("admin","Alex").click();
  await control("back").click();
  assert.equal(await phone.locator(".im-avatar-stack .im-avatar").count(),2);
  assert.equal(await person("profile","Alex").locator("small").innerText(),"管理员");
  assert.ok(await phone.locator(".im-roster small").evaluateAll(labels=>labels.every(node=>{
    const [red,green,blue]=getComputedStyle(node).color.match(/\d+/g).map(Number);
    return red>green && red>blue;
  })));
  await person("profile","Alex").click();
  assert.ok(await phone.locator(".im-registration i").evaluate(node=>getComputedStyle(node,"::after").animationName==="im-clock"));
  assert.doesNotMatch(await phone.innerText(),/个性签名/);
  assert.match(await control("report").innerText(),/🚨/);
  await control("report").click();
  assert.ok(await control("done").isHidden());
  await phone.locator(".im-group-info textarea").fill("演示草稿");
  await control("done").click();
  assert.ok(await control("done").isHidden());
  await control("back").click();
  await control("back").click();
  await action(phone,"back").click();
}

async function checkContactParking(page,demo,send) {
  const phone=demo.locator('[data-end="phone"]'), desk=demo.locator('[data-end="desk"]');
  const bubble=action(phone,"resume"), messages=action(phone,"messages");
  await action(phone,"contacts").click();
  await action(phone,"chat").click();
  const sheet=phone.locator(".im-chat-sheet");
  await sheet.scrollIntoViewIfNeeded();
  const bounds=await sheet.boundingBox();
  const y=bounds.y+bounds.height*.45;
  await page.mouse.move(bounds.x+5,y);
  await page.mouse.down();
  await page.mouse.move(bounds.x+bounds.width*.63,y,{steps:5});
  await page.mouse.move(bounds.x-15,y);
  await page.mouse.up();
  assert.ok(await sheet.evaluate(node=>getComputedStyle(node).transform==="none"));
  assert.equal(await phone.locator(".im-underlay").count(),0);
  await parkCurrent(page,phone);
  assert.equal(await action(phone,"contacts").getAttribute("aria-pressed"),"true");
  const frame=await phone.boundingBox();
  for (const left of [true,false]) {
    await bubble.hover();
    await page.mouse.down();
    await page.mouse.move(frame.x+frame.width*(left ? .25 : .75),frame.y+frame.height*.35,{steps:8});
    await page.mouse.up();
    const pos=await bubble.boundingBox();
    assert.ok(Math.abs(left ? pos.x-frame.x-9 : frame.x+frame.width-pos.x-pos.width-9)<2);
    assert.ok(Math.abs(pos.y+pos.height/2-frame.y-frame.height*.35)<3);
  }
  await action(phone,"groups").click();
  await action(phone,"group-chat").click();
  await checkGroupDetails(phone);
  await parkCurrent(page,phone);
  const badge=bubble.locator(".im-badge");
  assert.equal(await badge.textContent(),"2");
  assert.ok(await badge.evaluate(node=>{
    const b=node.getBoundingClientRect(), parent=node.parentElement.getBoundingClientRect(), style=getComputedStyle(node);
    return b.top<parent.top && b.right>parent.right && b.height===b.width &&
      style.color==="rgb(255, 255, 255)" && style.backgroundColor==="rgb(217, 31, 53)";
  }));
  await messages.click();
  const portrait=async target=>target.locator(":scope > .im-avatar").evaluate(node=>node.outerHTML);
  await bubble.click();
  for (const [id,name] of [["direct","chat"],["group","group-chat"]]) {
    assert.equal(await portrait(phone.locator(`[data-action="resume-item"][data-room="${id}"]`)),await portrait(action(phone,name)));
  }
  await action(phone.locator(".im-park-panel"),"close-parking").click();
  await send("desk","单聊未读");
  await action(desk,"group-chat").click();
  await send("desk","群聊未读");
  await action(phone,"unread").click();
  assert.equal(await messages.locator(".im-badge").textContent(),"2");
  await messages.click({button:"right"});
  await action(phone,"read-all").click();
  assert.equal(await phone.locator(".im-row .demo-count,.im-tabs .im-badge,.im-row:visible").count(),0);
  assert.equal(await action(demo,"phone").locator(".demo-count").count(),0);
  assert.doesNotMatch(await action(phone,"unread").textContent(),/\d/);
  await send("desk","新增群消息");
  assert.equal(await messages.locator(".im-badge").textContent(),"1");
  await action(phone,"group").click();
  await action(phone,"delete-group").click();
  await action(phone,"cancel-delete").click();
  assert.ok(await action(phone,"group-chat").isVisible());
  await action(phone,"delete-group").click();
  await action(phone,"confirm-delete").click();
  assert.equal(await action(phone,"group-chat").count(),0);
  assert.equal(await badge.count(),0);
  await action(phone,"contacts").click();
  await action(phone,"groups").click();
  assert.equal(await action(phone,"group-chat").count(),0);
  await send("desk","恢复群聊");
  await action(phone,"group-chat").click();
  assert.doesNotMatch(await phone.locator(".im-history").textContent(),/新增群消息/);
  assert.match(await phone.locator(".im-history").textContent(),/恢复群聊/);
  assert.match(await desk.locator(".im-history").textContent(),/新增群消息/);
  await action(phone,"back").click();
  await action(desk,"messages").click();
  await bubble.click();
  await action(phone,"back").click();
  await action(phone,"all").click();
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
  await desk.locator('[name="support"]').fill("Alex_42");
  await enterChat(phone, "phone");
  assert.equal(await desk.locator('[name="support"]').inputValue(), "Alex_42");
  await action(desk, "auth-login").click();
  await action(phone, "back").press("Enter");
  await checkPersonalCenter(phone);
  await checkAccount(phone);
  // 手机登录、退出及找回密码都不能替 PC 登录。
  await enterChat(desk, "desk");
  await checkChatPicker(demo,send);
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
  assert.ok(await phone.locator(".im-self .im-body").last().evaluate(bubble=>
    bubble.querySelector(".im-time").getBoundingClientRect().top>=bubble.querySelector("span").getBoundingClientRect().bottom));
  assert.equal(await messages(desk, body), 1);
  await send("desk", "Web 回信");
  assert.equal(await messages(phone, "Web 回信"), 1);
  const network = action(demo, "network");
  await network.click();
  await send("phone", "待发测试");
  assert.equal(await messages(phone, "待发测试"), 1);
  assert.equal(await messages(desk, "待发测试"), 0);
  await network.click();
  await demo.locator('.demo-stage[data-sync="catching-up"]').waitFor();
  assert.equal(await messages(desk, "待发测试"), 0);
  await demo.locator('.demo-stage[data-sync="ready"]').waitFor();
  assert.equal(await messages(desk, "待发测试"), 1);
  await network.click();
  await network.click();
  await demo.locator('.demo-stage[data-sync="ready"]').waitFor();
  assert.equal(await messages(desk, "待发测试"), 1);

  await action(demo, "pc").press("Enter");
  await action(demo, "cli").press("Enter");
  const cliInput = form(demo, "cli");
  const cliPrompt = desk.locator(".im-terminal code");
  const log = desk.locator(".im-output");
  assert.equal(await cliPrompt.textContent(), "alex>");
  for (const operation of ["register","recover","profile-contacts","password-change"]) {
    await cliInput.fill(operation);
    await cliInput.press("Enter");
    const account=demo.locator(".im-cli-account");
    assert.ok(await account.isVisible());
    if (operation==="recover") {
      await account.locator('[name=username]').fill("unknown");
      await account.locator("[type=submit]").click();
      assert.match(await account.innerText(),/accountHelp=1/);
    } else if (operation==="register") {
      assert.equal(await account.locator(".demo-address").count(),0);
    } else if (operation==="password-change") {
      assert.equal(await account.locator("input").count(),2);
    } else {
      assert.equal(await account.locator(".demo-address input").count(),2);
    }
    await action(account,"cancel-cli-account").click();
    assert.doesNotMatch(await log.innerText(),/unknown/);
  }
  await send("cli", "sync-status");
  assert.match(await log.textContent(), /"catchingUp":false/);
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
  await checkContactParking(page,demo,send);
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
  await (await checkPrefill(phone, "lin")).locator("button[type=submit]").click();
  await action(phone, "group-chat").click();
  await action(phone, "info").click();
  for (const lang of languages) {
    await page.selectOption("#language-choice", lang);
    const roles=phone.locator(".im-roster small");
    assert.equal(await roles.count(), 2);
    assert.ok(await roles.evaluateAll(labels=>labels.every(label=>{
      const avatar=label.parentElement.querySelector(".im-avatar").getBoundingClientRect();
      const badge=label.getBoundingClientRect();
      return label.textContent.trim() && label.scrollWidth<=label.clientWidth+1 &&
        badge.top<=avatar.top && badge.right>=avatar.right-1;
    })), "群身份标识被截断或偏离头像右上角 " + lang);
  }
  await page.selectOption("#language-choice", "zh-CN");
  await action(phone, "back").click();
  await action(phone, "back").click();
  await action(phone, "chat").click();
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

async function checkFolding(page, demo, touch) {
  const phone=demo.locator('[data-end="phone"]');
  const input=form(phone,"phone");
  const switchScreen=async name=>{
    const control=action(demo,name);
    if (touch) await control.tap();
    else await control.press("Enter");
    assert.equal(await control.getAttribute("aria-pressed"),"true");
    assert.equal(await phone.getAttribute("data-screen"),name);
  };
  for (const phase of stages) {
    await demo.locator(`[data-phase="${phase}"]`).click();
    await action(demo,"phone").click();
    assert.equal(await phone.getAttribute("data-screen"),"regular");
    await switchScreen("folded");
    await enterChat(phone,"phone");
    for (const text of ["长文".repeat(60),"保留\n换行","是的。让消息回到人与人之间。"]) {
      await input.fill(text);
      await submit(phone,"phone").click();
    }
    await input.fill("未发送草稿");
    let foldedWidth;
    for (const name of ["folded","unfolded","regular","folded"]) {
      await switchScreen(name);
      assert.equal(await input.inputValue(),"未发送草稿");
      const measurements=await phone.evaluate(screen=>{
        const sheet=screen.querySelector(".im-chat-sheet");
        const lines=[...sheet.querySelectorAll(".im-body > span")].map(span=>{
          const range=document.createRange();
          range.selectNodeContents(span);
          return new Set([...range.getClientRects()].filter(box=>box.width).map(box=>box.top)).size;
        });
        return {
          lines, width:sheet.clientWidth, top:sheet.getBoundingClientRect().top-screen.getBoundingClientRect().top,
          fits:[...sheet.querySelectorAll(".im-body,.im-time")].every(box=>box.scrollWidth<=box.clientWidth+1),
        };
      });
      const [long, manual, short]=measurements.lines;
      assert.equal(measurements.lines.length,3);
      assert.ok(measurements.fits && long>1 && manual===2 && short<=(touch ? 2 : 1),
        phase+" "+name+" "+JSON.stringify(measurements));
      if (name==="folded") {
        assert.ok(measurements.top<12,"侧边状态栏不增加顶部高度");
        foldedWidth=measurements.width;
      } else if (name==="unfolded") assert.ok(measurements.width>foldedWidth);
    }
    if (phase==="basic") {
      await parkCurrent(page,phone);
      const tabs=await phone.locator(".im-tabs").boundingBox();
      const bubble=await action(phone,"resume").boundingBox();
      assert.ok(tabs.height>tabs.width && bubble.x+bubble.width<tabs.x);
      await switchScreen("unfolded");
      await action(phone,"resume").click();
      assert.equal(await input.inputValue(),"未发送草稿");
    }
  }
  await action(demo,"reset").click();
  await demo.locator('[data-phase="basic"]').click();
  assert.equal(await phone.getAttribute("data-screen"),"regular");
}

async function checkMissingKey(page, demo, touch) {
  const phone=demo.locator('[data-end="phone"]');
  const blocked=action(demo,"missing-key");
  const toggle=()=>touch ? blocked.tap() : blocked.press("Enter");
  for (const phase of stages) {
    await demo.locator('[data-phase="'+phase+'"]').click();
    await action(demo,"phone").click();
    await enterChat(phone,"phone");
    assert.equal(await blocked.getAttribute("aria-pressed"),"false");
    await toggle();
    assert.equal(await blocked.getAttribute("aria-pressed"),"true");
    assert.match(await demo.locator(".demo-status").textContent(),/暂停发送/);
    assert.match(await demo.locator("#demo-local").textContent(),/仅模拟 E2EE/);
    for (const room of ["direct","group"]) {
      if (room==="group") {
        await action(phone,"back").click();
        await action(phone,"group-chat").click();
      }
      const text="draft-"+phase+"-"+room;
      const input=form(phone,"phone");
      await input.fill(text);
      await input.press("Enter");
      assert.equal(await input.inputValue(),text);
      assert.equal(await demo.locator(".im-bubble").count(),0);
    }
    if (touch && phase==="basic") {
      for (const locale of await page.locator("#language-choice option[lang]").evaluateAll(els=>els.map(el=>el.value))) {
        await page.selectOption("#language-choice",locale);
        assert.ok((await demo.locator(".demo-status").innerText()).trim());
        assert.ok(await blocked.evaluate(el=>el.innerText.trim() && el.scrollWidth<=el.clientWidth+1),locale);
        assert.equal(await blocked.getAttribute("aria-pressed"),"true");
      }
      await page.selectOption("#language-choice","zh-CN");
    }
    await action(demo,"pc").click();
    await action(demo,"cli").click();
    const command=form(demo,"cli");
    await command.fill("send 42 blocked");
    await command.press("Enter");
    assert.equal(await command.inputValue(),"send 42 blocked");
    assert.doesNotMatch(await demo.locator(".im-output").innerText(),/blocked/);
    await action(demo,"phone").click();
    await toggle();
    assert.equal(await phone.locator(".im-bubble").count(),0);
    await submit(phone,"phone").click();
    assert.equal(await phone.locator(".im-bubble").count(),1);
    await action(demo,"web").click();
    const desk=demo.locator('[data-end="desk"]');
    const keys=desk.locator(".im-keys");
    const press=async name=>touch ? action(desk,name).tap() : action(desk,name).press("Enter");
    await desk.locator('[data-room="direct"]').click();
    const draft="Web-"+phase;
    const upload=desk.locator('[data-media-input="file"]');
    const file={ name:"demo.txt",mimeType:"text/plain" };
    await upload.setInputFiles({...file,buffer:Buffer.alloc(256*1024+1)});
    assert.match(await desk.locator('[data-media-panel="error"]').innerText(),/256/);
    assert.equal(await desk.locator(".im-attachment-draft").count(),0);
    await upload.setInputFiles({...file,buffer:Buffer.alloc(256*1024)});
    assert.equal(await desk.locator(".im-attachment-draft").count(),1);
    await form(desk,"desk").fill(draft);
    await press("key-panel");
    assert.match(await keys.innerText(),/等待原设备批准/);
    assert.equal(await keys.locator("code").count(),4);
    await press("key-approve");
    assert.match(await action(keys,"key-approve").innerText(),/提交/);
    await press("key-approve");
    assert.equal(await keys.locator("code").count(),5);
    assert.match(await keys.locator("[role=status]").innerText(),/设备列表已变化/);
    await press("key-panel");
    await submit(desk,"desk").click();
    assert.equal(await form(desk,"desk").inputValue(),draft);
    assert.equal(await desk.locator(".im-attachment-draft").count(),1);
    assert.equal(await desk.locator(".im-bubble").count(),0);
    await press("key-panel");
    await press("key-verify");
    await press("key-panel");
    await submit(desk,"desk").click();
    assert.equal(await desk.locator(".im-bubble").count(),1);
    await desk.locator('[data-room="group"]').click();
    await press("key-panel");
    assert.match(await keys.locator("[role=status]").innerText(),/设备列表已变化/);
    assert.match(await keys.innerText(),/Maya/);
    await press("key-verify");
    await press("key-revoke");
    assert.match(await action(keys,"key-revoke").innerText(),/提交/);
    await press("key-revoke");
    assert.match(await keys.innerText(),/已撤销/);
    assert.match(await keys.locator("[role=status]").innerText(),/设备列表已变化/);
    await action(demo,"pc").click();
    await action(demo,"cli").click();
    const run=async line=>{
      await command.fill(line);
      await command.press("Enter");
      return desk.locator(".im-output p").last().textContent();
    };
    assert.match(await run("devices"),/revoked/);
    assert.match(await run("verify-devices 43"),/Maya=.*\nverify-devices 43 DEMO-43-1/);
    assert.match(await run("verify-devices 43 DEMO-43-1"),/保存/);
    await action(demo,"reset").click();
  }
  await demo.locator('[data-phase="basic"]').click();
}

async function checkAutomaticReads(demo) {
  const phone=demo.locator('[data-end="phone"]');
  const desk=demo.locator('[data-end="desk"]');
  for (const phase of ["basic","standard"]) {
    await demo.locator(`[data-phase="${phase}"]`).click();
    await action(demo,"phone").click();
    await enterChat(phone,"phone");
    await action(demo,"pc").click();
    await enterChat(desk,"desk");
    for (const id of ["direct","group"]) {
      if (id==="group") {
        await action(phone,"back").click();
        await phone.locator('[data-room="group"]').click();
        await desk.locator('[data-room="group"]').click();
      }
      const editor=form(desk,"desk");
      const text=phase+" "+id+" 自动已读";
      await editor.fill(text);
      await submit(demo,"desk").click();
      const bubble=desk.locator(".im-self").filter({hasText:text});
      await phone.locator(".im-bubble").filter({hasText:text}).waitFor();
      await bubble.locator('[data-receipt="delivered"]').waitFor();
      assert.equal(await phone.locator("[data-read]").count(),0);
      await action(phone,"info").click();
      const sharing=phone.locator("[data-share]");
      assert.equal(await sharing.isChecked(),false);
      await sharing.check();
      await action(phone,"back").click();
      await phone.locator('.im-chat-sheet[data-read="submitting"]').waitFor();
      assert.equal(await phone.getByRole("button",{name:/重试已读|已读.*重试/}).count(),0);
      await bubble.locator('[data-receipt="read"]').waitFor();
      assert.equal(await phone.locator("[data-read]").count(),0);
      await action(phone,"back").click();
      assert.equal(await phone.locator(".demo-count,.im-badge").count(),0);
      await phone.locator(`[data-room="${id}"]`).click();
    }
  }
  await action(demo,"reset").click();
  await demo.locator('[data-phase="basic"]').click();
}

async function checkIncomingCalls(page, demo, touch) {
  const phone = demo.locator('[data-end="phone"]');
  const screen = phone.locator(".im-incoming");
  const press = async name => {
    const control = action(phone, name);
    if (touch) await control.tap();
    else await control.press("Enter");
  };
  for (const phase of stages) {
    await demo.locator('[data-phase="' + phase + '"]').click();
    await action(demo, "phone").click();
    await enterChat(phone, "phone");
    const editor = form(phone, "phone");
    const draft = "来电期间保留草稿";
    await editor.fill(draft);
    await press("call-demo");
    assert.ok(await screen.isVisible() && await editor.isHidden());
    assert.equal(await screen.getByRole("status").textContent(), "语音来电");
    assert.match(await screen.innerText(), /真机/);
    if (touch && phase === "basic") {
      const langs = await page.locator("#language-choice option[lang]").evaluateAll(options => options.map(n => n.value));
      assert.equal(langs.length, 10);
      for (const lang of langs) {
        await page.selectOption("#language-choice", lang);
        assert.ok(await screen.evaluate(node => node.scrollWidth <= node.clientWidth + 1 &&
          [...node.querySelectorAll("button, small")].every(item => item.innerText.trim() &&
            item.scrollWidth <= item.clientWidth + 1)), lang);
      }
      await page.selectOption("#language-choice", "zh-CN");
    }
    await press("call-decline");
    assert.equal(await editor.inputValue(), draft);
    await press("call-demo");
    await press("call-answer");
    assert.equal(await screen.getByRole("status").textContent(), "已接通");
    assert.equal(await screen.locator("button").count(), 1);
    assert.equal(await phone.locator("audio, video").count(), 0);
    await press("call-end");
    assert.equal(await editor.inputValue(), draft);
    assert.equal(await phone.locator(".im-body").count(), 0);
    await press("call-demo");
    await action(demo, "network").click();
    assert.ok(await screen.isHidden() && await action(phone, "call-demo").isDisabled());
    await editor.fill("离线待发 · "+phase);
    await submit(phone,"phone").click();
    assert.equal(await phone.locator(".im-bubble").count(),1);
    const network=action(demo,"network");
    await network.click();
    await demo.locator('.demo-stage[data-sync="catching-up"]').waitFor();
    assert.match(await demo.locator(".demo-status").textContent(), /补同步中/);
    await network.click();
    await demo.locator('.demo-stage[data-sync="offline"]').waitFor();
    await network.click();
    await demo.locator('.demo-stage[data-sync="ready"]').waitFor();
    assert.equal(await demo.locator(".demo-status").textContent(),"已追平");
    await action(demo,"web").click();
    const desk=demo.locator('[data-end="desk"]');
    if (await desk.locator(".im-panel").isVisible()) await action(desk,"messages").first().click();
    assert.equal(await desk.locator(".im-bubble").count(),1,"重连未重复投递");
    await action(demo,"phone").click();
  }
  await action(demo, "reset").click();
  await demo.locator('[data-phase="basic"]').click();
}

async function checkDiscover(page, demo, touch) {
  const panel = demo.locator(".im-discover");
  const logs = panel.locator(".support-logs");
  const field = name => logs.locator('[name="' + name + '"]');
  const quick = key => logs.locator('[data-quick="' + key + '"]');
  const tool = key => logs.locator('[data-tool="' + key + '"]');
  const scene = key => logs.locator('[data-scene="' + key + '"]');
  const serviceIds = () => field("service").locator("option").evaluateAll(options => options.map(option => option.value));
  const rows = logs.locator(".logs-row");
  const run = logs.locator(".logs-run");
  const reset = logs.getByRole("button", { name: "清空", exact: true });
  const press = async control => {
    if (!touch) return control.press("Enter");
    // The sticky demo heading can cover controls near the top of the inner log scroller.
    await control.evaluate(node => node.scrollIntoView({block:"center", inline:"nearest", behavior:"instant"}));
    await control.tap();
  };
  const search = async value => {
    await field("query").fill(value);
    await field("query").press("Enter");
  };
  const count = async expected => {
    const total = logs.locator('.logs-results[aria-busy="false"] #logs-title strong');
    await total.waitFor();
    assert.equal(await total.innerText(), String(expected));
    assert.equal(await rows.count(), expected);
    const bars = await logs.locator("[data-bucket] small").allTextContents();
    assert.equal(bars.length, 12);
    assert.equal(bars.reduce((sum, value) => sum + Number(value), 0), expected);
  };
  for (const stage of stages) {
    await demo.locator('[data-phase="' + stage + '"]').click();
    await action(demo, "web").click();
    await press(action(demo, "discover"));
    assert.equal(await logs.locator("#discover-title").innerText(), "日志查询");
    assert.match(await page.locator("#demo-guide").textContent(), /设置 → 内部日志平台.*15 分钟/);
    assert.match(await panel.locator(".sample").innerText(), /模拟数据 · 仅本页保留/);
    assert.equal(await demo.locator("[data-action=mail-toggle], [data-end=desk] .im-editor").count(), 0);
    assert.equal(await field("range").inputValue(), "15");
    assert.deepEqual(await field("view").locator("option").allTextContents(), ["消息与媒体", "登录与同步"]);
    assert.deepEqual(await serviceIds(), ["", "message", "media", "conversation"]);
    assert.equal(await field("service").locator('option[value="message"]').innerText(), "消息服务");
    assert.doesNotMatch(await logs.innerText(), /查询语法|service:|level:|status:| AND /);
    assert.equal(await quick("all").getAttribute("aria-pressed"), "true");
    await count(4);
    assert.deepEqual(await logs.locator(".logs-metrics strong").allTextContents(), ["3", "1", "3", "3", "0"]);
    await press(scene("send"));
    await count(2);
    await press(logs.locator('[data-chip="scene"]'));
    await count(4);
    await press(quick("warn"));
    await count(3);
    await press(quick("429"));
    await count(2);
    await press(quick("403"));
    await count(1);
    await field("service").selectOption("message");
    await press(quick("503"));
    assert.equal(await field("status").inputValue(), "503");
    assert.equal(await quick("503").getAttribute("aria-pressed"), "true");
    await count(1);
    await field("interval").selectOption("15");
    await press(rows.locator("summary"));
    await rows.locator("p code").waitFor();
    await field("interval").locator('option[value="0"]:checked').waitFor({ state:"attached" });
    assert.match(await rows.innerText(), /DEPENDENCY_UNAVAILABLE[\s\S]*排查建议[\s\S]*建议回复/);
    const trace = await rows.locator("p code").innerText();
    await press(rows.locator('[data-row="timeline"]'));
    await rows.locator(".logs-steps").waitFor();
    assert.equal(await rows.locator(".logs-steps li").count(), 3);
    assert.match(await rows.locator(".logs-steps").innerText(), /业务服务[\s\S]*网关[\s\S]*客户端自报/);
    await press(rows.locator('[data-row="analyze"]'));
    assert.match(await rows.locator(".logs-advice").innerText(), /本地规则建议/);
    await press(rows.locator('[data-row="ticket"]'));
    await rows.locator('[data-row="ticket"]:disabled').waitFor();
    await press(tool("ops"));
    await logs.locator('.logs-ops [title="' + trace + '"]').waitFor();
    assert.equal(await field("threshold").count(), 0);
    assert.equal(await logs.getByText("标为已解决").count(), 0);
    await press(tool("ops"));
    if (stage === "basic" && touch) {
      const titles = new Set();
      const languages = await page.locator("#language-choice option[lang]").evaluateAll(nodes => nodes.map(n => n.value));
      assert.equal(languages.length, 10);
      await page.setViewportSize({width:320, height:900});
      for (const lang of languages) {
        await page.selectOption("#language-choice", lang);
        const title = await logs.locator("#discover-title").textContent();
        assert.ok(title && (await page.locator("#demo-guide").textContent()).startsWith(title + " · "), lang);
        titles.add(title);
        assert.equal(await field("service").inputValue(), "message");
        assert.equal(await field("status").inputValue(), "503");
        assert.equal(await quick("503").getAttribute("aria-pressed"), "true");
        assert.equal(await rows.locator("p code").innerText(), trace);
        assert.ok(await rows.locator("p code").isVisible());
        const overflow = await panel.evaluate(el => [el, el.closest(".im-demo"), ...el.shadowRoot.querySelectorAll("button, details")]
          .filter(n => n.scrollWidth > n.clientWidth + 1).map(n => n.outerHTML.slice(0,100)));
        assert.deepEqual(overflow, [], lang + " " + JSON.stringify(overflow));
        assert.doesNotMatch(await logs.textContent(), /undefined/);
      }
      assert.equal(titles.size, languages.length);
      await page.selectOption("#language-choice", "zh-CN");
      for (const theme of ["light","dark","system"]) {
        await page.selectOption("#theme-choice", theme);
        assert.equal(await panel.getAttribute("data-theme"), await page.getAttribute("html","data-theme"));
        assert.equal(await rows.locator("p code").innerText(), trace);
      }
      await page.setViewportSize({width:375, height:900});
    }
    await press(logs.locator('[data-period="60"]'));
    await count(2);
    await press(logs.locator('[data-mode="groups"]'));
    assert.equal(await logs.locator(".logs-groups button").count(), 1);
    assert.match(await logs.locator(".logs-groups").innerText(), /次数 · 2/);
    await press(logs.locator(".logs-groups button"));
    await count(2);
    assert.equal(await field("query").inputValue(), "DEPENDENCY_UNAVAILABLE");
    await field("query").fill("dependency_unavailable");
    await press(quick("error"));
    assert.equal(await field("status").inputValue(), "");
    assert.equal(await field("query").inputValue(), "dependency_unavailable");
    await count(2);
    await search(trace);
    await count(1);
    await press(logs.getByRole("button", {name:"刷新", exact:true}));
    await count(1);
    await field("view").selectOption("account");
    assert.deepEqual(await serviceIds(), ["", "identity", "sync"]);
    assert.equal(await field("service").inputValue(), "");
    await count(3);
    await search("401");
    assert.equal(await field("query").inputValue(), "");
    assert.equal(await field("status").inputValue(), "401");
    assert.equal(await quick("401").getAttribute("aria-pressed"), "true");
    await count(1);
    await field("range").selectOption("1440");
    await press(quick("warn"));
    await count(3);
    await field("status").fill("503");
    assert.equal(await quick("warn").getAttribute("aria-pressed"), "false");
    await field("status").press("Enter");
    await count(2);
    await field("service").selectOption("identity");
    await press(quick("503"));
    await count(1);
    assert.match(await rows.innerText(), /身份认证/);
    await field("service").selectOption("");
    await field("status").fill("599");
    await press(run);
    await count(0);
    assert.match(await logs.innerText(), /没有匹配/);
    await press(quick("warn"));
    await count(3);
    await field("range").selectOption("0");
    await press(run);
    await count(3);
    const dates = logs.locator(".logs-dates input");
    await dates.first().fill(await dates.last().inputValue());
    await press(run);
    assert.match(await logs.getByRole("alert").innerText(), /24 小时/);
    await press(reset);
    assert.equal(await field("view").inputValue(), "chat");
    assert.equal(await field("query").inputValue(), "");
    assert.equal(await field("status").inputValue(), "");
    assert.equal(await quick("all").getAttribute("aria-pressed"), "true");
    await count(4);
    await field("status").fill("200");
    await press(run);
    assert.equal(await field("status").getAttribute("aria-invalid"), "true");
    assert.match(await logs.getByRole("alert").innerText(), /400.*599/);
    await field("status").fill("");
    await search("???");
    assert.equal(await field("query").getAttribute("aria-invalid"), "true");
    assert.match(await logs.getByRole("alert").innerText(), /排查码|诊断码/);
    if (stage === "basic") {
      await search("发不出消息");
      await count(2);
      await press(tool("favorite"));
      await press(tool("saved"));
      await press(logs.locator(".logs-saved section").first().getByText(/消息发送失败/));
      await count(2);
      await press(tool("more"));
      assert.equal(await field("user").count(), 0);
      await field("client").selectOption("web");
      await field("version").fill("1.0.0");
      await press(run);
      await count(1);
      await press(reset);
      await count(4);
      await press(tool("previous"));
      await count(0);
      await press(tool("next"));
      await count(4);
      await press(logs.locator(".logs-rank button").first());
      await count(2);
      assert.equal(await field("service").inputValue(), "message");
      await press(logs.getByRole("button", {name:"折线图"}));
      assert.ok(await logs.locator(".logs-bars polyline").isVisible());
      await press(logs.locator("[data-bucket]").filter({hasText:"1"}).first());
      await count(1);
      await press(reset);
      await count(4);
      await press(scene("network"));
      await count(1);
      assert.match(await rows.innerText(), /NETWORK_ERROR/);
      await press(rows.locator("summary"));
      assert.equal(await rows.locator('[data-row="ticket"],[data-row="analyze"]').count(), 0);
      await press(rows.locator('[data-row="timeline"]'));
      await rows.locator(".logs-steps").waitFor();
      assert.equal(await rows.locator(".logs-steps li").count(), 1);
      await press(reset);
      await count(4);
      await search(trace);
      await count(1);
      await action(demo,"network").click();
      assert.ok(await panel.locator(".offline").isVisible());
      assert.ok(await logs.isHidden());
      await action(demo,"network").click();
      await demo.locator('.demo-stage[data-sync="ready"]').waitFor();
      await count(1);
    }
    assert.ok(!await page.evaluate(value => JSON.stringify([localStorage,sessionStorage,document.cookie]).includes(value)
      || Object.keys(localStorage).some(key => key.startsWith("jobsim.log.filters.")), trace));
    await action(demo, "web-chat").click();
    assert.equal(await panel.count(), 0);
    assert.ok(!(await demo.textContent()).includes(trace));
  }
  await action(demo, "reset").click();
  await demo.locator('[data-phase="basic"]').click();
}

async function check(browser, url, touch) {
  const viewport={width:touch ? 375 : 1440,height:900};
  const context = await browser.newContext({
    locale: "zh-CN", reducedMotion: touch ? "reduce" : "no-preference",
    viewport, hasTouch: touch, serviceWorkers: "block",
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
    if (!touch) {
      await checkAuthSettings(demo.locator('[data-end="phone"]'));
      await checkMobileTheme(demo);
    }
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
    await page.setViewportSize(viewport);
    await page.reload();
    await demo.locator(".demo-live").waitFor();
    assert.ok(!(await demo.textContent()).includes(marker));
    await checkVerification(page,demo,touch);
    await checkFolding(page,demo,touch);
    await checkMissingKey(page,demo,touch);
    await checkIncomingCalls(page,demo,touch);
    if (!touch) await checkAutomaticReads(demo);
    await checkDiscover(page,demo,touch);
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
