import assert from "node:assert/strict";
import { createRequire } from "node:module";
import { cpSync, existsSync, mkdirSync, mkdtempSync, readdirSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const root = fileURLToPath(new URL("../../../", import.meta.url));
const { chromium } = createRequire(join(root, ".官网/package.json"))("playwright-core");
const standard = existsSync(join(root, "项目代码/大前端代码/PC／Web端代码/Web/Src/VideoCallDevices.tsx"));
const temp = mkdtempSync(join(tmpdir(), "JobsIM 断网 "));
const copy = join(temp,"改名后 UI");
const issues = [];
const shotDir = process.env.JOBSIM_UI_SHOTS;
if (shotDir) mkdirSync(shotDir,{recursive:true});
const capture = async (page,name) => {
  if (shotDir) await page.screenshot({path:join(shotDir,name+".png"),fullPage:true});
};
const files = ["index","全端预览","移动端","电脑端","Web端","登录注册","管理端","命令行","搜索与收藏","内部日志平台"];
if (standard) files.push("通话设备");
const entry = name => pathToFileURL(join(copy,name+".html")).href;
const nav = async (page, route) => {
  await page.locator('[data-route="'+route+'"]').click();
  await page.locator('html[data-view="'+route+'"]').waitFor();
};

async function checkPage(page) {
  page.setDefaultTimeout(5000);
  page.on("pageerror",e => issues.push(e.message));
  page.on("console",msg => { if (msg.type()==="error") issues.push(msg.text().slice(0,160)); });
  page.on("requestfailed",r => issues.push(r.url().slice(0,150)));
  page.on("request",r => {
    if (/^(data|blob|about):/.test(r.url())) return;
    if (!r.url().startsWith(pathToFileURL(copy).href+"/")) issues.push("非交付目录请求 "+r.url().slice(0,150));
  });
  page.on("websocket",s => issues.push("websocket "+s.url()));
}
async function chat(page) {
  const phone = page.locator('[data-end="phone"]');
  const desk = page.locator('[data-end="desk"]');
  const submit = async (source,text) => {
    await source.locator(".im-editor").fill(text);
    await source.locator("button[type=submit]").click();
  };
  await capture(page,"全端预览");
  if (standard) {
    await desk.locator('[data-pref=camera]').selectOption("1");
    await desk.locator('[data-action=weak]').click();
    assert.match(await desk.locator(".im-call").innerText(), /网络连接不稳定/);
    await desk.locator('[data-room=direct]').click();
  } else assert.equal(await desk.locator("[data-action=devices]").count(),0);
  await submit(phone,"周六早上见 🏕️");
  await desk.locator(".im-bubble").getByText("周六早上见 🏕️").waitFor();
  await phone.locator('[data-action="info"]').click();
  await phone.locator("[data-share]").check();
  await phone.locator('[data-action="back"]').click();
  await page.locator('[data-action=network]').click();
  await submit(desk,"等我一起出发");
  const received = phone.locator(".im-bubble").getByText("等我一起出发");
  assert.equal(await received.count(),0);
  await page.locator('[data-action=network]').click();
  await received.waitFor();
  assert.equal(await received.count(),1);
  await phone.locator('.im-chat-sheet[data-read="submitting"]').waitFor();
  assert.equal(await phone.getByRole("button",{name:/重试已读|已读.*重试/}).count(),0);
  const reply=desk.locator(".im-self").filter({hasText:"等我一起出发"});
  await reply.locator('[data-receipt="read"]').waitFor();
  assert.equal(await phone.locator("[data-read]").count(),0);
  if (standard) {
    await nav(page,"web");
    await desk.locator("[data-action=devices]").click();
    await page.locator('html[data-view=devices]').waitFor();
    await desk.locator("[data-room=direct]").click();
    await page.locator('html[data-view=web]').waitFor();
    await desk.locator(".im-editor").waitFor();
    await nav(page,"all");
  }
  await phone.locator(".im-editor").fill("尚未发出");
  await page.locator("#switches").getByText("Windows").click();
  await page.locator('[data-channel=windowsos]').waitFor();
  await page.locator("#language-choice").selectOption("en");
  await page.locator("#theme-choice").selectOption("dark");
  assert.equal(await phone.locator(".im-editor").inputValue(),"尚未发出");
  await page.locator("#language-choice").selectOption("zh-CN");
  await nav(page,"cli");
  await submit(desk,"history 42");
  assert.match(await desk.locator(".im-output").innerText(),/等我一起出发/);
  await submit(desk,"send 42 湖边集合");
  await nav(page,"phone");
  await phone.getByText("湖边集合",{exact:true}).waitFor();
  await page.locator(".demo-phone [data-action=unfolded]").click();
  await phone.locator("[data-media-action=preview]").first().click();
  await page.locator(".im-media-dialog[open]").waitFor();
  await page.keyboard.press("Escape");
  await phone.locator("[data-action=back]").click();
  await phone.locator("[data-room=group]").click();
  await phone.locator("[data-action=info]").click();
  await phone.locator(".im-group-info").waitFor();
  await nav(page,"login");
  for (const side of [phone,desk]) await side.locator("form[data-auth=login] button[type=submit]").click();
  await phone.locator("[data-room=direct]").click();
  await nav(page,"logs");
  assert.deepEqual(await page.locator(".im-discover select[name=view] option").evaluateAll(
    options => options.map(option => option.value)),["chat","account"]);
  const logPanel = page.locator(".im-discover");
  await logPanel.locator("select[name=service]").selectOption("message");
  await logPanel.locator('[data-quick="503"]').click();
  assert.equal(await logPanel.locator("#logs-title strong").innerText(),"1");
  const logTitles = {
    "zh-CN":"日志查询", "zh-TW":"日誌查詢", en:"Log search", ja:"ログ検索", fr:"Recherche de journaux",
    es:"Búsqueda de registros", de:"Protokollsuche", ru:"Поиск по журналам", ko:"로그 검색", bo:"ཐོ་དེབ་འཚོལ་ཞིབ།",
  };
  const results = page.locator(".im-discover .logs-row");
  await results.locator("summary").click();
  const trace = await results.locator("p code").innerText();
  for (const [lang,title] of Object.entries(logTitles)) {
    await page.selectOption("#language-choice",lang);
    assert.equal(await page.locator(".im-discover #discover-title").textContent(),title,lang);
    assert.equal(await page.locator("#explanation").textContent(),title,lang);
    assert.equal(await logPanel.locator("select[name=service]").inputValue(),"message");
    assert.equal(await logPanel.locator("input[name=status]").inputValue(),"503");
    assert.equal(await logPanel.locator('[data-quick="503"]').getAttribute("aria-pressed"),"true");
    assert.equal(await logPanel.locator("input[name=query]").inputValue(),"");
    assert.equal(await results.locator("p code").innerText(),trace);
    assert.ok(await results.locator("p code").isVisible());
  }
  await page.selectOption("#language-choice","zh-CN");
  await logPanel.locator('[data-row=timeline]').click();
  await logPanel.locator(".logs-steps").first().waitFor();
  assert.equal(await logPanel.locator(".logs-steps").count(),1);
  await logPanel.locator('[data-tool=more]').click();
  assert.equal(await logPanel.locator("[name=user]").count(),0);
  await capture(page,"内部日志");
  await page.reload();
  assert.equal(await page.locator("html").getAttribute("data-theme"),"dark");
  await page.locator("#theme-choice").selectOption("system");
  await page.emulateMedia({colorScheme:"light"});
  await page.locator('html[data-theme=light]').waitFor();
  await nav(page,"all");
  assert.equal(await phone.getByText("湖边集合",{exact:true}).count(),0);
  assert.equal(await phone.locator(".im-editor").inputValue(),"");
  const keys = await page.evaluate(() => Object.keys(localStorage));
  assert(keys.every(key => /^jobsim\.ui\.(basic|standard)\.(language|theme)$/.test(key)));
}

async function adminLogs(page, admin, touch) {
  const link = '.admin-sidebar a[href="#admin-section-support-logs"]';
  await admin.locator(link).waitFor();
  assert.equal(await admin.locator(link).count(),1);
  const group = admin.locator(".admin-nav-group").filter({hasText:"内部日志平台"});
  assert.equal(await group.locator("h2").textContent(),"设置");
  if (touch) await admin.locator(link).tap();
  else await admin.locator(link).click();
  const form = admin.locator(".support-logs");
  await form.waitFor();
  assert.equal(await admin.locator(link).getAttribute("aria-current"),"page");
  assert.equal(await admin.locator("#admin-section-title").textContent(),"内部日志平台");
  assert.equal(await form.locator("#discover-title").textContent(),"日志查询");
  const filters = form.locator(".logs-filters select");
  assert.deepEqual(await filters.first().locator("option").allTextContents(),["JobsIM · HTTP 4xx / 5xx"]);
  assert.equal(await filters.first().inputValue(),"@instance");
  assert.equal(await filters.nth(1).inputValue(),"15");
  if (touch) await capture(page,"设置日志入口窄屏");
  const query = form.getByRole("searchbox");
  const run = form.locator(".logs-run");
  const service = form.locator("select[name=service]");
  const status = form.locator("input[name=status]");
  const quick = key => form.locator('[data-quick="' + key + '"]');
  assert.equal(await service.inputValue(),"");
  assert.equal(await status.inputValue(),"");
  assert.equal(await service.locator("option").count(),9);
  await service.selectOption("message");
  if (touch) await quick("503").tap();
  else await quick("503").click();
  assert.equal(await status.inputValue(),"503");
  assert.equal(await query.inputValue(),"");
  const row = form.locator(".logs-row");
  await row.locator("summary").click();
  assert.match(await row.innerText(),/DEPENDENCY_UNAVAILABLE/);
  assert.equal(await form.locator(".logs-bars > span").count(),12);
  assert.ok(await form.evaluate(node => node.scrollWidth <= node.clientWidth + 1));
  if (touch) await row.locator("p code").scrollIntoViewIfNeeded();
  await capture(page,touch ? "设置日志查询窄屏" : "设置日志查询");
  const trace = await row.locator("div code").textContent();
  await quick("warn").click();
  await row.locator("summary").getByText("RATE_LIMITED").waitFor();
  assert.equal(await status.inputValue(),"");
  await quick("all").click();
  await row.nth(1).waitFor();
  await query.fill(trace);
  await query.press("Enter");
  await row.locator("summary").getByText("DEPENDENCY_UNAVAILABLE").waitFor();
  assert.equal(await row.count(),1);
  await query.fill("");
  await status.fill("599");
  await run.click();
  await form.getByText(/没有匹配的日志/).waitFor();
  assert.equal(await row.count(),0);
  await service.selectOption("identity");
  await quick("401").click();
  await row.locator("summary").getByText("UNAUTHORIZED").waitFor();
  await form.getByRole("button",{name:"清空",exact:true}).click();
  await row.nth(1).waitFor();
  assert.equal(await service.inputValue(),"");
  assert.equal(await status.inputValue(),"");
  assert.equal(await quick("all").getAttribute("aria-pressed"),"true");
  await form.locator("[data-scene=send]").click();
  await form.locator("[data-mode=groups]").click();
  await form.locator(".logs-groups button").filter({hasText:"503"}).click();
  assert.equal(await status.inputValue(),"503");
  await row.locator("summary").click();
  await row.locator("[data-row=timeline]").click();
  await row.locator(".logs-steps").nth(1).waitFor();
  assert.match(await row.innerText(),/相邻操作/);
  await row.locator("[data-row=analyze]").click();
  await row.locator(".logs-advice").filter({hasText:"本地规则建议"}).waitFor();
  await row.locator("[data-row=ticket]").click();
  await row.locator("[data-row=ticket]:disabled").waitFor();
  assert.ok(await form.evaluate(node => node.scrollWidth <= node.clientWidth + 1));
  await row.locator(".logs-steps").first().scrollIntoViewIfNeeded();
  await capture(page,touch ? "请求时间线窄屏" : "请求时间线");
  await form.locator("[data-tool=ops]").click();
  const ops = form.locator(".logs-ops");
  await ops.getByText("标为已解决",{exact:true}).click();
  await ops.getByText("已解决",{exact:true}).waitFor();
  await ops.locator("input[name=threshold]").fill("1");
  await ops.locator("button[type=submit]").click();
  await ops.getByText("确认告警",{exact:true}).first().click();
  await ops.getByText("已确认",{exact:true}).first().waitFor();
  await form.locator("[data-tool=ops]").click();
  await form.locator("[data-scene=network]").click();
  await row.locator("summary").click();
  assert.match(await row.innerText(),/NETWORK_ERROR/);
  assert.doesNotMatch(await row.innerText(),/HTTP 0/);
  assert.equal(await row.locator("[data-row=ticket]").count(),0);
  await form.locator("[data-row=timeline]").click();
  await row.locator(".logs-steps").first().waitFor();
  await form.locator("[data-chip=scene]").click();
  await form.locator("[data-tool=more]").click();
  await form.locator("[name=user]").fill("+12025550101");
  await form.locator("[name=client]").selectOption("web");
  await form.locator("[name=version]").fill("1.0.0");
  await run.click();
  await row.first().waitFor();
  await form.locator('[data-period="5"]').click();
  await form.locator("[data-tool=favorite]").click();
  await form.locator("[data-tool=saved]").click();
  await form.locator(".logs-saved section").first().getByText(/12025550101/).click();
  await row.first().waitFor();
  await form.locator("[data-bucket]").last().click();
  assert.equal(await filters.nth(1).inputValue(),"0");
  await form.locator('[data-period="30"]').click();
  await form.locator("[data-tool=previous]").click();
  await form.locator("[data-tool=next]").click();
  await form.locator("[data-chip=user]").click();
  assert.equal(await form.locator("[name=user]").inputValue(),"");
  assert.ok(await form.evaluate(node => node.scrollWidth <= node.clientWidth + 1));
}

async function workbench(page) {
  const admin = page.frameLocator("[data-panel=admin]");
  const lookup = page.frameLocator("[data-panel=lookup]");
  await nav(page,"lookup");
  await lookup.locator(".sidebar .saved-row").first().waitFor();
  await lookup.locator(".sidebar .saved-row").nth(49).waitFor({state:"attached"});
  assert.equal(await lookup.locator(".sidebar .saved-row").count(),50);
  await lookup.locator(".lookup-open").click();
  await lookup.locator(".modal input[name=q]").fill("IM");
  await lookup.locator(".modal .primary").click();
  await lookup.locator(".modal .saved-row").nth(2).click();
  assert.match(await lookup.locator(".thread-body [aria-current=true]").innerText(),/IM-198/);
  await capture(page,"搜索与收藏");
  await nav(page,"admin");
  await admin.locator(".admin-desk .desk-ring strong").waitFor();
  await capture(page,"管理端");
  await adminLogs(page,admin,false);
  await admin.locator('.admin-sidebar a[href="#admin-section-capabilities"]').click();
  await admin.locator(".capability-switches button[role=switch]").first().waitFor();
  const searchSwitch = admin.getByRole("switch", {name:"搜索消息或联系人",exact:true});
  for (const checked of [false,true]) {
    await searchSwitch.click();
    await admin.locator('.capability-switches [aria-label="搜索消息或联系人"][aria-checked="'+checked+'"]').waitFor();
    await admin.locator('.capability-switches .capability-tip').waitFor();
    assert.equal(await searchSwitch.getAttribute("aria-checked"),String(checked));
    assert.equal(await admin.locator(".admin-operation:visible").count(),0);
  }
  const open = admin.locator(".admin-workspace-section section:not([hidden]) > button.setting-line");
  if (standard) {
    await open.click();
    const row = admin.locator(".membership-level").nth(2);
    await row.locator("input[type=number]").nth(0).fill("173");
    await row.locator("input[type=number]").nth(1).fill("156");
    await admin.locator(".membership-admin form").first().locator("button[type=submit]").click();
    await admin.locator(".membership-review button.primary").click();
    await admin.locator(".membership-notice").waitFor();
    await nav(page,"lookup");
    await lookup.locator(".sidebar .lookup-membership select").selectOption("156");
    await lookup.locator(".sidebar .saved-row").nth(155).waitFor({state:"attached"});
    assert.equal(await lookup.locator(".sidebar .saved-row").count(),156);
    await lookup.locator(".lookup-open").click();
    await lookup.locator(".modal .lookup-membership select").selectOption("173");
    // 关闭过搜索能力，重新启用后须重新提交查询。
    await lookup.locator(".modal input[name=q]").fill("IM");
    await lookup.locator(".modal .primary").click();
    await lookup.locator(".modal .saved-row").nth(172).waitFor({state:"attached"});
    assert.equal(await lookup.locator(".modal .saved-row").count(),173);
    await page.keyboard.press("Escape");
    await page.reload();
    await lookup.locator(".sidebar .lookup-membership select").selectOption("150");
    await lookup.locator(".sidebar .saved-row").nth(149).waitFor({state:"attached"});
    assert.equal(await lookup.locator(".sidebar .saved-row").count(),150);
  } else {
    assert.equal(await open.count(),0);
    assert.equal(await lookup.locator(".lookup-membership").count(),0);
  }
}

async function mobile(page) {
  for (const name of files) {
    await page.goto(entry(name));
    await page.locator('nav a[aria-current]').waitFor();
    if (name==="管理端" || name==="搜索与收藏") {
      await page.frameLocator("iframe").locator(".app").waitFor();
      if (name==="管理端") await adminLogs(page,page.frameLocator("[data-panel=admin]"),true);
    } else {
      await page.locator(".demo-device:visible").first().waitFor();
    }
    assert.equal(await page.evaluate(() => document.documentElement.scrollWidth > innerWidth),false,name);
  }
  await page.goto(entry("全端预览"));
  await page.locator("#switches button").first().tap();
  await page.locator('[data-end=phone]:visible .im-editor').fill("草稿");
  for (const lang of ["zh-CN","zh-TW","en","es","de","fr","ja","ru","ko","bo"]) {
    await page.locator("#language-choice").selectOption(lang);
    await page.locator('html[lang="'+lang+'"]').waitFor();
    assert.equal(await page.locator('[data-end=phone] .im-editor').inputValue(),"草稿");
    assert.equal(await page.evaluate(() => document.documentElement.scrollWidth > innerWidth),false,lang);
  }
  await page.locator("#language-choice").selectOption("zh-CN");
  await page.locator("#theme-choice").selectOption("light");
  await page.locator("#view-menu select").selectOption("phone");
  await page.locator("html[data-view=phone]").waitFor();
  await page.setViewportSize({width:390,height:844});
  await page.locator('.demo-phone [data-action=folded]').tap();
  await page.locator('[data-screen=folded]').waitFor();
  await capture(page,"移动端折叠");
}

let browser;
try {
  // 只拷贝浏览器直接读取的成品，在没有工程、依赖及服务的路径中逐个双击。
  mkdirSync(copy);
  for (const file of readdirSync(join(root,".UI"))) {
    if (/\.(html|css|js|svg)$/.test(file)) cpSync(join(root,".UI",file),join(copy,file));
  }
  browser = await chromium.launch({channel:"chrome",headless:true});
  for (const touch of [false,true]) {
    const page = await browser.newPage({offline:true,locale:"zh-CN",colorScheme:"light",
      reducedMotion:"reduce",hasTouch:touch,viewport:touch ? {width:320,height:690} : {width:1440,height:900}});
    await checkPage(page);
    if (touch) await mobile(page);
    else {
      await page.goto(entry("index"));
      await chat(page);
      await workbench(page);
      await page.goto(entry("管理端") + "#admin-section-support-logs");
      const logs = page.frameLocator("[data-panel=admin]").locator(".support-logs");
      await logs.locator("select[name=service]").selectOption({label:"身份认证"});
      await logs.locator('[data-quick="503"]').click();
      await logs.locator(".logs-row summary").click();
      assert.match(await logs.locator(".logs-row").innerText(),/HTTP_503/);
      await capture(page,"身份认证503");
    }
    await page.close();
  }
  assert.deepEqual(issues,[]);
  console.log(standard ? "标准版" : "基础版",browser.version(),files.length,"个入口，离线交互和隔离检查通过。");
} finally {
  await browser?.close();
  rmSync(temp,{recursive:true,force:true});
}
