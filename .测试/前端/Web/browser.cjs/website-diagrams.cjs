const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { chromium } = require(process.env.JOBSIM_PLAYWRIGHT_MODULE || "playwright");

async function checkReadmeAlignment(page) {
  for (const id of ["deployment", "architecture"]) {
    const controls = page.locator(`section#${id}[aria-labelledby="${id}-title"] .deployment-controls`);
    const row = await controls.boundingBox();
    const link = await controls.getByRole("link").boundingBox();
    assert.ok(Math.abs(row.x + row.width - link.x - link.width) < 1, `${id} README should align right`);
  }
}

async function checkCharts(browser, webURL, out) {
  const url = new URL("/website/", webURL);
  const page = await browser.newPage({ viewport: { width: 1440, height: 900 } });
  let releaseRenderer;
  const rendererGate = new Promise((resolve) => { releaseRenderer = resolve; });
  let rendererRequests = 0;
  const errors = [];
  page.on("pageerror", (error) => errors.push(error.message));
  await page.route("**/website/mermaid.min.js", async (route) => {
    rendererRequests++;
    await rendererGate;
    await route.continue();
  });
  try {
    await page.goto(url.href);
    await page.selectOption("#language-choice", "zh-CN");
    const messages = await page.evaluate(async () => (await import("./translations.js")).translations["zh-CN"]);
    const loading = page.locator("#deployment-chart-status");
    assert.equal(await loading.locator("[role=status]").textContent(), messages.diagramPending);
    assert.equal(rendererRequests, 0, "Browsing the top should not request the renderer");
    await page.locator("#deployment-chart").scrollIntoViewIfNeeded();
    await loading.getByText(messages.diagramLoading, { exact: true }).waitFor();
    assert.equal(await page.locator("#deployment-chart").getAttribute("aria-busy"), "true");
    if (out) await page.screenshot({ path: path.join(out, "website-diagram-loading.png") });
    releaseRenderer();
    await page.locator("#deployment-chart svg").waitFor();
    await loading.waitFor({ state: "hidden" });
    assert.equal(await page.locator("#deployment-chart").getAttribute("aria-busy"), "false");
    await page.selectOption("#deployment-system", "Ubuntu");
    await page.locator('#deployment-chart svg[aria-label^=Ubuntu]').waitFor();
    assert.match(await page.locator("#deployment-readme").getAttribute("href"), /Ubuntu\/README[.]md#deployment-flow$/);
    await page.locator("#architecture-chart").scrollIntoViewIfNeeded();
    await page.locator("#architecture-chart svg").waitFor();
    await page.selectOption("#architecture-topic", "forwarding");
    await page.locator('#architecture-chart svg[aria-label^="转发引用生命周期"]').waitFor();
    await checkReadmeAlignment(page);
    await page.locator('#middleware #jobs-mobile-db [data-i18n="mobileDbChart"]').click();
    await page.locator('#architecture-chart svg[aria-label^="JobsMobileDB"]').waitFor();
    assert.match(await page.locator("#architecture-readme").getAttribute("href"), /README[.]md#jobs-mobile-db-architecture$/);
    await checkReadmeAlignment(page);
    const lightChart = await page.locator("#architecture-chart svg").getAttribute("id");
    await page.selectOption("#theme-choice", "dark");
    await page.locator(`#architecture-chart svg:not([id="${lightChart}"])`).waitFor();
    assert.equal(await page.locator("html").getAttribute("data-theme"), "dark");
    assert.equal(rendererRequests, 1, "Both diagrams should share the same renderer");
    assert.deepEqual(errors, []);
    if (out) {
      await page.locator("#architecture-chart").scrollIntoViewIfNeeded();
      await page.screenshot({ path: path.join(out, "website-diagram-ready.png") });
    }
  } finally {
    releaseRenderer();
    await page.close();
  }

  const withoutJS = await browser.newPage({ javaScriptEnabled: false, viewport: { width: 420, height: 780 } });
  try {
    await withoutJS.goto(new URL("#deployment", url).href);
    await withoutJS.locator("#deployment-chart-status [role=status]").waitFor();
    await checkReadmeAlignment(withoutJS);
    assert.match(await withoutJS.locator("#deployment-readme").getAttribute("href"), /MacOS\/README[.]md#deployment-flow$/);
  } finally {
    await withoutJS.close();
  }

  const withoutObserver = await browser.newPage();
  try {
    await withoutObserver.addInitScript(() => { window.IntersectionObserver = undefined; });
    await withoutObserver.goto(new URL("#jobs-mobile-db-architecture", url).href);
    await withoutObserver.locator('#architecture-chart svg[aria-label^="JobsMobileDB"]').waitFor();
    assert.equal(await withoutObserver.inputValue("#architecture-topic"), "mobile-db");
  } finally {
    await withoutObserver.close();
  }

  for (const filename of ["mermaid.min.js", "architecture-flowcharts.json"]) {
    const retryPage = await browser.newPage({ locale: "en-US", viewport: { width: 420, height: 780 } });
    let attempts = 0;
    await retryPage.route(`**/website/${filename}`, (route) => {
      attempts++;
      return attempts === 1 ? route.abort() : route.continue();
    });
    try {
      await retryPage.goto(new URL("#architecture", url).href);
      const messages = await retryPage.evaluate(async () => (await import("./translations.js")).translations.en);
      const failed = retryPage.locator("#architecture-chart-status");
      await failed.getByText(messages.deploymentUnavailable, { exact: true }).waitFor();
      assert.match(await retryPage.getByRole("link", { name: messages.architectureReadme }).getAttribute("href"), /README[.]md#flows$/);
      if (out && filename === "mermaid.min.js") await retryPage.screenshot({ path: path.join(out, "website-diagram-error.png") });
      await failed.getByRole("button", { name: messages.diagramRetry }).click();
      await retryPage.locator("#architecture-chart svg").waitFor();
      await failed.waitFor({ state: "hidden" });
      assert.equal(attempts, 2);
    } finally {
      await retryPage.close();
    }
  }
}

(async () => {
  const webURL = process.env.JOBSIM_WEB_URL;
  const out = process.env.JOBSIM_WEB_OUTPUT;
  if (!webURL) throw new Error("Set JOBSIM_WEB_URL to the isolated HTTPS site serving a production Web build");
  if (out) fs.mkdirSync(out, { recursive: true });
  const browser = await chromium.launch({
    executablePath: process.env.BROWSER_EXECUTABLE || "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
  });
  try {
    await checkCharts(browser, webURL, out);
    console.log("PASS website diagrams: cold lazy load, scroll, deep link, selector, theme, renderer retry, data retry, observer fallback and no-script fallback");
  } finally {
    await browser.close();
  }
})().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
