import { diagramLabels, serviceCatalog, translations } from "./translations.js";

const root = document.documentElement;
const theme = document.querySelector("#theme-choice");
const language = document.querySelector("#language-choice");
const systemDark = matchMedia("(prefers-color-scheme: dark)");
const reducedMotion = matchMedia("(prefers-reduced-motion: reduce)");
const hero = document.querySelector(".hero");
const stories = hero.querySelector(".stories");
const slides = [...stories.children];
const slideButtons = [...hero.querySelectorAll("[data-slide]")];
const heroTitle = hero.querySelector("#title");
const heroIntro = hero.querySelector(".hero-intro");
const heroCopy = hero.querySelector(".hero-copy");
const heroEntries = hero.querySelector(".hero-entries");
const slideInterval = 6500;
const diagramLoadTimeout = 45_000;
const diagramSources = new Map();
const chartViews = [
  { name: "deployment", selector: "#deployment-system", label: "deploymentGraph" },
  { name: "architecture", selector: "#architecture-topic", label: "architectureGraph" },
  { name: "mobile-db", source: "architecture", label: "architectureGraph", hash: "#jobs-mobile-db" },
].map(({ name, selector, label, source = name, hash = "#" + name }) => {
  const status = document.querySelector(`#${name}-chart-status`);
  return {
    name, source, hash,
    menu: selector ? document.querySelector(selector) : null,
    node: document.querySelector(`#${name}-chart`),
    status,
    message: status.querySelector("[role=status]"),
    retry: status.querySelector("button"),
    label,
    visible: false,
    version: 0,
  };
});
const deploymentReadme = document.querySelector("#deployment-readme");
const architectureReadme = document.querySelector("#architecture-readme");
const mobileDbHash = "#jobs-mobile-db-architecture";
const sourceRoot = "https://github.com/JobsKits/JobsIM/blob/main/";

const localized = [
  ["i18n", "textContent"],
  ["i18nAria", "aria-label"],
  ["i18nContent", "content"],
].flatMap(([key, target]) => [...document.querySelectorAll(
  `[data-${key.replace(/[A-Z]/g, (letter) => `-${letter.toLowerCase()}`)}]`,
)].map((node) => ({
  node,
  key: node.dataset[key],
  target,
  fallback: target === "textContent" ? node.textContent : node.getAttribute(target),
})));

let locale = "zh-CN";
let activeSlide = location.hash === "#databases" ? 1 : 0;
let readingSlide = false;
let carouselTimer;
let heroOnScreen = typeof IntersectionObserver !== "function";
let drag;
let mermaidLoader;
let diagramRenderQueue = Promise.resolve();
let websiteContact;

function restore(select) {
  try {
    const saved = localStorage.getItem(`jobsim.website.${select.id}`);
    if ([...select.options].some((option) => option.value === saved)) {
      select.value = saved;
    } else if (select === theme && saved !== null) {
      // 已下线的主题沿用系统明暗，首次访问仍采用首页默认值。
      theme.value = "system";
      remember(theme);
    }
  } catch {
    // Preference controls still work when storage is restricted.
  }
}

function remember(select) {
  try {
    localStorage.setItem(`jobsim.website.${select.id}`, select.value);
  } catch {
    // Storage is optional for the current visit.
  }
}

function systemLocale() {
  for (const preferred of navigator.languages ?? []) {
    const code = preferred.toLowerCase();
    const base = code.split("-")[0];
    if (base === "zh") return /^zh-(hant|tw|hk|mo)(-|$)/.test(code) ? "zh-TW" : "zh-CN";
    if (Object.hasOwn(translations, base)) return base;
  }
  return "zh-CN";
}

function translate(key, fallback) {
  return translations[locale]?.[key] ?? fallback ?? translations["zh-CN"]?.[key];
}

function updateLanguage() {
  locale = language.value === "system" ? systemLocale() : language.value;
  root.lang = locale;
  for (const item of document.querySelectorAll("[data-service-role]")) {
    const [name, description] = serviceCatalog[locale][item.dataset.serviceRole];
    item.querySelector("dt span").textContent = name;
    item.querySelector("dd").textContent = description;
  }
  for (const { node, key, target, fallback } of localized) {
    const value = translate(key, fallback);
    if (target === "textContent") {
      node.textContent = value;
    } else {
      node.setAttribute(target, value);
      if (node instanceof HTMLSelectElement) node.title = value;
    }
  }
  document.querySelector(".locale").textContent = language.querySelector(`option[value="${locale}"]`).textContent;
  const { headline, intro } = translate("hero").continuity;
  if (locale.startsWith("zh")) {
    const firstLine = locale === "zh-TW" ? 5 : 3;
    const tail = document.createElement("span");
    tail.textContent = headline.slice(firstLine);
    heroTitle.replaceChildren(headline.slice(0, firstLine), tail);
  } else {
    heroTitle.textContent = headline;
  }
  heroIntro.textContent = intro;
  renderVisibleCharts();
  websiteContact?.updateLabels();
}

function updateTheme() {
  root.dataset.theme = theme.value === "system"
    ? (systemDark.matches ? "dark" : "light")
    : theme.value;
  document.querySelector('meta[name="theme-color"]').content =
    root.dataset.theme === "dark" ? "#050b18" : "#f7faff";
  renderVisibleCharts();
}

function initializeEntryQRPreview(links) {
  const preview = document.querySelector(".hero-qr-preview");
  if (!preview?.showPopover) return () => {};
  const image = preview.querySelector("img");
  const masthead = document.querySelector(".masthead");
  const pageJump = document.querySelector(".page-jump");
  let hovered;
  let focused;
  let hoveringPreview = false;
  let active;
  let hoverTimer;

  function close() {
    if (preview.matches(":popover-open")) preview.hidePopover();
    image.removeAttribute("src");
    active = null;
    hoveringPreview = false;
  }

  function position(link) {
    const viewport = window.visualViewport;
    const gap = 10;
    const viewportLeft = viewport?.offsetLeft ?? 0;
    const viewportTop = viewport?.offsetTop ?? 0;
    const left = viewportLeft + gap;
    const right = viewportLeft + (viewport?.width ?? root.clientWidth) - gap;
    const top = Math.max(viewportTop, masthead?.getBoundingClientRect().bottom ?? 0) + gap;
    const bottom = viewportTop + (viewport?.height ?? root.clientHeight) - gap;
    const card = link.getBoundingClientRect();
    const row = heroEntries.getBoundingClientRect();
    if (card.bottom <= top || card.top >= bottom || card.right <= left || card.left >= right) return false;
    let spaces = [
      ["above", left, top, right, Math.min(bottom, row.top - gap)],
      ["below", left, Math.max(top, row.bottom + gap), right, bottom],
      ["left", left, top, Math.min(right, row.left - gap), bottom],
      ["right", Math.max(left, row.right + gap), top, right, bottom],
    ];
    for (const control of [pageJump]) {
      if (!control || control.hidden) continue;
      const busy = control.getBoundingClientRect();
      spaces = spaces.flatMap(([side, x1, y1, x2, y2]) => {
        if (x1 >= busy.right + gap || x2 <= busy.left - gap || y1 >= busy.bottom + gap || y2 <= busy.top - gap) {
          return [[side, x1, y1, x2, y2]];
        }
        return [
          [side, x1, y1, busy.left - gap, y2],
          [side, busy.right + gap, y1, x2, y2],
          [side, x1, y1, x2, busy.top - gap],
          [side, x1, busy.bottom + gap, x2, y2],
        ];
      });
    }
    const cardCenterX = (card.left + card.right) / 2;
    const cardCenterY = (card.top + card.bottom) / 2;
    // 三个入口都优先在正上方预览，允许缩小，避免左侧空白更大时跳到整排左边。
    const priority = { above: 0, below: 1, left: 2, right: 2 };
    const placement = spaces.map(([side, x1, y1, x2, y2]) => {
      const size = Math.floor(Math.min(256, x2 - x1, y2 - y1));
      const centeredX = Math.max(x1, Math.min(x2 - size, cardCenterX - size / 2));
      const centeredY = Math.max(y1, Math.min(y2 - size, cardCenterY - size / 2));
      const x = side === "left" ? x2 - size : side === "right" ? x1 : centeredX;
      const y = side === "above" ? y2 - size : side === "below" ? y1 : centeredY;
      const distance = Math.hypot(x + size / 2 - cardCenterX, y + size / 2 - cardCenterY);
      return { side, size, x, y, distance };
    }).filter(({ size }) => size >= card.width + 28)
      .sort((a, b) => priority[a.side] - priority[b.side] || b.size - a.size || a.distance - b.distance)[0];
    if (!placement) return false;
    const { side, size, x, y } = placement;
    preview.dataset.side = side;
    preview.style.left = `${x}px`;
    preview.style.top = `${y}px`;
    preview.style.width = `${size}px`;
    return true;
  }

  function update() {
    const link = hovered ?? (hoveringPreview ? active : focused);
    const src = link?.querySelector("img").currentSrc;
    if (!src || heroEntries.hidden || !position(link)) {
      close();
      return;
    }
    if (image.src !== src) image.src = src;
    active = link;
    if (!preview.matches(":popover-open")) preview.showPopover();
  }

  function dismiss() {
    clearTimeout(hoverTimer);
    hovered = null;
    focused = null;
    close();
  }

  for (const link of links) {
    link.addEventListener("pointerenter", (event) => {
      if (event.pointerType === "touch") return;
      clearTimeout(hoverTimer);
      hovered = link;
      update();
    });
    link.addEventListener("pointerleave", () => {
      if (hovered !== link) return;
      hovered = null;
      hoverTimer = setTimeout(update, 120);
    });
    link.addEventListener("focus", () => {
      focused = link.matches(":focus-visible") ? link : null;
      update();
    });
    link.addEventListener("blur", () => {
      if (focused === link) focused = null;
      update();
    });
  }
  preview.addEventListener("pointerenter", () => {
    clearTimeout(hoverTimer);
    hoveringPreview = true;
  });
  preview.addEventListener("pointerleave", () => {
    hoveringPreview = false;
    hoverTimer = setTimeout(update, 120);
  });
  const reposition = () => { if (active || focused) update(); };
  for (const event of ["scroll", "resize"]) {
    window.addEventListener(event, reposition, { passive: true });
    window.visualViewport?.addEventListener(event, reposition, { passive: true });
  }
  new ResizeObserver(reposition).observe(heroEntries.parentElement);
  document.addEventListener("keydown", (event) => {
    if (event.key === "Escape" && active) dismiss();
  });
  return dismiss;
}

function initializeDeploymentEntryQRs() {
  if (!heroEntries || location.protocol !== "https:") return;
  const images = [...heroEntries.querySelectorAll("[data-entry-qr]")];
  const links = [...heroEntries.querySelectorAll("a")];
  const imageURLs = images.map((image) => new URL(`./entry-qr/${image.dataset.entryQr}.svg`, new URL("/website/", location.href)).href);
  if (images.length !== 3 || links.length !== 3) return;
  const dismissPreview = initializeEntryQRPreview(links);
  let check;
  let timer;
  let displayedURLs = [];

  function hideEntries() {
    dismissPreview();
    heroEntries.hidden = true;
    hero.classList.remove("has-entry-qr");
    images.forEach((image) => image.removeAttribute("src"));
    displayedURLs.forEach((url) => URL.revokeObjectURL(url));
    displayedURLs = [];
  }

  function inspect(url, method, contentType, signal) {
    return fetch(url, { method, cache: "no-store", credentials: "omit", redirect: "error", signal })
      .then((response) => {
        if (!response.ok || !response.headers.get("content-type")?.startsWith(contentType)) {
          throw new Error("Deployment entry unavailable");
        }
        return response;
      });
  }

  async function checkEntries() {
    if (check || document.hidden || !navigator.onLine) return;
    clearTimeout(timer);
    const request = new AbortController();
    check = request;
    const loadImages = heroEntries.hidden;
    const loadedURLs = [];
    const limit = setTimeout(() => {
      request.abort();
      if (check === request) hideEntries();
    }, 5000);
    try {
      const [, responses] = await Promise.all([
        Promise.all(links.map((link) => inspect(link.href, "HEAD", "text/html", request.signal))),
        Promise.all(imageURLs.map((url) => inspect(url, loadImages ? "GET" : "HEAD", "image/svg+xml", request.signal))),
      ]);
      if (loadImages) {
        const blobs = await Promise.all(responses.map((response) => response.blob()));
        if (request.signal.aborted || check !== request) return;
        await Promise.all(images.map((image, index) => {
          const url = URL.createObjectURL(blobs[index]);
          loadedURLs.push(url);
          image.src = url;
          return image.decode();
        }));
      }
      if (request.signal.aborted || check !== request) return;
      if (loadImages) displayedURLs = loadedURLs;
      hero.classList.add("has-entry-qr");
      heroEntries.hidden = false;
    } catch {
      request.abort();
      if (check === request) hideEntries();
    } finally {
      clearTimeout(limit);
      if (loadedURLs !== displayedURLs) loadedURLs.forEach((url) => URL.revokeObjectURL(url));
      if (check === request) {
        check = null;
        if (!document.hidden) timer = setTimeout(checkEntries, 20000);
      }
    }
  }

  function pauseEntryChecks() {
    clearTimeout(timer);
    const pending = check;
    check = null;
    pending?.abort();
  }

  document.addEventListener("visibilitychange", () => {
    if (document.hidden) {
      pauseEntryChecks();
      dismissPreview();
    } else {
      void checkEntries();
    }
  });
  window.addEventListener("offline", () => {
    pauseEntryChecks();
    hideEntries();
  });
  window.addEventListener("online", checkEntries);
  void checkEntries();
}

function scheduleSlide() {
  clearTimeout(carouselTimer);
  if (drag || readingSlide || !heroOnScreen || document.hidden || reducedMotion.matches ||
      hero.hasAttribute("data-paused") || hero.hasAttribute("data-rotating") ||
      heroCopy.matches(":focus-visible") || heroCopy.querySelector(":focus-visible") ||
      slides[activeSlide].querySelector("details[open]")) return;
  carouselTimer = setTimeout(() => moveSlide(1 - activeSlide), slideInterval);
}

function slidePosition(percent) {
  return `translateX(${percent}%)`;
}

function moveSlide(index, direction = 1, offset = 0) {
  const previous = activeSlide;
  if (index !== previous && slides[previous].contains(document.activeElement)) {
    heroCopy.focus({ preventScroll: true });
  }
  activeSlide = index;
  hero.dataset.story = index;
  slides.forEach((slide, i) => {
    const hidden = i !== index;
    slide.inert = hidden;
    if (hidden) slide.setAttribute("aria-hidden", "true");
    else slide.removeAttribute("aria-hidden");
    slideButtons[i].setAttribute("aria-pressed", String(!hidden));

    // 两页共用一条轨道，松手时从实际拖到的位置继续滑行。
    const from = (i === previous ? 0 : direction * 100) + offset;
    const to = hidden ? (index === previous ? direction : -direction) * 100 : 0;
    slide.getAnimations().forEach(animation => animation.cancel());
    slide.style.transform = "";
    if (from !== to && !reducedMotion.matches) {
      slide.animate([{ transform: slidePosition(from) }, { transform: slidePosition(to) }],
        { duration: 360, easing: "cubic-bezier(.2,.7,.3,1)" });
    }
  });
  scheduleSlide();
}

function beginDrag(event) {
  if (drag || !event.isPrimary || event.button !== 0 || event.target.closest("a,button,summary,.platform-badges li")) return;
  drag = { id: event.pointerId, x: event.clientX, y: event.clientY, width: stories.clientWidth, offset: 0 };
  stories.setPointerCapture(event.pointerId);
  hero.classList.add("is-dragging");
  scheduleSlide();
}

function followDrag(event) {
  if (event.pointerId !== drag?.id) return;
  const dx = event.clientX - drag.x;
  if (!drag.offset && Math.abs(dx) <= Math.abs(event.clientY - drag.y)) return;
  drag.offset = Math.max(-100, Math.min(100, 100 * dx / drag.width));
  slides.forEach((slide, i) => {
    slide.getAnimations().forEach(animation => animation.cancel());
    const origin = i === activeSlide ? 0 : dx < 0 ? 100 : -100;
    slide.style.transform = slidePosition(origin + drag.offset);
  });
}

function endDrag(event) {
  if (event.pointerId !== drag?.id) return;
  const dx = event.clientX - drag.x;
  const dy = event.clientY - drag.y;
  const { offset } = drag;
  drag = undefined;
  hero.classList.remove("is-dragging");
  const change = event.type === "pointerup" && Math.abs(dx) > Math.abs(dy);
  moveSlide(change ? 1 - activeSlide : activeSlide, (offset || dx) < 0 ? 1 : -1, offset);
}

function followSlideLink(hash) {
  if (hash === "#databases" || hash === "#page-top") {
    const index = hash === "#databases" ? 1 : 0;
    if (index !== activeSlide) moveSlide(index, index ? 1 : -1);
  }
}

function loadMermaid() {
  if (window.mermaid) return Promise.resolve(window.mermaid);
  mermaidLoader ??= new Promise((resolve, reject) => {
    const script = document.createElement("script");
    script.src = "./mermaid.min.js";
    const failed = () => {
      window.clearTimeout(timeout);
      script.remove();
      reject(new Error("Mermaid did not load"));
    };
    const timeout = window.setTimeout(failed, diagramLoadTimeout);
    script.onload = () => {
      if (!window.mermaid) {
        failed();
        return;
      }
      window.clearTimeout(timeout);
      resolve(window.mermaid);
    };
    script.onerror = failed;
    document.head.append(script);
  }).catch((error) => {
    mermaidLoader = undefined;
    throw error;
  });
  return mermaidLoader;
}

function setDiagramStatus(view, key) {
  view.status.hidden = !key;
  view.message.textContent = key ? translate(key) : "";
  view.retry.hidden = key !== "deploymentUnavailable";
}

function renderVisibleCharts() {
  for (const view of chartViews) {
    if (view.visible) void renderChart(view);
    else setDiagramStatus(view, "diagramPending");
  }
}

// The embedded database diagram and the topic selector read one set of charts.
function loadDiagrams(source) {
  const embedded = window.JobsIMPreviewCharts?.[source];
  if (embedded) return embedded;
  if (!diagramSources.has(source)) {
    const request = fetch(`./${source}-flowcharts.json`, { signal: AbortSignal.timeout(diagramLoadTimeout) })
      .then((response) => {
        if (!response.ok) throw new Error(`${source} chart data is unavailable`);
        return response.json();
      }).catch((error) => {
        diagramSources.delete(source);
        throw error;
      });
    diagramSources.set(source, request);
  }
  return diagramSources.get(source);
}

async function renderChart(view) {
  const { node, menu, name, label, source } = view;
  const version = ++view.version;
  const selected = menu?.value ?? name;
  node.setAttribute("aria-busy", "true");
  setDiagramStatus(view, "diagramLoading");
  if (name === "deployment") {
    deploymentReadme.href = new URL(`部署/${selected}/README.md#deployment-flow`, sourceRoot);
  } else if (name === "architecture") {
    node.dataset.topic = selected;
    const anchor = selected === "mobile-db" ? mobileDbHash : "#flows";
    architectureReadme.href = new URL("README.md" + anchor, sourceRoot);
  }
  try {
    const [diagrams, mermaid] = await Promise.all([loadDiagrams(source), loadMermaid()]);
    // Mermaid configuration is shared, so overlapping theme changes and chart renders run in order.
    const rendering = diagramRenderQueue.then(() => {
      if (version !== view.version) return;
      mermaid.initialize({
        startOnLoad: false,
        securityLevel: "strict",
        theme: root.dataset.theme === "dark" ? "dark" : "neutral",
        flowchart: { htmlLabels: false, useMaxWidth: false },
      });
      const labels = diagramLabels[locale] ?? {};
      const code = diagrams[selected]
        .replace(/"([^"]+)"/g, (_, text) => `"${labels[text] ?? text}"`)
        .replace(/\|([^|]+)\|/g, (_, text) => `|${labels[text] ?? text}|`);
      return mermaid.render(`${name}-flow-${version}`, code);
    });
    diagramRenderQueue = rendering.catch(() => {});
    const { svg } = await rendering ?? {};
    if (version !== view.version) return;
    if (!svg) throw new Error(`${name} chart did not produce an SVG`);
    view.cleanup?.();
    node.innerHTML = svg;
    const title = menu?.selectedOptions[0].textContent ?? "JobsMobileDB";
    node.firstElementChild.setAttribute("aria-label", `${title} · ${translate(label)}`);
    // Read the opening steps of tall deployment graphs at a useful size.
    view.cleanup = window.JobsDiagramViewport?.mount(node, { initialZoom: name === "deployment" ? 2.35 : 1 });
    setDiagramStatus(view, "");
  } catch (error) {
    if (version !== view.version) return;
    view.cleanup?.();
    view.cleanup = undefined;
    diagramSources.delete(source);
    node.replaceChildren();
    setDiagramStatus(view, "deploymentUnavailable");
    console.error(`JobsIM ${name} chart`, error);
  } finally {
    if (version === view.version) node.setAttribute("aria-busy", "false");
  }
}

restore(theme);
restore(language);
updateTheme();
updateLanguage();
initializeDeploymentEntryQRs();
theme.addEventListener("change", () => {
  remember(theme);
  updateTheme();
});
language.addEventListener("change", () => {
  remember(language);
  updateLanguage();
});
systemDark.addEventListener("change", () => {
  if (theme.value === "system") updateTheme();
});
window.addEventListener("languagechange", () => {
  if (language.value === "system") updateLanguage();
});

function initializeCarousel() {
  hero.classList.add("is-carousel");
  heroCopy.querySelector(".story-switch").hidden = false;
  moveSlide(activeSlide);
  slideButtons.forEach((button, index) => {
    button.addEventListener("click", () => moveSlide(index, index ? 1 : -1));
  });
  for (const link of document.querySelectorAll('a[href="#databases"],a[href="#page-top"]')) {
    link.addEventListener("click", event => {
      if (!event.metaKey && !event.ctrlKey && !event.shiftKey && !event.altKey) followSlideLink(link.hash);
    });
  }
  window.addEventListener("hashchange", () => followSlideLink(location.hash));
  hero.addEventListener("motionchange", scheduleSlide);
  heroCopy.addEventListener("keydown", event => {
    if (drag) return;
    if (event.key === " " && event.target === heroCopy) {
      event.preventDefault();
      hero.toggleAttribute("data-paused");
      hero.dispatchEvent(new Event("motionchange"));
    } else if (event.key === "ArrowLeft" || event.key === "ArrowRight") {
      event.preventDefault();
      moveSlide(1 - activeSlide, event.key === "ArrowRight" ? 1 : -1);
    }
  });
  for (const event of ["focusin", "focusout"]) {
    heroCopy.addEventListener(event, () => requestAnimationFrame(scheduleSlide));
  }
  for (const event of ["pointerenter", "pointerleave"]) {
    heroCopy.addEventListener(event, pointer => {
      readingSlide = pointer.pointerType === "mouse" && pointer.type === "pointerenter";
      scheduleSlide();
    });
  }
  stories.addEventListener("toggle", scheduleSlide, true);
  stories.addEventListener("scroll", scheduleSlide, true);
  stories.addEventListener("pointerdown", beginDrag);
  stories.addEventListener("pointermove", followDrag);
  for (const event of ["pointerup", "pointercancel", "lostpointercapture"]) {
    stories.addEventListener(event, endDrag);
  }
  document.addEventListener("visibilitychange", scheduleSlide);
  reducedMotion.addEventListener("change", scheduleSlide);
  if (typeof IntersectionObserver === "function") {
    const heroObserver = new IntersectionObserver(([entry]) => {
      heroOnScreen = entry.isIntersecting;
      scheduleSlide();
    });
    heroObserver.observe(stories);
  }
}
initializeCarousel();

for (const view of chartViews) {
  const render = () => {
    view.visible = true;
    observer?.disconnect();
    void renderChart(view);
  };
  const observer = typeof IntersectionObserver === "function"
    ? new IntersectionObserver(([entry]) => {
      if (entry.isIntersecting && !view.visible) render();
    }, { rootMargin: "600px 0px" })
    : undefined;
  const renderAnchoredChart = () => {
    if (view.name === "architecture" && location.hash === mobileDbHash) {
      view.menu.value = "mobile-db";
      render();
    } else if (!view.visible && location.hash === view.hash) {
      render();
    }
  };
  view.menu?.addEventListener("change", () => {
    if (view.name === "architecture") {
      if (view.menu.value === "mobile-db") {
        history.replaceState(history.state, "", mobileDbHash);
      } else if (location.hash === mobileDbHash) {
        history.replaceState(history.state, "", "#architecture");
      }
    }
    render();
  });
  view.retry.addEventListener("click", () => {
    view.node.focus({ preventScroll: true });
    render();
  });
  window.addEventListener("hashchange", renderAnchoredChart);
  observer?.observe(view.node);
  renderAnchoredChart();
  if (!observer && !view.visible) render();
}

const websiteContactLocales = {
  "zh-CN": {
    title: "官网咨询", history: "咨询记录", retry: "重试", message: "在此输入咨询内容", send: "发送",
    me: "我", peer: "客服", connecting: "正在连接…", unavailable: "当前无法连接官网咨询。",
    readFailed: "暂时无法读取咨询记录。", sending: "正在发送…", sent: "已发送。",
    limited: "发送过于频繁，请稍后再试。", full: "此咨询已达到消息上限。", sendFailed: "发送结果未确认，点击发送可重试。",
  },
  "zh-TW": {
    title: "官網諮詢", history: "諮詢記錄", retry: "重試", message: "在此輸入諮詢內容", send: "傳送",
    me: "我", peer: "客服", connecting: "正在連線…", unavailable: "暫時無法連線到官網諮詢。",
    readFailed: "暫時無法讀取諮詢記錄。", sending: "正在傳送…", sent: "已傳送。",
    limited: "傳送過於頻繁，請稍後再試。", full: "這則諮詢已達到訊息上限。", sendFailed: "傳送結果尚未確認，請點傳送重試。",
  },
  en: {
    title: "Website support", history: "Conversation history", retry: "Retry", message: "Enter your inquiry here", send: "Send",
    me: "You", peer: "Support", connecting: "Connecting…", unavailable: "Website support is unavailable.",
    readFailed: "Conversation history is unavailable.", sending: "Sending…", sent: "Sent.",
    limited: "Too many messages. Try again shortly.", full: "This conversation has reached its message limit.", sendFailed: "Delivery unconfirmed. Select Send to retry.",
  },
  ja: {
    title: "お問い合わせ", history: "会話履歴", retry: "再試行", message: "お問い合わせ内容を入力", send: "送信",
    me: "自分", peer: "サポート", connecting: "接続中…", unavailable: "現在お問い合わせを利用できません。",
    readFailed: "会話履歴を取得できません。", sending: "送信中…", sent: "送信しました。",
    limited: "送信が多すぎます。少し待ってからお試しください。", full: "メッセージ数の上限に達しました。", sendFailed: "送信結果を確認できません。送信ボタンで再試行してください。",
  },
  ko: {
    title: "웹사이트 문의", history: "대화 기록", retry: "다시 시도", message: "여기에 문의 내용을 입력하세요", send: "보내기",
    me: "나", peer: "지원팀", connecting: "연결 중…", unavailable: "현재 웹사이트 문의를 이용할 수 없습니다.",
    readFailed: "대화 기록을 불러올 수 없습니다.", sending: "보내는 중…", sent: "보냈습니다.",
    limited: "메시지가 너무 많습니다. 잠시 후 다시 시도하세요.", full: "이 대화의 메시지 한도에 도달했습니다.", sendFailed: "전송이 확인되지 않았습니다. 보내기를 눌러 다시 시도하세요.",
  },
  fr: {
    title: "Assistance du site", history: "Historique", retry: "Réessayer", message: "Saisissez votre demande ici", send: "Envoyer",
    me: "Vous", peer: "Assistance", connecting: "Connexion…", unavailable: "L’assistance du site est indisponible.",
    readFailed: "L’historique est indisponible.", sending: "Envoi…", sent: "Envoyé.",
    limited: "Trop de messages. Réessayez dans un instant.", full: "Cette conversation a atteint sa limite de messages.", sendFailed: "Envoi non confirmé. Sélectionnez Envoyer pour réessayer.",
  },
  es: {
    title: "Soporte del sitio", history: "Historial", retry: "Reintentar", message: "Escribe aquí tu consulta", send: "Enviar",
    me: "Tú", peer: "Soporte", connecting: "Conectando…", unavailable: "El soporte del sitio no está disponible.",
    readFailed: "El historial no está disponible.", sending: "Enviando…", sent: "Enviado.",
    limited: "Demasiados mensajes. Inténtalo en breve.", full: "Esta conversación alcanzó el límite de mensajes.", sendFailed: "Envío sin confirmar. Pulsa Enviar para reintentar.",
  },
  de: {
    title: "Website-Support", history: "Gesprächsverlauf", retry: "Erneut versuchen", message: "Geben Sie hier Ihre Anfrage ein", send: "Senden",
    me: "Sie", peer: "Support", connecting: "Verbindung wird hergestellt…", unavailable: "Der Website-Support ist nicht verfügbar.",
    readFailed: "Der Gesprächsverlauf ist nicht verfügbar.", sending: "Wird gesendet…", sent: "Gesendet.",
    limited: "Zu viele Nachrichten. Versuchen Sie es gleich erneut.", full: "Das Nachrichtenlimit für dieses Gespräch ist erreicht.", sendFailed: "Versand nicht bestätigt. Wählen Sie Senden, um es erneut zu versuchen.",
  },
  ru: {
    title: "Поддержка сайта", history: "История переписки", retry: "Повторить", message: "Введите ваш вопрос здесь", send: "Отправить",
    me: "Вы", peer: "Поддержка", connecting: "Подключение…", unavailable: "Поддержка сайта недоступна.",
    readFailed: "История переписки недоступна.", sending: "Отправляется…", sent: "Отправлено.",
    limited: "Слишком много сообщений. Повторите попытку позже.", full: "Достигнут лимит сообщений в переписке.", sendFailed: "Доставка не подтверждена. Нажмите «Отправить» ещё раз.",
  },
  bo: {
    title: "དྲ་ཚིགས་རོགས་རམ།", history: "གླེང་མོལ་ཟིན་ཐོ།", retry: "བསྐྱར་ཚོད།", message: "འདིར་དྲི་བ་འབྲི་རོགས།", send: "སྐུར།",
    me: "ང་།", peer: "རོགས་རམ།", connecting: "མཐུད་བཞིན་ཡོད།", unavailable: "དྲ་ཚིགས་རོགས་རམ་ལ་མཐུད་མ་ཐུབ།",
    readFailed: "གླེང་མོལ་ཟིན་ཐོ་ཀློག་མ་ཐུབ།", sending: "སྐུར་བཞིན་ཡོད།", sent: "བསྐུར་ཟིན།",
    limited: "འཕྲིན་མང་དྲགས་པས་ཏོག་ཙམ་ནས་བསྐྱར་ཚོད་བྱོས།", full: "འཕྲིན་གྱི་ཚད་ལ་སླེབས་སོང་།", sendFailed: "བསྐུར་ཡོད་མེད་ངེས་མེད། སྐུར་ལ་བསྐྱར་གནོན་བྱོས།",
  },
};

const websiteContactFileLabels = {
  "zh-CN": ["添加文件", "移除文件", "每条消息最多 9 个文件。", "请选择非空文件，合计不超过 1 GB。", "附件超出剩余空间。"],
  "zh-TW": ["加入檔案", "移除檔案", "每則訊息最多 9 個檔案。", "請選擇非空檔案，合計不得超過 1 GB。", "附件超出剩餘空間。"],
  en: ["Add files", "Remove file", "Add up to 9 files per message.", "Choose nonempty files totaling no more than 1 GB.", "The attachments exceed the remaining storage."],
  ja: ["ファイルを追加", "ファイルを削除", "1 件につき最大 9 ファイルです。", "空でないファイルを合計 1 GB 以内で選んでください。", "残りの容量を超えています。"],
  ko: ["파일 추가", "파일 제거", "메시지당 파일을 최대 9개 추가할 수 있습니다.", "비어 있지 않은 파일을 총 1 GB 이하로 선택하세요.", "남은 첨부 용량을 초과했습니다."],
  fr: ["Ajouter des fichiers", "Retirer le fichier", "Ajoutez jusqu’à 9 fichiers par message.", "Choisissez des fichiers non vides totalisant au plus 1 Go.", "Les pièces jointes dépassent l’espace disponible."],
  es: ["Añadir archivos", "Quitar archivo", "Añade hasta 9 archivos por mensaje.", "Elige archivos no vacíos de hasta 1 GB en total.", "Los adjuntos superan el espacio disponible."],
  de: ["Dateien hinzufügen", "Datei entfernen", "Pro Nachricht sind bis zu 9 Dateien möglich.", "Wählen Sie nicht leere Dateien mit insgesamt höchstens 1 GB aus.", "Die Anhänge überschreiten den verbleibenden Speicherplatz."],
  ru: ["Добавить файлы", "Удалить файл", "До 9 файлов в одном сообщении.", "Выберите непустые файлы общим размером до 1 ГБ.", "Вложения превышают доступный объём."],
  bo: ["ཡིག་ཆ་ཁ་སྣོན།", "ཡིག་ཆ་སུབ།", "འཕྲིན་རེར་ཡིག་ཆ་ 9 བར་སྣོན་ཐུབ།", "ཡིག་ཆ་སྟོང་པ་མིན་པ་དང་། སྤྱིའི་ཚད་ 1 GB ལས་མི་བརྒལ་བ་འདེམས།", "ཟུར་སྣོན་གྱིས་ལྷག་མའི་ཤོང་ཚད་བརྒལ་སོང་།"],
};

const websiteContactChunkBytes = 1024 * 1024;
const attachmentIDPattern = /^[\da-f]{8}(?:-[\da-f]{4}){3}-[\da-f]{12}$/i;

async function runWebsiteContact(path, signal, body, method = body === undefined ? "GET" : "POST") {
  const headers = { "X-JobsIM-Website": "contact" };
  const options = { method, headers, credentials: "same-origin", signal: AbortSignal.any([signal, AbortSignal.timeout(12000)]), cache: "no-store" };
  if (body !== undefined) {
    headers["Content-Type"] = body instanceof Blob ? "application/octet-stream" : "application/json";
    options.body = body instanceof Blob ? body : JSON.stringify(body);
  }
  const response = await fetch("/api/website-contact" + path, options);
  const value = await response.json().catch(() => ({}));
  if (!response.ok) {
    const error = new Error("Website consultation request failed");
    error.status = response.status;
    error.code = value.error?.code;
    throw error;
  }
  return value;
}

function websiteContactLabels() {
  const [addFiles, removeFile, tooManyFiles, invalidFiles, attachmentQuota] = websiteContactFileLabels[locale] ?? websiteContactFileLabels.en;
  return { ...(websiteContactLocales[locale] ?? websiteContactLocales.en), addFiles, removeFile, tooManyFiles, invalidFiles, attachmentQuota, empty: "" };
}

function createWebsiteContact(button) {
  const labels = websiteContactLabels();
  const dialog = document.createElement("section");
  dialog.id = "website-contact-panel";
  dialog.className = "website-contact-dialog";
  dialog.setAttribute("role", "dialog");
  dialog.setAttribute("aria-label", labels.title);
  dialog.tabIndex = -1;

  const host = document.createElement("div");
  host.className = "website-contact-kit";
  dialog.append(host);
  button.after(dialog);
  button.setAttribute("aria-controls", dialog.id);
  let kit;
  let notice;
  if (location.protocol !== "https:" || !globalThis.JobsIMDirectChat) {
    notice = document.createElement("p");
    notice.className = "website-contact-notice";
    notice.setAttribute("role", "status");
    notice.textContent = labels.unavailable;
    host.append(notice);
  } else {
    kit = globalThis.JobsIMDirectChat.mountPanel(host, {
      labels,
      embedded: true,
      textOnly: true,
      titleLogo: location.protocol === "file:" ? "./Logo.svg" : "/Logo.svg",
      fileAttachments: { maxCount: 9, maxBytes: 1_000_000_000 },
      maxLength: 2000,
      shouldPoll: () => !dialog.hidden,
      async resolveTarget({ signal }) {
        const open = () => runWebsiteContact("", signal, {});
        const opened = navigator.locks
          ? await navigator.locks.request("jobsim-website-contact", { signal }, open)
          : await open();
        return {
          kind: "direct",
          conversationId: opened.id,
          async listMessages({ signal: readSignal }) {
            const result = await runWebsiteContact("/history", readSignal);
            const { peer } = websiteContactLabels();
            return result.items.map(message => ({ ...message, senderName: peer }));
          },
          sendText({ text, clientId, signal: sendSignal }) {
            return runWebsiteContact("/messages", sendSignal, { text, clientId });
          },
          async sendFiles({ text, clientId, files, signal: sendSignal }) {
            for (const attachment of files) {
              const { id, file } = attachment;
              const parameters = new URLSearchParams({ name: file.name, size: String(file.size) });
              const partCount = Math.ceil(file.size / websiteContactChunkBytes);
              while (attachment.nextChunk < partCount) {
                const index = attachment.nextChunk;
                const start = index * websiteContactChunkBytes;
                attachment.started = true;
                await runWebsiteContact(`/attachments/${id}/chunks/${index}?${parameters}`, sendSignal,
                  file.slice(start, start + websiteContactChunkBytes), "PUT");
                attachment.nextChunk++;
              }
            }
            return runWebsiteContact("/messages", sendSignal, { text, clientId, attachments: files.map(({ id }) => id) });
          },
          discardFiles({ files, signal: discardSignal }) {
            return Promise.allSettled(files.filter(({ started }) => started).map(({ id }) =>
              runWebsiteContact(`/attachments/${id}`, discardSignal, undefined, "DELETE")));
          },
          attachmentURL(id) {
            return typeof id === "string" && attachmentIDPattern.test(id) ? `/api/website-contact/attachments/${id}` : "";
          },
        };
      },
    });
  }
  return {
    dialog,
    button,
    refresh: () => kit?.refresh(),
    updateLabels() {
      const current = websiteContactLabels();
      dialog.setAttribute("aria-label", current.title);
      kit?.setLabels(current);
      if (notice) notice.textContent = current.unavailable;
    },
  };
}

function closeWebsiteContact(restoreFocus = false) {
  if (!websiteContact || websiteContact.dialog.hidden) return;
  const { dialog, button } = websiteContact;
  dialog.hidden = true;
  button.setAttribute("aria-expanded", "false");
  if (restoreFocus) button.focus({ preventScroll: true });
}

function dismissWebsiteContactOutside(event) {
  if (websiteContact && !event.composedPath().includes(websiteContact.dialog)) closeWebsiteContact();
}

document.addEventListener("pointerdown", dismissWebsiteContactOutside, true);
document.addEventListener("focusin", dismissWebsiteContactOutside);
document.addEventListener("keydown", event => {
  if (event.key !== "Escape" || event.defaultPrevented || !websiteContact || websiteContact.dialog.hidden) return;
  event.preventDefault();
  closeWebsiteContact(true);
});

for (const button of document.querySelectorAll("[data-website-contact]")) {
  const icon = globalThis.JobsIMDirectChat?.createSupportIcon?.();
  if (icon) button.querySelector(".website-contact-icon").append(icon);
  button.addEventListener("click", () => {
    websiteContact ??= createWebsiteContact(button);
    websiteContact.dialog.hidden = false;
    button.setAttribute("aria-expanded", "true");
    websiteContact.dialog.focus({ preventScroll: true });
    void websiteContact.refresh();
  });
}

const get = selector => document.querySelector(selector);
const menu = get(".menu-toggle");
const navigation = get("#main-sections");
const groupButtons = [...navigation.querySelectorAll("button[aria-controls]")];
const groupLinks = button => document.getElementById(button.getAttribute("aria-controls"));
function openGroup(button) {
  for (const item of groupButtons) {
    item.setAttribute("aria-expanded", String(item === button));
    groupLinks(item).hidden = item !== button;
  }
}
function expand(show) {
  if (!show) openGroup(null);
  menu.setAttribute("aria-expanded", String(show));
  navigation.classList.toggle("is-open", show);
}
menu.onclick = event => {
  const open = menu.getAttribute("aria-expanded") !== "true";
  expand(open);
  if (open && event.detail === 0) navigation.querySelector("a").focus();
};
for (const button of groupButtons) {
  button.onclick = () => openGroup(groupLinks(button).hidden ? button : null);
  button.addEventListener("keydown", event => {
    if (!["ArrowDown", "ArrowUp"].includes(event.key)) return;
    event.preventDefault();
    openGroup(button);
    const items = groupLinks(button).querySelectorAll("a");
    items[event.key === "ArrowUp" ? items.length - 1 : 0].focus();
  });
}
document.addEventListener("click", event => {
  if (!event.target.closest(".menu-toggle,.section-menu button")) expand(false);
});
document.addEventListener("focusin", event => {
  if (!event.target.closest(".menu-toggle,.sections")) expand(false);
  else if (!event.target.closest(".section-menu")) openGroup(null);
});
document.addEventListener("keydown", event => {
  if (event.key !== "Escape") return;
  const current = groupButtons.find(button => !groupLinks(button).hidden);
  if (current) {
    openGroup(null);
    current.focus();
  } else if (menu.getAttribute("aria-expanded") === "true") {
    expand(false);
    menu.focus();
  }
});
matchMedia("(max-width:1270px)").addEventListener("change", () => expand(false));
const links = [...document.querySelectorAll(".sections a")];
// 目录始终定位到组的静态起点，吸顶后的标题不再代表原始位置。
const targets = links.map(link => get(link.hash));
const architectureTopic = get("#architecture-topic");
const architectureSection = get("#architecture");
const middleware = get("#middleware");
const servicesLink = get('.sections a[href="#services"]');
const mobileDbLink = get('.sections a[href="#jobs-mobile-db"]');
const masthead = get(".masthead");
function scrollSpy() {
  const last = window.scrollY + innerHeight >= document.documentElement.scrollHeight - 3;
  const marker = Math.max(innerHeight * 0.32, masthead.offsetHeight + 32);
  let current = last ? links.at(-1) : links[targets.findLastIndex(el => el.getBoundingClientRect().top <= marker)];
  // 中间件总标题与第一项之间的留白也属于中间件。
  if (current === servicesLink && middleware.getBoundingClientRect().top <= marker) current = mobileDbLink;
  if (!last && location.hash === mobileDbHash && architectureTopic.value === "mobile-db") {
    const bounds = architectureSection.getBoundingClientRect();
    if (bounds.top <= marker && marker < bounds.bottom) current = mobileDbLink;
  }
  links.forEach(link => {
    if (link === current) link.setAttribute("aria-current", "location");
    else link.removeAttribute("aria-current");
  });
  for (const button of groupButtons) {
    button.classList.toggle("is-current", Boolean(current && groupLinks(button).contains(current)));
  }
}
new ResizeObserver(() => {
  root.style.setProperty("--nav-height", masthead.offsetHeight + "px");
  scrollSpy();
}).observe(masthead);
architectureTopic.addEventListener("change", scrollSpy);
addEventListener("hashchange", scrollSpy);
addEventListener("scroll", scrollSpy, { passive: true });
scrollSpy();

if (heroEntries) {
  new ResizeObserver(([entry]) => {
    hero.style.setProperty("--qr-space", entry.contentRect.height + 18 + "px");
  }).observe(heroEntries);
}
