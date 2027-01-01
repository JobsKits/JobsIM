import { mailPanel } from "./demo-verification.js";
import {
  ArrowLeftRight, Bookmark, Check, ChevronDown, ChevronLeft, ChevronRight, ContactRound,
  Search, Settings, Trash2, UserRoundPlus, createElement,
} from "lucide";

// 对照 IMPersonalCenterVC 和 IMRootVC。每个演示标段只持有本页的资料和本地媒体。
const icon = name => {
  const svg = createElement(name);
  svg.setAttribute("aria-hidden", "true");
  return svg.outerHTML;
};
const text = value => String(value).replaceAll("&", "&amp;").replaceAll("<", "&lt;")
  .replaceAll(">", "&gt;").replaceAll('"', "&quot;");
const action = (key, content, attrs = "") =>
  `<button type="button" data-profile-action="${key}" ${attrs}>${content}</button>`;
const pages = { profile:"myProfile", saved:"mySaved", settings:"settings" };
const menu = [["profile", ContactRound], ["saved", Bookmark], ["settings", Settings], ["switchAccount", ArrowLeftRight]];

function portrait(item) {
  if (item?.video) return `<video src="${item.url}" muted loop autoplay playsinline></video>`;
  const url = item?.url ?? document.querySelector('link[rel="icon"]').href;
  return `<img src="${text(url)}" alt="" draggable="false">`;
}

export function profileTab(lang, selected, profile = {}) {
  const title = selected ? JOBSIM_PROFILE_LABELS[lang].personalTabMe : portrait(profile.avatar) + "lin";
  return `<button type="button" data-action="profile" aria-pressed="${selected}">${title}</button>`;
}

function home(w, profile) {
  const rows = menu.map(([key, symbol]) => action(key,
    icon(symbol) + `<span>${w[pages[key] ?? key]}</span>` + icon(ChevronRight))).join("");
  return `<div class="personal-identity">
      ${action("avatar", portrait(profile.avatar), `aria-label="${w.changeAvatar}"`)}
      <b>${text(profile.nickname || "Lin")}</b><small>@lin</small>
    </div>
    <div class="personal-group">${rows}</div>
    <div class="personal-footer">${action("logout", w.logout)}</div>`;
}

function section(title, rows) {
  return `<details open><summary>${title}${icon(ChevronDown)}</summary><div class="personal-group">${rows}</div></details>`;
}

function fact(title, value) {
  return `<div class="personal-fact"><span>${title}</span><span>${value}</span></div>`;
}

function details(w, profile) {
  return `<div class="personal-group">
    ${fact(w.username, "lin")}
    <label>${w.myProfileNickname}<input data-personal="nickname" maxlength="32" autocomplete="off"
      value="${text(profile.nickname || "Lin")}"></label>
    ${action("qr", `<span>${w.myProfileQRCode}</span>`+icon(ChevronRight))}
    </div>` +
    section(w.profileIntroductionSection, `<textarea rows="3" data-personal="signature" maxlength="140"
      aria-label="${w.profileIntroductionSection}" placeholder="${w.profileSignaturePlaceholder}">${text(profile.signature || "")}</textarea>`) +
    section(w.profileDetailsSection, fact(w.profileUID, "demo-lin") + fact(w.profileBirthday, w.profileBirthdayNotSet)
      + fact(w.profileAddress, w.profileBirthdayNotSet)) +
    section(w.profileContactSection, mailPanel(profile.language, "profile", profile.identity));
}

function preferences(w, profile) {
  const language = document.getElementById("language-choice");
  const current = Array.from(language.options).find(option => option.value === profile.language);
  const theme = document.getElementById("theme-choice").selectedOptions[0];
  const toggle = key => `<label>${w[key]}<input type="checkbox" role="switch" data-personal="${key}"
    ${profile[key] ? "checked" : ""}></label>`;
  return section(w.settingsBasic,
    fact(w.theme, w[profile.theme] || text(theme.textContent)) + fact(w.language, text(current.textContent)) +
    fact(w.font, w[profile.font] || w.standard) + toggle("notifications") + toggle("notificationPreview")) +
    section(w.settingsPrivacyGroup, toggle("shareLocation") + toggle("usernameSearchAllowed") + fact(w.joinGroup, "")) +
    section(w.settingsAccountGroup, fact(w.devices, "1") + `<button type="button" data-action="auth-change"><span>${w.settingsAccountSecurity}</span>${w.passwordChange}${icon(ChevronRight)}</button>` + fact(w.myReports, "0")) +
    section(w.settingsStorageGroup, fact(w.settingsDataTools, ""));
}

function panel(w, profile) {
  const page = profile.page;
  if (!page) return home(w, profile);
  const header = `<header class="im-head">${action("back", icon(ChevronLeft), `aria-label="${w.back}"`)}
    <strong>${w[pages[page]]}</strong></header>`;
  if (page === "profile") return header + details(w, profile);
  if (page === "settings") return header + preferences(w, profile);
  return header + `<label class="personal-search">${icon(Search)}
    <input type="search" autocomplete="off" placeholder="${w.search}" aria-label="${w.search}"></label>
    ${(profile.saved ?? []).map(label => `<p class="im-saved-row">${icon(Bookmark)}${text(label)}</p>`).join("")}
    <div class="personal-empty" ${profile.saved?.length ? "hidden" : ""}>${icon(Bookmark)}${w.empty}</div>`;
}

export function profileScreen(lang, profile = {}) {
  return `<div class="im-personal" data-personal-page="${profile.page || "home"}">
    <div class="personal-list">${panel(JOBSIM_PROFILE_LABELS[lang], profile)}</div></div>`;
}

// 弹层仅覆盖手机屏幕，旁边的桌面仍可独立操作。
function present(root, title, html, alert = false) {
  const layer = document.createElement("div");
  layer.className = "personal-layer";
  layer.innerHTML = `<div role="${alert ? "alertdialog" : "dialog"}" aria-label="${title}">${html}</div>`;
  root.querySelector(".personal-list").inert = true;
  root.append(layer);
  layer.querySelector("button").focus({preventScroll:true});
}

function dismiss(root) {
  root.querySelector(".personal-layer")?.remove();
  root.querySelector(".personal-list").inert = false;
}

function render(root, profile, focus) {
  root.outerHTML = profileScreen(profile.language, profile);
  if (focus) document.querySelector(`.im-personal [data-profile-action="${focus}"]`)?.focus({preventScroll:true});
}

function gallery(root, profile, w) {
  const items = profile.history || [];
  const slides = items.length ? items.map(portrait).join("") : portrait();
  const remove = items.length ? action("remove", icon(Trash2), `aria-label="${w.avatarHistoryDelete}"`) : "";
  const identity = root.querySelector(".personal-identity");
  identity.querySelector("button").outerHTML = `<div class="personal-gallery">
    <div tabindex="0" class="personal-slides">${slides}</div>
    ${action("collapse", icon(ChevronDown), `aria-label="${w.back}"`)}${remove}</div>`;
  const track = identity.querySelector(".personal-slides");
  track.scrollLeft = Math.max(0, items.indexOf(profile.avatar)) * track.clientWidth;
}

function currentSlide(root) {
  const track = root.querySelector(".personal-slides");
  return Math.round(track.scrollLeft / track.clientWidth);
}

export function profileAction(control, lang, profile) {
  const root = control.closest(".im-personal");
  const w = JOBSIM_PROFILE_LABELS[lang], key = control.dataset.profileAction;
  const cancel = action("cancel", w.cancel);
  if (key === "back" || Object.hasOwn(pages, key)) {
    const previous = profile.page;
    profile.page = key === "back" ? null : key;
    render(root, profile, profile.page ? "back" : previous);
  } else if (key === "switchAccount") {
    present(root, w.switchAccount, action("current", portrait(profile.avatar) + "<span>lin</span>" + icon(Check)) +
      `<button type="button" data-action="auth-login">${icon(UserRoundPlus)}${w.addAccount}</button>`);
  } else if (key === "logout") {
    present(root, w.logout, `<b>${w.logout}</b><p>${w.logoutConfirmCurrent}</p>${cancel}
      <button type="button" data-action="auth-login">${w.logout}</button>`, true);
  } else if (key === "qr") {
    present(root, w.myProfileQRCode, `<p>${w.profileQRUnavailable}</p>${cancel}`, true);
  } else if (key === "avatar") {
    present(root, w.changeAvatar, action("album", w.avatarAlbum) + action("camera", w.avatarCamera) + cancel +
      `<input type="file" hidden accept="image/png,image/jpeg,image/gif,video/mp4,video/quicktime" data-avatar-file>`);
  } else if (key === "camera") {
    // 官网演示保留原生的相机不可用分支，不申请设备权限。
    dismiss(root);
    present(root, w.changeAvatar, `<p>${w.avatarCameraUnavailable}</p>${cancel}`, true);
  } else if (key === "album") {
    root.querySelector("[data-avatar-file]").click();
  } else if (key === "collapse") {
    profile.avatar = profile.history?.[currentSlide(root)];
    render(root, profile, "avatar");
  } else if (key === "remove") {
    present(root, w.avatarHistoryDelete, `<p>${w.avatarHistoryDeleteConfirm}</p>${cancel}${action("delete", w.avatarHistoryDelete)}`, true);
  } else if (key === "delete") {
    const [removed] = profile.history.splice(currentSlide(root), 1);
    if (removed === profile.avatar) profile.avatar = null;
    URL.revokeObjectURL(removed.url);
    render(root, profile, "avatar");
  } else if (key === "current" || key === "cancel") {
    dismiss(root);
  }
}

async function choosePhoto(input, profile) {
  const file = input.files[0];
  if (!file) return;
  input.value = "";
  const root = input.closest(".im-personal");
  const w = JOBSIM_PROFILE_LABELS[profile.language];
  if (!input.accept.split(",").includes(file.type)) {
    dismiss(root);
    present(root, w.changeAvatar, `<p>JPEG · PNG · GIF · MP4 · MOV</p>${action("cancel", w.cancel)}`, true);
    return;
  }
  const item = {url:URL.createObjectURL(file), video:file.type.startsWith("video/")};
  const media = document.createElement(item.video ? "video" : "img");
  const available = await new Promise(resolve => {
    media[item.video ? "onloadedmetadata" : "onload"] = () => resolve(true);
    media.onerror = () => resolve(false);
    media.src = item.url;
  });
  if (!input.isConnected || !available || media.duration > 60) {
    URL.revokeObjectURL(item.url);
    if (!input.isConnected) return;
    dismiss(root);
    present(root, w.changeAvatar, `<p>${available ? w.avatarVideoLimit : "JPEG · PNG · GIF · MP4 · MOV"}</p>${action("cancel", w.cancel)}`, true);
    return;
  }
  (profile.history ??= []).unshift(item);
  profile.avatar = item;
  render(root, profile, "avatar");
}

export function bindProfile(phone, getProfile) {
  phone.addEventListener("input", event => {
    const input = event.target;
    if (input.dataset.personal) {
      getProfile()[input.dataset.personal] = input.type === "checkbox" ? input.checked : input.value;
    }
  });
  phone.addEventListener("change", event => {
    if (event.target.matches("[data-avatar-file]")) choosePhoto(event.target, getProfile());
  });
  phone.addEventListener("keydown", event => {
    const root = event.target.closest(".im-personal");
    if (!root) return;
    if (event.key === "Escape" && event.target.closest(".personal-layer")) dismiss(root);
    if (event.key === "ArrowDown" && event.target.matches('[data-profile-action="avatar"]')) {
      event.preventDefault();
      gallery(root, getProfile(), JOBSIM_PROFILE_LABELS[phone.lang]);
      root.querySelector(".personal-slides").focus({preventScroll:true});
    }
  });
  phone.addEventListener("click", event => {
    if (event.target.matches(".personal-layer")) dismiss(event.target.closest(".im-personal"));
  });
  phone.addEventListener("pointerdown", event => {
    if (event.button !== 0 || !event.isPrimary) return;
    const track = event.target.closest(".personal-slides");
    if (track) {
      const remove = track.parentElement.querySelector('[data-profile-action="remove"]');
      if (!remove) return;
      const timer = setTimeout(() => { if (remove.isConnected) remove.click(); }, 600);
      const abort = new AbortController();
      const finish = () => { clearTimeout(timer); abort.abort(); };
      for (const type of ["pointerup", "pointercancel", "pointerleave", "scroll"]) {
        track.addEventListener(type, finish, {signal:abort.signal});
      }
      return;
    }
    const avatar = event.target.closest('[data-profile-action="avatar"]');
    if (!avatar || avatar.closest(".personal-list").scrollTop > 0) return;
    const start = event.clientY;
    const drag = move => avatar.style.setProperty("--pull", Math.max(0, Math.min(1, (move.clientY - start) / 90)));
    avatar.setPointerCapture(event.pointerId);
    avatar.addEventListener("pointermove", drag);
    const cancel = () => avatar.style.removeProperty("--pull");
    avatar.addEventListener("pointercancel", cancel);
    avatar.addEventListener("lostpointercapture", () => {
      avatar.removeEventListener("pointermove", drag);
      avatar.removeEventListener("pointercancel", cancel);
      const expanded = avatar.style.getPropertyValue("--pull") >= .9;
      avatar.style.removeProperty("--pull");
      if (expanded && avatar.isConnected) gallery(avatar.closest(".im-personal"), getProfile(), JOBSIM_PROFILE_LABELS[phone.lang]);
    }, {once:true});
  });
}

export function releaseProfile(profile) {
  for (const item of profile?.history ?? []) URL.revokeObjectURL(item.url);
}
