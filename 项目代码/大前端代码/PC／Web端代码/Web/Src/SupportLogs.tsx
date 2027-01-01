// Created by Jobs on 2026年12月28日，星期一.

import { useEffect, useRef, useState } from "react";
import { ChevronDown, Clock3, Database, RefreshCw, Star, X, Search, Server, ShieldCheck } from "lucide-react";
import { api, ApiError } from "./api";
import { logWords } from "./SupportLogWords";
import {
  activeQuick, editStatus, emptyFilters, pickQuick, quickKeys, quickLabel, serviceLabel,
} from "./SupportLogFilters";
import "./SupportLogs.css";

import {
  absoluteRange, chip, clients, description, equalQuery, fields, initial, period, prepare, remember, reusable, savedFilters,
  scenes, type Page, type SearchState, type View,
} from "./SupportLogDesk";
import { LogRecord, OperationsPanel, useOperations } from "./SupportLogActions";
import { Summary, Groups } from "./SupportLogStats";

type Access = { actor: string; advanced?: boolean; views?: View[]; error?: "denied" | "failed" };
type Props = {
  locale: string; views: View[]; revoke: () => void; advanced?: boolean; admin?: boolean;
  service?: string; actor?: string; preview?: boolean; offline?: boolean;
};
const denied = (e: unknown) => e instanceof ApiError && (e.status === 401 || e.status === 403);
const validTime = (value: string) => typeof value === "string" && Number.isFinite(Date.parse(value));
const count = (value: number) => Number.isSafeInteger(value) && value >= 0;

function validPage(page: Page, view: View, network: boolean) {
  return page && validTime(page.from) && validTime(page.to) && validTime(page.oldestAt)
    && count(page.total) && count(page.nextBefore) && typeof page.limited === "boolean"
    && Array.isArray(page.buckets) && page.buckets.length === 12 && page.buckets.every(count)
    && (!page.stats || (count(page.stats.warn) && count(page.stats.error) && count(page.stats.users)
      && count(page.stats.services) && (page.stats.previous === undefined || count(page.stats.previous))
      && (!page.stats.seenAt || validTime(page.stats.seenAt))
      && page.stats.groups.every(g => view.services.includes(g.service) && count(g.count) && validTime(g.lastAt))
      && page.stats.rankings.every(g => view.services.includes(g.service) && count(g.count))))
    && Array.isArray(page.items) && page.items.length <= 30 && page.items.every(row =>
      row && validTime(row.at) && view.services.includes(row.service) && count(row.durationMs)
      && Number.isInteger(row.status) && (network ? row.status === 0 && row.code === "NETWORK_ERROR" : row.status >= 400 && row.status <= 599)
      && row.level === (row.status >= 500 ? "error" : "warn")
      && typeof row.code === "string" && /^[A-Z0-9_]{1,96}$/.test(row.code)
      && typeof row.traceId === "string" && /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(row.traceId));
}

// 每次返回后台都重新确认可见视图，切换账号时不借用前一次授权。
export function useSupportLogAccess(actor?: string) {
  const [access, setAccess] = useState<Access>();
  const [revision, setRevision] = useState(0);
  useEffect(() => {
    setAccess(undefined);
    if (!actor) return;
    const controller = new AbortController();
    const { signal } = controller;
    api<{ allowed: boolean; advanced?: boolean; views: View[] }>("/support/logs/access", { signal, cache: "no-store", redirect: "error" })
      .then(reply => {
        if (signal.aborted || document.hidden) return;
        if (reply?.allowed !== true) return setAccess({ actor, error: "denied" });
        if (!Array.isArray(reply.views) || !reply.views.every(view => view && typeof view.id === "string" && view.id
          && typeof view.name === "string" && Array.isArray(view.services) && view.services.length > 0
          && view.services.every(service => typeof service === "string"))) {
          setAccess({ actor, error: "failed" });
          return;
        }
        setAccess({ actor, advanced: reply.advanced === true, views: reply.views });
      })
      .catch(e => {
        if (!signal.aborted && !document.hidden) setAccess({ actor, error: denied(e) || (e instanceof ApiError && e.status === 404) ? "denied" : "failed" });
      });
    return () => controller.abort();
  }, [actor, revision]);

  useEffect(() => {
    if (!actor) return;
    function visibility() {
      if (document.hidden) setAccess(undefined);
      else setRevision(n => n + 1);
    }
    document.addEventListener("visibilitychange", visibility);
    return () => document.removeEventListener("visibilitychange", visibility);
  }, [actor]);

  return {
    access: actor && actor === access?.actor ? access : undefined,
    retry: () => setRevision(n => n + 1),
    revoke: () => actor && setAccess({ actor, error: "denied" }),
  };
}

export default function SupportLogs(props: Props) {
  const [viewId, setViewId] = useState(() =>
    props.views.find(v => props.service && v.services.includes(props.service))?.id ?? props.views[0].id);
  const [origin, setOrigin] = useState(props.service ?? "");
  function switchView(id: string) {
    setOrigin("");
    setViewId(id);
  }
  const view = props.views.find(option => option.id === viewId) ?? props.views[0];
  return <Desk key={view.id} {...props} view={view} setViewId={switchView} service={origin} />;
}

function Desk({ locale, views, view, setViewId, actor, revoke, advanced = false, admin = false, preview, offline, service }: Props & {
  view: View; setViewId: (id: string) => void;
}) {
  const labels = logWords(locale);
  const [filters, setFilters] = useState(initial);
  const { minutes, from, to } = filters;
  const [results, setResults] = useState<Page>();
  const [pending, setPending] = useState(false);
  const [error, setError] = useState<string>();
  const active = useRef<AbortController | null>(null);
  const search = useRef<HTMLInputElement>(null);
  const status = useRef<HTMLInputElement>(null);
  const date = new Intl.DateTimeFormat(locale, { dateStyle: "short", timeStyle: "medium" });
  const selected = activeQuick(filters);
  const network = advanced && filters.scene === "network";
  const [more, setMore] = useState(false);
  const [menu, setMenu] = useState<"ops" | "saved" | "">("");
  const [groups, setGroups] = useState(false);
  const [interval, setIntervalSeconds] = useState(0);
  const [history, setHistory] = useState<SearchState[]>([]);
  const store = advanced && actor && !preview && !offline ? "jobsim.log.filters." + actor + "/" + view.id : "";
  const [favorites, setFavorites] = useState(() => savedFilters(store, view));
  const [temporary, setTemporary] = useState(!store);
  const starred = favorites.some(item => equalQuery(item, filters));
  const ops = useOperations(view, locale, revoke);
  const alerts = ops.data?.alerts.filter(a => !a.acknowledged).length ?? 0;
  const ctx = { w: labels, view, locale, date, admin, revoke, drill };

  function star(f: SearchState) {
    const items = favorites.some(item => equalQuery(item, f))
      ? favorites.filter(item => !equalQuery(item, f)) : remember(favorites, f, 12);
    setFavorites(items);
    if (store) {
      try { localStorage.setItem(store, JSON.stringify(items.filter(reusable))); }
      catch { setTemporary(true); }
    }
  }
  function changeFilters(next: SearchState) {
    active.current?.abort();
    setPending(false);
    setResults(undefined);
    setError(undefined);
    setFilters(next);
  }
  function reset() {
    setMenu("");
    setMore(false);
    setIntervalSeconds(0);
    setGroups(false);
    setViewId(views[0].id);
    if (advanced && view === views[0]) void run(initial);
    else changeFilters(initial);
    search.current?.focus();
  }
  function range(value: number, submit = false) {
    const now = Date.now();
    const next = { ...filters, ...(value ? { minutes: value, from: "", to: "" }
      : absoluteRange(now - (minutes > 0 ? Math.min(minutes,1439) : 15) * 60000, now)) };
    if (submit || (advanced && value)) void run(next);
    else changeFilters(next);
  }
  function drill(patch: Partial<SearchState>) {
    setMenu("");
    setGroups(false);
    void run({ ...filters, ...patch });
  }
  async function run(input = filters, previous?: Page, polling = false) {
    active.current?.abort();
    setPending(false);
    setError(undefined);
    if (!previous && !polling) setResults(undefined);
    const request = prepare(input, view, labels, locale, advanced, admin);
    const next = request.state;
    if (!polling) setFilters(next);
    if (request.error) {
      setError(request.error);
      if (request.error === "invalidStatus") status.current?.focus();
      if (request.error === "invalidCode") search.current?.focus();
      if (request.error === "invalidExtra") setMore(true);
      return;
    }
    const now = Date.now();
    const start = next.minutes === -1 ? Math.max(new Date(now).setHours(0,0,0,0), now - 86398000) : Date.parse(next.from);
    const end = next.minutes === -1 ? now : Date.parse(next.to);
    if (next.minutes <= 0 && !previous && (!Number.isFinite(start) || !Number.isFinite(end)
      || start >= end || start < now - 86400000 || end > now)) {
      setError("invalid");
      return;
    }
    const controller = new AbortController();
    active.current = controller;
    const { signal } = controller;
    setPending(true);
    try {
      const page = await api<Page>("/support/logs/query", {
        method: "POST", signal, cache: "no-store", redirect: "error",
        body: JSON.stringify({
          viewId: view.id, minutes: Math.max(0, next.minutes), query: request.query, before: previous?.nextBefore ?? 0,
          ...request.extra,
          ...(previous ? { from: previous.from, to: previous.to }
            : next.minutes <= 0 && { from: new Date(start).toISOString(), to: new Date(end).toISOString() }),
        }),
      });
      if (signal.aborted || document.hidden) return;
      if (!validPage(page, view, next.scene === "network")) throw new Error("Invalid log response");
      setResults(previous ? { ...page, items: [...previous.items, ...page.items] } : page);
      if (!previous && !polling && advanced) setHistory(items => remember(items, next));
    } catch (e) {
      if (signal.aborted) return;
      setResults(undefined);
      setIntervalSeconds(0);
      if (denied(e)) revoke();
      else setError(e instanceof ApiError && e.status === 400 ? "invalid" : e instanceof ApiError && e.status === 429 ? "busy" : "failed");
    } finally {
      if (!signal.aborted) setPending(false);
    }
  }
  // 告警由服务端独立产生。仅在可见期间同步摘要，避免覆盖正在编辑的阈值。
  useEffect(() => {
    if (!advanced || offline || menu) return;
    const timer = window.setInterval(() => {
      if (!document.hidden) void ops.perform("list");
    }, 60000);
    return () => window.clearInterval(timer);
  }, [advanced, offline, menu]);
  // 只在已授权的视图进入时发起首次查询。语言变化不会重发请求。
  useEffect(() => {
    if (advanced) {
      void run({ ...initial, service: service ?? "" });
      void ops.perform("list");
    }
    return () => active.current?.abort();
  }, [advanced]);
  useEffect(() => {
    if (offline || !interval || pending || !results || menu || !minutes) return;
    const timer = window.setTimeout(() => {
      if (!document.hidden) void run(filters, undefined, true);
    }, interval * 1000);
    return () => window.clearTimeout(timer);
  }, [interval, pending, results, minutes, menu, offline]);
  const a = results ? Date.parse(results.from) : 0;
  const b = results ? Date.parse(results.to) : 0;
  function shift(direction: number) {
    const width = b - a;
    const end = Math.min(Date.now(), b + direction * width);
    drill(absoluteRange(end - width, end));
  }

  return (
    <section className="support-logs" aria-labelledby="discover-title">
      <form autoComplete="off" onSubmit={event => { event.preventDefault(); if (!pending) void run(); }}>
        <header>
          <h2 id="discover-title">{labels.logSearch}</h2>
          {advanced ? <div className="logs-inline">
            {admin && !offline && <a href={"#admin-section-workbench" + (filters.service && view.services.includes(filters.service) ? "/" + filters.service : "")}>{labels.monitor}</a>}
            <button type="button" data-tool="favorite" aria-pressed={starred} onClick={() => star(filters)}>
              <Star size={15} fill={starred ? "currentColor" : "none"}/>{starred ? labels.unstar : labels.star}
              {(temporary || !reusable(filters)) && <small> · {labels.session}</small>}
            </button>
            <button type="button" data-tool="saved" aria-expanded={menu === "saved"}
              onClick={() => setMenu(menu === "saved" ? "" : "saved")}>{labels.saved}</button>
            <button type="button" data-tool="ops" aria-expanded={menu === "ops"} onClick={() => {
              setMenu(menu === "ops" ? "" : "ops");
              if (menu !== "ops") void ops.perform("list");
            }}>{labels.ops}{alerts > 0 && <b className="logs-alert-count">{alerts}</b>}</button>
          </div> : <span><ShieldCheck size={16} aria-hidden="true" />{labels.readOnly} · HTTP 4xx / 5xx</span>}
        </header>
        {menu === "saved" && <div className="logs-saved">
          {[favorites, history].map((items, i) => <section key={i}>
            <h3>{i ? labels.history + " · " + labels.session : labels.saved}</h3>
            {!items.length && <p>{labels.none}</p>}
            {items.map((f, index) => <div className="logs-inline" key={index}>
              <button type="button" onClick={() => drill(f)}>{description(f, labels, locale)}</button>
              <button type="button" aria-label={labels.remove} onClick={() => i ? setHistory(history.filter(x => x !== f)) : star(f)}><X size={14}/></button>
            </div>)}
          </section>)}
        </div>}
        {advanced && <div className="logs-quick logs-scenes" role="group" aria-label={labels.scene}>
          <span>{labels.scene}</span>
          {scenes.map(key => <button type="button" key={key} data-scene={key} aria-pressed={filters.scene === key}
            onClick={() => drill({ ...emptyFilters, scene: filters.scene === key ? "" : key })}>{labels[key]}</button>)}
        </div>}
        {advanced && <div className="logs-quick logs-period" role="group" aria-label={labels.range}>
          <span>{labels.range}</span>
          {[5,15,30,60,360,-1].map(n => <button type="button" key={n} data-period={n === -1 ? "today" : n}
            aria-pressed={minutes === n} onClick={() => range(n, true)}>{labels[period(n)]}</button>)}
          <button type="button" data-tool="previous" disabled={!results || a - (b - a) < Date.now() - 86400000}
            onClick={() => shift(-1)}>{labels.previous}</button>
          <button type="button" data-tool="next" disabled={!results || minutes !== 0 || b >= Date.now() - 1000}
            onClick={() => shift(1)}>{labels.next}</button>
        </div>}
        {!minutes && <div className="logs-filters logs-dates">
            <label>{labels.from}
              <input type="datetime-local" step="any" value={from} required onChange={e => changeFilters({ ...filters, from: e.target.value })} />
            </label>
            <label>{labels.to}
              <input type="datetime-local" step="any" value={to} required onChange={e => changeFilters({ ...filters, to: e.target.value })} />
            </label>
        </div>}
        {!network && <div className="logs-quick" role="group" aria-label={labels.quick}>
          <span>{labels.quick}</span>
          {quickKeys.map(key => (
            <button key={key} type="button" data-quick={key} aria-pressed={key === selected}
              onClick={() => void run({ ...filters, ...pickQuick(filters, key) })}>
              {quickLabel(labels, key)}
            </button>
          ))}
        </div>}
        <div className={advanced ? "logs-primary" : undefined}>
          <div className="logs-filters">
            <label>{labels.view}
              <span><Database size={16} aria-hidden="true" />
                <select name="view" value={view.id} onChange={e => {
                  changeFilters({ ...filters, service: "" });
                  setViewId(e.target.value);
                }}>
                  {views.map(item => <option key={item.id} value={item.id}>{item.name}</option>)}
                </select>
                <ChevronDown size={16} aria-hidden="true" />
              </span>
            </label>
            <label>{labels.range}
              <span><Clock3 size={16} aria-hidden="true" />
                <select name="range" value={minutes} onChange={e => range(Number(e.target.value))}>
                  {(advanced ? [5, 15, 30, 60, 360, 1440, -1, 0] : [15, 60, 1440, 0]).map(n => <option key={n} value={n}>{labels[period(n)]}</option>)}
                </select>
                <ChevronDown size={16} aria-hidden="true" />
              </span>
            </label>
            <label>{labels.service}
              <span><Server size={16} aria-hidden="true" />
                <select name="service" value={filters.service}
                  onChange={e => {
                    const next = { ...filters, service: e.target.value };
                    if (advanced) void run(next);
                    else changeFilters(next);
                  }}>
                  <option value="">{labels.allServices}</option>
                  {view.services.map(id => <option key={id} value={id}>{serviceLabel(locale, id)}</option>)}
                </select>
                <ChevronDown size={16} aria-hidden="true" />
              </span>
            </label>
            <label>HTTP {labels.status}
              <input name="status" disabled={network} ref={status} inputMode="numeric" value={filters.status}
                placeholder={filters.level ? (filters.level === "warn" ? "4xx" : "5xx") : labels.anyStatus}
                aria-invalid={error === "invalidStatus"} aria-describedby={error === "invalidStatus" ? "logs-error" : undefined}
                onChange={e => changeFilters({ ...filters, ...editStatus(filters, e.target.value) })} />
            </label>
          </div>
          <div className="logs-search">
            <label title={advanced ? labels.lookup : undefined}>{advanced ? labels.find : labels.search}
              <input ref={search} name="query" type="search" maxLength={512} autoCapitalize="off" autoCorrect="off" spellCheck={false}
                value={filters.query} placeholder={advanced ? labels.lookup : labels.placeholder}
                aria-invalid={error === "invalidCode"} aria-describedby={error === "invalidCode" ? "logs-error" : undefined}
                onChange={e => changeFilters({ ...filters, query: e.target.value })} />
            </label>
            <button className="logs-run" type="submit" disabled={pending}><Search size={17} aria-hidden="true" />{labels.run}</button>
            {advanced && <button type="button" data-tool="more" aria-expanded={more} onClick={() => setMore(!more)}>{labels.moreFilters}</button>}
            <button type="button" onClick={reset}>{labels.reset}</button>
          </div>
        </div>
        {advanced && more && <div className="logs-filters logs-extra">
          {admin && <label>{labels.userSearch}
            <input name="user" value={filters.user} maxLength={128} placeholder={labels.ident} spellCheck={false}
              onChange={e => changeFilters({ ...filters, user: e.target.value })}/>
          </label>}
          <label>{labels.client}<span>
            <select name="client" value={filters.client} onChange={e => changeFilters({ ...filters, client: e.target.value })}>
              <option value="">{labels.all}</option>
              {clients.map(c => <option key={c} value={c}>{c}</option>)}
            </select><ChevronDown size={16}/>
          </span></label>
          <label>{labels.version}<input name="version" maxLength={32} placeholder="1.0.0" value={filters.version}
            onChange={e => changeFilters({ ...filters, version: e.target.value })}/></label>
        </div>}
        {advanced && fields.some(k => filters[k]) && <div className="logs-inline logs-chips">
          {fields.filter(k => filters[k]).map(k =>
            <button type="button" key={k} data-chip={k} onClick={() => drill({ [k]: "" })}>
              {chip(k, filters, labels, locale)} <X size={14}/>
            </button>)}
          <button type="button" onClick={() => drill({ ...initial, minutes, from, to })}>{labels.resetFilters}</button>
        </div>}
      </form>
      {menu === "ops" && <OperationsPanel ops={ops} ctx={ctx}/>}
      <section className="logs-results" aria-busy={pending} aria-labelledby="logs-title">
        <header>
          <h2 id="logs-title" aria-live="polite">{labels.results}{results && <strong>{results.total.toLocaleString(locale)}</strong>}</h2>
          <div className="logs-inline">
            {results?.stats && (["records", "groups"] as const).map(mode =>
              <button key={mode} data-mode={mode} aria-pressed={groups === (mode === "groups")}
                onClick={() => setGroups(mode === "groups")}>{labels[mode]}</button>)}
            {advanced && <label>{labels.interval}
              <select name="interval" disabled={!minutes || !results || !!menu}
                value={minutes && results && !menu ? interval : 0} onChange={e => setIntervalSeconds(Number(e.target.value))}>
                {[0,5,15,30,60].map(n => <option key={n} value={n}>{n ? n + " s" : labels.pause}</option>)}
              </select>
            </label>}
            {results && <button type="button" onClick={() => void run()} disabled={pending}>
              <RefreshCw size={15} aria-hidden="true" />{labels.refresh}
            </button>}
          </div>
        </header>
        {error ? <p className="logs-state" id="logs-error" role="alert">{labels[error]}
          {(error === "busy" || error === "failed") && <button type="button" onClick={() => void run()}>{labels.retry}</button>}
        </p> : !results ? <p className="logs-state" role="status">{labels[pending ? "loading" : "idle"]}</p> : <>
          <Summary page={results} w={labels} {...{ locale, date, drill, network, advanced }}/>
          {!results.items.length ? <p className="logs-state" role="status">{labels.empty}</p>
            : groups && results.stats ? <Groups page={results} w={labels} {...{ locale, date, drill }}/> : <>
            <div className="logs-columns logs-head" aria-hidden="true">
              {["at", "service", "level", "status", "code", "duration"].map(key => <span key={key}>{labels[key]}</span>)}
            </div>
            {results.items.map(row => <LogRecord key={row.traceId} {...{ row, ctx, ops, advanced }} pause={() => setIntervalSeconds(0)}/>)}
            {results.nextBefore > 0 && <button className="logs-more" type="button" disabled={pending}
              onClick={() => { setIntervalSeconds(0); void run(filters, results); }}>{pending ? labels.loading : labels.more}</button>}
          </>}
        </>}
      </section>
    </section>
  );
}
