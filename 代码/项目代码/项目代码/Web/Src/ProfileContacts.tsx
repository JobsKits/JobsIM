import { useCallback, useEffect, useRef, useState } from "react";
import { CheckCircle, Mail, PenLine, Phone, Plus, Trash2 } from "lucide-react";
import { api, json } from "./api";
import { ContactChallenge, ContactInput, validContact, type Kind, type Label } from "./ContactFields";

type Details = { emails: string[]; phones: string[] };
type Bindings = { email: { value: string }[]; phone: { value: string }[]; delivery: Record<Kind, boolean> };
type Editor = { kind: Kind; value: string; region?: string; previous?: string; verified?: boolean };
function canonical(kind: Kind, value: string) {
  return kind === "email" ? value.trim().toLowerCase() : value.replace(/[ ()\-.]/g, "");
}

export function ProfileContacts({ owner, emailEnabled, phoneEnabled, t }: { owner: string; emailEnabled: boolean; phoneEnabled: boolean; t: Label }) {
  const [profile, setProfile] = useState<{ details: Details; bindings: Bindings }>();
  const [edit, setEdit] = useState<Editor>();
  const [savedPhone, setSavedPhone] = useState("");
  const [error, setError] = useState(""), [busy, setBusy] = useState(false);
  const flight = useRef<AbortController | null>(null);
  const update = useCallback(async (change?: Editor, remove = false) => {
    flight.current?.abort();
    const request = new AbortController();
    flight.current = request;
    setError("");
    setBusy(true);
    if (change) setSavedPhone("");
    try {
      const details = await api<Details>("/me/profile-contact-details", {
        ...(change ? json("PUT", {
          value: change.value.trim(), kind: change.kind,
          operation: remove ? "remove" : change.previous ? "replace" : "add",
          ...(change.previous && !remove ? { previousValue: change.previous } : {}),
        }) : {}),
        cache: "no-store", signal: request.signal,
      });
      request.signal.throwIfAborted();
      setProfile(undefined);
      const bindings = await api<Bindings>("/me/contact-bindings", { cache: "no-store", signal: request.signal });
      request.signal.throwIfAborted();
      setProfile({ details, bindings });
      setEdit(undefined);
    } catch {
      if (!request.signal.aborted) setError(change ? "badContact" : "failure");
    } finally {
      if (!request.signal.aborted) setBusy(false);
    }
  }, []);
  useEffect(() => {
    void update();
    return () => flight.current?.abort();
  }, [update]);
  function section(kind: Kind) {
    if (!profile) return null;
    const { details, bindings } = profile;
    const raw = kind === "email" ? details.emails : details.phones;
    const verified = bindings[kind].map(item => item.value);
    const values = [...new Map([...verified, ...raw].map(v => [canonical(kind, v), v])).values()];
    const title = t(kind === "email" ? "contactEmail" : "contactPhone");
    const supported = kind === "phone" ? phoneEnabled : emailEnabled && bindings.delivery.email;
    return <div key={kind} className="contact-section">
      <div className="contact-heading">
        <h3>{kind === "email" ? <Mail size={17} /> : <Phone size={17} />}{title}</h3>
        <button type="button" aria-label={t("add") + " · " + title} disabled={busy || !!edit}
          onClick={() => setEdit({ kind, value: "" })}><Plus size={18} />{t("add")}</button>
      </div>
      {values.map(value => {
        const confirmed = verified.some(v => canonical(kind, value) === canonical(kind, v));
        return <div key={value} className="contact-item">
          <div>{value}
            <span className={confirmed ? "contact-success" : ""}>
              {confirmed && <CheckCircle size={14} />}{t(confirmed ? "verified" : "notVerified")}
            </span>
          </div>
          <button type="button" aria-label={t("edit") + " · " + value} disabled={busy || !!edit}
            onClick={() => setEdit({ kind, value, previous: value, verified: confirmed })}><PenLine size={16} /></button>
          <button type="button" aria-label={t("remove") + " · " + value} disabled={busy || !!edit} onClick={() => {
            if (window.confirm(t("remove") + " " + value + "?\n" + (confirmed ? t("changeWarning") : "")))
              void update({ kind, value }, true);
          }}><Trash2 size={16} /></button>
        </div>;
      })}
      {kind === "phone" && !edit && savedPhone && raw.includes(savedPhone) && !verified.includes(savedPhone) &&
        <p role="status">{t("demoDone")}</p>}
      {edit?.kind === kind && <>
        {edit.verified && <p>{t("changeWarning")}</p>}
        <ContactInput value={edit.value} kind={kind} t={t} region={edit.region}
          onChange={(value, region) => { setEdit({ ...edit, value, region }); setError(""); }} />
        <div className="contact-actions">
          <button type="button" className="secondary" onClick={() => { setEdit(undefined); setError(""); }}>{t("cancel")}</button>
          <button type="button" className="secondary" disabled={busy || !edit.value.trim() || edit.value === edit.previous}
            onClick={() => void update(edit)}>{t("save")}</button>
        </div>
        {supported && !edit.verified && (!edit.previous || edit.previous === edit.value) &&
          <ContactChallenge key={(edit.region || "") + ":" + edit.value} value={canonical(kind, edit.value)} t={t} purpose="profile"
            owner={owner} kind={kind} onVerified={() => void update()} onSimulated={() => { setSavedPhone(canonical(kind, edit.value)); void update(); }} />}
        {supported && !edit.verified && !validContact(kind, canonical(kind, edit.value)) && !!edit.value &&
          <p>{t("badContact")}</p>}
        {kind === "email" && !supported && <p>{t("notSupported")}</p>}
      </>}
    </div>;
  }
  return <section className="contact-profile">
    <h3>{t("contactInfo")}</h3>
    {section("email")}
    {section("phone")}
    {error && <button type="button" role="alert" className="contact-warning" onClick={() => void update()}>{t(error)} · {t("reload")}</button>}
    {busy && <p role="status">{t("working")}</p>}
  </section>;
}

