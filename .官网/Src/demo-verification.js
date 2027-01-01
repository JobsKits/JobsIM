import { callingCountry, callingLabel, chooseCallingCode, internationalNumber, splitNumber } from "../../项目代码/大前端代码/PC／Web端代码/Web/Src/CallingCode.ts";

const keys = ["admin","verifyEmail","optional","sendCode","code","local","check","invalid","wrong","verified","chat","mismatch","weakPassword"];
const text = {
  "zh-CN":["模拟后台","邮箱验证","选填","发送验证码","验证码","模拟验证码","验证","邮箱不匹配","验证码无效","已验证","客服一对一","请输入绑定的邮箱","密码过于常见，请换一个"],
  "zh-TW":["模擬後台","信箱驗證","選填","傳送驗證碼","驗證碼","模擬驗證碼","驗證","信箱不符","驗證碼無效","已驗證","客服一對一","請輸入綁定的信箱","密碼過於常見，請換一個"],
  en:["Demo admin","Email verification","Optional","Send code","Code","Demo code","Verify","Email does not match","Invalid code","Verified","Private support","Enter the linked email","Choose a less common password"],
  ja:["管理画面の体験","メール確認","任意","コードを送信","確認コード","模擬コード","確認","アドレスが違います","無効なコード","確認済み","個別サポート","登録したアドレスを入力","一般的でないパスワードにしてください"],
  fr:["Admin démo","Vérification e-mail","Facultatif","Envoyer le code","Code","Code de démo","Valider","Adresse incorrecte","Code invalide","Vérifié","Aide privée","Saisissez l’adresse associée","Choisissez un mot de passe moins courant"],
  es:["Admin demo","Verificación de correo","Opcional","Enviar código","Código","Código de prueba","Verificar","Correo incorrecto","Código inválido","Verificado","Soporte privado","Escribe el correo vinculado","Elige una contraseña menos común"],
  de:["Demo-Admin","E-Mail-Bestätigung","Optional","Code senden","Code","Demo-Code","Prüfen","Adresse stimmt nicht überein","Ungültiger Code","Bestätigt","Privater Support","Verknüpfte E-Mail eingeben","Weniger übliches Passwort wählen"],
  ru:["Демо администратора","Проверка почты","Необязательно","Отправить код","Код","Демокод","Проверить","Адрес не совпадает","Неверный код","Подтверждено","Чат с поддержкой","Введите привязанный адрес","Выберите менее частый пароль"],
  ko:["관리자 체험","이메일 인증","선택","코드 보내기","인증 코드","모의 코드","확인","이메일 불일치","잘못된 코드","인증됨","1:1 고객 지원","연결한 이메일 입력","흔하지 않은 비밀번호를 사용하세요"],
  bo:["དོ་དམ་ཚོད་ལྟ།","གློག་འཕྲིན་ར་སྤྲོད།","འདེམས་ཆོག","ཨང་བསྐུར།","ར་སྤྲོད་ཨང་།","ཚོད་ལྟའི་ཨང་།","ར་སྤྲོད།","ཁ་བྱང་མི་མཐུན།","ཨང་མི་འགྲིག","ར་སྤྲད་ཟིན།","སྒེར་གླེང་།","སྦྲེལ་ཟིན་པའི་ཁ་བྱང་འཇུག","གསང་ཚིག་གཞན་འདེམས།"],
};

const bindingKeys = ["emailCheck","smsBind","registrationCaptcha","imageCode","anotherImage","createdAccount","linkNow","linkLater","bindingTitle","bindingWhy","bindingInfo","demoCode","demoDone","bindingDone","bindingAsk"];
const bindingText = {"zh-CN":["邮箱绑定","手机短信验证码绑定","注册图形验证码","图形验证码","换一张验证码","注册成功","继续绑定","以后再说","账户身份绑定","绑定有什么用？","绑定后，忘记密码时可通过已验证的邮箱或手机确认身份。也可以稍后在「我的档案」中办理。","任意字符","号码已保存，未验证","完成","选择是否现在绑定联系方式，方便日后找回密码。"],
 "zh-TW":["信箱綁定","手機簡訊驗證碼綁定","註冊圖形驗證碼","圖形驗證碼","換一張驗證碼","註冊成功","繼續綁定","稍後再說","帳戶身分綁定","綁定有什麼用？","綁定後可用已驗證的信箱或手機重設密碼。也可稍後在「我的檔案」處理。","任意字元","號碼已儲存，未驗證","完成","現在綁定聯絡方式以便日後找回密碼？"],
 "en":["Link email","Link phone by SMS","Registration CAPTCHA","Image code","Refresh image code","Account created","Link now","Later","Link your account","Why link a contact?","A verified email or phone lets you reset a forgotten password. You can also link a contact later in My profile.","Any characters","Number saved, not verified.","Done","Link a contact now for easier password recovery?"],
 "ja":["メール連携","SMSによる携帯番号連携","登録用画像認証","画像認証コード","画像を更新","登録完了","今すぐ連携","後で","アカウント連携","連携の目的","認証済みのメールや電話でパスワードを再設定できます。後でプロフィールからも設定できます。","任意の文字","電話番号を保存しました。未認証です。","完了","パスワード再設定用の連絡先を連携しますか？"],
 "fr":["Associer un e-mail","Associer un mobile par SMS","CAPTCHA à l’inscription","Code de l’image","Actualiser l’image","Compte créé","Associer","Plus tard","Associer mes coordonnées","Pourquoi ?","Votre e-mail ou mobile vérifié permet de réinitialiser le mot de passe. Vous pouvez le faire aussi dans Mon profil.","Caractères au choix","Numéro enregistré, non vérifié.","Terminer","Associer un contact pour récupérer le mot de passe ?"],
 "es":["Vincular correo","Vincular teléfono por SMS","CAPTCHA de registro","Código de imagen","Cambiar imagen","Cuenta creada","Vincular","Más tarde","Vincular mi cuenta","¿Por qué vincular?","Puedes recuperar tu contraseña con tu correo o teléfono verificado. También se pueden vincular en Mi perfil.","Cualquier carácter","Número guardado, sin verificar.","Listo","¿Vincular un contacto para recuperar la contraseña?"],
 "de":["E-Mail verknüpfen","Handynummer per SMS verknüpfen","Registrierungs-CAPTCHA","Bildcode","Bild wechseln","Konto erstellt","Verknüpfen","Später","Konto verknüpfen","Warum verknüpfen?","Mit einer bestätigten Adresse oder Nummer können Sie Ihr Passwort zurücksetzen. Das Verknüpfen geht auch später unter Mein Profil.","Beliebige Zeichen","Nummer gespeichert, nicht bestätigt.","Fertig","Kontakt für das Zurücksetzen des Passworts verknüpfen?"],
 "ru":["Привязать почту","Привязать телефон по СМС","Капча при регистрации","Код с картинки","Сменить картинку","Регистрация завершена","Привязать","Позже","Привязка контактов","Зачем это нужно?","С подтверждённой почтой или телефоном можно восстановить пароль. Привязка доступна и в профиле.","Любые символы","Номер сохранён, но не подтверждён.","Готово","Привязать контакт для восстановления пароля?"],
 "ko":["이메일 연결","문자로 휴대전화 연결","가입 시 이미지 인증","이미지 코드","이미지 새로 고침","가입 완료","연결","나중에","계정에 연락처 연결","연결하는 이유","인증된 이메일이나 휴대전화로 비밀번호를 재설정할 수 있습니다. 내 프로필에서도 연결할 수 있습니다.","임의의 문자","번호가 저장되었으며 아직 인증되지 않았습니다.","완료","비밀번호를 복구할 연락처를 지금 연결할까요?"],
 "bo":["གློག་འཕྲིན་སྦྲེལ།","འཕྲིན་ཐུང་གིས་ཁ་པར་སྦྲེལ།","ཐོ་འགོད་རིས་ཨང་།","རིས་ཨང་།","རིས་བརྗེ་བ།","ཐོ་འགོད་གྲུབ།","སྦྲེལ།","རྗེས་སུ།","རྩིས་ཐོ་སྦྲེལ།","དགོས་པ།","སྦྲེལ་ཟིན་པའི་གློག་འཕྲིན་ནམ་ཁ་པར་གྱིས་གསང་ཚིག་བསྐྱར་བཟོ་ཐུབ།","ཡི་གེ་གང་རུང་།","ཁ་པར་ཨང་གྲངས་ཉར་ཟིན། ར་སྤྲོད་བྱས་མེད།","གྲུབ།","གསང་ཚིག་བསྐྱར་བཟོར་འབྲེལ་གནས་སྦྲེལ་ལམ།"]};

export function verificationLabels(lang) {
  const row = text[lang];
  if (row?.length !== keys.length) throw Error("Incomplete verification labels: " + lang);
  const extra = bindingText[lang];
  if (extra?.length !== bindingKeys.length) throw Error("Missing binding labels: " + lang);
  return {...JOBSIM_PROFILE_LABELS[lang], ...Object.fromEntries(keys.map((key, i) => [key, row[i]])),
    ...Object.fromEntries(bindingKeys.map((key, i) => [key, extra[i]])), verifyEmail:extra[0]};
}

// 按标段隔离，仅在页面内模拟。地址可随会话保留，验证码只属于请求它的输入区。
export function demoIdentity() {
  return { enabled:true, sms:false, captcha:false, registered:{}, contacts:new Map(), active:{phone:"lin", desk:"alex"}, recovery:{} };
}

const proof = new WeakMap();
const escaped = value => value.replaceAll("&","&amp;").replaceAll('"',"&quot;").replaceAll("<","&lt;").replaceAll(">","&gt;");
const mailButton = (key, label) => `<button type="button" data-mail-action="${key}">${label}</button>`;

export function mailPanel(lang, mode, identity, side = "phone") {
  const w = verificationLabels(lang);
  const profile = mode === "profile", recovering = mode === "forgot";
  const contact = identity.contacts.get(identity.active[side]) || {};
  const [name, domain] = (profile ? contact.email || "" : "").split("@");
  const email = identity.contacts.get(identity.recovery[side])?.email;
  const note = recovering && email ? `<small>${w.mismatch}</small><bdi dir="ltr">${escaped(email.replace(/^(.)([^@]*)@/, (_, first, rest) => first + "*".repeat(rest.length) + "@"))}</bdi>` : "";
  const input = (key, label, value) => `<input type="text" name="${key}" autocomplete="off" autocapitalize="none"
    placeholder="${label}" aria-label="${label}" spellcheck="false" value="${escaped(value || "")}">`;
  const verify = identity.enabled ? `
    <div class="demo-code-row"><input name="code" inputmode="numeric" autocomplete="off" placeholder="${w.code}" aria-label="${w.code}" maxlength="6" hidden>
    ${mailButton("send", w.sendCode)}</div>
    <div class="demo-code" hidden>
      <small>${w.local} · <bdi dir="ltr"></bdi></small>
      ${mailButton("check", w.check)}
    </div>` : "";
  const phone = profile ? (identity.sms ? smsPanel(w,lang,contact.tel || "") :
    `<b>${w.profilePhone}</b>` + phoneField(w,lang,contact.tel || "")) + mailButton("save", w.save) : "";
  return `<div class="demo-mail" lang="${lang}" data-mail="${mode}"${!identity.enabled && !profile ? " hidden" : ""}>
    <b>${profile ? w.profileEmail : w.verifyEmail}</b>
    ${note}
    <div class="demo-address" dir="ltr">${input("prefix",w.profileEmailLocalPart,name)}<span>@</span>${input("domain",w.profileEmailDomain,domain)}</div>
    <small data-mail-status aria-live="polite">${profile && contact.verified ? "✓ "+w.verified : ""}</small>
    ${verify}${phone}
  </div>`;
}

export function mailAddress(panel) {
  const prefix = panel.querySelector("[name=prefix]").value.trim();
  const domain = panel.querySelector("[name=domain]").value.trim().toLowerCase();
  return prefix + "@" + domain;
}

export function hasProof(panel) {
  const value = proof.get(panel);
  return value?.verified && value.email === mailAddress(panel) && value.until > Date.now();
}

function persist(identity, side, panel, email) {
  const key = identity.active[side];
  const old = identity.contacts.get(key) || {};
  const field = panel.querySelector("[name=tel]");
  const tel = field ? phoneValue(field) : old.tel ?? "";
  const verified = !!email && (hasProof(panel) || (old.email === email && old.verified));
  identity.contacts.set(key,{email,tel,verified});
  return verified;
}

export function linking(lang, page, identity, side) {
  const w = verificationLabels(lang);
  if (page === "prompt") return `<strong>${w.createdAccount}</strong><p>${w.bindingAsk}</p>
    <button type="button" data-action="auth-link">${w.linkNow}</button>
    <button type="button" data-action="auth-login">${w.linkLater}</button>`;
  return `<div class="demo-binding"><strong>${w.bindingTitle}</strong>
    <button type="button" data-link-help aria-label="${w.bindingWhy}" aria-expanded="false">?</button>
    <div role="note" hidden>${w.bindingInfo}</div></div>
    ${identity.enabled ? mailPanel(lang,"link",identity,side) : ""}
    ${identity.sms ? smsPanel(w,lang) : ""}
    <button type="button" data-action="auth-login">${w.bindingDone}</button>`;
}

function phoneField(w, lang, tel) {
  const {country, local} = splitNumber(tel || "");
  return `<div class="contact-number" lang="${lang}" dir="ltr">
    <button type="button" data-iso="${country.iso}" aria-haspopup="dialog" aria-label="${escaped(callingLabel(country,lang))}">
      <span aria-hidden="true">${country.flag}</span><bdi>${country.prefix}</bdi>⌄
    </button>
    <input type="tel" name="${tel == null ? "phone" : "tel"}" autocomplete="tel-national" value="${escaped(local)}"
      maxlength="40" placeholder="${w.profilePhone}" aria-label="${w.profilePhone}">
  </div>`;
}

function phoneValue(field) {
  return internationalNumber(callingCountry(field.previousElementSibling.dataset.iso), field.value);
}

function setRegion(button, country) {
  button.dataset.iso = country.iso;
  button.setAttribute("aria-label", callingLabel(country,button.parentElement.lang));
  button.querySelector("span").textContent = country.flag;
  button.querySelector("bdi").textContent = country.prefix;
}

function smsPanel(w,lang,tel) {
  return `<div class="demo-mail" data-sms lang="${lang}">
    <b>${w.smsBind}</b>
    ${phoneField(w,lang,tel)}
    <div class="demo-code-row"><input type="text" name="smsCode" hidden maxlength="128" placeholder="${w.demoCode}" aria-label="${w.demoCode}">
      <button type="button" data-sms-send>${w.sendCode}</button></div>
    <button type="button" data-sms-check hidden>${w.check}</button>
    <small role="status"></small>
  </div>`;
}

// The site is an offline sandbox. Only the app's challenges come from the server.
const captchaLifetime = 3 * 60 * 1000;
function captchaImage(previous) {
  const number = Math.floor(Math.random() * 100000);
  const value = String(number === Number(previous) ? (number + 1) % 100000 : number).padStart(5,"0");
  return `<svg viewBox="0 0 158 58" width="158" height="58" aria-hidden="true">
    <rect width="158" height="58" rx="7" fill="#e0f1eb"/>
    <path d="M2 33Q61 5 154 42M4 9Q98 68 158 12" stroke="#82a89e" stroke-width="2" fill="none"/>
    ${Array.from(value,(digit,i)=>`<text x="${16+i*28}" y="${36+i%2*6}" font-family="monospace" font-size="32" font-weight="700"
      transform="rotate(${Math.random()*26-13} ${20+i*28} 30)" fill="#194b46">${digit}</text>`).join("")}</svg>`;
}
export function demoCaptcha(w, icon) {
  return `<div class="demo-captcha"><div class="auth-field"><span class="demo-prefix">${icon}</span><input name="imageCode"
    inputmode="numeric" autocomplete="off" maxlength="5" placeholder="${w.code}" aria-label="${w.imageCode}"></div>
    <button type="button" data-demo-refresh data-expires="${Date.now()+captchaLifetime}" aria-label="${w.anotherImage}">${captchaImage()}</button></div>
    <small data-demo-error role="alert" hidden>${w.wrong}</small>`;
}

function imageValue(button) {
  return [...button.querySelectorAll("text")].map(node=>node.textContent).join("");
}

function freshImage(button, focus) {
  button.innerHTML=captchaImage(imageValue(button));
  button.dataset.expires=String(Date.now()+captchaLifetime);
  button.form.querySelector("[data-demo-error]").hidden=true;
  const field=button.form.elements.imageCode;
  field.value="";
  if (focus) field.focus();
}

// 两块演示屏共用最近一次到期的定时器。手动换图后按新期限判断，后台恢复时只补换一次。
export function watchDemoCaptchas(root) {
  let timer;
  function sync() {
    clearTimeout(timer);
    if (document.hidden) return;
    let next=Infinity;
    for (const button of root.querySelectorAll("[data-demo-refresh]")) {
      if (Date.now() >= Number(button.dataset.expires)) freshImage(button,false);
      next=Math.min(next,Number(button.dataset.expires));
    }
    if (Number.isFinite(next)) timer=setTimeout(sync,Math.max(0,next-Date.now()));
  }
  document.addEventListener("visibilitychange",sync);
  window.addEventListener("pageshow",sync);
  return sync;
}

export function checkCaptcha(form) {
  const button = form.querySelector("[data-demo-refresh]");
  if (!button) return true;
  const expired=Date.now() >= Number(button.dataset.expires);
  if (!expired && form.elements.imageCode.value === imageValue(button)) return true;
  freshImage(button,true);
  form.querySelector("[data-demo-error]").hidden=expired;
  return false;
}
function resend(button) {
  const title = button.textContent;
  const until = Date.now()+60000;
  function tick() {
    if (!button.isConnected) return;
    const left = Math.max(0,Math.ceil((until-Date.now())/1000));
    button.disabled = left > 0;
    button.textContent = left ? left+" s" : title;
    if (left) setTimeout(tick,1000);
  }
  tick();
}

function report(panel, msg, error = false) {
  const note = panel.querySelector("[data-mail-status]");
  note.textContent = msg;
  note.classList.toggle("demo-mail-error", error);
}

export function clearProof(panel) {
  proof.delete(panel);
  const code = panel.querySelector(".demo-code");
  if (code) {
    code.hidden = true;
    const field = panel.querySelector("[name=code]");
    field.hidden=true; field.value="";
    code.querySelector("bdi").textContent = "";
  }
  if (panel.dataset.mail === "forgot") {
    const stage = panel.closest("form").querySelector("[data-new-password]");
    stage.hidden = true;
    for (const input of stage.querySelectorAll("input")) input.value = "";
  }
  report(panel, "");
}

function mailAction(button, identity) {
  const panel = button.closest(".demo-mail"), w = verificationLabels(panel.lang);
  const side = panel.closest("[data-end]").dataset.end;
  const email = mailAddress(panel), mode = panel.dataset.mail;
  const action = button.dataset.mailAction;
  if (action === "save" && email === "@") {
    persist(identity,side,panel,"");
    return report(panel,w.done);
  }
  if (!/^[^@\s]+@[^@.\s]+(?:\.[^@.\s]+)+$/.test(email)) return report(panel,w.profileEmailValueInvalid,true);
  if (action === "save") {
    const verified = persist(identity,side,panel,email);
    return report(panel,verified ? "✓ "+w.verified : w.done);
  }
  if (!identity.enabled) return;
  const bound = identity.contacts.get(identity.recovery[side]);
  if (mode === "forgot" && (!bound?.verified || email !== bound.email)) return report(panel,w.invalid,true);
  const code = panel.querySelector(".demo-code");
  const field = panel.querySelector("[name=code]");
  if (action === "send") {
    clearProof(panel);
    const value = String(100000+Math.floor(Math.random()*900000));
    proof.set(panel,{email, value, until:Date.now()+300000});
    resend(button);
    field.hidden = false;
    code.hidden = false;
    code.querySelector("bdi").textContent = value;
    field.focus();
    return;
  }
  const item = proof.get(panel);
  if (!item || item.verified || item.email !== email || field.value !== item.value || item.until <= Date.now()) {
    return report(panel,w.wrong,true);
  }
  item.verified = true;
  field.hidden = true;
  if (mode === "link") {
    const account=identity.registered[side];
    identity.contacts.set(account,{...identity.contacts.get(account),email,verified:true});
  }
  code.hidden = true;
  field.value = "";
  report(panel,"✓ "+w.verified);
  if (mode === "profile") persist(identity,side,panel,email);
  if (mode === "forgot") {
    const stage = panel.closest("form").querySelector("[data-new-password]");
    stage.hidden = false;
    stage.querySelector("input").focus();
  }
}

export function supportChat(lang) {
  const w = verificationLabels(lang);
  return `<div class="demo-support">
    <b>${w.chat}</b>
    <div role="log" aria-label="${w.chat}"></div>
    <select name="sender" aria-label="${w.chat}"><option>${w.reportUser}</option><option>${w.admin}</option></select>
    <input name="support" autocomplete="off" maxlength="500" aria-label="${w.send}" placeholder="${w.chat}">
    <button type="submit">${w.send}</button>
  </div>`;
}

export function postSupport(form) {
  const {support, sender} = form.elements;
  if (!support.value.trim()) return;
  const log = form.querySelector("[role=log]");
  const row = document.createElement("p");
  row.textContent = sender.value + " · " + support.value.trim();
  row.className = sender.selectedIndex ? "demo-answer" : "";
  log.append(row);
  support.value = "";
  log.scrollTop = log.scrollHeight;
  support.focus();
}

export function bindVerification(root, getIdentity) {
  root.addEventListener("click", event => {
    const region = event.target.closest(".contact-number button");
    if (region) {
      chooseCallingCode(region, callingCountry(region.dataset.iso), country => {
        setRegion(region, country);
        region.nextElementSibling.dispatchEvent(new Event("input", {bubbles:true}));
      });
      return;
    }
    const image = event.target.closest("[data-demo-refresh]");
    if (image) return freshImage(image,true);
    const help = event.target.closest("[data-link-help]");
    if (help) {
      const tip=help.nextElementSibling;
      tip.hidden=!tip.hidden; help.setAttribute("aria-expanded",String(!tip.hidden));
      return;
    }
    const sms = event.target.closest("[data-sms]");
    if (sms) {
      const field=sms.querySelector("[name=smsCode]");
      const phone=sms.querySelector("[type=tel]");
      const w=verificationLabels(sms.closest("[lang]").lang);
      if (event.target.matches("[data-sms-send]")) {
        if (!/^\+[1-9]\d{6,14}$/.test(phoneValue(phone))) return phone.focus();
        field.hidden=false; field.value="";
        sms.querySelector("[data-sms-check]").hidden=false;
        resend(event.target); field.focus();
      } else if (event.target.matches("[data-sms-check]") && field.value.trim()) {
        const identity=getIdentity();
        const side=sms.closest("[data-end]").dataset.end;
        const account=phone.name==="tel" ? identity.active[side] : identity.registered[side];
        identity.contacts.set(account,{...identity.contacts.get(account),tel:phoneValue(phone)});
        field.hidden=true; field.value=""; event.target.hidden=true;
        sms.querySelector("[role=status]").textContent=w.demoDone;
      }
      return;
    }
    const button = event.target.closest("[data-mail-action]");
    if (button) mailAction(button,getIdentity());
  });
  root.addEventListener("input", event => {
    if (event.target.matches(".contact-number input")) {
      const field = event.target, button = field.previousElementSibling;
      const {country,local} = splitNumber(field.value, callingCountry(button.dataset.iso));
      if (country.iso !== button.dataset.iso) setRegion(button, country);
      if (field.value !== local) field.value = local;
    }
    if (event.target.type === "tel" && event.target.closest("[data-sms]")) {
      const sms = event.target.closest("[data-sms]");
      sms.querySelector("[role=status]").textContent="";
      sms.querySelector("[name=smsCode]").hidden=true;
      sms.querySelector("[data-sms-check]").hidden=true;
    }
    if (event.target.name === "imageCode") event.target.form.querySelector("[data-demo-error]").hidden=true;
    const panel = event.target.closest(".demo-mail");
    if (panel && ["prefix","domain"].includes(event.target.name)) clearProof(panel);
  });
}
