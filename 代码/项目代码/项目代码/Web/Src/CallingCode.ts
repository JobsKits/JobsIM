import rows from "./CallingCodes.json";

const countries = rows.map(([iso, digits, english, chinese]) => ({
  iso, prefix: "+" + digits, english, chinese,
  flag: String.fromCodePoint(...Array.from(iso, c => c.charCodeAt(0) + 127397)),
}));
export type CallingCountry = typeof countries[number];

export function callingCountry(iso?: string): CallingCountry {
  if (!iso) {
    try { iso = new Intl.Locale(navigator.language).region; } catch { /* No region supplied. */ }
  }
  return countries.find(c => c.iso === iso) ?? countries.find(c => c.iso === "CN")!;
}

export function internationalNumber(country: CallingCountry, local: string) {
  if (!local || local.startsWith("+")) return local;
  return country.prefix + local;
}

// Only explicit international prefixes select a different region. Shared prefixes keep the user's choice.
export function splitNumber(input: string, current = callingCountry()) {
  const compact = input.normalize("NFKC").replace(/[\s().-]/g, "").replace(/^00(?=\d)/, "+");
  if (!compact.startsWith("+")) return { country: current, local: compact };
  const country = compact.startsWith(current.prefix) ? current : countries.find(c => compact.startsWith(c.prefix));
  return country ? { country, local: compact.slice(country.prefix.length) } : { country: current, local: compact };
}

const labels: Record<string, string[]> = {
  "zh-CN": ["国家或地区", "搜索国家、地区或区号", "没有匹配的结果", "关闭"],
  "zh-TW": ["國家或地區", "搜尋國家、地區或區碼", "沒有符合的結果", "關閉"],
  en: ["Country or region", "Search country, region or code", "No results", "Close"],
  ja: ["国または地域", "国・地域・国番号を検索", "該当する項目がありません", "閉じる"],
  fr: ["Pays ou région", "Pays, région ou indicatif", "Aucun résultat", "Fermer"],
  es: ["País o región", "País, región o prefijo", "Sin resultados", "Cerrar"],
  de: ["Land oder Region", "Land, Region oder Vorwahl suchen", "Keine Treffer", "Schließen"],
  ru: ["Страна или регион", "Страна, регион или код", "Нет результатов", "Закрыть"],
  ko: ["국가 또는 지역", "국가, 지역 또는 번호 검색", "검색 결과 없음", "닫기"],
  bo: ["རྒྱལ་ཁབ་བམ་ས་ཁུལ།", "རྒྱལ་ཁབ་དང་ས་ཁུལ་གྱི་ཨང་བཤེར།", "འཚོལ་འབྲས་མེད།", "སྒོ་རྒྱག"],
};

function countryName(country: CallingCountry, lang: string, names?: Intl.DisplayNames) {
  if (lang === "zh-CN") return country.chinese;
  return names?.of(country.iso) || country.english;
}

function displayNames(lang: string) {
  try { return new Intl.DisplayNames([lang], { type:"region", fallback:"none" }); }
  catch { return undefined; }
}

export function callingLabel(country: CallingCountry, lang = document.documentElement.lang) {
  const [title] = labels[lang] ?? labels.en;
  return title + " · " + countryName(country, lang, displayNames(lang)) + " " + country.prefix;
}

// A native modal keeps keyboard focus and Escape local even when the caller is itself a dialog.
export function chooseCallingCode(trigger: HTMLButtonElement, selected: CallingCountry, choose: (country: CallingCountry) => void) {
  const lang = trigger.closest<HTMLElement>("[lang]")?.lang || "en";
  const [title, hint, none, close] = labels[lang] ?? labels.en;
  const names = displayNames(lang);
  const dialog = document.createElement("dialog");
  dialog.className = "calling-picker";
  dialog.lang = lang;
  dialog.dataset.theme = trigger.closest<HTMLElement>("[data-theme-choice]")?.dataset.themeChoice || document.documentElement.dataset.theme;
  dialog.setAttribute("aria-label", title);
  const header = document.createElement("header");
  const heading = document.createElement("strong");
  heading.textContent = title;
  const dismiss = document.createElement("button");
  dismiss.type = "button";
  dismiss.setAttribute("aria-label", close);
  dismiss.textContent = "×";
  dismiss.onclick = () => dialog.close();
  header.append(heading, dismiss);
  const search = document.createElement("input");
  search.type = "search";
  search.placeholder = hint;
  search.setAttribute("aria-label", hint);
  search.autocomplete = "off";
  search.autofocus = true;
  const results = document.createElement("ul");
  const empty = document.createElement("p");
  empty.setAttribute("role", "status");
  empty.textContent = none;
  dialog.append(header, search, results, empty);
  const normalize = (text: string) => text.normalize("NFKD").replace(/[\u0300-\u036f\s]/g, "").toLowerCase();
  const entries = countries.map(country => {
    const name = countryName(country, lang, names);
    const row = document.createElement("li");
    const button = document.createElement("button");
    button.type = "button";
    button.dataset.iso = country.iso;
    button.setAttribute("aria-pressed", String(country.iso === selected.iso));
    const flag = document.createElement("span");
    flag.textContent = country.flag;
    flag.setAttribute("aria-hidden", "true");
    const prefix = document.createElement("bdi");
    prefix.textContent = country.prefix;
    const countryLabel = document.createElement("span");
    countryLabel.textContent = name;
    button.append(flag, countryLabel, prefix);
    button.onclick = () => {
      dialog.close();
      if (country.iso !== selected.iso) choose(country);
      trigger.focus({preventScroll: true});
    };
    row.append(button);
    results.append(row);
    const terms = [name, country.chinese, country.english, country.iso, country.prefix].map(normalize);
    return {row, button, terms};
  });
  search.oninput = () => {
    const query = normalize(search.value);
    let found = 0;
    for (const {row, terms} of entries) {
      row.hidden = !terms.some(term => term.includes(query));
      if (!row.hidden) found++;
    }
    empty.hidden = !!found;
    results.scrollTop = 0;
  };
  empty.hidden = true;
  dialog.onkeydown = event => {
    if (event.key === "Escape" && !event.isComposing) {
      event.preventDefault();
      event.stopPropagation();
      dialog.close();
      return;
    }
    const visible = entries.filter(item => !item.row.hidden);
    if (!visible.length) return;
    if (event.target === search && event.key === "Enter" && !event.isComposing) {
      event.preventDefault();
      visible[0].button.click();
    }
    if (!["ArrowDown","ArrowUp"].includes(event.key)) return;
    event.preventDefault();
    const index = visible.findIndex(item => item.button === document.activeElement);
    if (event.key === "ArrowUp" && index === 0) search.focus();
    else visible[index < 0 ? (event.key === "ArrowDown" ? 0 : visible.length - 1)
      : Math.min(visible.length - 1, index + (event.key === "ArrowDown" ? 1 : -1))].button.focus();
  };
  dialog.onclick = event => {
    if (event.target !== dialog) return;
    const rect = dialog.getBoundingClientRect();
    if (event.clientX < rect.left || event.clientY < rect.top || event.clientX > rect.right || event.clientY > rect.bottom) dialog.close();
  };
  const owner = new MutationObserver(() => { if (!trigger.isConnected) dialog.close(); });
  dialog.onclose = () => {
    owner.disconnect();
    dialog.remove();
    trigger.setAttribute("aria-expanded", "false");
  };
  document.body.append(dialog);
  owner.observe(document.body, { childList:true, subtree:true });
  trigger.setAttribute("aria-expanded", "true");
  dialog.showModal();
  const row = entries.find(item => item.button.dataset.iso === selected.iso)?.row;
  if (row) results.scrollTop = row.offsetTop - results.offsetTop - 4;
}
