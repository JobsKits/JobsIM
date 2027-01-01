// Created by Jobs on 2026年12月30日，星期三.

import { useEffect, useRef, useState } from "react";
import { ChevronRight } from "lucide-react";
import { api, ApiError } from "./api";
import { serviceLabel } from "./SupportLogFilters";
import { absoluteRange, initial, type Drill, type Entry, type View, type Words } from "./SupportLogDesk";

type Ticket = Pick<Entry, "traceId" | "at" | "service" | "status" | "code"> & { id: string; resolved: boolean };
type Alert = { id: string; service: string; count: number; at: string; acknowledged: boolean };
type Operations = {
  admin: boolean; aiEnabled: boolean; threshold: number; tickets: Ticket[]; alerts: Alert[];
  analysis?: string; source?: "ai" | "rules";
};
type Action = "list" | "create" | "analyze" | "resolve" | "ack" | "configure";
type Step = Pick<Entry, "traceId" | "at" | "service" | "status" | "action" | "durationMs"> & {
  source: "client" | "gateway" | "service";
};
type Context = {
  locale: string; w: Words; date: Intl.DateTimeFormat; view: View;
  admin: boolean; revoke: () => void; drill: Drill;
};
function failure(e: unknown, revoke: () => void) {
  if (e instanceof ApiError) {
    if (e.status === 401 || e.status === 403) revoke();
    if (e.status === 404) return "missing";
    if (e.status === 429) return "busy";
  }
  return "failed";
}
async function post<T>(path: string, body: object, signal: AbortSignal) {
  return api<T>("/support/logs/" + path, {
    method: "POST", cache: "no-store", signal, redirect: "error", body: JSON.stringify(body),
  }, 12000);
}

export function useOperations(view: View, locale: string, revoke: () => void) {
  const [data, setData] = useState<Operations>();
  const [notice, setNotice] = useState("");
  const [busy, setBusy] = useState(false);
  const active = useRef<AbortController | null>(null);
  useEffect(() => () => { active.current?.abort(); active.current = null; }, []);
  async function perform(action: Action, params: { traceId?: string; id?: string; threshold?: number } = {}) {
    if (active.current) return;
    const controller = new AbortController();
    active.current = controller;
    setBusy(true);
    setNotice("");
    try {
      const result = await post<Operations>("ops", { viewId: view.id, action, language: locale, ...params }, controller.signal);
      if (controller.signal.aborted || document.hidden) return;
      if (!result.tickets.every(t => view.services.includes(t.service) && Number.isFinite(Date.parse(t.at)))
        || !result.alerts.every(a => view.services.includes(a.service) && Number.isFinite(Date.parse(a.at)))) throw Error();
      setData(result);
      if (action !== "list" && action !== "analyze") setNotice("updated");
      return result;
    } catch (e) {
      if (!controller.signal.aborted) {
        setData(undefined);
        setNotice(failure(e, revoke));
      }
    } finally {
      if (active.current === controller) active.current = null;
      if (!controller.signal.aborted) setBusy(false);
    }
  }
  return { data, notice, busy, perform };
}
type Ops = ReturnType<typeof useOperations>;
export function OperationsPanel({ ops, ctx }: { ops: Ops; ctx: Context }) {
  const { w, locale, date, drill, admin } = ctx;
  const { data, perform, busy, notice } = ops;
  const manage = admin && data?.admin;
  return <section className="logs-ops" aria-label={w.ops} aria-busy={busy}>
    <header><h2>{w.ops}</h2>
      <button disabled={busy} onClick={() => void perform("list")}>{w.refresh}</button>
    </header>
    {(busy || notice) && <p role="status">{w[busy ? "loading" : notice]}</p>}
    {data && <>
      <h3>{w.alerts} · {data.alerts.filter(a => !a.acknowledged).length}</h3>
      {manage && <form className="logs-inline" key={data.threshold} onSubmit={e => {
        e.preventDefault();
        void perform("configure", { threshold: Number(new FormData(e.currentTarget).get("threshold")) });
      }}>
        <label>{w.threshold}
          <input type="number" name="threshold" min={0} max={10000} required defaultValue={data.threshold} />
        </label>
        <button type="submit" disabled={busy}>{w.save}</button>
      </form>}
      {!data.alerts.length && <p>{w.none}</p>}
      {data.alerts.map(a => <div key={a.id} className="logs-inline">
        <button onClick={() => drill({ ...initial, ...absoluteRange(Date.parse(a.at) - 300000, Date.parse(a.at) + 1000), service: a.service, level: "error" })}>
          {serviceLabel(locale, a.service)} · 5xx × {a.count}
        </button>
        <time>{date.format(Date.parse(a.at))}</time>
        {a.acknowledged ? <span>{w.acked}</span> : manage && <button disabled={busy} onClick={() => void perform("ack", { id: a.id })}>{w.ack}</button>}
      </div>)}
      <h3>{w.tickets} · {data.tickets.filter(t => !t.resolved).length}</h3>
      {!data.tickets.length && <p>{w.none}</p>}
      {data.tickets.map(t => <div key={t.id} className="logs-inline">
        <button title={t.traceId} onClick={() => drill({ ...initial, minutes: 1440, query: t.traceId })}>
          {serviceLabel(locale, t.service)} · {t.status} · {t.code} · {t.traceId.slice(-8)}
        </button>
        <time>{date.format(Date.parse(t.at))}</time>
        {t.resolved ? <span>{w.resolved}</span> : manage && <button disabled={busy} onClick={() => void perform("resolve", { id: t.id })}>{w.resolve}</button>}
      </div>)}
    </>}
  </section>;
}

export function LogRecord({ row, ctx, ops, advanced, pause }: {
  row: Entry; ctx: Context; ops: Ops; advanced: boolean; pause: () => void;
}) {
  const { w, date, drill, locale, view, revoke, admin } = ctx;
  const [steps, setSteps] = useState<Step[]>();
  const [analysis, setAnalysis] = useState<{ language: string; text?: string; ai: boolean }>();
  const [notice, setNotice] = useState("");
  const active = useRef<AbortController | null>(null);
  useEffect(() => () => active.current?.abort(), []);
  const cause = row.status >= 500 ? "server" : row.status === 429 ? "rate"
    : [401, 403].includes(row.status) ? "auth" : "client";
  const reply = !row.status ? w.replyOffline : row.status === 403 ? w.replyForbidden
    : row.status === 413 && row.service === "media" ? w.replyUpload : w["reply" + cause[0].toUpperCase() + cause.slice(1)];
  const advice = !row.status ? w.network + " · " + w.report : w[cause + "Hint"];
  const ticket = ops.data?.tickets.find(t => t.traceId === row.traceId);
  const time = Date.parse(row.at);
  async function copy(value: string) {
    try {
      await navigator.clipboard.writeText(value);
      setNotice("copied");
    } catch { setNotice("copyFail"); }
  }
  async function timeline() {
    if (steps) { setSteps(undefined); return; }
    active.current?.abort();
    const { signal } = active.current = new AbortController();
    setNotice("loading");
    try {
      const result = await post<{ events: Step[] }>("timeline", { viewId: view.id, traceId: row.traceId }, signal);
      if (signal.aborted || document.hidden) return;
      if (!result.events.every(e => view.services.includes(e.service) && Number.isFinite(Date.parse(e.at))
        && (e.traceId === row.traceId || admin))) throw Error();
      setSteps(result.events);
      setNotice(result.events.length ? "" : "missing");
    } catch (e) {
      if (!signal.aborted) setNotice(failure(e, revoke));
    }
  }
  async function act(action: "create" | "analyze") {
    setNotice("loading");
    const result = await ops.perform(action, { traceId: row.traceId });
    if (action === "analyze") setAnalysis(result && { language: locale, ai: result.source === "ai", text: result.analysis });
    setNotice(!result ? "failed" : action === "create" ? "updated" : "");
  }
  return <details className="logs-row" onToggle={event => { if (event.currentTarget.open) pause(); }}>
    <summary className="logs-columns">
      <time dateTime={row.at}>{date.format(time)}</time>
      <span title={row.service}>{serviceLabel(locale, row.service)}</span><b data-level={row.level}>{row.status ? w[row.level] : w.report}</b>
      <span>{row.status ? "HTTP " + row.status : w.network}</span><code>{row.code}</code><span>{row.durationMs.toLocaleString(locale)} ms</span>
      <ChevronRight size={17} aria-hidden="true" />
    </summary>
    <div>
      <p>{w.traceId} · <code>{row.traceId}</code></p>
      {advanced && <div className="logs-inline">
        {row.action && <span>{w[row.action] ?? w.request}</span>}
        <button onClick={() => drill({ service: row.service })}>{serviceLabel(locale, row.service)}</button>
        {!!row.status && <><button onClick={() => drill({ status: String(row.status), level: "" })}>HTTP {row.status}</button>
        <button onClick={() => drill({ query: row.code })}>{row.code}</button></>}
        {row.client && <button onClick={() => drill({ client: row.client })}>{row.client}</button>}
        {row.version && <button onClick={() => drill({ version: row.version })}>{w.version} · {row.version}</button>}
        {admin && row.userId && <button onClick={() => drill({ ...initial, minutes: 1440, user: row.userId })}>{w.user} · {row.userId}</button>}
      </div>}
      {advanced && !!row.status && <p>{w.cause} · {w["http" + row.status] ?? (row.status >= 500 ? w.server : row.code)}</p>}
      <p>{w.advice} · {advice}</p>
      {advanced && <>
        <p>{w.reply} · {reply}</p>
        <div className="logs-inline">
          <button data-row="timeline" aria-expanded={!!steps} onClick={timeline}>{w.timeline}</button>
          <button data-row="nearby" onClick={() => drill({ ...initial, ...absoluteRange(time - 300000, time + 300000), scene: row.status ? "" : "network",
            ...(admin && row.userId ? { user: row.userId } : { service: row.service }) })}>{w.nearby} · {admin && row.userId ? w.user : w.service}</button>
          <button data-row="trace" onClick={() => void copy(row.traceId)}>{w.copyTrace}</button>
          <button data-row="reply" onClick={() => void copy(reply)}>{w.copyReply}</button>
          {!!row.status && <><button data-row="ticket" disabled={ops.busy || !!ticket} onClick={() => void act("create")}>
            {ticket ? (ticket.resolved ? w.resolved : w.tickets + " · " + ticket.id.slice(-8)) : w.create}
          </button>
          <button data-row="analyze" disabled={ops.busy} onClick={() => void act("analyze")}>{w.analysis}</button></>}
        </div>
        {notice && <p role="status">{w[notice]}</p>}
        {analysis?.language === locale && <aside className="logs-advice">
          <b>{analysis.ai ? w.analysis : w.fallback}</b> · {w.note}
          <p>{analysis.ai ? analysis.text : advice}</p>
        </aside>}
        {steps && [true, false].map(current => {
          const group = steps.filter(s => (s.traceId === row.traceId) === current);
          return group.length > 0 && <div key={String(current)} className="logs-steps">
            <b>{current ? w.current : w.related + " · " + w.nearby}</b>
            <ol>{group.map((s, i) => <li key={i}>
              <time>{date.format(Date.parse(s.at))}</time> · {s.source === "client" ? w.report : s.source === "gateway" ? w.gateway : w.origin}
              {" · "}{serviceLabel(locale, s.service)} · {w[s.action || "request"] ?? w.request}
              {" · "}{s.status ? "HTTP " + s.status : w.network} · {s.durationMs} ms
              {!current && <small title={s.traceId}> · {s.traceId.slice(-8)}</small>}
            </li>)}</ol>
          </div>;
        })}
      </>}
    </div>
  </details>;
}
