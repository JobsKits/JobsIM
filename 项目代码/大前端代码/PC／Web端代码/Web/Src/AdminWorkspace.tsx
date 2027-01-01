// Created by Jobs on 2026年12月7日，星期一.

import { createContext, useEffect, useRef, useState, type ReactNode } from "react";
import { ChevronDown, ChevronRight, Flag, Globe, Image, LayoutDashboard, Logs, LogOut, MessagesSquare, Monitor, PanelLeftClose, PanelLeftOpen, SlidersHorizontal, Users } from "lucide-react";
import { languageFlags, languages } from "./i18n";
import AdminWorkbench from "./AdminWorkbench";
import SupportLogs, { useSupportLogAccess } from "./SupportLogs";
import { supportLogLabels } from "./SupportLogLabels";
import "./AdminWorkspace.css";

const navigation = [
  { label: "admin", items: [
    { id: "workbench", label: "workbench", Icon: LayoutDashboard },
    { id: "accounts", label: "accountState", Icon: Users },
    { id: "reports", label: "reports", Icon: Flag },
    { id: "website-contact", label: "websiteContact", Icon: MessagesSquare },
  ] },
  { label: "settings", items: [
    { id: "capabilities", label: "capabilities", Icon: SlidersHorizontal },
    { id: "launch-image", label: "splashTitle", Icon: Image },
    { id: "support-logs", label: "supportLogs", Icon: Logs },
  ] },
] as const;
const pages = navigation.flatMap(group => [...group.items]);
export type AdminSection = typeof pages[number]["id"];
export const RetainMembership = createContext<(actor?: string) => void>(() => {});

const sectionHash = "#admin-section-";
const workbenchHref = sectionHash + "workbench";
// 两个入口只传服务标识。账号、查询条件与排查码不进入地址栏。
const requestedService = () => location.hash.match(/^#admin-section-(?:workbench|support-logs)\/(identity|directory|message|conversation|media|control|governance|sync)$/)?.[1] ?? "";
const currentSection = (): AdminSection | "registered" => location.hash === workbenchHref + "/registered" ? "registered"
  : requestedService() && location.hash.startsWith(sectionHash + "support-logs/") ? "support-logs"
  : pages.find(({ id }) => location.hash === sectionHash + id)?.id ?? "workbench";

export default function AdminWorkspace({
  t, locale, language, onLocale, theme, onTheme, reportsEnabled, websiteContactEnabled, booted, user, blocked, onSignIn, onSignOut, children, preview,
}: {
  t: (key: string) => string;
  locale: string;
  language: string;
  onLocale: (locale: string) => void;
  theme: string;
  onTheme: (theme: string) => void;
  reportsEnabled: boolean;
  websiteContactEnabled: boolean;
  booted: boolean;
  preview?: boolean;
  user?: { id: string; username: string; admin?: boolean };
  blocked: boolean;
  onSignIn: () => void;
  onSignOut: () => void;
  children: (section: AdminSection) => ReactNode;
}) {
  const [service, setService] = useState(requestedService);
  const [requested, setRequested] = useState(currentSection);
  const [editingAs, setEditingAs] = useState<string>();
  const [collapsed, setCollapsed] = useState(false);
  const main = useRef<HTMLElement>(null);
  const supportOnly = !!user && !user.admin;
  const { access, retry, revoke } = useSupportLogAccess(
    booted && user && (supportOnly || requested === "support-logs")
      ? (supportOnly ? "support:" : "admin:") + user.id : undefined,
  );
  const logs = supportLogLabels[locale] ?? supportLogLabels.en;
  const sectionLabel = (label: string) => label === "supportLogs" ? logs.title : t(label);
  const sectionAvailable = (id: AdminSection) =>
    id === "support-logs" ? !!user?.admin || !!access?.views :
    !supportOnly && (id !== "reports" || reportsEnabled) &&
    (id !== "website-contact" || (websiteContactEnabled && user?.admin === true));
  const selected = supportOnly ? "support-logs" : requested !== "registered" && sectionAvailable(requested) ? requested : "workbench";
  const standalone = selected === "support-logs" || selected === "workbench" || selected === "website-contact";
  const page = pages.find(({ id }) => id === selected) ?? pages[0];

  const heading = supportOnly && !access?.views ? t("admin") : sectionLabel(page.label);

  useEffect(() => {
    const readSection = () => {
      if (!location.hash || location.hash.startsWith(sectionHash)) {
        setRequested(currentSection());
        setService(requestedService());
      }
    };
    window.addEventListener("hashchange", readSection);
    return () => window.removeEventListener("hashchange", readSection);
  }, []);

  return (
    <div className="admin-entry-content" inert={blocked}>
      <a className="skip-link" href="#admin-workspace-content" onClick={event => {
        if (!main.current) return;
        event.preventDefault();
        main.current.focus();
      }}>{user?.admin && requested === "registered" ? t("deskRegistrations") : heading}</a>
      <header className="admin-entry-header">
        <div className="admin-entry-identity">
          <a href="/" className="admin-entry-brand"><img src="/Logo.svg" alt="" width="36" height="36" />JobsIM</a>
          <span className="admin-entry-title">{t("admin")}</span>
        </div>
        <div className="admin-entry-tools">
          <label className="admin-entry-preference">
            <Monitor size={16} aria-hidden="true" />
            <select aria-label={t("theme")} value={theme} onChange={event => onTheme(event.target.value)}>
              {["light", "dark", "system"].map(name => <option key={name} value={name}>{t(name)}</option>)}
            </select>
            <ChevronDown size={13} aria-hidden="true" />
          </label>
          <label className="admin-entry-preference">
            <Globe size={16} aria-hidden="true" />
            <select aria-label={t("language")} value={language} onChange={event => onLocale(event.target.value)}>
              <option value="system">{t("system")}</option>
              {Object.entries(languages).map(([code, name]) => <option key={code} value={code}>{languageFlags[code]} {name}</option>)}
            </select>
            <ChevronDown size={13} aria-hidden="true" />
          </label>
          {user && (
            <button className="admin-entry-logout" type="button" aria-label={t("logout")} title={t("logout")} onClick={onSignOut}>
              <LogOut size={17} aria-hidden="true" />
            </button>
          )}
        </div>
      </header>
      <div className="admin-workspace" data-collapsed={collapsed}>
        <aside className="admin-sidebar">
          <nav id="admin-menu" aria-label={t("admin")}>
            {navigation.filter(group => group.items.some(({ id }) => sectionAvailable(id))).map(group => (
              <div className="admin-nav-group" key={group.label}>
                <h2>{t(group.label)}</h2>
                <ul>
                  {group.items.filter(({ id }) => sectionAvailable(id)).map(({ id, label, Icon }) => (
                    <li key={id}>
                      <a
                        href={sectionHash + id}
                        aria-label={sectionLabel(label)}
                        title={collapsed ? sectionLabel(label) : undefined}
                        aria-current={selected === id ? "page" : undefined}
                        onClick={event => {
                          if (booted && !user && !event.metaKey && !event.ctrlKey && !event.shiftKey && !event.altKey) onSignIn();
                        }}
                      >
                        <Icon size={18} aria-hidden="true" />
                        <span>{sectionLabel(label)}</span>
                        <ChevronRight className="admin-nav-arrow" size={14} aria-hidden="true" />
                      </a>
                    </li>
                  ))}
                </ul>
              </div>
            ))}
          </nav>
          <button className="admin-menu-toggle" type="button" aria-controls="admin-menu" aria-expanded={!collapsed}
            aria-label={t(collapsed ? "expandMenu" : "collapseMenu")} title={t(collapsed ? "expandMenu" : "collapseMenu")}
            onClick={() => setCollapsed(value => !value)}>
            {collapsed ? <PanelLeftOpen size={18} /> : <PanelLeftClose size={18} />}
            <span>{t(collapsed ? "expandMenu" : "collapseMenu")}</span>
          </button>
          {user && <div className="admin-sidebar-account">
            <span className="admin-account-avatar" aria-hidden="true">{user.username.slice(0, 1).toUpperCase()}</span>
            <span>@{user.username}</span>
          </div>}
        </aside>
        <main ref={main} className="admin-workspace-main" id="admin-workspace-content" tabIndex={-1} aria-labelledby="admin-section-title">
          {user?.admin && selected === "workbench" ? (
            <AdminWorkbench key={user.id + service} service={service} t={t} locale={locale}
              workbenchHref={workbenchHref} showRegistrations={requested === "registered"}
              links={pages.filter(({ id }) => id !== "workbench" && sectionAvailable(id))
                .map(({ id, label, Icon }) => ({ href: sectionHash + id, label: sectionLabel(label), Icon }))} />
          ) : (
            <>
              <header className="admin-module-header">
                <span className="admin-module-icon"><page.Icon size={23} aria-hidden="true" /></span>
                <h1 id="admin-section-title">{heading}</h1>
              </header>
              {selected === "support-logs" ? (
                access?.views?.length ? (
                  <SupportLogs key={access.actor + service} service={user?.admin ? service : ""} locale={locale} views={access.views} revoke={revoke}
                    advanced={access.advanced} actor={access.actor} admin={user?.admin === true} preview={preview} />
                ) : (
                  <section className="admin-entry-auth">
                    <p role="status">{!access ? logs.loading : !access.error ? logs.unconfigured
                      : access.error === "denied" && supportOnly ? t("adminEntryDenied") : logs[access.error]}</p>
                    {access && <button type="button" className="primary" onClick={retry}>{logs.retry}</button>}
                  </section>
                )
              ) : user?.admin ? (selected === "website-contact" && children(selected)) : (
                <section className="admin-entry-auth">
                  {booted ? user ? (
                    <p role="status">{t("adminEntryDenied")}</p>
                  ) : (
                    <button className="primary" type="button" onClick={onSignIn}>{t("signIn")}</button>
                  ) : <p role="status">{t("working")}</p>}
                </section>
              )}
            </>
          )}
          {/* 独立页面通常卸载管理面板。会员编辑期间保留同一管理员的草稿和待核对原单。 */}
          {user?.admin && (!standalone || editingAs === user.id) && (
            <RetainMembership.Provider key={"panel-" + user.id} value={setEditingAs}>
              <div hidden={standalone}>{children(standalone ? "capabilities" : selected)}</div>
            </RetainMembership.Provider>
          )}
        </main>
      </div>
    </div>
  );
}
