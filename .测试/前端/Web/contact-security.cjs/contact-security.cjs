const assert = require("node:assert/strict");
const { chromium } = require(process.env.JOBSIM_PLAYWRIGHT_MODULE || "playwright");
const { installChatFixture } = require("../会话接口夹具.cjs");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path");
const { pathToFileURL } = require("node:url");
const root = path.resolve(__dirname, "../../../..");
const web = path.join(root, "项目代码/大前端代码/PC／Web端代码/Web");

(async () => {
  const work = fs.mkdtempSync(path.join(os.tmpdir(), "JobsIM-ContactSecurity-"));
  const { createServer } = await import(pathToFileURL(path.join(web, "node_modules/vite/dist/node/index.js")));
  const vite = await createServer({ root: web, configFile: false, publicDir: "Public", cacheDir: work, server: { host: "127.0.0.1", port: 0 } });
  let browser;
  try {
    await vite.listen();
    const origin = vite.resolvedUrls.local[0];
    browser = await chromium.launch({ headless: true, executablePath: process.env.BROWSER_EXECUTABLE || "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" });
    const page = await browser.newPage({ viewport: { width: 390, height: 830 }, colorScheme: "dark", locale:"zh-CN" });
    page.setDefaultTimeout(7500);
    page.setDefaultNavigationTimeout(30000);
    const errors = [], log = [], chat = [];
    const pictures = process.env.JOBSIM_CONTACT_OUTPUT;
    if (pictures) fs.mkdirSync(pictures, { recursive: true });
    const snap = name => pictures && page.screenshot({ path: path.join(pictures, name + ".png"), animations: "disabled" });
    let image = 0, recoveryMinimum;
    page.on("pageerror", err => errors.push(err.message));
    const fixture = await installChatFixture(page, { signedIn: false, featureOverrides: { email_otp: true, sms_otp: true, registration_captcha: true, auth_retirement_chain: true } });
    let bound = false, details = { phones: ["+12025550123"], emails: [] }, enabled = true;
    await page.route("**/api/**", async route => {
      const req = route.request(), name = new URL(req.url()).pathname.slice(4);
      const data = req.postDataJSON() || {};
      const send = json => route.fulfill({ json });
      log.push({ name, data });
      if (name === "/auth/captcha") {
        if (image) assert.equal(data.previousId, "mock-" + image);
        return send({ captchaId: "mock-" + (++image), imageBase64: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVQIW2P4////fwAJ+wP+htJq2AAAAABJRU5ErkJggg==" });
      }
      if (name === "/auth/register") {
        if (data.captchaCode !== "00123") return route.fulfill({ json:{error:{code:"CAPTCHA_INVALID"}}, status:400 });
        fixture.session.user.username = data.username;
        fixture.setSignedIn(true);
        return send(fixture.session);
      }
      if (name === "/auth/confirm") return send({});
      if (name === "/me/contact-bindings/challenges" && data.kind === "phone") return send({ challengeId:"sms",simulated:true });
      if (name === "/me/contact-bindings/verify" && data.challengeId === "sms") return send({ simulated:true });
      if (recoveryMinimum !== undefined && name === "/bootstrap") return send({ features: { email_otp: true }, registrationPasswordMinimum: recoveryMinimum });
      if (!enabled && name === "/bootstrap") return send({ features: { email_otp: false } });
      if (name === "/auth/contact/options") return send({ email: data.username === "owner_2" ? ["j***@example.com"] : [], phone: [] });
      if (name === "/auth/contact/send" || name === "/me/contact-bindings/challenges") return send({ challengeId: "fixture", expiresAt: new Date(Date.now() + 60000) });
      if (name === "/auth/contact/verify") return send({ proof: "fixture-proof" });
      if (name === "/auth/contact/reset") return send({ status: "changed" });
      if (name === "/website-contact" || name.startsWith("/website-contact/")) {
        assert.equal(req.headers()["x-jobsim-website"], "contact");
        if (name.endsWith("history")) return send({ items: chat });
        if (name.endsWith("messages")) chat.push({ ...data, id: "fixture-text", own: true });
        return send({ id: "fixture" });
      }
      if (name === "/me/profile-contact-details") {
        if (data.operation === "replace") { details.emails = [data.value]; bound = false; }
        if (data.operation === "remove") details.phones = [];
        return send(details);
      }
      if (name === "/me/contact-bindings/verify") bound = true;
      if (name.startsWith("/me/contact-bindings")) return send({ email: bound ? [{ value: "jobs@example.com" }] : [], phone: [], delivery: { email: true, phone: false } });
      if (name === "/auth/csrf") return send({ csrfToken: "fixture-token" });
      return route.fallback();
    });
    const btn = name => page.getByRole("button", { name, exact: true }).last();
    const input = name => page.locator("input[name=" + name + "]");
    const fillEmail = async local => {
      await page.getByLabel("邮箱前缀").fill(local);
      await page.getByLabel("邮箱域名").fill("example.com");
    };
    const verify = async () => {
      await btn("发送验证码").click();
      await page.getByLabel("六位验证码").fill("238094");
      await btn("验证").click();
    };
    const fit = async () => assert(await page.locator(".modal").evaluate(el => el.scrollWidth <= el.clientWidth + 1));
    const register = async () => {
      const sent = page.waitForRequest(r => r.url().endsWith("/api/auth/register"));
      await btn("注册").click();
      return (await sent).postDataJSON();
    };
    await page.goto(origin);
    await btn("登录").click();
    assert(await btn("登录").isDisabled());
    await input("username").fill("owner");
    assert(await btn("登录").isDisabled());
    await input("password").fill("sample");
    assert(await btn("登录").isEnabled());
    await input("password").fill("");
    assert(await btn("登录").isDisabled());
    await btn("注册").click();
    await page.waitForFunction(() => document.querySelector("input[name=captchaId]")?.value === "mock-1");
    assert.equal(await page.getByLabel("邮箱前缀").count(), 0);
    await btn("换一张验证码").click();
    await page.waitForFunction(() => document.querySelector("input[name=captchaId]")?.value === "mock-2");
    await input("captchaCode").fill("00000");
    await snap("register");
    await input("username").fill("owner");
    await input("password").fill("short");
    await input("confirmPassword").focus();
    await page.getByText("密码须为 15～128 个字符").waitFor();
    await btn("清空密码 · 密码").click();
    assert.equal(await page.locator(".contact-warning").count(), 0);
    const pairErrors = page.locator(".contact-secret .contact-warning");
    for (const [value, message] of [["short", "密码须为 15～128 个字符"], ["passwordpassword", "密码过于常见，请换一个"]]) {
      await input("password").fill(value);
      await input("confirmPassword").fill(value);
      if (value === "short") await input("confirmPassword").blur();
      else {
        await input("confirmPassword").press("Enter");
        await page.waitForFunction(() => document.activeElement.name === "password");
      }
      await pairErrors.nth(1).waitFor();
      assert.deepEqual(await pairErrors.allTextContents(), [message, message]);
      assert.equal(await page.locator('.contact-secret-box[data-error="true"]').count(), 2);
      const [modalBox, submitBox] = await Promise.all([page.locator(".modal").boundingBox(), btn("注册").boundingBox()]);
      assert.ok(submitBox.y + submitBox.height <= modalBox.y + modalBox.height, "double errors clipped registration");
      await input("confirmPassword").fill("diff");
      await input("confirmPassword").blur();
      await page.getByText("两次输入的密码不一致").waitFor();
      assert.deepEqual(await pairErrors.allTextContents(), [message, "两次输入的密码不一致"]);
      await btn("清空密码 · 确认密码").click();
      assert.equal(await input("confirmPassword").getAttribute("aria-invalid"), "false");
      await btn("清空密码 · 密码").click();
      assert.equal(await pairErrors.count(), 0);
    }
    const password = "Testing password only";
    await input("password").fill(password);
    await input("confirmPassword").fill("diff");
    await btn("注册").click();
    await page.getByText("两次输入的密码不一致").waitFor();
    await input("confirmPassword").focus();
    assert.equal(await input("confirmPassword").getAttribute("aria-invalid"), "true");
    await input("confirmPassword").fill(password);
    assert.equal((await register()).captchaCode, "00000");
    await page.waitForFunction(() => document.querySelector("input[name=captchaId]")?.value === "mock-3");
    await page.locator(".toast button").click();
    await input("captchaCode").fill("00123");
    const sent = await register();
    assert.equal(sent.captchaId, "mock-3");
    assert.equal(sent.emailProof, undefined);
    await btn("继续绑定").waitFor();
    await snap("prompt");
    await page.locator(".modal-overlay").click({ position: { x: 8, y: 8 } });
    await btn("继续绑定").click();
    await btn("绑定有什么用？").click();
    await page.getByRole("note").waitFor();
    await snap("help");
    await btn("绑定有什么用？").click();
    const email = page.locator(".contact-section").first();
    await fillEmail("join");
    assert.equal(await email.locator('input[autocomplete="one-time-code"]').count(), 0);
    await email.getByText("发送验证码").click();
    await email.getByText(/^\d+ s$/).waitFor();
    assert(await email.getByText(/^\d+ s$/).isDisabled());
    await snap("code");
    await page.getByLabel("六位验证码").fill("238094");
    await email.getByText("验证", { exact: true }).click();
    await email.getByText(/已验证/).waitFor();
    const region = page.locator(".contact-number button"), phone = page.getByLabel("电话", {exact:true});
    const picker = page.locator("dialog.calling-picker[open]");
    const search = picker.getByRole("searchbox");
    assert.equal(await region.getAttribute("data-iso"), "CN");
    await region.click();
    await search.waitFor();
    assert.equal(await picker.locator("li").count(),245);
    assert.match(await picker.locator("[data-iso=CN]").innerText(), /🇨🇳\s*中国\s*\+86/);
    await snap("country");
    await search.fill("missing-region");
    await picker.getByText("没有匹配的结果").waitFor();
    await search.fill("Canada");
    await search.press("Enter");
    assert.equal(await region.getAttribute("data-iso"), "CA");
    await phone.fill("2025550124");
    await region.click();
    await search.fill("美国");
    await picker.locator("[data-iso=US]").click();
    assert.equal(await phone.inputValue(), "2025550124");
    await btn("发送验证码").click();
    await page.getByLabel("任意字符").fill("任意内容");
    assert.equal(log.find(r => r.name.endsWith("/challenges") && r.data.kind==="phone").data.value, "+12025550124");
    await snap("sms-code");
    await btn("验证").click();
    await page.getByText("号码已保存，未验证").waitFor();
    await snap("demo");
    await btn("完成").click();
    const resets = () => log.filter(r => r.name.endsWith("/contact/reset"));
    await page.evaluate(() => localStorage.setItem("jobsim.locale", JSON.stringify("system")));
    const systemLanguage = async locale => {
      await page.evaluate(code => {
        Object.defineProperty(navigator, "languages", { configurable: true, value: ["it-IT", code] });
        window.dispatchEvent(new Event("languagechange"));
      }, locale);
      await page.locator('html[lang="' + locale + '"]').waitFor({ state: "attached" });
    };
    for (const minimum of [4, 15, undefined]) {
      recoveryMinimum = minimum;
      const length = minimum ?? 15;
      await page.goto(origin + "?accountHelp=recover");
      await page.getByLabel("用户名").fill("owner_2");
      await btn("下一步").click();
      await page.getByText("j***@example.com").waitFor();
      await fillEmail("other");
      assert(await btn("发送验证码").isDisabled());
      await fillEmail("jobs");
      await verify();
      const count = resets().length;
      const submitPair = async value => {
        await input("password").fill(value);
        await input("confirmPassword").fill(value);
        await btn("提交").click();
      };
      const short = "e\u0301" + "字".repeat(length - 2);
      await submitPair(short);
      await page.getByText("密码须为 " + length + "～128 个字符").first().waitFor();
      assert.equal(resets().length, count);
      for (const locale of ["zh-TW","bo","en","ja","fr","es","de","ru","ko","zh-CN"]) {
        await systemLanguage(locale);
        const expected = await page.evaluate(async ([code, min]) =>
          (await import("/Src/i18n.ts")).translate(code, "passwordRule").replace("{min}", String(min)), [locale, length]);
        assert.equal(await page.locator('.contact-secret [role="alert"]').first().innerText(), expected);
        assert.ok(expected.includes(String(length)) && expected.includes("128"), locale);
        assert.equal(await input("password").inputValue(), short);
        assert.equal(await input("confirmPassword").inputValue(), short);
      }
      await submitPair(short + "!");
      await page.locator("h2[role=status]").waitFor();
      assert.equal(resets().length, count + 1);
      assert.deepEqual(resets().at(-1).data, { proof: "fixture-proof", newPassword: short + "!" });
    }
    await page.goto(origin + "?accountHelp=recover");
    await page.getByLabel("用户名").fill("unbound");
    await btn("下一步").click();
    await page.getByRole("log").waitFor();
    await page.getByText("共用此浏览器的人可能看到同一客服会话。请勿发送密码或验证码。").waitFor();
    assert.equal(chat.length, 0);
    await page.getByPlaceholder("写一条消息…").fill("test");
    await systemLanguage("en");
    await page.emulateMedia({ colorScheme: "light" });
    await page.locator('html[data-theme="light"]').waitFor({ state: "attached" });
    assert.equal(await page.locator(".contact-actions input").inputValue(), "test");
    assert.equal((await page.locator("#modal-title").innerText()).trim(), "Contact JobsIM support");
    await systemLanguage("zh-CN");
    await page.emulateMedia({ colorScheme: "dark" });
    await btn("发送").click();
    await page.getByRole("log").getByText("test").waitFor();
    await fit();
    enabled = false;
    await page.goto(origin + "?accountHelp=recover");
    await page.getByRole("log").waitFor();
    await page.goto(origin + "?accountHelp=1");
    await page.getByRole("log").waitFor();
    assert.equal(log.filter(r => r.name.endsWith("/contact/send")).length, 3);
    assert.equal(chat.length, 1);
    enabled = true;
    bound = false;
    await page.evaluate(() => localStorage.clear());
    fixture.setSignedIn(true);
    await page.setViewportSize({ width: 1220, height: 840 });
    await page.goto(origin);
    await btn("个人资料").click();
    await btn("我的档案").click();
    await btn("添加 · 邮箱").click();
    await fillEmail("signup");
    await verify();
    await page.getByText("已验证", { exact: true }).waitFor();
    await btn("编辑 · jobs@example.com").click();
    await fillEmail("changed");
    await btn("保存").click();
    await page.getByText("changed@example.com").waitFor();
    assert.equal(await page.getByText("已验证", { exact: true }).count(), 0);
    await btn("编辑 · +12025550123").click();
    assert.equal(await region.getAttribute("data-iso"), "US");
    assert.equal(await phone.inputValue(), "2025550123");
    assert.doesNotMatch(await page.locator(".modal").innerText(), /尚未接入|暂未开通|短信不可用/);
    await btn("发送验证码").click();
    await page.getByLabel("任意字符").fill("anything");
    await btn("验证").click();
    await btn("编辑 · +12025550123").waitFor();
    await page.getByText("号码已保存，未验证").waitFor();
    assert.equal(await page.getByText("已验证", {exact:true}).count(),0);
    await btn("添加 · 电话").click();
    await phone.fill("+44 (20) 7946-0000");
    assert.equal(await region.getAttribute("data-iso"),"GB");
    assert.equal(await phone.inputValue(),"2079460000");
    await region.click();
    await search.fill("+86");
    await search.press("Escape");
    await picker.waitFor({state:"hidden"});
    assert.equal(await region.getAttribute("data-iso"),"GB");
    assert(await page.getByRole("button",{name:/^\d+ s$/}).isDisabled());
    await btn("取消").click();
    page.once("dialog", d => d.accept());
    await btn("移除 · +12025550123").click();
    await page.getByText("+12025550123").waitFor({ state: "hidden" });
    await fit();
    for (const [email_otp, sms_otp] of [[false,false],[true,false],[false,true]]) {
      const trial = await browser.newPage({ viewport: {width:320,height:680}, locale:"en-GB", colorScheme:"light" });
      trial.setDefaultTimeout(8000);
      trial.on("pageerror", error => errors.push(error.message));
      const data = await installChatFixture(trial, { signedIn:false,
        featureOverrides:{email_otp, sms_otp, registration_captcha:false, auth_retirement_chain:true} });
      let challenges = 0, lookups = 0;
      await trial.route("**/api/me/contact-bindings/challenges", route =>
        sms_otp ? route.fulfill({ json:{challengeId:"demo-sms", simulated:true} }) :
          route.fulfill({status:429,headers:{"Retry-After":"17"},json:{error:{code:"RATE_LIMITED"}}}));
      await trial.route("**/api/auth/**", route => {
        const name = new URL(route.request().url()).pathname;
        if (name === "/api/auth/contact/options") lookups++;
        if (name === "/api/auth/captcha") challenges++;
        if (name === "/api/auth/register") {
          const body = route.request().postDataJSON();
          assert.equal(body.captchaId,undefined);
          assert.equal(body.captchaCode,undefined);
          assert.equal(body.emailProof,undefined);
          data.session.user.username = body.username;
          data.setSignedIn(true);
          return route.fulfill({json:data.session});
        }
        if (name === "/api/auth/confirm") return route.fulfill({json:{}});
        return route.fallback();
      });
      try {
        await trial.goto(origin);
        await trial.getByRole("button",{name:"登录",exact:true}).last().click();
        if (!email_otp) {
          await trial.route("**/api/website-contact", route => route.fulfill({json:{}}));
          await trial.route("**/api/website-contact/history", route => route.fulfill({json:{items:[]}}));
          assert.equal(await trial.locator("[name=username]").inputValue(),"");
          await trial.getByRole("button",{name:"找回密码",exact:true}).click();
          await trial.getByRole("log",{name:"联系 JobsIM 客服"}).waitFor();
          assert.equal(await trial.getByLabel("用户名").count(),0);
          assert.equal(lookups,0);
          await trial.getByRole("button",{name:"登录",exact:true}).last().click();
        }
        const register = trial.getByRole("button",{name:"注册",exact:true}).last();
        await register.click();
        await trial.locator("[name=username]").fill("third_user");
        await trial.locator("[name=password]").fill(password);
        await trial.locator("[name=confirmPassword]").fill(password);
        await register.click();
        const proceed = trial.getByText("继续绑定",{exact:true});
        if (email_otp || sms_otp) {
          await proceed.click();
          await trial.getByRole("heading",{name:"账户身份绑定"}).waitFor();
          assert.equal(await trial.getByLabel("邮箱前缀").count(),Number(email_otp));
          assert.equal(await trial.getByLabel("电话",{exact:true}).count(),Number(sms_otp));
          assert.doesNotMatch(await trial.locator(".modal").innerText(), /尚未接入|暂未开通|短信不可用/);
          assert(await trial.locator(".modal").evaluate(el => el.scrollWidth <= el.clientWidth + 1));
          if (sms_otp) {
            const local = trial.getByLabel("电话",{exact:true});
            const region = trial.locator(".contact-number button");
            assert.equal(await region.getAttribute("data-iso"), "GB");
            await local.fill("+1 202 555 0100");
            assert.equal(await local.inputValue(),"2025550100");
            assert.equal(await region.getAttribute("data-iso"),"US");
            await trial.getByText("发送验证码").click();
            await trial.getByLabel("任意字符").fill("xyz");
            await region.click();
            assert(await trial.locator("dialog.calling-picker").evaluate(el => el.scrollWidth<=el.clientWidth+1));
            if (pictures) await trial.screenshot({path:path.join(pictures,"country-narrow.png"),animations:"disabled"});
            await trial.locator(".calling-picker [data-iso=CA]").click();
            assert.equal(await region.getAttribute("data-iso"),"CA");
            assert.equal(await trial.getByLabel("任意字符").count(),0);
            assert(await trial.getByRole("button",{name:/^\d+ s$/}).isDisabled());
          }
          if (email_otp) {
            const name = trial.getByLabel("邮箱前缀");
            await name.fill("wait");
            await trial.getByLabel("邮箱域名").fill("example.com");
            await trial.getByText("发送验证码").click();
            await trial.getByText("请稍后再试").waitFor();
            assert(await trial.getByRole("button",{name:/^1[567] s$/}).isDisabled());
            await name.fill("changed");
            assert(await trial.getByRole("button",{name:/^1[567] s$/}).isDisabled());
          }
          await trial.getByText("完成",{exact:true}).click();
        } else {
          await trial.locator(".modal").waitFor({state:"hidden"});
          assert.equal(await proceed.count(),0);
        }
        assert.equal(challenges,0);
        if (sms_otp) {
          await trial.route("**/api/bootstrap", route => route.fulfill({json:{features:{sms_otp:true,sms_recovery:true}}}));
          await trial.route("**/api/auth/contact/options", route => route.fulfill({json:{email:["u***@example.com"],phone:["+1********24"]}}));
          await trial.goto(origin+"?accountHelp=recover");
          await trial.getByLabel("用户名").fill("third_user");
          await trial.getByText("下一步",{exact:true}).click();
          await trial.getByText("+1********24",{exact:true}).waitFor();
          await trial.locator(".contact-number button").click();
          await trial.locator(".calling-picker input").fill("+1");
          await trial.locator(".calling-picker [data-iso=US]").click();
          await trial.getByLabel("电话",{exact:true}).fill("2025550124");
          assert(await trial.getByText("发送验证码").isEnabled());
        }
      } finally {
        await trial.close();
      }
    }
    assert.deepEqual(errors, []);
    console.log("JobsIM contact security · registration, recovery, support, profile, password feedback passed");
  } finally {
    await browser?.close();
    await vite.close();
  }
})().catch(err => { console.error(err); process.exitCode = 1; });

