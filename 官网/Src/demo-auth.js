import { ChevronLeft, CircleArrowLeft, CircleUserRound, CircleX, Eye, EyeOff, Settings, createElement } from "lucide";

// 只复用客户端文案和外观。演示不接入账户、密码管理或部署实例。
const accounts = {
  phone: { username: "lin", password: "Lin-JobsIM-demo!" },
  desktop: { username: "alex", password: "Alex-JobsIM-demo!" },
};
const fields = ["tagline", "notice", "join", "return", "remember", "confirm", "mismatch", "length", "missing", "done", "clear", "hide", "welcome"];
const translations = {
  "zh-CN": [
    "让消息回到人与人之间。", "仅本页模拟，不保存。请勿输入真实账号或密码。", "新用户注册", "返回登录",
    "记住密码", "确认密码", "两次输入内容不一致", "密码须为 15～128 个字符", "请输入演示密码", "模拟完成",
    "清除输入", "隐藏密码", "连接到 JobsIM",
  ],
  "zh-TW": [
    "讓訊息回到人與人之間。", "僅本頁模擬，不儲存。請勿輸入真實帳號或密碼。", "新用戶註冊", "返回登入",
    "記住密碼", "確認密碼", "兩次輸入的密碼不一致", "密碼須為 15～128 個字元", "請輸入示範密碼", "模擬完成",
    "清除輸入", "隱藏密碼", "連線到 JobsIM",
  ],
  en: [
    "A quieter place for conversation.", "Local demo. Nothing is saved. Use made-up details only.", "Create account", "Back to sign in",
    "Remember password", "Confirm password", "Passwords do not match", "Use 15–128 characters", "Enter a demo password", "Demo complete",
    "Clear input", "Hide password", "Connect to JobsIM",
  ],
  ja: [
    "人と人をつなぐ、静かな会話。", "このページだけの体験です。保存されません。架空の情報を入力してください。", "新規登録", "ログインに戻る",
    "パスワードを記憶", "パスワードの確認", "パスワードが一致しません", "パスワードは15～128文字です", "体験用パスワードを入力してください", "体験完了",
    "入力を消去", "パスワードを隠す", "JobsIM に接続",
  ],
  fr: [
    "Un lieu plus calme pour discuter.", "Démo locale sans enregistrement. Utilisez des données fictives.", "Créer un compte", "Retour à la connexion",
    "Mémoriser le mot de passe", "Confirmer", "Les mots de passe ne correspondent pas", "De 15 à 128 caractères", "Saisissez un mot de passe fictif", "Simulation terminée",
    "Effacer la saisie", "Masquer le mot de passe", "Connexion à JobsIM",
  ],
  es: [
    "Un lugar tranquilo para conversar.", "Demo local sin guardar datos. Usa solo datos ficticios.", "Crear cuenta", "Volver al inicio de sesión",
    "Recordar contraseña", "Confirmar clave", "Las contraseñas no coinciden", "De 15 a 128 caracteres", "Escribe una contraseña ficticia", "Simulación completada",
    "Borrar entrada", "Ocultar contraseña", "Conectar a JobsIM",
  ],
  de: [
    "Ein ruhiger Ort für Gespräche.", "Lokale Demo ohne Speicherung. Nur erfundene Daten verwenden.", "Konto anlegen", "Zurück zur Anmeldung",
    "Passwort merken", "Bestätigen", "Die Passwörter stimmen nicht überein", "15–128 Zeichen", "Bitte ein Testpasswort eingeben", "Simulation abgeschlossen",
    "Eingabe löschen", "Passwort ausblenden", "Mit JobsIM verbinden",
  ],
  ru: [
    "Спокойное место для общения.", "Локальное демо без сохранения. Вводите только вымышленные данные.", "Создать аккаунт", "Вернуться ко входу",
    "Запомнить пароль", "Повтор пароля", "Пароли не совпадают", "От 15 до 128 символов", "Введите тестовый пароль", "Симуляция завершена",
    "Очистить ввод", "Скрыть пароль", "Подключение к JobsIM",
  ],
  ko: [
    "사람과 사람을 잇는 편안한 대화.", "이 페이지에서만 실행되며 저장되지 않습니다. 가상 정보만 입력하세요.", "회원 가입", "로그인으로",
    "비밀번호 기억", "비밀번호 확인", "비밀번호가 일치하지 않습니다", "비밀번호는 15~128자로 입력하세요", "체험용 비밀번호를 입력하세요", "체험 완료",
    "입력 지우기", "비밀번호 숨기기", "JobsIM 연결",
  ],
  bo: [
    "མི་དང་མིའི་འཕྲིན།", "ཤོག་ངོས་འདིར་ཚོད་ལྟ་ཙམ་ཡིན། ཉར་ཚགས་མི་བྱེད། གནས་ཚུལ་ངོ་མ་མ་འགོད།", "ཐོ་བཀོད།", "ཕྱིར་འཛུལ།",
    "གསང་ཨང་ཉར་ཚགས།", "གསང་ཨང་གཏན་འཁེལ།", "གསང་ཚིག་གཉིས་མི་མཐུན།", "ཡིག་འབྲུ་15 ནས་128 བར།", "ཚོད་ལྟའི་གསང་ཨང་འཇུག་རོགས།", "ཚོད་ལྟ་གྲུབ།",
    "འཇུག་བྲིས་སུབ།", "གསང་ཨང་སྦེད།", "JobsIM མཐུད།",
  ],
};

function labels(lang) {
  const row = translations[lang];
  if (row?.length !== fields.length) throw new Error("Missing authentication copy for " + lang);
  return { ...JOBSIM_DEMO_LABELS[lang], ...Object.fromEntries(fields.map((key, i) => [key, row[i]])) };
}

function icon(name) {
  const svg = createElement(name);
  svg.setAttribute("aria-hidden", "true");
  return svg.outerHTML;
}

function field(name, label, w, account, mobile) {
  const secret = name !== "username";
  const clear = mobile ? `<button type="button" data-auth-action="clear"
    aria-label="${w.clear} · ${label}">${icon(CircleX)}</button>` : "";
  const toggle = secret ? `<button type="button" data-auth-action="visibility"
    aria-label="${w.showPassword} · ${label}" data-alternate="${w.hide} · ${label}">${icon(EyeOff)}</button>` : "";
  return `<div class="auth-field">
    <input type="${secret ? "password" : "text"}" name="${name}" placeholder="${label}" aria-label="${label}"
      value="${account?.[name] ?? ""}" autocomplete="${secret ? "new-password" : "off"}"
      autocorrect="off" autocapitalize="none" spellcheck="false" required>${clear}${toggle}
  </div>`;
}

function desktopTabs(w, page) {
  if (page === "forgot") {
    return `<button type="button" data-action="auth-login">${icon(CircleArrowLeft)}${w.return}</button>`;
  }
  return `<div class="auth-switch">
    <button type="button" data-action="auth-login" aria-pressed="${page === "login"}">${w.signIn}</button>
    <button type="button" data-action="auth-register" aria-pressed="${page === "register"}">${w.register}</button>
  </div>`;
}

export function authScreen(lang, page, completed, device = "phone", appearance = {}) {
  lang = appearance.language || lang;
  const w = labels(lang);
  const mobile = device === "phone", login = page === "login", register = page === "register";
  const account = login ? accounts[mobile ? "phone" : "desktop"] : null;
  const title = login ? w.signIn : register ? w.register : w.recovery;
  const logo = document.createElement("img");
  logo.src = document.querySelector('link[rel="icon"]').href;
  logo.alt = mobile ? "JobsIM" : "";
  const brand = mobile ? "" : `<div class="auth-brand">${logo.outerHTML}<strong>JobsIM</strong><span>${w.tagline}</span></div>`;
  const heading = mobile ? `${logo.outerHTML}<strong>${title}</strong>` : `
    ${device === "windowsos" ? `<strong>${page === "forgot" ? title : w.welcome}</strong>` : ""}
    ${desktopTabs(w, page)}`;
  const help = login ? `<div class="auth-assistance">
    <label><input type="checkbox" name="remember">${w.remember}</label>
    <button type="button" data-action="auth-forgot">${w.recovery}</button>
  </div>` : `<small>${w.length}</small>`;
  const rail = mobile ? `<button type="button" class="auth-rail" data-action="${login ? "auth-register" : "auth-login"}">
    ${icon(login ? CircleUserRound : CircleArrowLeft)}<span>${login ? w.join : w.return}</span>
  </button>` : "";
  const background = mobile ? ` style="background-image:url('${JOBSIM_AUTH_BACKGROUND}')"` : "";
  const settings = mobile ? `<button type="button" class="auth-gear" data-auth-action="settings"
    aria-label="${w.settings}">${icon(Settings)}</button>` : "";
  // method=dialog 在没有提交处理器时也不会把模拟表单发送给页面所在的服务器。
  return `<div class="im-auth" lang="${lang}" data-device="${device}"
    data-font="${appearance.font ?? "standard"}"${background}>
    ${settings}${brand}
    <div class="auth-panel">
      <form data-auth="${page}" method="dialog" novalidate autocomplete="off" aria-label="${title}">
        ${heading}
        ${completed ? `<small class="auth-success" role="status">✓ ${completed === "register" ? w.register : w.recovery} · ${w.done}</small>` : ""}
        ${field("username", w.username, w, account, mobile)}
        ${field("password", page === "forgot" ? w.newPassword : w.password, w, account, mobile)}
        ${login ? "" : field("confirm", w.confirm, w, account, mobile)}
        ${help}
        <small role="alert" hidden></small>
        <button type="submit">${title}</button>
        <small class="auth-note">${w.notice}</small>
      </form>
      ${rail}
    </div>
  </div>`;
}

// 登录设置只影响当前演示手机，不写官网偏好或真实服务器配置。
function showSettings(auth, focus = "button") {
  const w = JOBSIM_PROFILE_LABELS[auth.lang];
  const row = (key, values, selected) => `<label>${w[key]}
    <select data-auth-pref="${key}">${values.map(([value, name]) =>
      new Option(name, value, selected === value).outerHTML).join("")}</select></label>`;
  const options = key => [...document.querySelectorAll(`#${key}-choice option`)]
    .filter(option => option.value !== "system").map(option => [option.value, option.textContent]);
  const theme=auth.closest("[data-end=phone]").dataset.themeChoice || document.documentElement.dataset.theme;
  auth.classList.remove("auth-enter");
  auth.querySelector(".auth-settings")?.remove();
  auth.insertAdjacentHTML("beforeend", `<div class="auth-settings">
    <div class="im-head"><button type="button" aria-label="${w.back}" data-auth-action="back">${icon(ChevronLeft)}</button>
      <strong>${w.settings}</strong></div>
    <h4>${w.settingsBasic}</h4>
    <button type="button" class="auth-theme" data-auth-action="theme" data-auth-pref="theme"
      role="switch" aria-checked="${theme==="dark"}">${w.settingsTheme}<span>${w[theme]}</span></button>
    ${row("language", options("language"), auth.lang)}
    ${row("font", ["small", "standard", "large"].map(size => [size, w[size]]), auth.dataset.font)}
  </div>`);
  auth.scrollTop = 0;
  auth.querySelector(".auth-settings " + focus).focus({preventScroll:true});
}

export function changeAuthPreference(select, appearance, completed) {
  const auth = select.closest(".im-auth");
  const key = select.dataset.authPref;
  appearance[key] = select.value;
  if (key === "font") auth.dataset.font = select.value;
  if (key !== "language") return;
  if (select.value === document.documentElement.lang) delete appearance.language;
  // 切换语言保留已输入的演示表单，密码不进入状态、HTML 或浏览器存储。
  const form = auth.querySelector("form");
  const next = document.createElement("template");
  next.innerHTML = authScreen(select.value, form.dataset.auth, completed, "phone", appearance);
  const screen = next.content.firstElementChild;
  for (const input of screen.querySelectorAll("input")) {
    const previous = form.elements[input.name];
    if (input.type === "checkbox") input.checked = previous.checked;
    else input.value = previous.value;
  }
  auth.replaceWith(screen);
  showSettings(screen, '[data-auth-pref="language"]');
}

export function authAction(button,appearance) {
  if (button.dataset.authAction === "theme") {
    const auth=button.closest(".im-auth");
    const dark=button.getAttribute("aria-checked")!=="true";
    appearance.theme=dark ? "dark" : "light";
    auth.closest("[data-end=phone]").dataset.themeChoice=appearance.theme;
    button.setAttribute("aria-checked",String(dark));
    button.querySelector("span").textContent=JOBSIM_PROFILE_LABELS[auth.lang][appearance.theme];
    return;
  }
  if (button.dataset.authAction === "settings") return showSettings(button.closest(".im-auth"));
  if (button.dataset.authAction === "back") {
    const auth = button.closest(".im-auth");
    button.closest(".auth-settings").remove();
    auth.querySelector(".auth-gear").focus({preventScroll:true});
    return;
  }
  const input = button.closest(".auth-field").querySelector("input");
  if (button.dataset.authAction === "clear") {
    input.value = "";
    input.focus();
    input.dispatchEvent(new Event("input", { bubbles: true }));
    return;
  }
  const visible = input.type === "password";
  input.type = visible ? "text" : "password";
  const previous = button.getAttribute("aria-label");
  button.setAttribute("aria-label", button.dataset.alternate);
  button.dataset.alternate = previous;
  button.innerHTML = icon(visible ? Eye : EyeOff);
}

export function submitAuth(form, lang) {
  const page = form.dataset.auth;
  const w = labels(lang);
  const { username, password, confirm } = form.elements;
  const alert = form.querySelector('[role="alert"]');
  const invalid = (input, message) => {
    input.setAttribute("aria-invalid", "true");
    alert.textContent = message;
    alert.hidden = false;
    input.focus();
  };
  form.querySelector('[aria-invalid="true"]')?.removeAttribute("aria-invalid");
  if (!/^[a-zA-Z0-9_]{3,32}$/.test(username.value)) {
    return invalid(username, `${w.username} · 3–32 · A–Z a–z 0–9 _`);
  }
  const secret = password.value.normalize("NFC");
  if (!secret.trim()) return invalid(password, w.missing);
  const length = Array.from(secret).length;
  if (page !== "login" && (length < 15 || length > 128)) return invalid(password, w.length);
  if (page !== "login" && secret !== confirm.value.normalize("NFC")) return invalid(confirm, w.mismatch);
  form.reset();
  return page === "login" ? "chat" : "login";
}
