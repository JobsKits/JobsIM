import {
  createElement, AudioLines, CirclePlus, Clapperboard, Download, FileText, IdCard,
  Image, MapPin, Mic, Smile, X,
} from "lucide";

const languages = {
  "zh-CN": ["照片", "视频", "语音", "文件", "位置", "个人名片", "手动输入地点", "选择本地音频", "最近使用", "所有表情", "请重新选择文件"],
  "zh-TW": ["照片", "影片", "語音", "檔案", "位置", "個人名片", "手動輸入地點", "選擇本機音訊", "最近使用", "所有表情", "請重新選擇檔案"],
  en: ["Photo", "Video", "Audio", "File", "Location", "Contact", "Enter a place", "Choose local audio", "Recent", "All emoji", "Choose another file"],
  ja: ["写真", "動画", "音声", "ファイル", "場所", "連絡先", "場所を入力", "音声ファイルを選択", "最近使用", "すべての絵文字", "ファイルを選び直してください"],
  fr: ["Photo", "Vidéo", "Audio", "Fichier", "Lieu", "Contact", "Saisir un lieu", "Choisir un fichier audio", "Récents", "Tous les émojis", "Choisissez un autre fichier"],
  es: ["Foto", "Vídeo", "Audio", "Archivo", "Lugar", "Contacto", "Escribe un lugar", "Elegir audio local", "Recientes", "Todos los emojis", "Elige otro archivo"],
  de: ["Foto", "Video", "Audio", "Datei", "Ort", "Kontakt", "Ort eingeben", "Lokale Audiodatei wählen", "Zuletzt", "Alle Emojis", "Andere Datei auswählen"],
  ru: ["Фото", "Видео", "Аудио", "Файл", "Место", "Контакт", "Введите место", "Выбрать аудиофайл", "Недавние", "Все эмодзи", "Выберите другой файл"],
  ko: ["사진", "동영상", "음성", "파일", "위치", "연락처", "장소 직접 입력", "오디오 파일 선택", "최근 사용", "모든 이모지", "다른 파일을 선택하세요"],
  bo: ["པར།", "བརྙན།", "སྒྲ།", "ཡིག་ཆ།", "ས་གནས།", "མིང་བྱང་།", "ས་གནས་ཀྱི་མིང་འབྲི།", "སྒྲ་ཡིག་འདེམས།", "ཉེ་ལམ།", "གདོང་རིས་ཚང་མ།", "ཡིག་ཆ་གཞན་འདེམས།"],
};
const tools = { image: Image, video: Clapperboard, audio: AudioLines, file: FileText, location: MapPin, card: IdCard };
const labels = lang => {
  const [image, video, audio, file, location, card, place, chooseAudio, recent, all, invalid] = languages[lang];
  return { ...JOBSIM_DEMO_LABELS[lang], image, video, audio, file, location, card, place, chooseAudio, recent, all, invalid };
};
const formats = {
  image: "image/jpeg,image/png,image/gif,image/webp,image/avif,image/bmp",
  video: "video/mp4,video/webm,video/quicktime,video/ogg,video/x-m4v",
  audio: "audio/mpeg,audio/mp4,audio/wav,audio/x-wav,audio/x-m4a,audio/webm,audio/ogg,audio/aac,audio/flac",
  file: "",
};
const emoji = [
  "😀", "😄", "😂", "🙂", "😊", "🥰", "😉", "👍", "❤️", "🎉", "😎", "🤔", "🤗", "😢", "😭", "😴",
  "🥳", "😍", "😅", "😮", "🙃", "🤩", "👋", "👏", "🤝", "✌️", "👌", "🙏", "💪", "🙌", "🌹", "🌻",
  "☀️", "🌙", "🌈", "⭐", "🎁", "🍰", "🍎", "☕", "🐶", "🐱", "🐼", "🐰", "🏀", "🎯", "🔥", "🚀",
];
const escapeText = value => String(value).replaceAll("&","&amp;").replaceAll("<","&lt;")
  .replaceAll(">","&gt;").replaceAll('"',"&quot;");
const icon = picture => {
  const svg = createElement(picture);
  svg.setAttribute("aria-hidden", "true");
  return svg.outerHTML;
};
function tool(action, title, picture, attributes = "", text = false) {
  return `<button type="button" data-media-action="${action}" aria-label="${escapeText(title)}"
    title="${escapeText(title)}" ${attributes}>${picture ? icon(picture) : ""}${text ? escapeText(title) : ""}</button>`;
}
function sizeLabel(bytes) {
  if (bytes < 1024) return bytes + " B";
  return bytes < 1024 ** 2 ? Math.ceil(bytes / 1024) + " KiB" : (bytes / 1024 ** 2).toFixed(1) + " MiB";
}

export function mediaLabel(attachment, lang) {
  return "[" + labels(lang)[attachment.kind] + "] " + attachment.name;
}

function draftRow(draft, words) {
  if (!draft) return "";
  const title = escapeText(draft.name);
  const image = draft.kind==="image" ? `<img src="${draft.url}" alt="">` : icon(tools[draft.kind]);
  const hint = draft.url ? sizeLabel(draft.size) : words[draft.kind];
  return `<div class="im-attachment-draft">${image}<span title="${title}">${title}<small>${hint}</small></span>
    ${tool("cancel", words.cancel, X)}</div>`;
}

function emojiPanel(words, recent) {
  const grid = items => items.map(item => tool("insert", item, null, "", true)).join("");
  return `<div class="im-media-panel im-emoji-panel" data-media-panel="emoji" hidden>
    <div class="im-emoji-options">
      ${tool("recent", words.recent, null, recent.length ? 'aria-pressed="true"' : 'disabled aria-pressed="false"', true)}
      ${tool("all", words.all, null, `aria-pressed="${!recent.length}"`, true)}
    </div>
    <div data-emoji-group="recent" ${recent.length ? "" : "hidden"}>${grid(recent)}</div>
    <div data-emoji-group="all" ${recent.length ? "hidden" : ""}>${grid(emoji)}</div>
  </div>`;
}

// 文件选取只生成当前页草稿，音频通过已有录音文件导入，位置由体验者手填。
export function mediaTools(side, lang, draft, recent = []) {
  const words = labels(lang);
  const files = Object.entries(formats).map(([kind, accept]) =>
    `<input hidden type="file" aria-label="${words[kind]}" data-media-input="${kind}" ${accept ? `accept="${accept}"` : ""}>`);
  const menu = Object.entries(tools).map(([kind, picture]) => tool(kind, words[kind], picture, "", true));
  return `${draftRow(draft, words)}
    ${side==="phone" ? tool("voice", words.chooseAudio, Mic) : ""}
    ${tool("emoji", words.emoji, Smile, 'aria-expanded="false"')}
    ${tool("more", words.attachment, CirclePlus, 'aria-expanded="false"')}
    ${files.join("")}
    <div class="im-media-panel im-attachment-menu" data-media-panel="more" hidden>${menu.join("")}</div>
    ${emojiPanel(words, recent)}
    <div class="im-media-panel im-location-form" data-media-panel="location" hidden>
      <input data-media-location autocomplete="off" maxlength="80" placeholder="${words.place}" aria-label="${words.place}">
      ${tool("add-location", words.add, MapPin)}${tool("dismiss", words.cancel, X)}
    </div>
    <div class="im-media-panel" data-media-panel="error" role="alert" hidden></div>`;
}

export function mediaBubble(attachment, lang) {
  const { kind, url, size } = attachment;
  const words = labels(lang);
  const name = escapeText(attachment.name);
  let content;
  if (kind==="location") {
    content = `${icon(MapPin)}<span><b>${name}</b><small>${words.location}</small></span>`;
  } else if (kind==="card") {
    content = `<button type="button" data-media-action="details"><b class="im-avatar im-${name}">${name[0]}</b>
      <span>${name} · @${name.toLowerCase()}<small>${words.card}</small></span></button>`;
  } else {
    const download = `<a download="${name}" href="${url}" aria-label="${words.download} ${name}" title="${words.download}">${icon(Download)}</a>`;
    if (kind==="image") {
      content = `<button type="button" data-media-action="preview"><img src="${url}" alt="${name}"></button>`;
    } else if (kind==="video" || kind==="audio") {
      content = `<${kind} preload="metadata" controls playsinline src="${url}" aria-label="${name}"></${kind}>`;
    } else content = icon(FileText);
    if (kind==="file") content += `<span title="${name}">${name}<small>${sizeLabel(size)}</small></span>`;
    content += download;
  }
  return `<div data-media-kind="${kind}">${content}</div>`;
}

function preview(button, words) {
  const dialog = document.createElement("dialog");
  dialog.className = "im-media-dialog";
  const image = button.querySelector("img");
  const label = image ? image.alt : words.card;
  dialog.setAttribute("aria-label", label);
  dialog.innerHTML = `<header><strong>${escapeText(label)}</strong>${tool("close", words.close, X, "autofocus")}</header>`;
  if (image) {
    dialog.append(image.cloneNode());
  } else {
    const profile = document.createElement("div");
    profile.className = "im-profile";
    profile.append(button.querySelector(".im-avatar").cloneNode(true), button.querySelector("span").firstChild.cloneNode());
    dialog.append(profile);
  }
  button.parentElement.append(dialog);
  dialog.addEventListener("close", () => dialog.remove(), { once:true });
  dialog.addEventListener("click", event => { if (event.target===dialog) dialog.close(); });
  dialog.showModal();
}

export function releaseMedia(attachment) {
  if (attachment?.url) URL.revokeObjectURL(attachment.url);
}

function showPanel(form, name) {
  for (const panel of form.querySelectorAll("[data-media-panel]")) panel.hidden = panel.dataset.mediaPanel!==name;
  for (const button of form.querySelectorAll("[data-media-action][aria-expanded]")) {
    button.setAttribute("aria-expanded", String(button.dataset.mediaAction===name));
  }
}

export function createMedia({ setDraft, insertText, root }) {
  const dismiss = event => {
    for (const panel of root.querySelectorAll("[data-media-panel]:not([hidden])")) {
      const form = panel.closest("form");
      if (!form.contains(event.target) || event.target.matches(".im-editor")) showPanel(form);
    }
  };
  root.addEventListener("pointerdown", dismiss);
  root.addEventListener("focusin", dismiss);
  root.addEventListener("keydown", event => {
    const form = event.target.closest(".im-compose");
    if (!form) return;
    if (event.key==="Escape" && form.querySelector("[data-media-panel]:not([hidden])")) {
      showPanel(form);
      form.querySelector(".im-editor").focus({preventScroll:true});
    }
    if (event.key==="Enter" && event.target.matches("[data-media-location]")) {
      event.preventDefault();
      if (!event.isComposing) form.querySelector('[data-media-action="add-location"]').click();
    }
  });

  function mediaAction(button, lang) {
    const action = button.dataset.mediaAction;
    const words = labels(lang);
    if (action==="close") return button.closest("dialog").close();
    if (action==="preview" || action==="details") return preview(button, words);
    const form = button.form;
    const side = form.dataset.side;
    if (action==="more" || action==="emoji") {
      showPanel(form, button.getAttribute("aria-expanded")==="true" ? null : action);
    } else if (action==="recent" || action==="all") {
      for (const grid of form.querySelectorAll("[data-emoji-group]")) grid.hidden = grid.dataset.emojiGroup!==action;
      for (const option of form.querySelectorAll(".im-emoji-options button")) option.setAttribute("aria-pressed", String(option===button));
    } else if (action==="insert") {
      insertText(side, button.textContent.trim());
    } else if (action==="cancel") {
      setDraft(side, null);
    } else if (action==="card") {
      setDraft(side, {kind:"card", name:side==="phone" ? "Lin" : "Alex"});
    } else if (action==="location") {
      showPanel(form, "location");
      form.querySelector("[data-media-location]").focus({preventScroll:true});
    } else if (action==="add-location") {
      const field = form.querySelector("[data-media-location]");
      const name = field.value.trim();
      if (name) setDraft(side, {kind:"location", name});
      else field.focus({preventScroll:true});
    } else if (action==="dismiss") {
      showPanel(form);
    } else {
      const kind = action==="voice" ? "audio" : action;
      form.querySelector(`[data-media-input="${kind}"]`)?.click();
    }
  }

  function mediaChange(input, lang) {
    const file = input.files?.[0];
    if (!file || !input.isConnected) return;
    const form = input.form;
    const kind = input.dataset.mediaInput;
    input.value = "";
    const words = labels(lang);
    const unsupported = kind!=="file" && !formats[kind].split(",").includes(file.type);
    const overLimit = kind!=="video" && file.size > 64 * 1024 ** 2;
    if (unsupported || overLimit || !file.size) {
      const error = form.querySelector('[data-media-panel="error"]');
      error.textContent = overLimit ? words.attachmentLimit + " · 64 MiB" : words.invalid;
      showPanel(form, "error");
      return;
    }
    const blob = kind==="file" ? file.slice(0, file.size, "application/octet-stream") : file;
    setDraft(form.dataset.side, {kind, name:file.name, size:file.size, url:URL.createObjectURL(blob)});
  }

  return { mediaAction, mediaChange };
}
