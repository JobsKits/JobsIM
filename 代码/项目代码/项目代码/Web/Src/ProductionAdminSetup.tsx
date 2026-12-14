// Created by Jobs on 2026年12月7日，星期一.

import { useState, type FormEvent } from "react";
import { ApiError } from "./api";

const setupPath = "/api/auth/administrator-setup";
const reminderKey = "jobsim.admin-password-reminder.";

export function readProductionAdminReminder(deployment: string): string {
  if (!deployment) return "";
  try {
    return localStorage.getItem(reminderKey + deployment) ?? "";
  } catch {
    return "";
  }
}

async function sendSetup<T>(suffix: string, payload: object): Promise<T> {
  const response = await fetch(setupPath + suffix, {
    method: "POST",
    headers: { "Content-Type": "application/json", "X-JobsIM-Client": "web" },
    credentials: "omit",
    cache: "no-store",
    redirect: "error",
    referrerPolicy: "no-referrer",
    body: JSON.stringify(payload),
    signal: AbortSignal.timeout(15000),
  });
  if (!response.ok) {
    const result = await response.json().catch(() => ({}));
    throw new ApiError(response.status, result.error?.code ?? "setup_failed", "");
  }
  return response.status === 204 ? undefined as T : response.json();
}

export async function verifyProductionAdminSetup(token: string): Promise<void> {
  await sendSetup<void>("/status", { token });
}

export default function ProductionAdminSetup({
  token, deployment, t, locale, onSignIn, onClose,
}: {
  token: string;
  deployment: string;
  locale: string;
  t: (key: string) => string;
  onSignIn: (data: FormData) => Promise<boolean | void>;
  onClose: () => void;
}) {
  const isChinese = locale === "zh-CN" || locale === "zh-TW";
  const label = (zh: string, en: string) => isChinese ? zh : en;
  const [email, setEmail] = useState("");
  const [challenge, setChallenge] = useState("");
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState("");
  const [created, setCreated] = useState(false);
  const showError = (error: unknown) => {
    const code = error instanceof ApiError ? error.code : "";
    if (code === "ADMIN_SETUP_UNAVAILABLE") {
      return label("初始化链接已失效，请从部署终端重新打开。", "Open a fresh setup link from the deployment terminal.");
    }
    if (code === "MFA_INVALID") return t("authOTPInvalid");
    if (code === "CONTACT_BINDING_DELIVERY_UNAVAILABLE") {
      return label("无法发送验证码，请在部署端检查邮件投递配置。", "Email delivery is unavailable. Check the deployment email configuration.");
    }
    return label("操作失败，请检查填写的资料和验证码后重试。", "Check the details and verification codes, then try again.");
  };
  const sendEmail = async () => {
    if (busy) return;
    setBusy(true);
    setNotice("");
    try {
      const result = await sendSetup<{ challengeId: string }>("/email", { token, email });
      setChallenge(result.challengeId);
      setNotice(label("验证码已发送，请检查邮箱。", "A verification code was sent to your email."));
    } catch (error) {
      setNotice(showError(error));
    } finally {
      setBusy(false);
    }
  };
  const submit = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (!challenge || busy) return;
    const data = new FormData(event.currentTarget);
    const text = (name: string) => String(data.get(name) ?? "");
    const { username, password, passwordAgain } = Object.fromEntries(
      ["username", "password", "passwordAgain"].map(name => [name, text(name)]),
    );
    if (password.normalize("NFC") !== passwordAgain.normalize("NFC")) {
      setNotice(label("两次密码不一致。", "The passwords do not match."));
      return;
    }
    setBusy(true);
    setNotice("");
    try {
      await sendSetup("", { token, username, password, passwordAgain, email, challengeId: challenge, emailCode: text("emailCode"), otp: text("otp") });
      setCreated(true);
      const reminder = text("reminder").trim();
      if (reminder && !reminder.toLowerCase().includes(password.toLowerCase())) {
        try {
          localStorage.setItem(reminderKey + deployment, reminder);
        } catch {
          // Account creation and sign-in do not depend on browser storage.
        }
      }
      if (!await onSignIn(data)) {
        setNotice(label("管理员已创建，请使用当前验证码登录。", "The administrator was created. Sign in with a current authenticator code."));
      }
    } catch (error) {
      setNotice(showError(error));
    } finally {
      setBusy(false);
    }
  };
  return (
    <main className="production-admin-setup">
      <form className="modal" onSubmit={event => void submit(event)}>
        <h1>{label("创建首位管理员", "Create the first administrator")}</h1>
        <p>{label("用手机验证器扫描部署终端的二维码，再填写账号和验证码。", "Scan the deployment terminal’s code with your authenticator, then enter the account details and verification codes.")}</p>
        {!created && <>
          <label>{t("username")}<input name="username" autoComplete="username" required minLength={3} maxLength={32} pattern="[A-Za-z0-9_]+" /></label>
          <label>{t("password")}<input name="password" type="password" autoComplete="new-password" required minLength={15} maxLength={128} /></label>
          <label>{label("再次输入密码", "Confirm password")}<input name="passwordAgain" type="password" autoComplete="new-password" required minLength={15} maxLength={128} /></label>
          <label>{label("助记提示（选填，仅保存在此浏览器）", "Password reminder (optional, saved in this browser)")}<input name="reminder" maxLength={80} autoComplete="off" /></label>
          <label>{label("绑定邮箱", "Recovery email")}<input required type="email" value={email} autoComplete="email" onChange={event => { setEmail(event.target.value); setChallenge(""); }} /></label>
          <button type="button" className="secondary" disabled={busy || !email} onClick={() => void sendEmail()}>{label("发送邮箱验证码", "Send email verification code")}</button>
          <label>{label("邮箱验证码", "Email verification code")}<input name="emailCode" required inputMode="numeric" pattern="[0-9]{6}" maxLength={6} /></label>
          <label>{t("otp")}<input name="otp" required inputMode="numeric" pattern="[0-9]{6}" maxLength={6} autoComplete="one-time-code" /></label>
          <button className="primary" disabled={busy || !challenge}>{busy ? t("working") : label("创建并登录", "Create and sign in")}</button>
        </>}
        {notice && <p role="status">{notice}</p>}
        <button type="button" className="secondary" disabled={busy} onClick={onClose}>{t(created ? "signIn" : "cancel")}</button>
      </form>
    </main>
  );
}
