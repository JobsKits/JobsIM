const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { chromium } = require(process.env.JOBSIM_PLAYWRIGHT_MODULE || "playwright");

function version(file, pattern) {
  const source = fs.readFileSync(path.resolve(__dirname, "../../../../项目代码/大前端代码", file), "utf8");
  const result = source.match(pattern);
  assert.ok(result, "Check database version declaration in " + file);
  return result[1];
}

// Recheck the embedded SQLite engine when switching either driver package.
function databaseVersions() {
  const gradle = "移动端代码/Android/app/build.gradle.kts";
  const harmony = "移动端代码/HarmonyOS/build-profile.json5";
  const bundled = version(gradle, /androidx\.sqlite:sqlite-bundled:([\d.]+)/);
  const cli = version("CLI端代码/go.mod", /modernc\.org\/sqlite\s+(v[\d.]+)/);
  assert.equal(bundled, "2.7.1", "Recheck Android SQLite in libsqliteJni.so");
  assert.equal(cli, "v1.62.0", "Recheck CLI SQLITE_VERSION in modernc.org/sqlite");
  return [
    ["Web / H5", "IndexedDB", version("PC／Web端代码/Web/Src/StorageDatabase.ts", /indexedDB\.open\("JobsIM",\s*(\d+)/)],
    ["iOS", "SQLite 3", "GRDB.swift " + version("移动端代码/iOS/Podfile.lock", /GRDB\.swift \(([\d.]+)\)/)],
    ["Android", "SQLite 3.50.1", "Room " + version(gradle, /androidx\.room:room-runtime:([\d.]+)/),
      "sqlite-bundled " + bundled, version("移动端代码/Android/app/src/main/java/com/jobs/im/Store.kt", /@Database\([\s\S]*?version\s*=\s*(\d+)/)],
    ["HarmonyOS", "RDB (SQLite)", version(harmony, /"compatibleSdkVersion":\s*"[^"]+\((\d+)\)/),
      version(harmony, /"targetSdkVersion":\s*"[^"]+\((\d+)\)/)],
    [null, "SQLite 3.54.1", "modernc.org/sqlite " + cli, version("CLI端代码/cmd/jobsim/store.go", /PRAGMA user_version=(\d+)/)],
    [null, "PostgreSQL 19.x", "PostgreSQL 18.x"],
  ];
}

async function verify(browser, url) {
  const page = await browser.newPage({ locale: "zh-CN", reducedMotion: "reduce" });
  const expected = databaseVersions();
  await page.goto(url.href);
  const translations = await page.evaluate(async () => (await import("./translations.js")).translations);
  assert.equal(Object.keys(translations).length, 10);
  const section = page.locator('.hero[data-story="1"] .hero-copy section#databases:not([inert])');
  const link = page.locator('.characteristics a[href="#databases"]');
  const copyOf = locator => locator.locator("[data-i18n]").evaluateAll(nodes =>
    nodes.map(el => [el.dataset.i18n, el.textContent]));
  await link.click();
  await page.waitForURL("**/#databases");
  await section.waitFor();
  assert.ok(await section.evaluate(el => {
    const top = el.getBoundingClientRect().top;
    return top >= document.querySelector(".masthead").getBoundingClientRect().bottom && top < innerHeight;
  }));
  const disclosures = section.locator(".database-list details");
  assert.equal(await disclosures.count(), expected.length);
  for (const disclosure of await disclosures.all()) {
    if (!(await disclosure.evaluate(el => el.open))) await disclosure.locator("summary").click();
    assert.ok(await disclosure.locator("p").isVisible());
  }
  for (const [locale, labels] of Object.entries(translations)) {
    await page.selectOption("#language-choice", locale);
    assert.equal(await link.textContent(), labels.seeDatabases);
    for (const key of ["mobileDbIntro", "mobileDbChart", "mobileDbExamples", "mobileDbScope", "kitsTimeLimitBody"]) {
      assert.ok(labels[key]?.trim(), locale + " missing " + key);
      assert.equal(await page.locator(`#middleware [data-i18n="${key}"]`).textContent(), labels[key]);
    }
    for (const [key, value] of await copyOf(section)) {
      assert.ok(labels[key]?.trim(), locale + " missing " + key);
      assert.equal(value, labels[key]);
    }
    const rows = await section.locator(".database-list > div").evaluateAll(nodes =>
      nodes.map(el => [el.querySelector("dt").textContent, el.querySelector("summary strong").textContent,
        el.querySelector("details[open] p").textContent.replace(/\s+/g, " ").trim()]));
    assert.equal(rows.length, expected.length);
    expected.forEach(([platform, engine, ...details], i) => {
      const [title, name, info] = rows[i];
      assert.equal(title, platform ?? (i === 4 ? labels.databaseCLI : labels.databaseServer));
      assert.equal(name, engine);
      for (const detail of details) assert.ok(info.includes(detail), locale + " " + title + " missing " + detail);
      if ([0, 2, 4].includes(i)) assert.ok(info.endsWith(labels.databaseSchema + " " + details.at(-1)));
    });
    for (const [width, theme] of [[320, "light"], [390, "dark"], [768, "light"], [1440, "dark"]]) {
      await page.setViewportSize({ width, height: 840 });
      await page.selectOption("#theme-choice", theme);
      assert.equal(await page.locator("html").getAttribute("data-theme"), theme);
      const fits = await section.evaluate(async el => {
        await document.fonts.ready;
        const right = document.querySelector(".website-contact-trigger").getBoundingClientRect().left;
        return [...el.querySelectorAll("h2, p, dt, dd, summary, .database-scroll, .platform-badges li")].every(node =>
          node.scrollWidth <= node.clientWidth + 1 && node.getBoundingClientRect().right <= right);
      });
      assert.ok(fits, locale + " at " + width + "px");
    }
  }
  await page.close();
  const plain = await browser.newPage({ javaScriptEnabled: false });
  await plain.goto(new URL("#databases", url).href);
  for (const [key, value] of await copyOf(plain.locator(".databases"))) {
    assert.equal(value, translations["zh-CN"][key]);
  }
  const sectionText = await plain.locator(".databases").innerText();
  for (const [, engine] of expected) assert.ok(sectionText.includes(engine));
  await plain.close();
}

(async () => {
  const url = new URL("/website/", process.env.JOBSIM_WEB_URL);
  assert.equal(url.protocol, "https:");
  const browser = await chromium.launch({
    executablePath: process.env.BROWSER_EXECUTABLE || "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
  });
  try {
    await verify(browser, url);
    console.log("PASS website database slide, expandable version declarations, 10 locales, 4 widths, light/dark, no JS");
  } finally {
    await browser.close();
  }
})().catch(error => {
  console.error(error);
  process.exitCode = 1;
});
