// Created by Jobs on 2026年12月7日，星期一.

import { useEffect, useRef, useState, type FormEvent } from "react";

const labels: Record<string, readonly string[]> = {
  "zh-CN": ["创建生产管理员", "确认密码", "密码助记词（选填，仅保存在此浏览器）", "收取邮箱验证码", "邮箱验证码", "用验证器扫描部署终端的绑定二维码，再填写当前六位验证码。", "请检查部署的邮件服务设置。", "邮箱验证码错误或已过期。", "密码至少 15 个字符，两次输入须一致。", "从部署终端重新打开设置链接。", "密码助记词"],
  "zh-TW": ["建立正式管理員", "確認密碼", "密碼提示（選填，僅儲存在此瀏覽器）", "收取電子郵件驗證碼", "電子郵件驗證碼", "用驗證器掃描部署終端的綁定 QR 碼，再填入目前六位驗證碼。", "請檢查部署的郵件服務設定。", "電子郵件驗證碼錯誤或已過期。", "密碼至少 15 個字元，兩次輸入須一致。", "從部署終端重新開啟設定連結。", "密碼提示"],
  en: ["Create production administrator", "Confirm password", "Password reminder (optional, saved in this browser)", "Send email code", "Email code", "Scan the deployment terminal’s QR code in your authenticator and enter its current six-digit code.", "Check the deployment’s email delivery settings.", "The email code is invalid or has expired.", "Matching passwords of at least 15 characters are required.", "Reopen the setup link from the deployment terminal.", "Password reminder"],
  ja: ["本番管理者を作成", "パスワードの確認", "パスワードのヒント（任意、このブラウザーのみに保存）", "確認コードを送信", "メール確認コード", "デプロイ端末の QR コードを認証アプリで読み取り、現在の6桁のコードを入力してください。", "メール配信の設定を確認してください。", "メール確認コードが正しくないか期限切れです。", "15文字以上の同じパスワードを入力してください。", "デプロイ端末から設定リンクを再度開いてください。", "パスワードのヒント"],
  fr: ["Créer l’administrateur de production", "Confirmer le mot de passe", "Indice (facultatif, enregistré dans ce navigateur)", "Envoyer le code par e-mail", "Code reçu par e-mail", "Scannez le code QR du terminal de déploiement et saisissez les six chiffres affichés par votre application.", "Vérifiez la configuration d’envoi des e-mails.", "Le code reçu par e-mail est invalide ou a expiré.", "Saisissez deux mots de passe identiques d’au moins 15 caractères.", "Rouvrez le lien de configuration depuis le terminal.", "Indice de mot de passe"],
  es: ["Crear administrador de producción", "Confirmar contraseña", "Pista (opcional, guardada en este navegador)", "Enviar código por correo", "Código de correo", "Escanea el QR de la terminal con el autenticador e introduce el código de seis dígitos.", "Comprueba la configuración de envío de correo.", "El código de correo no es válido o ha caducado.", "Introduce dos contraseñas iguales de al menos 15 caracteres.", "Vuelve a abrir el enlace de configuración desde la terminal.", "Pista de contraseña"],
  de: ["Produktionsadministrator erstellen", "Passwort bestätigen", "Passworthinweis (optional, nur in diesem Browser)", "E-Mail-Code senden", "E-Mail-Code", "Scanne den QR-Code im Bereitstellungsterminal und gib den aktuellen sechsstelligen Code ein.", "Prüfe die E-Mail-Versandeinstellungen.", "Der E-Mail-Code ist ungültig oder abgelaufen.", "Gib zweimal dasselbe Passwort mit mindestens 15 Zeichen ein.", "Öffne den Einrichtungslink erneut vom Terminal aus.", "Passworthinweis"],
  ru: ["Создать администратора", "Подтвердите пароль", "Подсказка (необязательно, хранится в этом браузере)", "Отправить код на почту", "Код из письма", "Отсканируйте QR-код в терминале и введите текущий шестизначный код приложения.", "Проверьте настройки отправки почты.", "Код из письма неверен или просрочен.", "Введите два одинаковых пароля длиной от 15 символов.", "Снова откройте ссылку настройки из терминала.", "Подсказка к паролю"],
  ko: ["운영 관리자 만들기", "비밀번호 확인", "비밀번호 힌트(선택 사항, 이 브라우저에 저장)", "이메일 코드 보내기", "이메일 코드", "인증 앱에서 배포 터미널의 QR 코드를 스캔하고 현재 6자리 코드를 입력하세요.", "이메일 전송 설정을 확인하세요.", "이메일 코드가 잘못되었거나 만료되었습니다.", "15자 이상의 동일한 비밀번호를 두 번 입력하세요.", "배포 터미널에서 설정 링크를 다시 여세요.", "비밀번호 힌트"],
  bo: ["ཐོན་སྐྱེད་དོ་དམ་པ་གསར་བཟོ།", "གསང་ཚིག་ངོས་འཛིན།", "གསང་ཚིག་དྲན་གསོ།", "གློག་འཕྲིན་ཨང་གྲངས་གཏོང་།", "གློག་འཕྲིན་ཨང་གྲངས།", "QR ཨང་གྲངས་བཤེར་ནས་ཨང་གྲངས་དྲུག་བྲིས།", "གློག་འཕྲིན་སྒྲིག་འགོད་ཞིབ་བཤེར།", "ཨང་གྲངས་ནོར་བའམ་དུས་ཚད་ཡོལ།", "གསང་ཚིག་གཉིས་གཅིག་མཚུངས་དགོས།", "མཐུད་སྦྲེལ་སླར་ཁ་ཕྱེ།", "གསང་ཚིག་དྲན་གསོ།"],
};

function reminderKey(deployment: string) {
  return "jobsim.admin-reminder." + deployment;
}

export function AdminLocalPasswordReminder({ deployment, locale }: { deployment: string; locale: string }) {
  let reminder = "";
  try {
    if (deployment) reminder = localStorage.getItem(reminderKey(deployment)) ?? "";
  } catch {
    return null;
  }
  return reminder ? (
    <details>
      <summary>{(labels[locale] ?? labels.en)[10]}</summary>
      <p>{reminder}</p>
    </details>
  ) : null;
}

export default function AdminProductionSetup({
  token, t, locale, deployment, onComplete,
}: {
  token: string;
  t: (key: string) => string;
  locale: string;
  deployment: string;
  onComplete: (login: FormData, username: string) => void;
}) {
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState("");
  const [email, setEmail] = useState("");
  const [challengeId, setChallengeId] = useState("");
  const request = useRef<AbortController | null>(null);
  const copy = labels[locale] ?? labels.en;
  useEffect(() => () => request.current?.abort(), []);

  const post = async (suffix: string, payload: Record<string, string>) => {
    const current = new AbortController();
    request.current = current;
    try {
      const response = await fetch("/api/auth/administrator-setup" + suffix, {
        method: "POST",
        headers: { "Content-Type": "application/json", "X-JobsIM-Client": "web" },
        body: JSON.stringify({ ...payload, token }),
        signal: AbortSignal.any([current.signal, AbortSignal.timeout(15000)]),
        mode: "same-origin",
        credentials: "omit",
        cache: "no-store",
        redirect: "error",
        referrerPolicy: "no-referrer",
      });
      const data = (await response.json().catch(() => ({}))) as { challengeId?: string; error?: { code?: string } };
      if (!response.ok) throw Error(data.error?.code ?? "");
      return data;
    } finally {
      if (request.current === current) request.current = null;
    }
  };

  const explain = (error: unknown) => {
    const code = error instanceof Error ? error.message : "";
    switch (code) {
      case "CONTACT_BINDING_DELIVERY_UNAVAILABLE": return copy[6];
      case "INVALID_CONTACT_BINDING_CODE": return copy[7];
      case "MFA_INVALID": return t("authOTPInvalid");
      case "INVALID_PASSWORD":
      case "WEAK_PASSWORD":
      case "PASSWORD_CONFIRMATION": return copy[8];
      case "ADMIN_SETUP_UNAVAILABLE":
      case "ADMIN_SETUP_CONFIGURED": return copy[9];
      default: return t("failure");
    }
  };

  const send = async (input: HTMLInputElement) => {
    if (busy || !input.reportValidity()) return;
    setNotice("");
    setBusy(true);
    try {
      const result = await post("/email", { email });
      if (!result.challengeId) throw Error();
      setChallengeId(result.challengeId);
    } catch (error) {
      setNotice(explain(error));
    } finally {
      setBusy(false);
    }
  };

  const setup = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (busy || !challengeId) return;
    const data = new FormData(event.currentTarget);
    const username = String(data.get("username") ?? "").trim();
    const password = String(data.get("password") ?? "");
    const passwordAgain = String(data.get("passwordAgain") ?? "");
    const reminder = String(data.get("reminder") ?? "").trim();
    if (password.normalize("NFC") !== passwordAgain.normalize("NFC") ||
        reminder.includes(password)) {
      setNotice(copy[8]);
      return;
    }
    setNotice("");
    setBusy(true);
    try {
      await post("", {
        username, password, passwordAgain, email, challengeId,
        emailCode: String(data.get("emailCode") ?? ""), otp: String(data.get("otp") ?? ""),
      });
      try {
        if (reminder) localStorage.setItem(reminderKey(deployment), reminder);
        else localStorage.removeItem(reminderKey(deployment));
      } catch {
        // Browser storage can be unavailable after the account is committed.
      }
      onComplete(data, username);
    } catch (error) {
      setNotice(explain(error));
    } finally {
      setBusy(false);
    }
  };

  const emailInput = useRef<HTMLInputElement>(null);
  return (
    <>
      <h2 id="modal-title">{copy[0]}</h2>
      <form onSubmit={event => void setup(event)}>
        <label>{t("username")}<input autoFocus required name="username" autoComplete="username" pattern="[A-Za-z0-9_]{3,32}" maxLength={32} /></label>
        <label>{t("password")}<input required name="password" type="password" autoComplete="new-password" minLength={15} maxLength={128} /></label>
        <label>{copy[1]}<input required name="passwordAgain" type="password" autoComplete="new-password" minLength={15} maxLength={128} /></label>
        <label>{copy[2]}<input name="reminder" maxLength={100} autoComplete="off" /></label>
        <label>{t("email")}<input ref={emailInput} required type="email" autoComplete="email" value={email} maxLength={254} onChange={event => {
          setEmail(event.target.value);
          setChallengeId("");
        }} disabled={busy} /></label>
        <button className="secondary" type="button" disabled={busy} onClick={() => {
          if (emailInput.current) void send(emailInput.current);
        }}>{copy[3]}</button>
        {challengeId && <label>{copy[4]}<input required name="emailCode" inputMode="numeric" autoComplete="one-time-code" pattern="[0-9]{6}" maxLength={6} /></label>}
        <p>{copy[5]}</p>
        <label>{t("otp")}<input required name="otp" inputMode="numeric" autoComplete="off" pattern="[0-9]{6}" maxLength={6} /></label>
        {notice && <p role="alert">{notice}</p>}
        <button className="primary" disabled={busy || !challengeId}>{busy ? t("working") : copy[0]}</button>
      </form>
    </>
  );
}
