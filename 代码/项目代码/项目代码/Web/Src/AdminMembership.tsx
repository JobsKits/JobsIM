// Created by Jobs on 2026年12月23日，星期三.

import { useEffect, useRef, useState, type FormEvent } from "react";
import { ArrowLeft, History, RefreshCw, RotateCcw, TriangleAlert } from "lucide-react";
import { api, ApiError, json } from "./api";
import { authSnapshot, authSnapshotCurrent } from "./AuthSession";
import { sendAdminWrite, uncertainAdminRequest, type AdminWrite } from "./AdminWrite";
import {
  draftError, fromHistory, inheritance, limits, localTime, resize, uuid, validPolicy, validPreview,
  type Assignment, type Draft, type Level, type Policy, type Preview,
} from "./AdminMembershipPolicy";
import "./AdminMembership.css";

type Props = {
  t: (key: string) => string;
  canWrite: boolean;
  requiresAdminOTP: boolean;
  users: { id: string; username: string }[];
  onBack: () => void;
};
const path = "/admin/membership";
const publish = { action: "membership.publish", targetId: "membership", method: "PUT", path };
const errors: Record<string, string> = {
  VERSION_CONFLICT: "membershipConflict",
  INVALID_MEMBERSHIP: "membershipInvalid",
  MEMBERSHIP_MIGRATION_REQUIRED: "membershipMigration",
  MEMBERSHIP_PREVIEW_REQUIRED: "membershipExpired",
};

export default function AdminMembership({ t, canWrite, requiresAdminOTP, users, onBack }: Props) {
  const [live, setLive] = useState<Policy>();
  const [draft, setDraft] = useState<Draft>();
  const [review, setReview] = useState<Preview>();
  const [input, setInput] = useState("");
  const [error, setError] = useState("");
  const [published, setPublished] = useState("");
  const [busy, setBusy] = useState(false);
  const [dirty, setDirty] = useState(false);
  const request = useRef<AbortController | null>(null);
  const pending = useRef<AdminWrite | null>(null);
  const owner = useRef(authSnapshot());
  const heading = useRef<HTMLHeadingElement>(null);
  const confirmation = useRef<HTMLHeadingElement>(null);

  function invalidate() {
    setReview(undefined);
    pending.current = null;
    setError("");
  }
  function change(next: Draft) {
    invalidate();
    setPublished("");
    setDirty(true);
    setDraft(next);
  }
  function canDiscard() {
    if (pending.current?.checkingResult) return confirm(t("unknownResult"));
    return !dirty || confirm(t("membershipDiscard"));
  }

  async function run(action: (signal: AbortSignal) => Promise<void>) {
    if (request.current || !authSnapshotCurrent(owner.current)) return;
    const controller = new AbortController();
    request.current = controller;
    setBusy(true);
    setError("");
    try {
      await action(controller.signal);
    } catch (reason) {
      if (controller.signal.aborted || !authSnapshotCurrent(owner.current)) return;
      if (pending.current && uncertainAdminRequest(reason, publish.action)) {
        pending.current.checkingResult = true;
        setError("membershipRecheck");
      } else if (reason instanceof ApiError && reason.code.startsWith("MFA_")) {
        setError("otpRequired");
      } else {
        invalidate();
        setError(reason instanceof ApiError ? errors[reason.code] ?? "failure" : "failure");
      }
    } finally {
      if (request.current === controller) {
        request.current = null;
        setBusy(false);
      }
    }
  }

  async function read(signal: AbortSignal, historical?: string) {
    const result = await api<Policy>(path + (historical ? "?version=" + encodeURIComponent(historical) : ""),
      { signal, cache: "no-store", redirect: "error" });
    if (signal.aborted || !authSnapshotCurrent(owner.current)) return;
    if (!validPolicy(result) || historical && result.version !== historical) throw Error("Invalid policy");
    invalidate();
    setInput("");
    if (historical && live) {
      change(fromHistory(live, result));
    } else {
      setLive(result);
      setDraft(result);
      setDirty(false);
    }
    heading.current?.focus();
  }

  useEffect(() => {
    void run(signal => read(signal));
    function changed() {
      if (authSnapshotCurrent(owner.current)) return;
      request.current?.abort();
      invalidate();
      setPublished("");
      setDraft(undefined);
      setLive(undefined);
      setInput("");
      setError("sessionExpired");
    }
    window.addEventListener("jobsim-auth-required", changed);
    window.addEventListener("storage", changed);
    return () => {
      request.current?.abort();
      request.current = null;
      window.removeEventListener("jobsim-auth-required", changed);
      window.removeEventListener("storage", changed);
    };
  }, []);
  useEffect(() => {
    if (!review) return;
    confirmation.current?.focus();
    const timer = window.setTimeout(() => {
      if (!request.current && !pending.current?.checkingResult) {
        invalidate();
        setError("membershipExpired");
      }
    }, 600000);
    return () => clearTimeout(timer);
  }, [review]);

  const frozen = busy || !!pending.current?.checkingResult;
  const header = <div className="membership-heading">
    <button type="button" className="secondary" disabled={busy} onClick={() => canDiscard() && onBack()}>
      <ArrowLeft size={16} />{t("back")}
    </button>
    <h2 ref={heading} tabIndex={-1}>{t("membershipTitle")}</h2>
    <button type="button" className="secondary" disabled={busy} onClick={() => canDiscard() && run(signal => read(signal))}>
      <RefreshCw size={15} />{t("reload")}
    </button>
  </div>;
  const notice = published && <p className="membership-notice" role="status">{t("membershipPublished")} {published}</p>;
  if (!draft || !live) return <section className="membership-admin">{header}{notice}
    <p className={error ? "membership-error" : undefined} role={error ? "alert" : "status"}>
      {t(error && published ? "membershipRefreshFailed" : error || "working")}
    </p>
  </section>;

  const levels = draft.levels.slice(0, draft.maxLevel + 1);
  const baseChanged = levels[0].name.trim() !== live.levels[0].name ||
    limits.some(key => levels[0][key] !== live.levels[0][key]);
  const disabled = limits.filter(key => review ? review.effective[0][key] === 0 : !live.enabled[key]);
  const inherited = inheritance(levels);
  const currentUsers = new Set(live.assignments.map(user => user.userId));
  const validation = draftError(live, draft);
  const name = (index: number) => t("membershipLevel") + " " + index;
  const feature = (key: string) => t(key === "search" ? "membershipSearch" : "favorites");
  const levelChange = (index: number, patch: Partial<Level>) => change({
    ...draft, levels: draft.levels.map((level, i) => i === index ? { ...level, ...patch } : level),
  });
  const assign = (index: number, patch: Partial<Assignment>) => change({
    ...draft, assignments: draft.assignments.map((item, i) => i === index ? { ...item, ...patch } : item),
  });
  function addUser() {
    const userId = input.trim().toLowerCase();
    if (!draft) return;
    if (!uuid.test(userId) || draft.assignments.some(item => item.userId === userId)) {
      setError("membershipUserError");
      return;
    }
    change({ ...draft, assignments: [...draft.assignments, { userId, level: -1, expiresAt: null }] });
    setInput("");
  }

  function preview(event: FormEvent) {
    event.preventDefault();
    if (frozen || !canWrite || validation || !draft || !live || input.trim()) return;
    invalidate();
    setPublished("");
    const payload = {
      expectedVersion: live.version, maxLevel: draft.maxLevel,
      levels: levels.map(row => ({ ...row, name: row.name.trim() })), assignments: draft.assignments,
    };
    void run(async signal => {
      const result = await api<Preview>(path + "/preview", { ...json("POST", payload), signal, redirect: "error" });
      if (signal.aborted || !authSnapshotCurrent(owner.current)) return;
      if (!validPreview(result, payload)) throw Error("Invalid preview");
      pending.current = { requestId: crypto.randomUUID(), payload: { ...payload, previewId: result.previewId } };
      setReview(result);
    });
  }

  function commit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const operation = pending.current;
    if (!canWrite || busy || !review || !operation) return;
    const form = event.currentTarget;
    const otp = requiresAdminOTP ? String(new FormData(form).get("otp") ?? "") : undefined;
    void run(async signal => {
      const result = await sendAdminWrite<{ version: string }>(publish, operation, owner.current, otp, () => form.reset(), signal);
      if (signal.aborted || !authSnapshotCurrent(owner.current)) return;
      if (typeof result?.version !== "string" || !/^[1-9]\d{0,18}$/.test(result.version)) {
        throw new SyntaxError("Invalid publication result");
      }
      invalidate();
      // 发布和刷新是两次独立请求。即使刷新失败，也必须保留已确认的版本。
      setPublished(result.version);
      setLive(undefined);
      setDraft(undefined);
      setDirty(false);
      await read(signal);
    });
  }

  return <section className="membership-admin">
    {header}
    {notice}
    <form onSubmit={preview}>
      <fieldset disabled={frozen || !canWrite}>
        <div className="membership-tools">
          <label>{t("membershipMax")}
            <select name="maxLevel" value={draft.maxLevel} onChange={event => change(resize(draft, +event.target.value))}>
              {Array.from({ length: 100 }, (_, i) => <option key={i + 1}>{i + 1}</option>)}
            </select>
          </label>
          <span>{t("membershipCurrent")} {live.version}</span>
        </div>
        <p>{t("membershipDescription")}</p>
        {!review && disabled.length > 0 && <p>{t("membershipDisabled")} · {disabled.map(feature).join(" / ")}</p>}
        {live.history.length > 0 && <details className="membership-history">
          <summary><History size={16} /> {t("membershipHistory")}</summary>
          <p>{t("membershipKeep")}</p>
          {live.history.map(row => <div key={row.version}>
            <strong>v{row.version}</strong>
            <time dateTime={row.activatedAt}>{new Date(row.activatedAt).toLocaleString(document.documentElement.lang || undefined)}</time>
            <span>{row.actorId}</span>
            {row.version !== live.version && <button className="secondary" type="button"
              onClick={() => canDiscard() && run(signal => read(signal, row.version))}>{t("membershipRestore")}</button>}
          </div>)}
        </details>}
        <div className="membership-levels">
          {levels.map((row, i) => <div key={i} className="membership-level">
            <label><strong>{name(i)} · {t("title")}</strong>
              <input aria-label={name(i) + " · " + t("title")} required value={row.name} name={"level-" + i}
                onChange={event => levelChange(i, { name: event.target.value })} />
            </label>
            {limits.map(key => {
              const { source, value } = inherited[i][key];
              const own = row[key] !== 0;
              const label = name(i) + " · " + feature(key);
              return <div className="membership-limit" key={key}>
                <label>
                  <input type="checkbox" aria-label={label} checked={own || source >= 0}
                    disabled={!live.enabled[key] || source >= 0}
                    onChange={event => levelChange(i, { [key]: event.target.checked ? 101 : 0 })} />
                  {feature(key)}
                </label>
                <div>
                  <input type="number" required disabled={!live.enabled[key] || (!own && source < 0)}
                    min={Math.max(101, value)} max={200} aria-label={label + " · " + t("membershipLimit")}
                    value={own ? Number.isNaN(row[key]) ? "" : row[key] : value}
                    onChange={event => levelChange(i, { [key]: event.target.valueAsNumber })} />
                  {!live.enabled[key] ? <small>{t("off")}</small> :
                    !own ? <small>{source < 0 ? t("membershipBase") : t("membershipInherited") + " " + source}</small> :
                      source >= 0 && <button type="button" className="membership-reset"
                        aria-label={label + " · " + t("membershipReset")} title={t("membershipReset")}
                        onClick={() => levelChange(i, { [key]: 0 })}><RotateCcw size={16}/></button>}
                </div>
              </div>;
            })}
          </div>)}
        </div>
        <h3>{t("membershipUsers")}</h3>
        <p>{t("membershipNoUsers")}</p>
        {draft.assignments.map((item, i) => {
          const outOfRange = item.level > draft.maxLevel || item.level < 0;
          return <div className="membership-assignment" key={item.userId}>
            <span>{item.userId}</span>
            <label>{outOfRange && item.level > 0 ? name(item.level) + " → " + t("membershipChange") : t("membershipLevel")}
              <select value={outOfRange ? "" : item.level} required aria-invalid={outOfRange}
                onChange={event => assign(i, +event.target.value === 0 ? { level: 0, expiresAt: null } : { level: +event.target.value })}>
                <option value="" disabled>{t("membershipChange")}</option>
                {levels.map((row, index) => <option key={index} value={index}>
                  {row.name === String(index) ? name(index) : name(index) + " · " + row.name}
                </option>)}
              </select>
            </label>
            <label>{t("membershipExpiry")}
              <input type="datetime-local" disabled={item.level <= 0 || outOfRange} value={localTime(item.expiresAt)}
                onChange={event => assign(i, { expiresAt: event.target.value ? new Date(event.target.value).toISOString() : null })}/>
            </label>
            <button className="secondary" type="button" disabled={item.level === 0}
              onClick={() => currentUsers.has(item.userId) ? assign(i, { level: 0, expiresAt: null })
                : change({ ...draft, assignments: draft.assignments.filter(a => a !== item) })}>
              {t("remove")}
            </button>
          </div>;
        })}
        <div className="membership-add">
          <label>{t("membershipUserId")}
            <input value={input} list="membership-users" autoComplete="off" spellCheck={false} maxLength={36}
              onChange={event => { invalidate(); setPublished(""); setInput(event.target.value); }}
              onKeyDown={event => {
                if (event.key === "Enter" && !event.nativeEvent.isComposing) { event.preventDefault(); addUser(); }
              }} />
          </label>
          <datalist id="membership-users">
            {users.map(user => <option key={user.id} value={user.id} label={user.username} />)}
          </datalist>
          <button type="button" className="secondary" disabled={!input.trim()} onClick={addUser}>{t("add")}</button>
        </div>
        {validation && <p className="membership-error" role="alert">{t(validation)}</p>}
        <button className={review ? "secondary" : "primary"} type="submit"
          disabled={!!validation || !!input.trim()}>{t(busy ? "working" : "membershipPreview")}</button>
      </fieldset>
    </form>
    {error && <p className="membership-error" role="alert">{t(error)}</p>}
    {review && <form className="membership-review" onSubmit={commit}>
      <h3 ref={confirmation} tabIndex={-1}>{t("membershipAffected")} · {review.affectedUsers}</h3>
      {baseChanged && <p className="membership-warning" role="alert">
        <TriangleAlert size={18} aria-hidden="true" />{t("membershipBaseWarning")}
      </p>}
      {disabled.length > 0 && <p className="membership-disabled">{t("membershipDisabled")} · {disabled.map(feature).join(" / ")}</p>}
      <table>
        <thead><tr><th>{t("membershipLevel")}</th><th>{feature("search")}</th><th>{feature("favorites")}</th></tr></thead>
        <tbody>{review.effective.map((row, i) => <tr key={i}>
          <th>{row.name === String(i) ? name(i) : name(i) + " · " + row.name}</th>
          <td>{row.search || t("off")}</td><td>{row.favorites || t("off")}</td>
        </tr>)}</tbody>
      </table>
      <p>{t("membershipPreviewNote")}</p>
      {requiresAdminOTP && !pending.current?.authorizationId && <label>{t("otp")}
        <input name="otp" type="text" inputMode="numeric" pattern="[0-9]{6}" required maxLength={6}
          autoComplete="one-time-code" placeholder={t("otpHint")}/>
      </label>}
      <button className="primary" disabled={busy || !canWrite}>
        {t(busy ? "working" : pending.current?.checkingResult ? "checkOriginalMessage" : "membershipPublish")}
      </button>
    </form>}
  </section>;
}
