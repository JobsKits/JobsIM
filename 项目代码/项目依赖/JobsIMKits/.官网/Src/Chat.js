"use strict";
const $ = selector => document.querySelector(selector);
const page = document.documentElement;
const language = $("#language");
const theme = $("#theme");
const dark = matchMedia("(prefers-color-scheme: dark)");
const input = $("input");
const messages = $(".messages");
// Anchor the sample conversation once so switching languages never changes when it happened.
const openedAt = Date.now();
const samples = [...messages.querySelectorAll("time")];
const threads = {
  direct: { draft: "", sent: [] },
  group: { draft: "", sent: [] }
};
let current = "direct";
let words;
let clock;
let fullTime;

function preferred() {
  for (const tag of navigator.languages) {
    const { language, script, region } = new Intl.Locale(tag);
    if (language === "zh") {
      const traditional = script ? script === "Hant" : ["TW","HK","MO"].includes(region);
      return traditional ? "zh-Hant" : "zh-Hans";
    }
    if (Object.hasOwn(languages, language)) return language;
  }
  return "en";
}
function appearance() {
  page.dataset.theme = theme.value;
  page.toggleAttribute("data-dark", theme.value === "dark" || (theme.value === "system" && dark.matches));
  if (words) theme.title = words.theme + " · " + theme.selectedOptions[0].text;
}
function recall(control, entries) {
  const key = "JobsIMKits." + control.id;
  for (const value of entries) control.add(new Option(value, value));
  try {
    const saved = localStorage.getItem(key);
    if (entries.includes(saved)) control.value = saved;
    else if (control === theme && saved !== null) localStorage.setItem(key, control.value);
  } catch {}
  control.onchange = () => {
    try { localStorage.setItem(key, control.value); } catch {}
    if (control === theme) appearance();
    else translate();
  };
}
function translate() {
  const locale = language.value === "system" ? preferred() : language.value;
  const row = phrases[locale].join("|").split("|");
  if (row.length !== labels.length || row.some(value => !value)) throw Error("Incomplete language: " + locale);
  words = Object.fromEntries(labels.map((label, i) => [label, row[i]]));
  page.lang = locale;
  clock = new Intl.DateTimeFormat(locale, { hour: "2-digit", minute: "2-digit", hourCycle: "h23" });
  fullTime = new Intl.DateTimeFormat(locale, { dateStyle: "medium", timeStyle: "medium" });
  samples.forEach((node, i) => showTime(node, openedAt - (samples.length - i) * 60000));
  document.title = "JobsIMKits · " + words.headline;
  $('meta[name="description"]').content = words.sub;
  for (const control of [theme, language]) {
    control.setAttribute("aria-label", words[control.id]);
    for (const option of control.options) option.text = languages[option.value] || words[option.value];
    control.title = words[control.id] + " · " + control.selectedOptions[0].text;
  }
  for (const el of document.querySelectorAll("[data-word]")) el.textContent = words[el.dataset.word];
  for (const el of document.querySelectorAll("[data-label]")) {
    const label = words[el.dataset.label];
    el.setAttribute("aria-label", label);
    if (el.matches("a")) el.title = label;
  }
  window.translateReportHelp(words);
  input.placeholder = words.type;
  input.setAttribute("aria-label", words.type);
  $(".send").setAttribute("aria-label", words.send);
  showChat();
}

function showTime(node, sentAt) {
  node.dateTime = new Date(sentAt).toISOString();
  node.textContent = clock.format(sentAt);
  node.title = fullTime.format(sentAt);
}
function bubble({ text, sentAt }) {
  const row = document.createElement("div");
  row.className = "message outgoing sent";
  const item = document.createElement("p");
  item.className = "mine";
  item.dir = "auto";
  item.textContent = text;
  const time = document.createElement("time");
  showTime(time, sentAt);
  row.append(item, time);
  messages.append(row);
}
function showChat() {
  const group = current === "group";
  page.dataset.chat = current;
  for (const button of document.querySelectorAll("[data-mode]")) {
    button.setAttribute("aria-pressed", button.dataset.mode === current);
  }
  $("#partner").textContent = group ? words.team : "Mia";
  $(".avatar").textContent = group ? "MT" : "M";
  const question = $('[data-word="question"]');
  const reply = $('[data-word="reply"]');
  question.textContent = group ? words.ask : words.question;
  reply.textContent = group ? words.agree : words.reply;
  if (group) {
    question.dataset.author = "Mia";
    reply.dataset.author = "Theo";
  } else {
    delete question.dataset.author;
    delete reply.dataset.author;
  }
  const file = group ? "ChatRoom.js" : "DirectChat.js";
  $("#filename").textContent = $("#start code b").textContent = file;
  $("#start code em").textContent = group ? "resolveGroupChat" : "resolvePrivateChat";
  $("#copy").textContent = words.copy;
  for (const item of messages.querySelectorAll(".sent")) item.remove();
  threads[current].sent.forEach(bubble);
  messages.scrollTop = threads[current].sent.length ? messages.scrollHeight : 0;
  input.value = threads[current].draft;
  $(".send").disabled = !input.value.trim();
}
for (const button of document.querySelectorAll("[data-mode]")) {
  button.onclick = () => {
    current = button.dataset.mode;
    showChat();
  };
}
input.oninput = () => {
  threads[current].draft = input.value;
  $(".send").disabled = !input.value.trim();
};
input.onkeydown = event => {
  if (event.key === "Enter" && event.isComposing) event.preventDefault();
};
$("form").onsubmit = event => {
  event.preventDefault();
  const text = input.value.trim();
  if (!text) return;
  const message = { text, sentAt: Date.now() };
  threads[current].sent.push(message);
  threads[current].draft = input.value = "";
  $(".send").disabled = true;
  bubble(message);
  messages.scrollTop = messages.scrollHeight;
  input.focus();
};
for (const block of document.querySelectorAll(".code")) {
  const button = block.querySelector("button");
  const code = block.querySelector("code");
  let reset;
  button.onclick = async () => {
    const text = code.textContent;
    try {
      await navigator.clipboard.writeText(text);
      if (text !== code.textContent) return;
      button.textContent = words.copied;
      clearTimeout(reset);
      reset = setTimeout(() => { button.textContent = words.copy; }, 1800);
    } catch {
      const range = document.createRange();
      range.selectNodeContents(code);
      getSelection().removeAllRanges();
      getSelection().addRange(range);
    }
  };
}
recall(theme, ["system", "light", "dark"]);
recall(language, ["system", ...Object.keys(languages)]);
dark.addEventListener("change", appearance);
window.addEventListener("languagechange", translate);
appearance();
translate();

function setupNavigation() {
  const header = $("header");
  const menu = $(".menu-toggle");
  const sections = $("#sections");
  const links = [...sections.querySelectorAll('a[href^="#"]')];
  const jumps = $(".page-jump");
  const up = jumps.querySelector('[href="#top"]');
  const down = jumps.querySelector('[href="#bottom"]');
  const scroll = document.scrollingElement;
  const compact = matchMedia("(max-width:1120px)");
  const isOpen = () => menu.getAttribute("aria-expanded") === "true";
  const close = () => menu.setAttribute("aria-expanded", "false");
  menu.addEventListener("click", () => menu.setAttribute("aria-expanded", String(!isOpen())));
  sections.addEventListener("click", event => {
    if (event.target.closest("a")) close();
  });
  document.addEventListener("keydown", event => {
    if (event.key !== "Escape" || !isOpen()) return;
    close();
    menu.focus();
  });
  for (const type of ["pointerdown", "focusin"]) {
    document.addEventListener(type, event => {
      if (!sections.contains(event.target) && !menu.contains(event.target)) close();
    });
  }
  compact.addEventListener("change", () => {
    if (!compact.matches) close();
  });

  function currentSection() {
    for (const link of links) {
      if (link.hash === location.hash) link.setAttribute("aria-current", "location");
      else link.removeAttribute("aria-current");
    }
  }
  function directions() {
    const end = scroll.scrollHeight - scroll.clientHeight;
    const focused = document.activeElement;
    jumps.hidden = end <= 1;
    up.hidden = scroll.scrollTop <= 1;
    down.hidden = scroll.scrollTop >= end - 1;
    if (jumps.hidden) return;
    if (focused === up && up.hidden) down.focus({ preventScroll: true });
    if (focused === down && down.hidden) up.focus({ preventScroll: true });
  }
  jumps.addEventListener("click", event => {
    const link = event.target.closest("a");
    if (!link || event.metaKey || event.ctrlKey || event.altKey || event.shiftKey) return;
    event.preventDefault();
    window.scrollTo({ top: link === up ? 0 : scroll.scrollHeight, behavior: "instant" });
    directions();
  });
  function layout() {
    page.style.setProperty("--bar-height", header.offsetHeight + "px");
    directions();
  }
  const resize = new ResizeObserver(layout);
  resize.observe(header);
  resize.observe(document.body);
  window.addEventListener("resize", layout);
  window.addEventListener("scroll", directions, { passive: true });
  window.addEventListener("hashchange", currentSection);
  currentSection();
  layout();
}

setupNavigation();
