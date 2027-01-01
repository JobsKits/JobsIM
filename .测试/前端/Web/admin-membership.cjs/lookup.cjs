// Created by Jobs on 2026年12月23日，星期三.
// 挂载真实搜索、收藏和鉴权客户端。所有业务请求都在浏览器内拦截，分别模拟基础版及标准版响应。
const assert = require("node:assert/strict");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const { pathToFileURL } = require("node:url");
const { chromium } = require(process.env.JOBSIM_PLAYWRIGHT_MODULE || "playwright");
const web = path.resolve(__dirname, "../../../../项目代码/大前端代码/PC／Web端代码/Web");
const shots = process.env.JOBSIM_MEMBERSHIP_SCREENSHOTS;
const conversationId = "11111111-1111-4111-8111-111111111111";
const family = "22222222-2222-4222-8222-222222222222";
const query = "发票 A + B & €";
const cursor = "page/2+token==";
const plan = { version: "7", level: 3, name: "LongNameWithoutSpacesForLayoutChecks", search: 172, favorites: 200 };

const fixture = `
import React, {useState} from "react";
import {createRoot} from "react-dom/client";
import MessageLookup from "/Src/MessageLookup";
import {translate} from "/Src/i18n";
import {api} from "/Src/api";
import {configureAuthProtocol,rememberPublicAuth} from "/Src/AuthSession";
import "/Src/styles.css";
const deploymentId = "33333333-3333-4333-8333-333333333333";
const until = "2099-01-01T00:00:00Z";
configureAuthProtocol(true, deploymentId);
rememberPublicAuth({ deploymentId, familyId:"${family}", userId:"44444444-4444-4444-8444-444444444444",
  username:"member", deviceId:"55555555-5555-4555-8555-555555555555", sourceContextId:"personal",
  refreshGeneration:"1", restoreEpoch:"1", accessExpiresAt:until, idleExpiresAt:until, absoluteExpiresAt:until });
const kind = location.hash === "#favorites" ? "favorites" : "search";
function Lookup({initial}) {
  const [features,setFeatures] = useState(initial);
  const [locale,setLocale] = useState("zh-CN");
  const [error,setError] = useState("");
  const t = key => translate(locale,key);
  window.fixture = {setLocale,setFeatures, t};
  document.documentElement.lang = locale;
  const content = <MessageLookup kind={kind} t={t} cached={[]} conversationId={kind === "search" ? "${conversationId}" : undefined}
    membershipLocale={features.membership_policy ? locale : undefined} date={value=>value} text={row=>row.text}
    onChoose={async()=>{}} onError={reason=>setError(reason.code || reason.message)}/>;
  return <div className="app">
    <output>{error}</output>
    {kind === "search" ?
      <div className="modal-overlay"><div className="modal"><h2>{t("search")}</h2>{content}</div></div>
      : <aside className="sidebar"><div className="conversation-list">{content}</div></aside>}
  </div>;
}
api("/capabilities").then(value => createRoot(document.querySelector("#root")).render(<Lookup initial={value.features}/>));`;

async function main() {
  const {createServer} = await import(pathToFileURL(path.join(web, "node_modules/vite/dist/node/index.js")).href);
  const id = path.join(web, "__lookup_test.tsx");
  const cacheDir = fs.mkdtempSync(path.join(os.tmpdir(), "jobsim-lookup-"));
  const vite = await createServer({
    root:web, publicDir:path.join(web, "Public"), configFile:false, cacheDir, logLevel:"error",
    server:{ host:"127.0.0.1", port:0, watch:null },
    plugins:[{
      name:"lookup-fixture",
      resolveId:name => name === "/__lookup_test.tsx" ? id : undefined,
      load:name => name === id ? fixture : undefined,
      configureServer(server) {
        server.middlewares.use((req,res,next) => {
          if (req.url !== "/") return next();
          res.setHeader("Content-Type","text/html");
          res.end('<!doctype html><meta name="viewport" content="width=device-width,initial-scale=1"><div id="root"></div><script type="module" src="/__lookup_test.tsx"></script>');
        });
      },
    }],
  });
  let browser;
  try {
    await vite.listen();
    const origin = "http://127.0.0.1:" + vite.httpServer.address().port;
    browser = await chromium.launch({headless:true, executablePath:process.env.BROWSER_EXECUTABLE});
    const page = await browser.newPage({viewport:{width:1280,height:800}});
    page.setDefaultTimeout(5000);
    const errors = [], calls = [];
    let features = {}, membership = plan, checks = 0, rejection = "";
    page.on("pageerror", error => { console.error(error); errors.push(error.message); });
    await page.route("**/*", route => {
      const request = route.request();
      const url = new URL(request.url());
      const name = url.pathname;
      if (url.origin !== origin || request.method() !== "GET") {
        errors.push(request.method() + " " + url.pathname);
        return route.abort();
      }
      if (!name.startsWith("/api/")) return route.continue();
      const send = (json, status=200) => route.fulfill({json,status});
      if (name === "/api/capabilities") return send({features});
      if (request.headers()["x-jobsim-auth-family"] !== family) errors.push("Unexpected auth family");
      if (name === "/api/me/membership") {
        checks++;
        return membership ? send(membership) : send({error:{code:"SERVICE_UNAVAILABLE"}},503);
      }
      if (name !== "/api/search" && name !== "/api/favorites") {
        errors.push(name);
        return route.abort();
      }
      const params = Object.fromEntries(url.searchParams);
      calls.push({ name, ...params });
      if (rejection && +params.limit > 100) {
        const status = rejection === "INVALID_LIMIT" ? 400 : rejection === "DEPENDENCY_UNAVAILABLE" ? 503 : 403;
        return send({error:{code:rejection}},status);
      }
      const item = (n) => ({
        id:"00000000-0000-4000-8000-00000000000" + n, conversationId, version:"1", text:"Result " + n,
        createdAt:"2026-12-23", deleted:false, type:"text", favorite:name === "/api/favorites",
      });
      return send({items:params.cursor ? [item(1),item(2)] : [item(1)], cursor:params.cursor ? "" : cursor, hasMore:!params.cursor});
    });
    const controls = page.locator(".lookup-membership");
    const size = controls.locator("select");
    const first = page.getByText("Result 1", {exact:true});
    const loadMore = page.locator(".load-more");
    const field = page.locator('input[name="q"]');
    const visit = async (kind) => {
      await page.goto("about:blank");
      await page.goto(origin + "/#" + kind);
      if (kind === "search") {
        await field.fill(query);
        await field.press("Enter");
      }
      await first.waitFor();
      await loadMore.waitFor();
    };
    const setSize = async (value, kind="search") => {
      const loaded = page.waitForResponse(response => {
        const url = new URL(response.url());
        return url.pathname === "/api/" + kind && url.searchParams.get("limit") === String(value);
      });
      await size.selectOption(String(value));
      await loaded;
      await page.locator(".load-more:enabled").waitFor();
    };
    const base = { name:"/api/search", limit:"50", q:query, conversationId };
    await visit("favorites");
    assert.deepEqual(calls.at(-1),{name:"/api/favorites",limit:"50"});
    await visit("search");
    assert.deepEqual(calls.at(-1),base);
    assert.equal(checks,0);
    assert.equal(await controls.count(),0);

    features = { membership_policy:true };
    await visit("search");
    await controls.waitFor();
    assert.equal(await controls.locator("span").innerText(),"免费等级 3 · " + plan.name);
    assert.deepEqual(await size.locator("option").allTextContents(),["50","100","172"]);
    await setSize(100);
    assert.deepEqual(calls.at(-1),{...base,limit:"100"});
    await setSize(172);
    assert.deepEqual(calls.at(-1),{...base,limit:"172"});
    await field.fill("尚未提交的查询");
    const beforeLanguages = checks;
    await page.setViewportSize({width:320,height:700});
    for (const locale of ["zh-CN","zh-TW","bo","en","ja","fr","es","de","ru","ko"]) {
      await page.evaluate(language => {
        document.documentElement.dataset.theme = ["en","de","bo","ja","es"].includes(language) ? "dark" : "light";
        window.fixture.setLocale(language);
      },locale);
      await page.waitForFunction(language => document.documentElement.lang === language,locale);
      const title = await controls.locator("span").innerText();
      if (locale === "en") assert.equal(title,"Free level 3 · " + plan.name);
      assert.equal(await size.inputValue(),"172");
      const bounds = await size.boundingBox();
      assert(bounds && bounds.x >= 0 && bounds.x + bounds.width <= 320, locale + " narrow dropdown");
      assert(await controls.evaluate(el => el.scrollWidth <= el.clientWidth + 1),locale + " label overflow");
      if (shots && locale === "de") {
        console.log("Screenshots",shots);
        await page.screenshot({path:path.join(shots,"lookup-search.png")});
      }
    }
    assert.equal(checks,beforeLanguages);
    rejection = "MEMBERSHIP_LIMIT";
    await loadMore.click();
    await page.getByText("Result 2",{exact:true}).waitFor();
    assert.deepEqual(calls.slice(-2),[{...base,limit:"172",cursor},{...base,cursor}]);
    assert.equal(await page.locator(".saved-row").count(),2);
    assert.equal(await field.inputValue(),"尚未提交的查询");
    assert.equal(await controls.count(),0);
    assert.equal(await page.locator("output").innerText(),"");

    rejection = "";
    await visit("favorites");
    await controls.waitFor();
    assert.deepEqual(await size.locator("option").allTextContents(),["50","100","200"]);
    await setSize(200,"favorites");
    assert.deepEqual(calls.at(-1),{name:"/api/favorites",limit:"200"});
    if (shots) await page.screenshot({path:path.join(shots,"lookup-favorites.png")});
    rejection = "DEPENDENCY_UNAVAILABLE";
    await loadMore.click();
    await page.getByText("Result 2",{exact:true}).waitFor();
    assert.deepEqual(calls.slice(-2),[
      {name:"/api/favorites",limit:"200",cursor},{name:"/api/favorites",limit:"50",cursor},
    ]);
    assert.equal(await controls.count(),0);
    rejection = "";
    await visit("search");
    await setSize(172);
    await page.evaluate(() => window.fixture.setFeatures({ membership_policy:false }));
    await controls.waitFor({state:"detached"});
    const beforeDisabled = checks;
    await loadMore.click();
    await page.getByText("Result 2",{exact:true}).waitFor();
    assert.deepEqual(calls.at(-1),{...base,cursor});
    assert.equal(checks,beforeDisabled);

    for (const status of [null,{...plan,search:0},{...plan,search:201}]) {
      membership = status;
      await visit("search");
      assert.deepEqual(calls.at(-1),base);
      assert.equal(await controls.count(),0);
      assert.equal(await page.locator("output").innerText(),"");
    }
    membership = plan;
    await visit("search");
    await setSize(172);
    rejection = "INVALID_LIMIT";
    await loadMore.click();
    await page.getByText("Result 2",{exact:true}).waitFor();
    assert.deepEqual(calls.slice(-2),[{...base,limit:"172",cursor},{...base,cursor}]);
    rejection = "";
    await visit("search");
    await setSize(172);
    const beforeDenied = calls.length;
    rejection = "FORBIDDEN";
    await loadMore.click();
    await page.locator("output").filter({hasText:"FORBIDDEN"}).waitFor();
    assert.equal(calls.length,beforeDenied+1);
    assert.equal(await page.locator(".saved-row").count(),0);
    assert.deepEqual(errors,[]);
    console.log("PASS MessageLookup, Chrome",browser.version(),"10 locales at 320px, both page types, local HTTP fixtures only");
  } finally {
    await browser?.close();
    await vite.close();
    fs.rmSync(cacheDir,{recursive:true,force:true});
  }
}
main().catch(error => { console.error(error); process.exitCode=1; });
