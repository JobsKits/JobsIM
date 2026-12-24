import { ArrowRight, CircleArrowLeft, CircleUserRound, Eye, EyeOff, createElement } from "lucide";

// 只复用客户端文案和外观。演示不接入账户、密码管理或部署实例。
const exampleCode = "DEMO-42";
const fields = ["skip", "notice", "join", "return", "remember", "confirm", "mismatch", "length", "missing", "done"];
const translations = {
  "zh-CN": [
    "游客直接体验", "仅本页模拟，不保存。请勿输入真实账号或密码。", "新用户注册", "返回登录",
    "记住密码", "确认密码", "两次输入内容不一致", "密码须为 15～128 个字符", "请输入演示密码", "模拟完成",
  ],
  "zh-TW": [
    "訪客直接體驗", "僅本頁模擬，不儲存。請勿輸入真實帳號或密碼。", "新用戶註冊", "返回登入",
    "記住密碼", "確認密碼", "兩次輸入的密碼不一致", "密碼須為 15～128 個字元", "請輸入示範密碼", "模擬完成",
  ],
  en: [
    "Continue as guest", "Local demo. Nothing is saved. Use made-up details only.", "Create account", "Back to sign in",
    "Remember password", "Confirm password", "Passwords do not match", "Use 15–128 characters", "Enter a demo password", "Demo complete",
  ],
  ja: [
    "ゲストで体験", "このページだけの体験です。保存されません。架空の情報を入力してください。", "新規登録", "ログインに戻る",
    "パスワードを記憶", "パスワードの確認", "パスワードが一致しません", "パスワードは15～128文字です", "体験用パスワードを入力してください", "体験完了",
  ],
  fr: [
    "Essayer sans compte", "Démo locale sans enregistrement. Utilisez des données fictives.", "Créer un compte", "Retour à la connexion",
    "Mémoriser le mot de passe", "Confirmer", "Les mots de passe ne correspondent pas", "De 15 à 128 caractères", "Saisissez un mot de passe fictif", "Simulation terminée",
  ],
  es: [
    "Probar sin cuenta", "Demo local sin guardar datos. Usa solo datos ficticios.", "Crear cuenta", "Volver al inicio de sesión",
    "Recordar contraseña", "Confirmar clave", "Las contraseñas no coinciden", "De 15 a 128 caracteres", "Escribe una contraseña ficticia", "Simulación completada",
  ],
  de: [
    "Als Gast testen", "Lokale Demo ohne Speicherung. Nur erfundene Daten verwenden.", "Konto anlegen", "Zurück zur Anmeldung",
    "Passwort merken", "Bestätigen", "Die Passwörter stimmen nicht überein", "15–128 Zeichen", "Bitte ein Testpasswort eingeben", "Simulation abgeschlossen",
  ],
  ru: [
    "Войти как гость", "Локальное демо без сохранения. Вводите только вымышленные данные.", "Создать аккаунт", "Вернуться ко входу",
    "Запомнить пароль", "Повтор пароля", "Пароли не совпадают", "От 15 до 128 символов", "Введите тестовый пароль", "Симуляция завершена",
  ],
  ko: [
    "게스트로 체험", "이 페이지에서만 실행되며 저장되지 않습니다. 가상 정보만 입력하세요.", "회원 가입", "로그인으로",
    "비밀번호 기억", "비밀번호 확인", "비밀번호가 일치하지 않습니다", "비밀번호는 15~128자로 입력하세요", "체험용 비밀번호를 입력하세요", "체험 완료",
  ],
  bo: [
    "མགྲོན་པོའི་ཚོད་ལྟ།", "ཤོག་ངོས་འདིར་ཚོད་ལྟ་ཙམ་ཡིན། ཉར་ཚགས་མི་བྱེད། གནས་ཚུལ་ངོ་མ་མ་འགོད།", "ཐོ་བཀོད།", "ཕྱིར་འཛུལ།",
    "གསང་ཨང་ཉར་ཚགས།", "གསང་ཨང་གཏན་འཁེལ།", "གསང་ཚིག་གཉིས་མི་མཐུན།", "ཡིག་འབྲུ་15 ནས་128 བར།", "ཚོད་ལྟའི་གསང་ཨང་འཇུག་རོགས།", "ཚོད་ལྟ་གྲུབ།",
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

function field(name, label, showPassword) {
  const toggle = showPassword ? `<button type="button" data-auth-action="visibility"
    aria-label="${showPassword} · ${label}" aria-pressed="false">${icon(EyeOff)}</button>` : "";
  return `<div class="auth-field">
    <input type="${showPassword ? "password" : "text"}" name="${name}" placeholder="${label}" aria-label="${label}"
      autocomplete="${showPassword ? "new-password" : "off"}" autocorrect="off" autocapitalize="none"
      spellcheck="false" required>${toggle}
  </div>`;
}

export function authScreen(lang, page, completed) {
  const w = labels(lang);
  const login = page === "login", register = page === "register";
  const title = login ? w.signIn : register ? w.register : w.recovery;
  const help = login ? `<div class="auth-assistance">
    <label><input type="checkbox" name="remember">${w.remember}</label>
    <button type="button" data-action="auth-forgot">${w.recovery}</button>
  </div>` : `<small>${w.length}</small>`;
  // method=dialog 在没有提交处理器时也不会把模拟表单发送给页面所在的服务器。
  return `<div class="im-auth" style="background-image:url('${JOBSIM_AUTH_BACKGROUND}')">
    <button type="button" data-action="auth-skip">${w.skip}${icon(ArrowRight)}</button>
    <div class="auth-panel">
      <form data-auth="${page}" method="dialog" novalidate autocomplete="off" aria-label="${title}">
        <img width="30" height="30" alt="JobsIM">
        <strong>${title}</strong>
        ${completed ? `<small class="auth-success" role="status">✓ ${completed==="register" ? w.register : w.recovery} · ${w.done}</small>` : ""}
        <small class="auth-note">${w.notice}</small>
        ${field("username", w.username)}
        ${field("password", page === "forgot" ? w.newPassword : w.password, w.showPassword)}
        ${register ? field("confirm", w.confirm, w.showPassword) : ""}
        ${help}
        ${page === "forgot" ? `<small>${w.recoveryCode} · <b>${exampleCode}</b></small>${field("code", w.recoveryCode)}` : ""}
        <small role="alert" hidden></small>
        <button type="submit">${title}</button>
      </form>
      <button type="button" class="auth-rail" data-action="${login ? "auth-register" : "auth-login"}">
        ${icon(login ? CircleUserRound : CircleArrowLeft)}<span>${login ? w.join : w.return}</span>
      </button>
    </div>
  </div>`;
}

export function authAction(button) {
  if (button.dataset.authAction !== "visibility") return;
  const input = button.previousElementSibling;
  const visible = input.type === "password";
  input.type = visible ? "text" : "password";
  button.setAttribute("aria-pressed", String(visible));
  button.innerHTML = icon(visible ? Eye : EyeOff);
}

export function submitAuth(form, lang) {
  const page = form.dataset.auth;
  const w = labels(lang);
  const { username, password, confirm, code } = form.elements;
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
  if (page === "register" && secret !== confirm.value.normalize("NFC")) return invalid(confirm, w.mismatch);
  if (page === "forgot" && code.value.trim() !== exampleCode) {
    return invalid(code, `${w.recoveryCode} · ${exampleCode}`);
  }
  form.reset();
  return page === "login" ? "chat" : "login";
}
