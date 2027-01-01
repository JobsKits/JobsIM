// Created by Jobs on 2026年12月18日，星期五.

import { useEffect, useRef, useState, type Ref } from "react";
import {
  Activity, BookUser, ChevronRight, CircleAlert, CircleCheck, CircleHelp, CircleX, FileClock, FolderOpen,
  Gauge, Globe, LayoutDashboard, MessagesSquare, MessageSquareText, RefreshCw, Search,
  ShieldCheck, SlidersHorizontal, UserRoundCheck, X, type LucideIcon,
} from "lucide-react";
import { serviceCatalog } from "../../../../../.官网/translations.js";
import { supportLogLabels } from "./SupportLogLabels";
import { api } from "./api";
import AdminRegistrations from "./AdminRegistrations";
import "./AdminWorkbench.css";

const roleIcons = {
  gateway: Globe, identity: UserRoundCheck, directory: BookUser, conversation: MessagesSquare,
  message: MessageSquareText, media: FolderOpen, control: SlidersHorizontal, journal: FileClock,
  governance: ShieldCheck, sync: RefreshCw,
};
type Role = keyof typeof roleIcons;
const roles = Object.keys(roleIcons) as Role[];
const statuses = {
  healthy: [CircleCheck, "deskHealthy"],
  overloaded: [CircleAlert, "deskOverloaded"],
  failed: [CircleX, "deskFailed"],
  unknown: [CircleHelp, "deskUnknown"],
} as const;
const stages = {
  ok: "", http: "deskHttp", timeout: "deskTimeout", database: "deskDatabase",
  pool: "deskPool", jetstream: "deskStream", latency: "deskSlow",
};
type Reading = {
  role: Role; status: Exclude<keyof typeof statuses, "unknown">;
  stage: keyof typeof stages; latencyMs: number;
};
type Users = { registered: number; online: number; offline: number };
type Snapshot = { checkedAt: string; services: Reading[]; users: Users | null };
type Label = (key: string) => string;
type Props = {
  locale: string; service?: string; t: Label; workbenchHref: string; showRegistrations: boolean;
  links: { href: string; label: string; Icon: LucideIcon }[];
};

function checkedSnapshot(data: Snapshot) {
  if (!data || typeof data.checkedAt !== "string" || !(Math.abs(Date.now() - Date.parse(data.checkedAt)) < 15000)
    || !Array.isArray(data.services) || data.services.length !== roles.length
    || !roles.every(role => data.services.some(row =>
      row?.role === role && ["healthy", "overloaded", "failed"].includes(row.status)
      && Object.hasOwn(stages, row.stage) && (row.status === "healthy") === (row.stage === "ok")
      && Number.isSafeInteger(row.latencyMs) && row.latencyMs >= 0))) return null;
  const u = data.users;
  const valid = u && [u.registered, u.online, u.offline].every(n => Number.isSafeInteger(n) && n >= 0)
    && u.registered === u.online + u.offline;
  return { ...data, users: valid ? u : null };
}

function useMonitor(enabled: boolean) {
  const [snapshot, setSnapshot] = useState<Snapshot | null>();
  const [revision, setRevision] = useState(0);
  const [busy, setBusy] = useState(false);
  useEffect(() => {
    if (!enabled) {
      setSnapshot(undefined);
      setBusy(false);
      return;
    }
    let current: AbortController | undefined;
    const read = async () => {
      if (document.hidden || current) return;
      const request = new AbortController();
      current = request;
      setBusy(true);
      try {
        const result = await api<Snapshot>("/admin/monitor", { signal: request.signal, cache: "no-store" }, 4200);
        if (!request.signal.aborted) setSnapshot(checkedSnapshot(result));
      } catch {
        if (!request.signal.aborted) setSnapshot(null);
      } finally {
        if (!request.signal.aborted) {
          setBusy(false);
          current = undefined;
        }
      }
    };
    function visibility() {
      if (document.hidden) {
        current?.abort();
        current = undefined;
        setSnapshot(undefined);
        setBusy(false);
      } else void read();
    }
    void read();
    const timer = window.setInterval(read, 5000);
    document.addEventListener("visibilitychange", visibility);
    return () => {
      clearInterval(timer);
      document.removeEventListener("visibilitychange", visibility);
      current?.abort();
    };
  }, [revision, enabled]);
  return { snapshot, busy, refresh: () => setRevision(n => n + 1) };
}

function RegistrationChart({ users, locale, t, href, ref }: {
  users?: Users | null; locale: string; t: Label; href: string; ref: Ref<HTMLAnchorElement>;
}) {
  const fraction = users?.registered ? users.online / users.registered : 0;
  const number = new Intl.NumberFormat(locale);
  const percent = new Intl.NumberFormat(locale, { style: "percent", maximumFractionDigits: 1 });
  return (
    <a ref={ref} href={href} className="desk-panel desk-counts">
      <header>
        <h2>{t("deskUsers")}</h2>
        <span>{t("deskDetails")}<ChevronRight size={16} aria-hidden="true" /></span>
      </header>
      {users ? (
        <div className="desk-user-chart">
          <div className="desk-ring">
            <svg viewBox="0 0 120 120" aria-hidden="true">
              <circle cx="60" cy="60" r="52" stroke={users.registered ? "var(--desk-offline)" : "var(--line)"} />
              <circle cx="60" cy="60" r="52" stroke="var(--desk-good)" pathLength="100"
                strokeDasharray={fraction * 100 + " 100"} transform="rotate(-90 60 60)" />
            </svg>
            <strong style={{ fontSize: Math.min(21, 114 / number.format(users.registered).length) + "cqi" }}>
              {number.format(users.registered)}
            </strong>
          </div>
          <dl>
            {(["online", "offline"] as const).map(key => (
              <div key={key}>
                <dt>{t(key === "online" ? "deskOnline" : "deskOffline")}</dt>
                <dd>{number.format(users[key])}</dd>
                <dd>{users.registered ? percent.format(users[key] / users.registered) : "—"}</dd>
              </div>
            ))}
          </dl>
        </div>
      ) : <p className="desk-empty">{t(users === null ? "deskUnavailable" : "working")}</p>}
    </a>
  );
}

function RoleCard({ role, labels, reading, t, logLabel }: {
  logLabel: string;
  role: Role; labels: readonly [string, string]; reading?: Reading; t: Label;
}) {
  const Icon = roleIcons[role];
  const status = reading?.status ?? "unknown";
  const [StatusIcon, statusKey] = statuses[status];
  return (
    <article data-role={role} data-health={status} className="desk-panel desk-service">
      <header>
        <Icon size={21} aria-hidden="true" />
        <span><StatusIcon size={14} aria-hidden="true" />{t(statusKey)}</span>
      </header>
      <h3>{labels[0]}{role !== "gateway" && role !== "journal" && <a className="desk-log-link"
        href={"#admin-section-support-logs/" + role} aria-label={labels[0] + " · " + logLabel}>{logLabel}</a>}</h3>
      <p>{labels[1]}</p>
      <footer>
        <span>{reading && reading.stage !== "ok" ? t(stages[reading.stage]) : role}</span>
        <span title={t("deskLatency")}><Gauge size={14} aria-hidden="true" />{reading ? (reading.latencyMs || "<1") + " ms" : "—"}</span>
      </footer>
    </article>
  );
}

export default function AdminWorkbench({ t, locale, service, links, workbenchHref, showRegistrations }: Props) {
  const { snapshot, busy, refresh } = useMonitor(!showRegistrations);
  const chart = useRef<HTMLAnchorElement>(null);
  const returning = useRef(showRegistrations);
  useEffect(() => {
    if (returning.current) chart.current?.focus();
    returning.current = showRegistrations;
  }, [showRegistrations]);
  const [query, setQuery] = useState(service ?? "");
  const [alertsOnly, setAlertsOnly] = useState(false);
  if (showRegistrations) return <AdminRegistrations locale={locale} t={t} backHref={workbenchHref} />;
  const catalog = serviceCatalog[locale] ?? serviceCatalog.en;
  const matches = (text: string) => text.toLocaleLowerCase(locale).includes(query.trim().toLocaleLowerCase(locale));
  const shortcuts = links.filter(link => matches(link.label));
  const readings = new Map(snapshot?.services.map(row => [row.role, row]));
  const alerts = roles.filter(role => readings.get(role)?.status !== "healthy");
  const visible = (alertsOnly ? alerts : roles).filter(role => matches([role, ...catalog[role]].join(" ")));
  const stamp = snapshot && new Date(snapshot.checkedAt).toLocaleTimeString(locale, { hour12: false });
  return (
    <div className="admin-desk">
      <header className="desk-header">
        <h1 id="admin-section-title"><LayoutDashboard size={22} aria-hidden="true" />{t("workbench")}</h1>
        <div className="desk-actions">
          <span>{stamp ? t("deskUpdated") + " " + stamp : t(snapshot === null ? "deskUnavailable" : "working")}</span>
          <button type="button" onClick={refresh} disabled={busy} title={t("deskPolling")}>
            <RefreshCw size={15} aria-hidden="true" />{t("websiteContactRefresh")}
          </button>
        </div>
      </header>
      <div className="desk-overview">
        <RegistrationChart users={snapshot === null ? null : snapshot?.users} locale={locale} t={t}
          href={workbenchHref + "/registered"} ref={chart} />
        <section className="desk-panel desk-links">
          <header>
            <h2>{t("deskQuick")}</h2>
            <div className="desk-search">
              <Search size={17} aria-hidden="true" />
              <input type="search" aria-label={t("deskSearch")} placeholder={t("deskSearch")} value={query}
                onChange={event => setQuery(event.target.value)}
                onKeyDown={event => {
                  if (event.key === "Enter" && !event.nativeEvent.isComposing && shortcuts.length === 1) {
                    location.hash = shortcuts[0].href;
                  }
                }} />
              {query && <button type="button" aria-label={t("deskClear")} onClick={() => setQuery("")}><X size={16} /></button>}
            </div>
          </header>
          <nav aria-label={t("deskQuick")}>
            {shortcuts.map(({ href, label, Icon }) =>
              <a key={href} href={href}><Icon size={23} aria-hidden="true" />{label}</a>)}
            {!shortcuts.length && <p className="desk-empty">{t("deskNoMatch")}</p>}
          </nav>
        </section>
      </div>
      <section aria-labelledby="desk-health">
        <header className="desk-toolbar">
          <h2 id="desk-health"><Activity size={20} aria-hidden="true" />{t("deskMonitor")}</h2>
          <div role="group" aria-label={t("deskFilter")}>
            <button type="button" aria-pressed={!alertsOnly} onClick={() => setAlertsOnly(false)}>{t("deskAll")} {roles.length}</button>
            <button type="button" aria-pressed={alertsOnly} onClick={() => setAlertsOnly(true)}>
              {t("deskAlerts")} {snapshot ? alerts.length : "—"}
            </button>
          </div>
        </header>
        <div role="alert">
          {snapshot === null ? <p className="desk-alert">{t("deskUnavailable")}</p> :
            snapshot && alerts.length > 0 && <p className="desk-alert"><CircleAlert size={17} />
              {alerts.map(role => catalog[role][0] + " · " + t(stages[readings.get(role)!.stage])).join(" / ")}
            </p>}
        </div>
        <div className="desk-grid">
          {visible.map(role => <RoleCard logLabel={(supportLogLabels[locale] ?? supportLogLabels.en).logSearch} key={role} role={role} labels={catalog[role]} reading={readings.get(role)} t={t} />)}
        </div>
        {!visible.length && <p className="desk-empty">{t("deskNoMatch")}</p>}
      </section>
    </div>
  );
}
