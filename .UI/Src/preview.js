import {
  createElement, AppWindow, Columns2, Globe, LogIn, Monitor, Moon, RotateCcw,
  Search, Settings2, Smartphone, Sun, Terminal, ScrollText, Video, Laptop, CircleCheck, Menu,
} from "lucide";
import { languages, languageFlags, browserLanguage } from "../../项目代码/大前端代码/PC／Web端代码/Web/Src/i18n";
import { mountDemo } from "../../.官网/Src/demo.js";
import { demoCopy } from "../../.官网/Src/demo-copy.js";
import { discoverLabels } from "../../.官网/Src/demo-discover.js";

const $ = selector => document.querySelector(selector);
const html = document.documentElement;
const phase = html.dataset.phase;
const standard = phase === "standard";
const compact = matchMedia("(max-width: 900px)");
const dark = matchMedia("(prefers-color-scheme: dark)");
const inFrame = ["lookup","admin"];
const frames = new Map();
const routes = {
  all: Columns2, phone: Smartphone, pc: Monitor, web: AppWindow, cli: Terminal,
  login: LogIn, lookup: Search, admin: Settings2, logs: ScrollText,
};
const copy = {
  "zh-CN":["全端预览","搜索与收藏","管理端","日志","本地样例 · 刷新后还原","湖边的照片拍好了吗？","刚拍的，发你看看。","水面好静！周末一起去吧。","好，周六见 ☀️","周六 9 点，湖边集合。"],
  "zh-TW":["全端預覽","搜尋與收藏","管理端","日誌","本機範例 · 重新整理後還原","湖邊的照片拍好了嗎？","剛拍的，傳給你看看。","湖面好靜！週末一起去吧。","好，週六見 ☀️","週六 9 點，湖邊集合。"],
  en:["Side by side","Search & saved","Admin","Logs","Local samples · Reload to reset","Did you get a photo of the lake?","Just took this one.","So still! Let’s go this weekend.","Saturday it is ☀️","By the lake, Saturday at 9."],
  ja:["並べて表示","検索とお気に入り","管理","ログ","ローカルの例 · 再読み込みでリセット","湖の写真は撮れた？","今撮ったところ。","静かだね！週末に行こう。","土曜日にね ☀️","土曜の9時に湖畔で集合。"],
  fr:["Côte à côte","Recherche et favoris","Gestion","Journaux","Exemples locaux · Actualisez pour réinitialiser","Tu as pris le lac en photo ?","Oui, à l’instant.","Quel calme ! On y va ce week-end ?","À samedi ☀️","Samedi à 9 h au bord du lac."],
  es:["En paralelo","Buscar y favoritos","Gestión","Registros","Ejemplos locales · Recarga para reiniciar","¿Tienes una foto del lago?","Acabo de hacer esta.","¡Qué calma! ¿Vamos el finde?","El sábado ☀️","El sábado a las 9 en el lago."],
  de:["Nebeneinander","Suche & Favoriten","Verwaltung","Protokolle","Lokale Beispiele · Neu laden zum Zurücksetzen","Hast du ein Foto vom See?","Gerade aufgenommen.","So ruhig! Wollen wir am Wochenende hin?","Bis Samstag ☀️","Samstag um 9 am See."],
  ru:["Два экрана","Поиск и избранное","Управление","Журналы","Пример · Перезагрузите для сброса","Есть фото озера?","Только что снял.","Как тихо! Поедем на выходных?","До субботы ☀️","В субботу в 9 у озера."],
  ko:["나란히 보기","검색 및 즐겨찾기","관리","로그","로컬 예시 · 새로고침으로 초기화","호수 사진 찍었어?","방금 찍었어.","정말 고요하네! 주말에 같이 갈까?","토요일에 봐 ☀️","토요일 9시에 호수에서 만나자."],
  bo:["འགྲམ་སྒྲིག","འཚོལ་ཞིབ་དང་ཉར་ཚགས།","དོ་དམ།","ཉིན་ཐོ།","རང་སའི་དཔེ་མཚོན། བསྐྱར་འཇུག་བྱས་ན་སླར་གསོ།","མཚོ་ཁའི་པར་བླངས་སམ།","ད་ལྟ་བླངས་པ་ཡིན།","ཞི་འཇགས་རེད། གཟའ་མཇུག་ལ་འགྲོ།","གཟའ་སྤེན་པར་མཇལ། ☀️","གཟའ་སྤེན་པའི་ཆུ་ཚོད་༩ པར་མཚོ་ཁར་འཛོམས།"],
};
const icon = glyph => {
  const svg = createElement(glyph);
  svg.setAttribute("aria-hidden","true");
  return svg;
};
const prefs = {};
for (const key of ["theme","language"]) {
  const node = $("#" + key + "-choice");
  const options = key === "theme" ? ["system","light","dark"] : ["system", ...Object.keys(languages)];
  const storageKey = "jobsim.ui." + phase + "." + key;
  let value = "system";
  try { value = localStorage.getItem(storageKey) || value; } catch {}
  const query = new URLSearchParams(location.search).get(key === "language" ? "lang" : key);
  prefs[key] = options.includes(query) ? query : options.includes(value) ? value : "system";
  for (const option of options) {
    const el = new Option(option, option);
    if (languages[option]) {
      el.lang = option;
      el.textContent = languageFlags[option] + " " + languages[option];
    }
    node.add(el);
  }
  node.value = prefs[key];
  node.addEventListener("change", () => {
    prefs[key] = node.value;
    try { localStorage.setItem(storageKey,node.value); } catch {}
    appearance();
  });
}

let w, title, names, current;
let device = standard ? "web" : "macos";
let smallSide = standard ? "desk" : "phone";
let membership;
const appearanceMessage = () => ({type:"jobsim-preview-appearance", lang:html.lang, theme:html.dataset.theme});
function appearance() {
  const lang = prefs.language === "system" ? browserLanguage() : prefs.language;
  if (html.lang !== lang) html.lang = lang;
  html.dataset.theme = prefs.theme === "system" ? dark.matches ? "dark" : "light" : prefs.theme;
  w = demoCopy(lang);
  title = JOBSIM_PREVIEW_LABELS[lang];
  const [all,lookup,admin,logs,local] = copy[lang];
  names = {all,lookup,admin,logs,phone:w.phone,pc:w.pc,web:w.web,cli:"CLI",login:w.signIn,devices:w.devices};
  $(".sample").textContent = local;
  $("#edition").textContent = (standard ? "II " : "I ") + title[phase];
  for (const key of ["theme","language"]) {
    const select = $("#" + key + "-choice");
    select.setAttribute("aria-label",title[key]);
    select.title = title[key];
    for (const option of select.options) if (title[option.value]) option.textContent = title[option.value];
    const picture = key === "language" ? Globe : html.dataset.theme === "light" ? Sun : Moon;
    select.previousElementSibling.replaceChildren(icon(picture));
  }
  const reset = $("#restart");
  reset.replaceChildren(icon(RotateCcw));
  reset.title = w.reset;
  reset.setAttribute("aria-label",w.reset);
  $("#views").setAttribute("aria-label",title.nav);
  $("#views").replaceChildren(...Object.entries(routes).map(([key,glyph]) => {
    const item = document.createElement("a");
    item.href = "#" + key;
    item.dataset.route = key;
    item.append(icon(glyph),names[key]);
    return item;
  }));
  const menu = $("#view-menu select");
  menu.setAttribute("aria-label",title.nav);
  menu.replaceChildren(...Object.keys(routes).map(key => new Option(names[key],key)));
  $("#view-menu span").replaceChildren(icon(Menu));
  for (const [name,frame] of frames) {
    frame.title = names[name];
    frame.contentWindow.postMessage(appearanceMessage(),"*");
  }
  if (current) toolbar();
}
appearance();
$("#view-menu select").onchange = event => { location.hash = event.target.value; };
function fitMenu() {
  const nav = $("#views");
  const menu = $("#view-menu");
  menu.hidden = nav.scrollWidth <= nav.clientWidth + (menu.hidden ? 0 : menu.offsetWidth);
}
new ResizeObserver(fitMenu).observe($("#views"));
dark.addEventListener("change", () => { if (prefs.theme === "system") appearance(); });
addEventListener("languagechange", () => { if (prefs.language === "system") appearance(); });
$("#restart").onclick = () => location.reload();

// 只读入已有历史。不会提交表单、触发发送、调用业务接口或替用户填写聊天框。
let session;
function prepareSession(s) {
  session = s;
  s.mobile = s.desktop = "chat";
  s.chatOrigin = "messages";
  s.directStarted = true;
  const now = Date.now();
  for (const [n,from] of ["desk","phone","phone","desk","phone","desk"].entries()) {
    const created = now - (6-n)*60000;
    const message = {
      created, from, room:n===5 ? "group" : "direct", read:true,
      time:new Date(created).toLocaleTimeString("en-GB",{hour:"2-digit",minute:"2-digit"}),
      get text() { return n === 2 ? "" : copy[html.lang][n < 2 ? n + 5 : n + 4]; },
    };
    if (n === 2) message.attachment = {kind:"image", name:"Lake.jpg", url:JOBSIM_AUTH_BACKGROUND};
    s.list.push(message);
  }
}
const show = mountDemo({
  initialPhase:phase, prepareSession,
  openFavorites:() => { location.hash = "lookup"; },
});
$("#actions").append($(".demo-tools"));
$("#controls").append($(".demo-phone"));
$("#controls").append($(".demo-status"));

// Web 侧栏和预览工具栏共享当前页，避免切换会话后工具栏仍停在通话设备。
$("#demo").addEventListener("click", event => {
  if (!standard || (current !== "web" && current !== "devices")) return;
  const control = event.target.closest(".im-rail button");
  if (current === "web" && control?.dataset.action === "devices") location.hash = "devices";
  if (current === "devices" && control?.dataset.room) location.hash = "web";
}, true);

function panel(name) {
  if (!frames.has(name)) {
    const frame = document.createElement("iframe");
    frame.title = names[name];
    frame.dataset.panel = name;
    frame.addEventListener("load", () => {
      frame.contentWindow.postMessage(appearanceMessage(),"*");
      if (name === "lookup" && membership) frame.contentWindow.postMessage(membership,"*");
    });
    const section = name === "admin" && location.hash === "#admin-section-support-logs" ? location.hash : "";
    frame.src = "./" + name + ".html" + section;
    frames.set(name,frame);
    $("#panels").append(frame);
  }
  for (const [key,frame] of frames) frame.hidden = key !== name;
}
// file:// 的来源可能均为 null。只从本页创建的管理窗口接收 Alex 的本地分页策略。
addEventListener("message", ({source,data}) => {
  const admin = frames.get("admin");
  if (!standard || !admin || source !== admin.contentWindow || data?.type !== "jobsim-preview-membership") return;
  const {level,levelName,search,favorites} = data;
  if (![level,search,favorites].every(n => Number.isInteger(n) && n >= 0 && n <= 200)) return;
  if (typeof levelName !== "string" || levelName.length > 128) return;
  membership = {type:data.type, level, levelName, search, favorites};
  frames.get("lookup")?.contentWindow.postMessage(membership,"*");
});

function toolbar() {
  const pair = current === "all" || current === "login";
  const small = pair && compact.matches;
  const scope = current === "phone" ? "iOS · Android · HarmonyOS" : current === "logs" ? discoverLabels(html.lang).title :
    current === "admin" ? title.admin : current === "lookup" ? "Alex · Web" : pair ? "Lin  ↔  Alex" : "Alex · " + names[current];
  $("#scope").textContent = scope;
  document.title = "JobsIM · " + title[phase] + " · " + names[current];
  for (const a of $("#views").children) {
    const selected = a.dataset.route === current || (current === "devices" && a.dataset.route === "web");
    if (selected) a.setAttribute("aria-current","page");
    else a.removeAttribute("aria-current");
  }
  $("#view-menu select").value = current === "devices" ? "web" : current;
  fitMenu();
  const bar = $("#switches");
  bar.replaceChildren();
  function button(label,glyph,active,fn) {
    const b = document.createElement("button");
    b.type = "button";
    b.setAttribute("aria-pressed",String(active));
    b.append(icon(glyph),label);
    b.onclick = fn;
    bar.append(b);
  }
  if (small) button(w.phone,Smartphone,smallSide === "phone", () => {
    smallSide = "phone";
    display();
  });
  if (pair || current === "pc") {
    const choices = current === "all" ? ["macos","windowsos","web"] : ["macos","windowsos"];
    for (const id of choices) {
      const label = {macos:"macOS",windowsos:"Windows",web:"Web"}[id];
      button(label, id === "web" ? Globe : id === "macos" ? Laptop : Monitor,
        (!small || smallSide === "desk") && device === id, () => {
          device = id;
          smallSide = "desk";
          display();
        });
    }
  }
  if (standard && (current === "web" || current === "devices")) {
    button(w.messages, AppWindow, current === "web", () => { location.hash = "web"; });
    button(w.devices, Video, current === "devices", () => { location.hash = "devices"; });
  }
  const info = $("#explanation");
  info.textContent = current === "cli" ? "help  ·  chat 42  ·  /back" :
    current === "logs" ? discoverLabels(html.lang).logSearch : current === "phone" ? "iOS · Android · HarmonyOS" :
    current === "all" && !small ? w.phone + "  +  " + (device === "web" ? w.web : w.pc) : "";
  if (info.textContent) info.prepend(icon(CircleCheck));
}

function display(first = false) {
  const pair = current === "all" || current === "login";
  html.dataset.view = current;
  $("#panels").hidden = !inFrame.includes(current);
  $("#demo").hidden = !$("#panels").hidden;
  toolbar();
  if (inFrame.includes(current)) {
    // 切入独立窗口前卸载日志演示，停止刷新并释放本页样例。
    if (session.discover) show({ device:"web" });
    return panel(current);
  }
  const target = pair || current === "pc" ? device : current === "phone" ? "phone" : current === "cli" ? "cli" : "web";
  const page = current === "logs" ? "discover" : current === "devices" ? "devices" : current === "web" ? "messages" : undefined;
  show({ device:target, page, phoneOnly:pair && compact.matches && smallSide === "phone", login:first && current === "login" });
}
function navigate() {
  const logs = location.hash === "#admin-section-support-logs";
  const route = logs ? "admin" : location.hash.slice(1) || html.dataset.start;
  if (logs && frames.has("admin")) frames.get("admin").src = "./admin.html" + location.hash;
  if (current === "login") {
    // 登录是单独的试用入口。离开未完成的表单时回到已打开的样例会话。
    if (document.querySelector('[data-end="phone"] .im-auth')) session.mobile = "chat";
    if (document.querySelector('[data-end="desk"] .im-auth')) session.desktop = "chat";
  }
  current = Object.hasOwn(routes,route) || (standard && route === "devices") ? route : "all";
  if (current === "pc" || current === "login") {
    device = new URLSearchParams(location.search).get("os") === "windows" ? "windowsos" : "macos";
  }
  if (current === "login") smallSide = "phone";
  display(true);
  const active = $("#views [aria-current]");
  const nav = $("#views");
  if (active.offsetLeft < nav.scrollLeft || active.offsetLeft + active.offsetWidth > nav.scrollLeft + nav.clientWidth)
    nav.scrollLeft = active.offsetLeft - (nav.clientWidth - active.offsetWidth)/2;
}
compact.addEventListener("change", () => display());
addEventListener("hashchange",navigate);
navigate();
// 初始历史有图片，首帧按最终容器高度定位。后续回滚和新消息由时间线接管。
requestAnimationFrame(() => {
  for (const feed of document.querySelectorAll(".im-feed")) if (feed.clientHeight) { feed.scrollTop = feed.scrollHeight; feed.dispatchEvent(new Event("scroll")); }
});
