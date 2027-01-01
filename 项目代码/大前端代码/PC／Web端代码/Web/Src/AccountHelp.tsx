import { useCallback, useEffect, useRef, useState } from "react";
import { Headphones, Send } from "lucide-react";
import { translate } from "./i18n";
import { useAppearance } from "./useAppearance";
import { userPasswordMinimum } from "./PasswordChangeProtocol";
import { ContactChallenge, ContactInput, PasswordPair, publicContact, validContact, type Kind, type Label, type PasswordCheck } from "./ContactFields";

type Option = { kind: Kind; mask: string };
type Message = {
  id: string; own: boolean; text: string; clientId?: string;
  attachments?: { id: string; name: string }[];
};

function Support({ t }: { t: Label }) {
  const [messages, setMessages] = useState<Message[]>([]);
  const [ready, setReady] = useState(false), [busy, setBusy] = useState(false);
  const [text, setText] = useState(""), [error, setError] = useState("");
  const [version, setVersion] = useState(0);
  const list = useRef<HTMLDivElement>(null);
  const pending = useRef<{ clientId: string; text: string } | null>(null);
  const path = "/website-contact";
  useEffect(() => {
    const controller = new AbortController();
    let timer: number;
    async function read(open: boolean) {
      try {
        if (open) await publicContact(path, {}, controller.signal);
        const result = await publicContact<{ items: Message[] }>(path + "/history", undefined, controller.signal);
        if (controller.signal.aborted) return;
        if (result.items.some(m => m.clientId && pending.current?.clientId === m.clientId)) {
          const delivered = pending.current?.text;
          setText(previous => previous.trim() === delivered ? "" : previous);
          pending.current = null;
        }
        setMessages(result.items);
        setReady(true);
        setError("");
        timer = window.setTimeout(() => void read(false), 3500);
      } catch {
        if (!controller.signal.aborted) { setReady(false); setError("connectionError"); }
      }
    }
    // Avoid opening two visitor sessions on an immediate unmount/re-mount.
    timer = window.setTimeout(() => void read(true), 0);
    return () => { controller.abort(); clearTimeout(timer); };
  }, [version]);
  useEffect(() => {
    if (list.current) list.current.scrollTop = list.current.scrollHeight;
  }, [messages.length]);
  async function send() {
    if (busy || !ready || !text.trim()) return;
    const payload = pending.current?.text === text.trim() ? pending.current : { text: text.trim(), clientId: crypto.randomUUID() };
    pending.current = payload;
    setBusy(true);
    try {
      await publicContact(path + "/messages", payload);
      pending.current = null;
      setText("");
      setVersion(v => v + 1);
    } catch { setError("unknownResult"); }
    finally { setBusy(false); }
  }
  return <>
    <h2 id="modal-title"><Headphones size={22} /> {t("askSupport")}</h2>
    <p>{t("supportWarning")}</p>
    <div role="log" ref={list} className="contact-transcript" aria-label={t("askSupport")}>
      {!messages.length && <span>{t(ready ? "emptyMessages" : error || "working")}</span>}
      {messages.map(m => <div key={m.id} className={m.own ? "mine" : ""}>
        {m.text}
        {m.attachments?.map(file => /^[a-f0-9-]{36}$/i.test(file.id) && <a key={file.id} download
          href={"/api/website-contact/attachments/" + file.id}>{file.name}</a>)}
      </div>)}
    </div>
    {error && <button type="button" className="contact-warning" onClick={() => setVersion(v => v + 1)}>{t(error)} · {t("retry")}</button>}
    <form className="contact-actions" onSubmit={e => { e.preventDefault(); void send(); }}>
      <input value={text} disabled={busy} aria-label={t("placeholder")} placeholder={t("placeholder")}
        maxLength={2000} autoComplete="off" onChange={e => { setText(e.target.value); setError(""); }} />
      <button className="secondary" disabled={busy || !ready || !text.trim()} aria-label={t("send")}><Send size={18} /></button>
    </form>
  </>;
}

export function AccountRecovery({ t, account = "", support = false, onSuccess }: {
  t: Label; account?: string; support?: boolean; onSuccess: () => void;
}) {
  const [username, setUsername] = useState(account);
  const [options, setOptions] = useState<Option[]>([]);
  const [selected, setSelected] = useState(0), [value, setValue] = useState("");
  const [region, setRegion] = useState<string>();
  const [proof, setProof] = useState(""), [error, setError] = useState("");
  const [chat, setChat] = useState(support), [busy, setBusy] = useState(!support);
  const flight = useRef<AbortController | null>(null);
  const passwords = useRef<PasswordCheck>(null);
  const [minimum, setMinimum] = useState<4 | 15>(15);
  const lookup = useCallback(async (name: string) => {
    flight.current?.abort();
    const request = new AbortController();
    flight.current = request;
    setError("");
    setBusy(true);
    try {
      const config = await publicContact<{ features: Record<string, boolean>; registrationPasswordMinimum?: number }>("/bootstrap", undefined, request.signal);
      request.signal.throwIfAborted();
      setMinimum(userPasswordMinimum(config.registrationPasswordMinimum));
      const enabled = {
        email: !!config.features?.email_otp,
        phone: !!config.features?.sms_otp && !!config.features?.sms_recovery,
      };
      if (!enabled.email && !enabled.phone) { setChat(true); return; }
      if (!/^[A-Za-z0-9_]{3,32}$/.test(name)) return;
      const masks = await publicContact<Record<Kind, string[]>>("/auth/contact/options", { username: name }, request.signal);
      if (request.signal.aborted) return;
      const items = (["email", "phone"] as const).filter(kind => enabled[kind]).flatMap(kind =>
        (masks[kind] ?? []).filter(mask => kind === "email" ? /^.[*]*@[^@\s]+$/.test(mask) : mask.includes("*"))
          .map(mask => ({ kind, mask })));
      if (!items.length) setChat(true);
      else setOptions(items);
    } catch {
      if (!request.signal.aborted) setError("connectionError");
    } finally {
      if (!request.signal.aborted) setBusy(false);
    }
  }, []);
  useEffect(() => {
    if (!support) void lookup(account);
    return () => flight.current?.abort();
  }, [account, support, lookup]);
  async function reset(newPassword: string) {
    if (busy || !proof || !passwords.current?.validate()) return;
    setBusy(true);
    const request = new AbortController();
    flight.current = request;
    try {
      const result = await publicContact<{ status: string }>("/auth/contact/reset", { proof, newPassword }, request.signal);
      if (!request.signal.aborted && result.status === "changed") onSuccess();
      else throw Error();
    } catch {
      if (!request.signal.aborted) { setError("failure"); setBusy(false); }
    }
  }
  if (chat) return <Support t={t} />;
  if (busy && !options.length) return <h2 id="modal-title">{t("working")}</h2>;
  const selectedOption = options[selected];
  const kind = selectedOption?.kind;
  const valid = kind && validContact(kind, value);
  const mask = kind === "phone" && valid ? value.slice(0, 2) + "*".repeat(value.length - 4) + value.slice(-2)
    : value.toLowerCase().replace(/^([^@])([^@]*)@/, (_, first, rest) => (rest.length ? first + "*".repeat(rest.length) : "*") + "@");
  const matches = !!valid && selectedOption.mask.toLowerCase() === mask;
  return <>
    <h2 id="modal-title">{t("recovery")}</h2>
    {proof ? <form onSubmit={e => {
      e.preventDefault();
      void reset(String(new FormData(e.currentTarget).get("password") ?? ""));
    }}>
      <PasswordPair t={t} check={passwords} minimum={minimum} reset />
      <button disabled={busy} className="primary">{t(busy ? "working" : "submit")}</button>
    </form> : !selectedOption ?
      <form onSubmit={e => { e.preventDefault(); if (!busy) void lookup(username); }}>
        <label>{t("username")}
          <input autoComplete="username" value={username} required pattern="[A-Za-z0-9_]{3,32}" maxLength={32}
            readOnly={busy} onChange={e => setUsername(e.target.value)} />
        </label>
        <button className="primary" disabled={busy}>{t(busy ? "working" : "nextStep")}</button>
      </form>
      : <div className="contact-section">
        <strong>{username}</strong>
        <p>{t("selectAddress")}</p>
        {options.length === 1 ? <strong>{selectedOption.mask}</strong> :
          <select value={selected} aria-label={t("selectAddress")} onChange={e => { setSelected(+e.target.value); setRegion(undefined); setValue(""); }}>
            {options.map((opt, i) => <option key={i} value={i}>{opt.mask}</option>)}
          </select>}
        <ContactInput t={t} kind={kind} value={value} region={region}
          onChange={(next, iso) => { setRegion(iso); setValue(next); }} />
        {valid && !matches && <div className="contact-warning" role="alert">{t("badMatch")}</div>}
        <ContactChallenge key={selected + ":" + region + ":" + value} kind={kind} value={value} purpose="recover"
          matches={matches} owner={username} username={username} t={t} onVerified={setProof} />
      </div>}
    {error && <div className="contact-warning" role="alert">{t(error)}</div>}
    {!busy && <button className="setting-line" type="button" onClick={() => setChat(true)}>{t("askSupport")}</button>}
  </>;
}

// Standalone Web recovery and support entry points do not need account details in the URL.
export function AccountHelp({ support }: { support: boolean }) {
  const [saved, setSaved] = useState(false);
  const { locale } = useAppearance(true);
  const t = (key: string) => translate(locale, key);
  return <main className="modal-overlay account-help">
    <section className="modal auth-modal">
      {saved ? <h2 role="status">{t("saved")}</h2> :
        <AccountRecovery t={t} support={support} onSuccess={() => setSaved(true)} />}
      <a className="setting-line" href={location.pathname}>{t("signIn")}</a>
    </section>
  </main>;
}

