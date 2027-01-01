// Created by Jobs on 2026年12月19日，星期六.

import { useEffect, useRef, useState } from "react";
import { ArrowDown, ArrowLeft, ChevronLeft, ChevronRight, CircleAlert, RefreshCw, Search, Users, X } from "lucide-react";
import { api } from "./api";

type Registration = {
  id: string;
  username: string;
  displayName: string;
  registeredAt: string;
  online: boolean;
};
type Results = { total: number; items: Registration[] };
type Query = { term: string; page: number; debounce?: boolean };
const limit = 20;

function validPage(result: Results, page: number) {
  return result && Number.isSafeInteger(result.total) && result.total >= 0 && Array.isArray(result.items)
    && result.items.length === Math.min(limit, Math.max(0, result.total - (page - 1) * limit))
    && result.items.every(item => item && typeof item.id === "string" && item.id
      && typeof item.username === "string" && item.username && typeof item.displayName === "string"
      && typeof item.online === "boolean" && typeof item.registeredAt === "string"
      && Number.isFinite(Date.parse(item.registeredAt)));
}

export default function AdminRegistrations({ t, locale, backHref }: {
  t: (key: string) => string; locale: string; backHref: string;
}) {
  const title = useRef<HTMLHeadingElement>(null);
  const search = useRef<HTMLInputElement>(null);
  const [query, setQuery] = useState<Query>({ term: "", page: 1 });
  const [composing, setComposing] = useState(false);
  const [visible, setVisible] = useState(!document.hidden);
  const [result, setResult] = useState<Results | null>();
  const { term, page } = query;
  const keyword = term.trim();

  function load(next: Query) {
    setResult(undefined);
    setQuery(next);
  }
  function clear() {
    load({ term: "", page: 1 });
    search.current?.focus();
  }
  function move(next: number) {
    load({ term, page: next });
    title.current?.focus();
  }

  useEffect(() => {
    title.current?.focus();
    const visibility = () => {
      setVisible(!document.hidden);
      if (document.hidden) setResult(undefined);
    };
    document.addEventListener("visibilitychange", visibility);
    return () => document.removeEventListener("visibilitychange", visibility);
  }, []);

  useEffect(() => {
    if (!visible || composing) return;
    const controller = new AbortController();
    const { signal } = controller;
    const read = async () => {
      const params = new URLSearchParams({ q: keyword, page: String(page), limit: String(limit) });
      try {
        const value = await api<Results>("/admin/users/registered?" + params,
          { signal, cache: "no-store", redirect: "error" });
        if (signal.aborted || document.hidden) return;
        if (!validPage(value, page)) {
          setResult(null);
          return;
        }
        // 查询期间账号可能已注销，回到最后一个仍存在的页。
        const last = Math.max(1, Math.ceil(value.total / limit));
        if (page > last) setQuery({ term, page: last });
        else setResult(value);
      } catch {
        if (!signal.aborted && !document.hidden) setResult(null);
      }
    };
    const timer = window.setTimeout(read, query.debounce && keyword ? 250 : 0);
    return () => {
      clearTimeout(timer);
      controller.abort();
    };
  }, [query, keyword, term, page, composing, visible]);

  const number = new Intl.NumberFormat(locale);
  const date = new Intl.DateTimeFormat(locale, { dateStyle: "medium", timeStyle: "medium" });
  const pages = result ? Math.ceil(result.total / limit) : 0;
  const message = result === undefined ? "working" : result === null ? "deskUnavailable"
    : keyword ? "deskNoMatch" : "deskNoRegistrations";
  return (
    <div className="admin-desk desk-registrations">
      <header className="desk-header">
        <div className="registration-title">
          <a href={backHref}><ArrowLeft size={17} aria-hidden="true" />{t("workbench")}</a>
          <h1 ref={title} tabIndex={-1} id="admin-section-title">{t("deskRegistrations")}</h1>
        </div>
        <div className="desk-actions">
          <button type="button" onClick={() => load({ term, page })} disabled={result === undefined}>
            <RefreshCw size={15} aria-hidden="true" />{t("websiteContactRefresh")}
          </button>
        </div>
      </header>
      <div className="desk-panel registration-panel">
        <header>
          <form className="desk-search" role="search" onSubmit={event => {
            event.preventDefault();
            if (!composing) load({ term, page: 1 });
          }}>
            <Search size={17} aria-hidden="true" />
            <input ref={search} type="search" autoComplete="off" maxLength={64} spellCheck={false}
              aria-label={t("deskRegistrationSearch")} placeholder={t("deskRegistrationSearch")}
              value={term} onChange={event => load({ term: event.target.value, page: 1, debounce: true })}
              onCompositionStart={() => setComposing(true)} onCompositionEnd={() => setComposing(false)} />
            {term && <button type="button" aria-label={t("deskClear")} onClick={clear}><X size={16} /></button>}
          </form>
          <span role="status">{result && t("deskTotal").replace("{count}", number.format(result.total))}</span>
        </header>
        {result?.items.length ? (
          <table aria-labelledby="admin-section-title">
            <thead>
              <tr>
                <th scope="col">{t("deskNickname")}</th>
                <th scope="col">{t("username")}</th>
                <th scope="col">{t("deskUserId")}</th>
                <th scope="col" aria-sort="descending">{t("deskRegisteredAt")} <ArrowDown size={14} aria-hidden="true" /></th>
                <th scope="col">{t("deskPresence")}</th>
              </tr>
            </thead>
            <tbody>
              {result.items.map(user => (
                <tr key={user.id}>
                  <th scope="row"><bdi>{user.displayName || "—"}</bdi></th>
                  <td><bdi>@{user.username}</bdi></td>
                  <td className="registration-id"><span aria-hidden="true">{t("deskUserId")}</span>{user.id}</td>
                  <td><span aria-hidden="true">{t("deskRegisteredAt")}</span>
                    <time dateTime={user.registeredAt}>{date.format(new Date(user.registeredAt))}</time>
                  </td>
                  <td><strong data-online={user.online}>{t(user.online ? "deskOnline" : "deskOffline")}</strong></td>
                </tr>
              ))}
            </tbody>
          </table>
        ) : (
          <div className="desk-actions registration-message" role={result === null ? "alert" : "status"}>
            {result === null ? <CircleAlert size={24} aria-hidden="true" /> : <Users size={24} aria-hidden="true" />}
            <p>{t(message)}</p>
            {result !== undefined && (result && keyword
              ? <button type="button" onClick={clear}>{t("deskClear")}</button>
              : <button type="button" onClick={() => load({ term, page })}>{t(result ? "reload" : "retry")}</button>)}
          </div>
        )}
        {pages > 1 && (
          <footer className="desk-actions registration-pages">
            <button type="button" disabled={page === 1} onClick={() => move(page - 1)}>
              <ChevronLeft size={16} aria-hidden="true" />{t("deskPrevious")}
            </button>
            <span>{number.format(page)} / {number.format(pages)}</span>
            <button type="button" disabled={page === pages} onClick={() => move(page + 1)}>
              {t("deskNext")}<ChevronRight size={16} aria-hidden="true" />
            </button>
          </footer>
        )}
      </div>
    </div>
  );
}
