// Created by Jobs on 2026年12月30日，星期三.
// Exercise the shipped request code in Chrome, with an in-memory build and an isolated transport.
const assert = require("node:assert/strict");
const { createRequire } = require("node:module");
const path = require("node:path");
const { pathToFileURL } = require("node:url");
const { test } = require("node:test");

const root = path.resolve(__dirname, "../../../..");
const web = path.join(root, "项目代码/大前端代码/PC／Web端代码/Web");
const { chromium } = createRequire(path.join(root, ".官网/package.json"))("playwright-core");

async function fixture(browser, configured = "") {
  const vite = createRequire(path.join(web, "package.json")).resolve("vite");
  const { build } = await import(pathToFileURL(vite).href);
  const entry = path.join(web, "Src/SupportClientFixture.ts");
  const bundle = await build({
    root: web, configFile: false, envFile: false, publicDir: false, logLevel: "error",
    define: { "import.meta.env.VITE_JOBSIM_VERSION": JSON.stringify(configured) },
    plugins: [{
      name: "support-client-fixture",
      resolveId: id => id === entry ? id : null,
      load: id => id === entry ? 'import * as auth from "./AuthSession"; import * as client from "./api"; window.auth = auth; window.client = client;' : null,
    }],
    build: { write: false, rolldownOptions: { input: entry, output: { entryFileNames: "assets/index-[hash].js" } } },
  });
  const script = bundle.output.find(file => file.isEntry);
  const page = await browser.newPage();
  await page.route("**/*", route => {
    const pathname = new URL(route.request().url()).pathname;
    if (pathname === "/") return route.fulfill({ contentType: "text/html", body: '<script type="module" src="/' + script.fileName + '"></script>' });
    if (pathname === "/" + script.fileName) return route.fulfill({ contentType: "text/javascript", body: script.code });
    return route.abort();
  });
  await page.goto("https://127.0.0.1/");
  await page.evaluate(() => {
    window.reports = [];
    window.requests = [];
    window.login = () => {
      const expires = new Date(Date.now() + 7200000).toISOString();
      auth.configureAuthProtocol(true, "fixture");
      auth.rememberPublicAuth({
        deploymentId: "fixture", familyId: crypto.randomUUID(), refreshGeneration: "1", sourceContextId: "personal",
        restoreEpoch: "1", userId: crypto.randomUUID(), deviceId: crypto.randomUUID(), username: "fixture",
        accessExpiresAt: expires, idleExpiresAt: expires, absoluteExpiresAt: expires,
      });
    };
    window.trace = crypto.randomUUID();
    window.outcome = "http";
    window.fetch = async (url, options) => {
      const headers = Object.fromEntries(options.headers);
      if (url === "/api/auth/csrf") {
        if (window.beforeProof) await window.beforeProof();
        return Response.json({ csrfToken: "fixture-proof" });
      }
      if (url === "/api/support/logs/client") {
        reports.push({ headers, body: JSON.parse(options.body), redirect: options.redirect, referrer: options.referrerPolicy });
        if (window.delayReport) await new Promise(resolve => { window.finishReport = resolve; });
        return Response.json({}, { status: 503, headers: { "X-JobsIM-Trace-ID": trace } });
      }
      requests.push({ url, headers });
      if (outcome === "network") throw new TypeError("network failure");
      if (outcome === "hang") return new Promise((_, reject) => {
        options.signal.addEventListener("abort", () => reject(options.signal.reason));
        window.cancelCaller?.();
      });
      if (outcome === "ok") return Response.json({ ok: true });
      return Response.json({ error: { code: "TEST", message: "private message" } },
        { status: 503, headers: { "X-JobsIM-Trace-ID": trace } });
    };
    window.run = async (path, options = {}, timeout = 3000) => {
      try { await client.api(path, options, timeout); return "ok"; }
      catch (error) { return error.code || error.name; }
    };
  });
  return { page, hash: /index-([\w-]+)\.js$/.exec(script.fileName)[1] };
}

test("Web client reports only authorized, bounded diagnostics", { timeout: 30000 }, async () => {
  const browser = await chromium.launch({ channel: "chrome", headless: true });
  try {
    const { page, hash } = await fixture(browser);
    const reports = () => page.evaluate(() => window.reports);
    const wait = n => page.waitForFunction(count => window.reports.length >= count, n, { timeout: 3000 });

    const family = await page.evaluate(async () => {
      await run("/contacts");
      login();
      for (const path of ["/admin/users", "/auth/context", "/support/logs/query", "/host/key", "/contacts-admin", "/conversations/id/location"])
        await run(path);
      window.delayReport = true;
      return auth.authSnapshot().auth.familyId;
    });
    assert.equal(await page.evaluate(() => run("/messages/id?secret=private")), "TEST");
    await wait(1);
    const [first] = await reports();
    assert.equal(first.headers["x-jobsim-client"], "web");
    assert.equal(first.headers["x-jobsim-version"], "web-" + hash);
    assert.equal(first.headers["x-jobsim-auth-family"], family);
    assert.equal(first.headers["x-csrf-token"], "fixture-proof");
    assert.equal(first.redirect, "error");
    assert.equal(first.referrer, "no-referrer");
    assert.equal(first.body.traceId, await page.evaluate(() => trace));
    assert.deepEqual(Object.keys(first.body).sort(), ["durationMs", "traceId"]);
    assert.ok(Number.isInteger(first.body.durationMs) && first.body.durationMs >= 0);
    await page.evaluate(async () => {
      window.delayReport = false;
      window.finishReport();
      window.outcome = "network";
      window.beforeProof = () => { delete window.beforeProof; throw new TypeError("offline before CSRF"); };
      await run("/conversations/id/messages?secret=private", client.json("POST", { body: "private message" }));
      await run("/media", client.json("POST", { attachment: "private image" }));
      await run("/conversations/id");
      await run("/contacts");
      await run("/sync/page");
      window.outcome = "hang";
      const controller = new AbortController();
      window.cancelCaller = () => controller.abort();
      await run("/media", { signal: controller.signal });
      delete window.cancelCaller;
      await run("/contacts", {}, 100);
    });
    assert.equal((await reports()).length, 1);
    await page.evaluate(() => dispatchEvent(new Event("online")));
    await wait(7);
    const restored = (await reports()).slice(1).map(item => item.body);
    assert.deepEqual(restored.map(body => [body.service, body.action]), [
      ["message", "send"], ["media", "upload"], ["conversation", "request"],
      ["directory", "request"], ["sync", "sync"], ["directory", "request"],
    ]);
    for (const body of restored) {
      assert.deepEqual(Object.keys(body).sort(), ["action", "at", "durationMs", "service"]);
      assert.ok(Number.isFinite(Date.parse(body.at)) && Number.isInteger(body.durationMs) && body.durationMs >= 0 && body.durationMs <= 300000);
    }

    await page.evaluate(async () => {
      window.outcome = "network";
      await run("/media");
      login();
      dispatchEvent(new Event("online"));
      await run("/sync/page");
      client.resetRequestContext();
      dispatchEvent(new Event("online"));
      await run("/contacts");
      const realNow = Date.now;
      Date.now = () => realNow() + 3600000;
      dispatchEvent(new Event("online"));
      Date.now = realNow;
      window.outcome = "http";
      window.beforeProof = () => { login(); delete window.beforeProof; };
      await run("/messages/id");
      await new Promise(resolve => setTimeout(resolve, 80));
    });
    assert.equal((await reports()).length, 7, "stale, expired or wrong-family report");

    await page.evaluate(async () => {
      window.outcome = "network";
      for (let i = 0; i < 16; i++) await run("/media");
      window.outcome = "ok";
      await run("/contacts");
    });
    await wait(19);
    assert.equal((await reports()).length, 19);
    const stored = await page.evaluate(() => JSON.stringify([localStorage, sessionStorage]));
    assert.ok(!stored.includes(first.body.traceId) && !stored.includes("durationMs"));
    await page.close();

    const configured = await fixture(browser, "2.3.4-beta.1");
    const version = await configured.page.evaluate(async () => {
      window.outcome = "ok";
      await run("/bootstrap");
      return requests[0].headers["x-jobsim-version"];
    });
    assert.equal(version, "2.3.4-beta.1");
  } finally {
    await browser.close();
  }
});
