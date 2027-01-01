// Created by Jobs on 2026年12月30日，星期三.
import { createElement } from "react";
import { createRoot } from "react-dom/client";
import { flushSync } from "react-dom";
import SupportLogs from "../../项目代码/大前端代码/PC／Web端代码/Web/Src/SupportLogs.tsx";
import styles from "../../项目代码/大前端代码/PC／Web端代码/Web/Src/SupportLogs.css";
import { supportLogLabels } from "../../项目代码/大前端代码/PC／Web端代码/Web/Src/SupportLogLabels.ts";
import { logWords } from "../../项目代码/大前端代码/PC／Web端代码/Web/Src/SupportLogWords.ts";
import { demoViews } from "./log-samples.js";
import { openLogSample } from "./log-preview-api.js";

const labels = {
  "zh-CN": ["模拟数据", "消息与媒体", "登录与同步", "默认显示近 15 分钟的记录，点选业务场景即可筛选。"],
  "zh-TW": ["模擬資料", "訊息與媒體", "登入與同步", "預設顯示近 15 分鐘的記錄，點選業務情境即可篩選。"],
  en: ["Sample data", "Messages and media", "Sign-in and sync", "Start with the last 15 minutes. Choose a scenario to filter the results."],
  ja: ["サンプルデータ", "メッセージとメディア", "ログインと同期", "最初に直近 15 分間の記録を表示します。シナリオを選んで絞り込めます。"],
  fr: ["Données fictives", "Messages et médias", "Connexion et synchro", "Les 15 dernières minutes s’affichent par défaut. Choisissez un scénario pour filtrer."],
  es: ["Datos de ejemplo", "Mensajes y medios", "Inicio y sincronización", "Se muestran los últimos 15 minutos. Selecciona un escenario para filtrar."],
  de: ["Beispieldaten", "Nachrichten und Medien", "Anmeldung und Abgleich", "Zu Beginn siehst du die letzten 15 Minuten. Wähle ein Szenario zum Filtern."],
  ru: ["Тестовые данные", "Сообщения и медиа", "Вход и синхронизация", "Сначала показаны записи за последние 15 минут. Выберите сценарий для фильтрации."],
  ko: ["예시 데이터", "메시지 및 미디어", "로그인 및 동기화", "처음에는 최근 15분간의 기록이 표시됩니다. 상황을 선택하여 필터링하세요."],
  bo: ["དཔེ་མཚོན་གྲངས་གཞི།", "འཕྲིན་ཐུང་དང་སྨྱན་སྦྱོར།", "ཐོ་འཇུག་དང་མཉམ་སྒྲིག", "ཐོག་མར་སྐར་མ་ 15 ཡི་ཐོ་འགོད་སྟོན། གནས་སྟངས་འདེམས་ནས་འཚག་རོགས།"],
};

export const discoverLabels = lang => ({ ...supportLogLabels[lang], idle: labels[lang][3] });

// 与正式管理端共用组件。隔离宿主的设备外观、聊天键盘事件和表单样式。
function openPanel(desk) {
  const panel = document.createElement("div");
  panel.className = "im-discover";
  const shadow = panel.attachShadow({ mode: "open" });
  const css = document.createElement("style");
  css.textContent = [
    "* { box-sizing:border-box }",
    ":host { display:block; min-width:0; container-type:inline-size; color:var(--text); font-size:14px; }",
    "button, input, select { font:inherit; color:inherit }",
    "button:not(:disabled) { cursor:pointer } button:disabled { opacity:.55 }",
    "svg { flex-shrink:0 } [hidden] { display:none!important }",
    ".sample { display:block; margin:6px 10px; font-size:13px; color:var(--muted); }",
    ".offline { text-align:center; color:var(--danger) }",
    styles.replaceAll(':root[data-theme="dark"]', ':host([data-theme="dark"])'),
  ].join("\n");
  const note = document.createElement("span");
  note.className = "sample";
  const alert = document.createElement("p");
  alert.className = "offline";
  alert.setAttribute("role", "alert");
  const body = document.createElement("div");
  shadow.append(css, note, alert, body);
  desk.replaceChildren(panel);
  const close = openLogSample();
  const root = createRoot(body);
  const theme = () => { panel.dataset.theme = document.documentElement.dataset.theme; };
  const observer = new MutationObserver(() => {
    if (panel.parentElement === desk) return theme();
    observer.disconnect();
    root.unmount();
    close();
  });
  theme();
  observer.observe(document.documentElement, { attributes:true, attributeFilter:["data-theme"] });
  observer.observe(desk, { childList:true });
  return { panel, note, alert, body, root };
}

export function mountDiscover(desk, state, lang, offline, words) {
  if (!state.page || state.page.panel.parentElement !== desk) state.page = openPanel(desk);
  const { panel, note, alert, body, root } = state.page;
  const [sample, chat, account] = labels[lang];
  if (panel.lang === lang && state.offline === offline) return;
  panel.lang = desk.lang = lang;
  desk.dataset.screenKey = "";
  state.offline = offline;
  note.textContent = sample + " · " + logWords(lang).session;
  alert.hidden = !offline;
  alert.textContent = offline ? words.offline : "";
  body.hidden = offline;
  flushSync(() => root.render(createElement(SupportLogs, {
    locale:lang, views:demoViews(chat, account), actor:"sample", admin:false, advanced:true, preview:true, offline,
    revoke:() => { body.hidden = true; alert.hidden = false; alert.textContent = supportLogLabels[lang].denied; },
  })));
}
