import { useEffect, useId, useImperativeHandle, useRef, useState, type Ref } from "react";
import { CheckCircle, ChevronDown, Eye, EyeOff, Mail, Phone, X } from "lucide-react";
import { api, ApiError, json } from "./api";
import { callingCountry, callingLabel, chooseCallingCode, internationalNumber, splitNumber } from "./CallingCode";

export type Label = (key: string) => string;
export type Kind = "email" | "phone";
export type PasswordCheck = { validate: () => boolean };
const commonPasswords = new Set(["passwordpassword", "123456789012345", "1234567890123456", "qwertyuiopasdfgh", "letmeinletmeinletmein"]);

export function PasswordPair({ t, minimum, check, reset = false }: {
  t: Label; minimum: number; check: Ref<PasswordCheck>; reset?: boolean;
}) {
  const id = useId();
  const first = useRef<HTMLInputElement>(null), second = useRef<HTMLInputElement>(null);
  const [errors, setErrors] = useState(["", ""]);
  const [visible, setVisible] = useState([false, false]);
  function inspect(complete: boolean) {
    const password = first.current?.value.normalize() ?? "";
    const confirmation = second.current?.value.normalize() ?? "";
    const n = [...password].length;
    const warning = n < minimum || n > 128 ? "passwordRule" :
      commonPasswords.has(password.toLowerCase()) ? "weakPassword" : "";
    const confirmationWarning = confirmation !== password ? "differentPassword" : warning;
    setErrors(previous => [warning, complete ? confirmationWarning : previous[1]]);
    return !warning && !confirmationWarning;
  }
  useImperativeHandle(check, () => ({ validate: () => {
    if (inspect(true)) return true;
    requestAnimationFrame(() => (first.current?.getAttribute("aria-invalid") === "true" ? first : second).current?.focus());
    return false;
  }}));
  return [first, second].map((input, index) => {
    const name = index ? "confirmPassword" : "password";
    const label = t(index ? "confirmPassword" : reset ? "newPassword" : "password");
    const clearError = () => setErrors(prev => index ? [prev[0], ""] : ["", ""]);
    const hide = () => setVisible(prev => prev.map((v, i) => i === index ? false : v));
    return <div key={name} className="contact-secret">
      <label htmlFor={id + name}>{label}</label>
      {errors[index] && <div id={id + name + "Error"} role="alert" className="contact-warning">
        {t(errors[index]).replace("{min}", String(minimum))}
      </div>}
      <div className="contact-secret-box" data-error={!!errors[index]}>
        <input id={id + name} ref={input} placeholder={label} type={visible[index] ? "text" : "password"} name={name}
          autoComplete="new-password" maxLength={512} aria-required="true" aria-invalid={!!errors[index]}
          aria-describedby={errors[index] ? id + name + "Error" : undefined}
          onFocus={() => { if (index) inspect(false); }}
          onBlur={() => { if (input.current?.value) inspect(!!index); }}
          onChange={e => { clearError(); if (!e.currentTarget.value) hide(); }} />
        <button type="button" aria-pressed={visible[index]} aria-label={t(visible[index] ? "hidePassword" : "showPassword") + " · " + label}
          onClick={() => setVisible(prev => prev.map((v, i) => i === index ? !v : v))}>
          {visible[index] ? <EyeOff size={17} /> : <Eye size={17} />}
        </button>
        <button type="button" aria-label={t("clearPassword") + " · " + label} onClick={() => {
          if (input.current) {
            input.current.value = "";
            input.current.dispatchEvent(new Event("input", { bubbles: true }));
            input.current.focus();
          }
          clearError();
          hide();
        }}><X size={17} /></button>
      </div>
    </div>;
  });
}

export function ContactInput({ kind, t, value, region, onChange }: {
  kind: Kind; t: Label; value: string; region?: string; onChange: (value: string, region?: string) => void;
}) {
  if (kind === "phone") {
    const {country, local} = splitNumber(value, callingCountry(region));
    return <div className="contact-number" dir="ltr">
      <button type="button" aria-haspopup="dialog" aria-label={callingLabel(country)} data-iso={country.iso}
        onClick={event => chooseCallingCode(event.currentTarget, country, next =>
          onChange(internationalNumber(next, local), next.iso))}>
        <span aria-hidden="true">{country.flag}</span>{country.prefix}<ChevronDown size={15} aria-hidden="true" />
      </button>
      <input type="tel" value={local} aria-label={t("contactPhone")} placeholder={t("contactPhone")}
        maxLength={40} inputMode="tel" autoComplete="tel-national" onChange={event => {
          const next = splitNumber(event.target.value, country);
          onChange(internationalNumber(next.country, next.local), next.country.iso);
        }} />
    </div>;
  }
  const [local, domain = ""] = value.split("@");
  return <div className="contact-address" dir="ltr">
    {[local, domain].map((part, index) => {
      const label = t(index ? "emailDomain" : "emailLocal");
      return <input key={index} type="text" aria-label={label} placeholder={label}
        autoCapitalize="off" spellCheck={false} autoComplete="off" inputMode="email"
        value={part} maxLength={index ? 253 : 64}
        onChange={e => {
          const v = e.target.value.trim();
          if (/^[^@\s]+@[^@\s]+$/.test(v)) return onChange(v);
          const clean = v.replace(/@/g, "");
          onChange(index ? local + "@" + clean : clean + "@" + domain);
        }} />;
    }).flatMap((item, index) => index === 0 ? [item, <span aria-hidden="true" key="at">@</span>] : [item])}
  </div>;
}

export function validContact(kind: Kind, value: string) {
  return kind === "phone" ? /^\+[1-9][0-9]{6,14}$/.test(value)
    : value.length <= 254 && /^[^\s@]+@[^\s@.]+(?:\.[^\s@.]+)+$/.test(value);
}

// Public proofs must stay separate from any active account, e.g. while adding another account.
export async function publicContact<T>(path: string, body?: object, signal?: AbortSignal): Promise<T> {
  const chat = path.startsWith("/website-contact");
  const response = await fetch("/api" + path, {
    method: body ? "POST" : "GET", credentials: chat ? "same-origin" : "omit",
    redirect: "error", cache: "no-store", headers: {
      ...(chat ? { "X-JobsIM-Website": "contact" } : { "X-JobsIM-Client": "web" }),
      ...(body ? { "Content-Type": "application/json" } : {}),
    },
    body: body ? JSON.stringify(body) : undefined,
    signal: AbortSignal.any([AbortSignal.timeout(16000), ...(signal ? [signal] : [])]),
  });
  if (response.status === 429) throw new ApiError(429, "RATE_LIMITED", "retryAfter", Number(response.headers.get("Retry-After")) * 1000);
  if (!response.ok) throw Error(
    response.status === 400 || response.status === 403 ? "badContact" : "failure");
  return response.json();
}

// The server throttles the account and channel even if the destination changes.
const deadlines = new Map<string, number>();
export function ContactChallenge({ t, kind, value, username, owner, purpose, onVerified, onSimulated, matches = true }: {
  t: Label; kind: Kind; value: string; purpose: "recover" | "profile";
  owner: string; username?: string; onVerified: (proof: string) => void; onSimulated?: () => void; matches?: boolean;
}) {
  const [challenge, setChallenge] = useState("");
  const [simulated, setSimulated] = useState(false);
  const [demoDone, setDemoDone] = useState(false);
  const [code, setCode] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const flight = useRef<AbortController | null>(null);
  const key = purpose + ":" + kind + ":" + owner.trim().toLowerCase();
  const seconds = () => Math.max(0, Math.ceil(((deadlines.get(key) || 0) - Date.now()) / 1000));
  const [remaining, setRemaining] = useState(seconds);
  function delay(ms: number) {
    const until = Date.now() + ms;
    deadlines.set(key, until);
    window.setTimeout(() => { if (deadlines.get(key) === until) deadlines.delete(key); }, ms);
    setRemaining(seconds());
  }
  useEffect(() => {
    if (!remaining) return;
    const tick = window.setTimeout(() => setRemaining(seconds()), 1000);
    return () => window.clearTimeout(tick);
  }, [remaining]);
  useEffect(() => () => flight.current?.abort(), []);
  const profile = purpose === "profile";
  const canSend = matches && validContact(kind, value) && (profile || /^[A-Za-z0-9_]{3,32}$/.test(username ?? ""));
  const validCode = simulated ? !!code.trim() : /^\d{6}$/.test(code);
  async function run(verify: boolean) {
    if (!canSend || flight.current || (verify ? !challenge || !validCode : seconds() > 0)) return;
    const operation = new AbortController();
    flight.current = operation;
    setBusy(true);
    setError("");
    try {
      const data = verify ? { challengeId: challenge, code }
        : { kind, value, ...(profile ? {} : { purpose, username }) };
      type Result = { proof?: string; challengeId?: string; simulated?: boolean };
      const result = profile
        ? await api<Result>("/me/contact-bindings/" + (verify ? "verify" : "challenges"), { ...json("POST", data), signal: operation.signal })
        : await publicContact<Result>("/auth/contact/" + (verify ? "verify" : "send"), data, operation.signal);
      if (operation.signal.aborted) return;
      if (verify) {
        if (simulated || result.simulated) {
          setDemoDone(true); setChallenge(""); setCode("");
          onSimulated?.();
        } else {
          if (!profile && !result.proof) throw Error();
          onVerified(result.proof ?? "");
        }
      } else {
        if (!result.challengeId) throw Error();
        delay(60000);
        setSimulated(result.simulated === true);
        setDemoDone(false);
        setChallenge(result.challengeId);
        setCode("");
      }
    } catch (err) {
      if (operation.signal.aborted) return;
      if (err instanceof ApiError && err.status === 429) {
        if (!verify) delay(err.retryAfterMs || 60000);
        setError("retryAfter");
      } else setError(verify ? "badCode" : "badContact");
    } finally {
      flight.current = null;
      if (!operation.signal.aborted) setBusy(false);
    }
  }
  return <div className="contact-challenge">
    <div className="contact-actions">
      {challenge && <input className="contact-enter" aria-label={t(simulated ? "demoCode" : "enterCode")}
        placeholder={t(simulated ? "demoCode" : "enterCode")} maxLength={simulated ? 128 : 6}
        inputMode={simulated ? "text" : "numeric"} value={code} autoComplete="one-time-code"
        onChange={e => setCode(simulated ? e.target.value : e.target.value.replace(/\D/g, ""))}
        onKeyDown={e => { if (e.key === "Enter") { e.preventDefault(); void run(true); } }} />}
      <button type="button" className="secondary send-code" disabled={!canSend || busy || remaining > 0}
        onClick={() => void run(false)}>{remaining ? remaining + " s" : t(busy ? "working" : "sendCode")}</button>
    </div>
    {challenge && <button type="button" disabled={busy || !validCode} className="primary" onClick={() => void run(true)}>{t("verifyCode")}</button>}
    {demoDone && !onSimulated && <p role="status">{t("demoDone")}</p>}
    {error && <div className="contact-warning" role="alert">{t(error)}</div>}
  </div>;
}

function LinkingField({ kind, t, owner }: { kind: Kind; t: Label; owner: string }) {
  const [value, setValue] = useState("");
  const [verified, setVerified] = useState(false);
  const [region, setRegion] = useState<string>();
  return <div className="contact-section">
    <h3>{kind === "email" ? <Mail size={17} /> : <Phone size={17} />}{t(kind === "email" ? "emailCheck" : "smsBind")}</h3>
    {verified ? <span className="contact-success" role="status"><CheckCircle size={15} />{value} · {t("verified")}</span> : <>
      <ContactInput kind={kind} t={t} value={value} region={region}
        onChange={(next, iso) => { setRegion(iso); setValue(next); }} />
      <ContactChallenge key={(region || "") + ":" + value} owner={owner} kind={kind} purpose="profile" t={t} value={value} onVerified={() => setVerified(true)} />
    </>}
  </div>;
}

export function AccountLink({ t, enabled, next, cancel, start, owner }: {
  owner: string;
  t: Label; enabled: Record<string, boolean>; next: () => void; cancel: () => void; start: boolean;
}) {
  const [help, setHelp] = useState(false);
  if (!start) return <>
    <h2 id="modal-title">{t("createdAccount")}</h2>
    <p>{t("bindingAsk")}</p>
    <div className="binding-actions">
      <button className="secondary" type="button" onClick={cancel}>{t("linkLater")}</button>
      <button className="primary" type="button" onClick={next}>{t("linkNow")}</button>
    </div>
  </>;
  return <>
    <div className="binding-heading">
      <h2 id="modal-title">{t("bindingTitle")}</h2>
      <button type="button" aria-label={t("bindingWhy")} aria-expanded={help} className="binding-help"
        onClick={() => setHelp(!help)} onKeyDown={e => { if (help && e.key === "Escape") { e.stopPropagation(); setHelp(false); } }}>?</button>
      {help && <div className="binding-info" role="note">{t("bindingInfo")}</div>}
    </div>
    {enabled.email_otp && <LinkingField owner={owner} t={t} kind="email" />}
    {enabled.sms_otp && <LinkingField owner={owner} t={t} kind="phone" />}
    <button type="button" onClick={cancel} className="secondary binding-finish">{t("bindingDone")}</button>
  </>;
}

export function ImageCaptcha({ t, disabled, refresh }: { t: Label; disabled: boolean; refresh: number }) {
  type ImageData = { captchaId: string; imageBase64: string };
  const [image, setImage] = useState<ImageData>(), [code, setCode] = useState("");
  const [busy, setBusy] = useState(true), [error, setError] = useState(false);
  const last = useRef(""), request = useRef<AbortController | null>(null);
  async function load() {
    request.current?.abort();
    const current = new AbortController();
    request.current = current;
    setBusy(true); setImage(undefined); setCode(""); setError(false);
    try {
      const next = await publicContact<ImageData>("/auth/captcha", last.current ? { previousId: last.current } : {}, current.signal);
      current.signal.throwIfAborted();
      if (!next.captchaId || !next.imageBase64) throw Error();
      last.current = next.captchaId;
      setImage(next);
    } catch { if (!current.signal.aborted) setError(true); }
    finally { if (!current.signal.aborted) setBusy(false); }
  }
  useEffect(() => {
    // StrictMode re-mounts effects. Cancel its first empty turn before issuing a challenge.
    const timer = window.setTimeout(() => void load(), 0);
    return () => { clearTimeout(timer); request.current?.abort(); };
  }, [refresh]);
  return <div className="registration-captcha">
    <input type="hidden" name="captchaId" value={image?.captchaId ?? ""} />
    <label htmlFor="register-captcha">{t("imageCode")}</label>
    <div className="contact-actions">
      <input name="captchaCode" id="register-captcha" aria-label={t("imageCode")} placeholder={t("imageCode")} value={code}
        required pattern="[0-9]{5}" inputMode="numeric" autoComplete="off" maxLength={5}
        disabled={disabled} onChange={e => setCode(e.target.value.replace(/\D/g, ""))} />
      <button type="button" aria-label={t("anotherImage")} disabled={disabled || busy} onClick={() => void load()}>
        {image ? <img alt="" src={"data:image/png;base64," + image.imageBase64} /> : t(busy ? "working" : "retry")}
      </button>
    </div>
    {error && <span className="contact-warning" role="alert">{t("failure")}</span>}
  </div>;
}
