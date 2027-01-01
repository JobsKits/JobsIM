// Created by Jobs on 2026年12月23日，星期三.
// 运行实际管理工作台和鉴权客户端，仅在本地拦截 HTTP 请求，不访问部署或使用真实凭据。
const assert = require("node:assert/strict");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const { pathToFileURL } = require("node:url");
const { chromium } = require(process.env.JOBSIM_PLAYWRIGHT_MODULE || "playwright");
const web = path.resolve(__dirname, "../../../../项目代码/大前端代码/PC／Web端代码/Web");
const shots = process.env.JOBSIM_MEMBERSHIP_SCREENSHOTS;
const first = "11111111-1111-4111-8111-111111111111";
const second = "22222222-2222-4222-8222-222222222222";
const postgres = process.argv.includes("--postgres");
const actor = postgres ? process.env.JOBS_IM_TEST_ACTOR : "33333333-3333-4333-8333-333333333333";
const family = "44444444-4444-4444-8444-444444444444";
const at = "2026-12-23T00:00:00Z";
assert.match(actor, /^[0-9a-f-]{36}$/);
const fixture = `
import React, { useState } from "react";
import { createRoot } from "react-dom/client";
import { translate } from "/Src/i18n";
import { configureAuthProtocol, rememberPublicAuth, blockAuth } from "/Src/AuthSession";
import AdminPanel from "/Src/AdminPanel";
import AdminWorkspace from "/Src/AdminWorkspace";
import "/Src/styles.css";
const user = { id: "${actor}", username: "admin", admin: true };
const deploymentId = "99999999-9999-4999-8999-999999999999";
const until = "2099-12-23T00:00:00Z";
configureAuthProtocol(true, deploymentId);
rememberPublicAuth({ familyId: "${family}", deploymentId, userId: user.id, username: user.username,
  deviceId: "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa", refreshGeneration:"1", restoreEpoch:"1",
  sourceContextId:"personal", accessExpiresAt: until, idleExpiresAt: until, absoluteExpiresAt: until });
function Panel() {
  const [locale, setLocale] = useState("zh-CN"), [theme, setTheme] = useState("light");
  const [write, setWrite] = useState(true), [otp, setOTP] = useState(${!postgres});
  const [notice, setNotice] = useState("");
  document.documentElement.lang = locale;
  document.documentElement.dataset.theme = theme;
  const t = key => translate(locale, key);
  window.fixture = {t, setWrite, setOTP, logout: () => blockAuth("AUTH_CONTEXT_CHANGED")};
  return <div className="app admin-entry">
    <output>{notice}</output>
    <AdminWorkspace t={t} locale={locale} onLocale={setLocale} theme={theme} onTheme={setTheme}
      booted user={user} blocked={false} reportsEnabled={false} websiteContactEnabled
      onSignIn={()=>{}} onSignOut={()=>{}}>
      {section => section === "website-contact" ? <p>Contact</p> : <AdminPanel t={t} actorId={user.id} canWrite={write} reportsEnabled={false}
        requiresAdminOTP={otp} workspaceSection={section} onNotice={setNotice} onFeatures={()=>{}}/>}
    </AdminWorkspace>
  </div>;
}
createRoot(document.querySelector("#root")).render(<Panel/>);`;

async function main() {
  const { createServer } = await import(pathToFileURL(path.join(web, "node_modules/vite/dist/node/index.js")).href);
  const id = path.join(web, "__membership_test.tsx");
  const cacheDir = fs.mkdtempSync(path.join(os.tmpdir(), "jobsim-membership-"));
  const vite = await createServer({
    root: web, publicDir: path.join(web, "Public"), configFile: false, cacheDir,
    server: { host: "127.0.0.1", port: 0, watch: null }, logLevel: "error",
    plugins: [{
      name: "membership-test",
      resolveId: name => name === "/__membership_test.tsx" ? id : undefined,
      load: name => name === id ? fixture : undefined,
      configureServer(server) {
        server.middlewares.use((req, res, next) => {
          if (req.url !== "/") return next();
          res.setHeader("Content-Type", "text/html");
          res.end('<!doctype html><meta name="viewport" content="width=device-width,initial-scale=1"><div id="root"></div><script type="module" src="/__membership_test.tsx"></script>');
        });
      },
    }],
  });
  let browser;
  try {
    await vite.listen();
    const origin = "http://127.0.0.1:" + vite.httpServer.address().port;
    browser = await chromium.launch({ headless: true, executablePath: process.env.BROWSER_EXECUTABLE });
    const page = await browser.newPage({ viewport: { width: 1280, height: 940 } });
    const failures = [];
    page.setDefaultTimeout(6500);
    page.on("pageerror", error => { failures.push(error.message); console.error(error.message); });
    page.on("console", entry => {
      if (entry.type() === "error" && entry.text().includes("same key")) failures.push(entry.text());
    });
    let discard = true;
    page.on("dialog", dialog => discard ? dialog.accept() : dialog.dismiss());
    if (postgres) {
      await require("./postgres.cjs")(page, origin, actor);
      assert.deepEqual(failures, []);
      return;
    }
    const revisions = [{version: "2", actorId: actor, activatedAt: at}, {version: "1", actorId: actor, activatedAt: at}];
    let live = {
      version: "2", enabled: { search: true, favorites: true }, history: revisions, maxLevel: 3,
      levels: [0, 1, 2, 3].map(i => ({name: String(i), search: i === 1 ? 150 : 0, favorites: 0})),
      assignments: [{userId: first, level: 3, expiresAt: null}],
    };
    let on = false, failPreview = "", lostResponses = 2, reads = 0, expired = false, failRead = false;
    const previews = [], writes = [], proofs = [];
    await page.route("**/*", async route => {
      const req = route.request(), url = new URL(req.url()), name = url.pathname;
      if (url.origin !== origin) { failures.push("external URL"); return route.abort(); }
      if (!name.startsWith("/api/")) return route.continue();
      const send = (json, status = 200) => route.fulfill({ status, json });
      const reject = (code, status = 409) => send({ error: { code } }, status);
      if (name === "/api/admin/users") return send({ items: [{id:second, username:"second"}] });
      if (name === "/api/admin/monitor") return reject("UNAVAILABLE",503);
      if (name === "/api/capabilities") return send({ features: { membership_policy:on, search:true }, versions:{ search:"1" } });
      if (name === "/api/auth/csrf") return send({ csrfToken: "local-fixture" });
      if (name === "/api/splash") return send({image:null});
      if (req.headers()["x-jobsim-auth-family"] !== family) failures.push("unexpected session");
      if (req.method() !== "GET" && req.headers()["x-csrf-token"] !== "local-fixture") failures.push("missing CSRF");
      if (name === "/api/admin/membership" && req.method() === "GET") {
        reads++;
        if (failRead) return reject("UNAVAILABLE",503);
        return send(url.searchParams.get("version") === "1" ? {
          ...live, version: "1", maxLevel:1, levels:live.levels.slice(0,2), assignments:[],
        } : live);
      }
      const data = req.postDataJSON();
      if (name === "/api/admin/membership/preview" && req.method() === "POST") {
        previews.push(data);
        if (failPreview) return reject(failPreview);
        let search=100, favorites=100;
        return send({
          affectedUsers: data.assignments.length, previewId:"preview-" + previews.length,
          effective:data.levels.map(row => ({
            name:row.name,
            search:live.enabled.search ? (search=row.search || search) : 0,
            favorites:live.enabled.favorites ? (favorites=row.favorites || favorites) : 0,
          })),
        });
      }
      if (name === "/api/auth/step-up") {
        proofs.push(data);
        return send({ authorizationId: "55555555-5555-4555-8555-555555555555" });
      }
      if (name === "/api/admin/membership" && req.method() === "PUT") {
        writes.push(data);
        if (expired) return reject("MEMBERSHIP_PREVIEW_REQUIRED");
        if (lostResponses-- > 0) return lostResponses === 0 ? reject("INTERNAL", 500) : reject("UNKNOWN", 503);
        live = { ...live, version:"3", levels:data.levels, assignments:data.assignments.filter(item => item.level), maxLevel:data.maxLevel };
        return send({ version:"3" });
      }
      if (name === "/api/capabilities/search" && req.method() === "PUT") {
        return send({ name:"search", enabled:false, version:"2", requestId:data.requestId });
      }
      failures.push(name);
      return reject("UNEXPECTED", 404);
    });

    const visit = async () => {
      await page.goto(origin + "/#admin-section-capabilities");
      await page.locator(".setting-line:enabled:visible").first().waitFor();
    };
    const label = key => page.evaluate(key => window.fixture.t(key), key);
    const editor = page.locator(".membership-admin");
    const level = i => editor.locator(".membership-level").nth(i);
    const input = i => level(i).locator("input[type=number]").first();
    const max = editor.locator("select[name=maxLevel]");
    const users = editor.locator(".membership-assignment");
    const add = editor.locator(".membership-add input");
    const preview = editor.locator("fieldset > button[type=submit]");
    const publish = editor.locator(".membership-review button");
    const locales = ["zh-CN","zh-TW","bo","en","ja","fr","es","de","ru","ko"];
    const switchSections = async () => {
      const count = reads;
      for (const section of ["accounts", "workbench", "website-contact", "capabilities"]) {
        const link = page.locator('#admin-menu a[href="#admin-section-' + section + '"]');
        await link.click();
        await page.waitForFunction(element => element.getAttribute("aria-current") === "page", await link.elementHandle());
        assert.equal(await editor.isVisible(), section === "capabilities");
      }
      await publish.waitFor();
      assert.equal(reads, count);
    };
    const open = async () => {
      await page.getByRole("button", {name:await label("membershipTitle")}).click();
      await max.waitFor();
    };
    await visit();
    assert.equal(await page.getByText(await label("membershipTitle")).count(), 0);
    assert.equal(reads, 0);
    on = true;
    await page.reload();
    await open();
    assert.equal(await max.inputValue(), "3");
    assert.equal(await input(2).inputValue(), "150");
    assert(await level(2).locator("input[type=checkbox]").first().isChecked());
    assert(await level(2).locator("input[type=checkbox]").first().isDisabled());
    await input(2).fill("149");
    assert(await preview.isDisabled());
    await input(2).fill("175");
    assert.equal(await input(3).inputValue(), "175");
    await level(2).locator(".membership-reset").click();
    assert.equal(await input(3).inputValue(), "150");
    await max.selectOption("100");
    assert.equal(await editor.locator(".membership-level").count(), 101);
    await max.selectOption("2");
    assert(await preview.isDisabled());
    assert.equal(await users.locator("select").inputValue(), "");
    await users.locator("select").selectOption("2");
    await add.fill(first);
    await editor.locator(".membership-add button").click();
    assert.equal(await editor.locator('[role="alert"]').innerText(), await label("membershipUserError"));
    await add.fill(second);
    await editor.locator(".membership-add button").click();
    await users.last().locator("select").selectOption("1");
    await users.last().locator("input").fill("2020-01-01T12:00");
    assert(await preview.isDisabled());
    await users.last().locator("input").fill("2098-01-01T12:00");
    await preview.click();
    await publish.waitFor();
    assert.equal(proofs.length,0);
    assert.equal(writes.length,0);
    assert.equal(previews[0].levels.length,3);
    assert.equal(previews[0].assignments.length,2);
    assert.equal(await editor.locator(".membership-warning").count(),0);
    assert.equal(await editor.locator(".membership-review h3").innerText(),"受影响的显式分配 · 2");
    await switchSections();
    assert.equal(await max.inputValue(),"2");
    assert.equal(previews.length,1);
    await input(1).fill("170");
    assert.equal(await publish.count(),0);
    failPreview = "VERSION_CONFLICT";
    await preview.click();
    await editor.locator('[role="alert"]').waitFor();
    assert.equal(await editor.locator('[role="alert"]').innerText(), await label("membershipConflict"));
    failPreview = "";
    await preview.click();
    await publish.waitFor();
    assert.equal(await editor.locator("h2").innerText(),"免费会员管理");
    if (shots) {
      console.log("Screenshots", shots);
      await page.evaluate(() => window.scrollTo(0,0));
      await page.screenshot({ path:path.join(shots,"desktop.png"), fullPage:true });
    }
    for (const width of [320, 768, 1280]) {
      await page.setViewportSize({ width, height:800 });
      for (const locale of locales) {
        await page.locator(".admin-entry-tools select").last().selectOption(locale);
        await page.locator(".admin-entry-tools select").first().selectOption(width===320 ? "dark" : "light");
        const title = await editor.locator("h2").innerText();
        assert.equal(title, await label("membershipTitle"));
        if (locale === "en") assert.equal(title, "Free membership");
        assert.equal(await input(1).inputValue(),"170");
        const overflow = await editor.evaluate(el => [...el.querySelectorAll("input,button,select,table,th,td")].some(node => {
          const box=node.getBoundingClientRect();
          return box.x < -1 || box.right > innerWidth + 1;
        }));
        assert(!overflow, "Layout overflow " + width + " / " + locale);
        if (shots && width === 320 && locale === "de") await page.screenshot({ path:path.join(shots,"mobile.png"), fullPage:true });
      }
    }
    await page.locator(".admin-entry-tools select").last().selectOption("en");
    await editor.locator("input[name=otp]").fill("123456");
    await publish.click();
    await editor.locator('[role="alert"]').waitFor();
    assert.equal(writes.length, 2);
    assert.deepEqual(writes[0], writes[1]);
    assert(await max.isDisabled());
    assert.equal(proofs.length,1);
    assert.equal(proofs[0].action,"membership.publish");
    assert.equal(proofs[0].targetId,"membership");
    assert.equal(proofs[0].otp,"123456");
    assert.deepEqual(proofs[0].payload,{...previews.at(-1),previewId:"preview-3"});
    assert.deepEqual(writes[0],{...proofs[0].payload,requestId:proofs[0].requestId,stepUpId:"55555555-5555-4555-8555-555555555555"});
    await switchSections();
    assert.equal(await editor.locator(".membership-error").innerText(),await label("membershipRecheck"));
    assert(await max.isDisabled());
    assert.equal(await publish.innerText(),await label("checkOriginalMessage"));
    discard = false;
    await editor.locator(".membership-heading button").first().click();
    await editor.locator(".membership-heading button").last().click();
    discard = true;
    assert.equal(await publish.innerText(),await label("checkOriginalMessage"));
    await publish.click();
    await editor.locator(".membership-notice").waitFor();
    assert.equal(proofs.length,1);
    assert.deepEqual(writes[2],writes[0]);
    await editor.locator("summary").click();
    await editor.locator(".membership-history button").last().click();
    await page.waitForFunction(() => document.querySelector("select[name=maxLevel]")?.value === "1");
    assert.equal(await users.count(),2);
    assert(await preview.isDisabled());
    await users.first().locator("select").selectOption("0");
    await preview.click();
    await publish.waitFor();
    assert.equal(previews.at(-1).expectedVersion,"3");
    assert.equal(previews.at(-1).assignments[0].level,0);
    assert.equal(writes.length,3);
    await page.evaluate(() => window.fixture.setWrite(false));
    assert(await publish.isDisabled());
    await page.evaluate(() => window.fixture.logout());
    await max.waitFor({ state:"detached" });
    assert.equal(await publish.count(),0);

    live = {
      version:"0", maxLevel:3, enabled:{search:true, favorites:false}, history:[], assignments:[],
      levels:[0,1,2,3].map(i => ({name:String(i),search:0,favorites:0})),
    };
    await page.reload();
    await open();
    assert.equal(await max.inputValue(),"3");
    assert(await level(0).locator("input[type=checkbox]").last().isDisabled());
    await level(0).locator("input[type=checkbox]").first().check();
    await input(0).fill("200");
    assert.equal(await input(3).inputValue(),"200");
    await preview.click();
    await publish.waitFor();
    const warning = editor.locator(".membership-warning");
    assert.equal(await warning.innerText(),"所有默认及到期用户都将使用新的 0 级。");
    assert.equal(await editor.locator(".membership-review h3").innerText(),"受影响的显式分配 · 0");
    const translated = new Set();
    for (const locale of locales) {
      await page.locator(".admin-entry-tools select").last().selectOption(locale);
      assert.equal(await warning.innerText(),await label("membershipBaseWarning"));
      translated.add(await warning.innerText());
      assert.equal(await editor.locator(".membership-disabled").innerText(),await label("membershipDisabled") + " · " + await label("favorites"));
      assert.equal(await editor.locator(".membership-review tbody td").nth(1).innerText(),await label("off"));
    }
    assert.equal(translated.size,locales.length);
    await page.locator(".admin-entry-tools select").last().selectOption("zh-CN");
    expired = true;
    await editor.locator("input[name=otp]").fill("654321");
    await publish.click();
    await editor.locator(".membership-error").waitFor();
    assert.equal(await editor.locator(".membership-error").innerText(), await label("membershipExpired"));
    assert.equal(await publish.count(),0);
    assert.equal(await input(0).inputValue(),"200");
    expired = false;
    await level(0).locator("input[type=checkbox]").first().uncheck();
    await level(0).locator("input[name=level-0]").fill("基础");
    await preview.click();
    await warning.waitFor();
    assert.equal(await warning.innerText(),"所有默认及到期用户都将使用新的 0 级。");
    await editor.locator("input[name=otp]").fill("654321");
    failRead = true;
    const priorWrites = writes.length;
    await publish.click();
    await editor.locator(".membership-error").waitFor();
    assert.equal(await editor.locator(".membership-notice").innerText(),"已发布版本 3");
    assert.equal(await editor.locator(".membership-error").innerText(),"已发布，但刷新失败。请重新加载以查看当前版本。");
    assert.equal(await publish.count(),0);
    failRead = false;
    await editor.locator(".membership-heading button").last().click();
    await max.waitFor();
    assert.equal(await level(0).locator("input[name=level-0]").inputValue(),"基础");
    assert.equal(writes.length,priorWrites + 1);
    await editor.locator(".membership-heading button").first().click();
    await page.evaluate(() => window.fixture.setOTP(false));
    const searchSwitch = page.getByRole("switch", { name: await label("search"), exact: true });
    assert.equal(await searchSwitch.getAttribute("aria-checked"), "true");
    await searchSwitch.click();
    await page.locator(".capability-switches .capability-tip").waitFor();
    assert.equal(await searchSwitch.getAttribute("aria-checked"), "false");
    assert.equal(await page.locator(".admin-operation:visible").count(), 0);
    assert.equal(proofs.at(-1).action,"capability.update");
    assert.equal("otp" in proofs.at(-1),false);
    assert.deepEqual(failures, []);
    console.log("PASS AdminMembership, Chrome", browser.version(), "30 locale/viewport combinations, local HTTP fixtures only");
  } finally {
    await browser?.close();
    await vite.close();
    fs.rmSync(cacheDir, { recursive: true, force: true });
  }
}
main().catch(error => { console.error(error); process.exitCode = 1; });
