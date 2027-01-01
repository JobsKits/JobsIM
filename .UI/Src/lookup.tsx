import { useLayoutEffect, useRef, useState, useSyncExternalStore } from "react";
import { createRoot } from "react-dom/client";
import { Bookmark, ChevronLeft, Search, X } from "lucide-react";
import "../../项目代码/大前端代码/PC／Web端代码/Web/Src/styles.css";
import { languages, translate } from "../../项目代码/大前端代码/PC／Web端代码/Web/Src/i18n";
import MessageLookup from "../../项目代码/大前端代码/PC／Web端代码/Web/Src/MessageLookup";
import type { Message } from "../../项目代码/大前端代码/PC／Web端代码/Web/Src/types";
import { history, body } from "./lookup-api";
import { membership, subscribe } from "./lookup-edition";
import "./lookup.css";

const html = document.documentElement;
const localeOfPage = () => Object.hasOwn(languages, html.lang) ? html.lang : "zh-CN";
const firstFavorite = history.filter(item => item.favorite).at(-1)!;

function Preview() {
  const [locale, setLocale] = useState(localeOfPage);
  const [selected, setSelected] = useState(firstFavorite);
  const [threadOpen, setThreadOpen] = useState(false);
  const [filter, setFilter] = useState("");
  const [error, setError] = useState(false);
  const search = useRef<HTMLDialogElement>(null);
  const selectedRow = useRef<HTMLElement>(null);
  const policy = useSyncExternalStore(subscribe, membership);
  const t = (key: string) => translate(locale, key);
  const format = new Intl.DateTimeFormat(locale, { dateStyle: "medium", timeStyle: "short" });
  const day = new Intl.DateTimeFormat(locale, { dateStyle: "full" });
  const time = new Intl.DateTimeFormat(locale, { timeStyle: "short" });
  useLayoutEffect(() => {
    const observer = new MutationObserver(() => setLocale(localeOfPage()));
    observer.observe(html, { attributes: true, attributeFilter: ["lang"] });
    setLocale(localeOfPage());
    return () => observer.disconnect();
  }, []);
  useLayoutEffect(() => {
    selectedRow.current?.scrollIntoView({ block: "center" });
  }, [selected, threadOpen, locale]);

  const lookup = (kind: "search" | "favorites") => policy?.[kind] === 0 ?
    <div className="empty" role="status">{t(kind)} · {t("off")}</div> :
    <MessageLookup
      kind={kind}
      {...(policy ? { membershipLocale: locale } : {})}
      cached={kind === "search" ? history.map(item => ({
        ...item, text: [item.text, item.senderId, body(item, locale)].join(" · "),
      })) : []}
      filter={kind === "favorites" ? filter : ""}
      t={t}
      text={item => kind === "search" ? item.text : item.text + " · " + body(item, locale)}
      date={value => format.format(new Date(value))}
      onError={() => setError(true)}
      onChoose={async item => {
        search.current?.close();
        setSelected(history[Number(item.sequence) - 1]);
        setThreadOpen(true);
        setError(false);
      }}
    />;

  function openSearch() {
    search.current?.showModal();
    search.current?.querySelector("input")?.focus();
  }
  const start = Math.floor((Number(selected.sequence) - 1) / 10) * 10;
  return <div className={"app" + (threadOpen ? " thread-open" : "")}>
    <aside className="sidebar">
      <div className="sidebar-heading">
        <h1>JobsIM</h1>
        <button className="secondary lookup-open" onClick={openSearch} aria-haspopup="dialog">
          <Search size={16} />{t("search")}
        </button>
      </div>
      {policy?.favorites !== 0 && <label className="search">
        <Bookmark size={16} />
        <input type="search" value={filter} onChange={event => setFilter(event.target.value)}
          aria-label={t("favorites")} placeholder="IM-197" />
      </label>}
      {lookup("favorites")}
      {error && <p role="alert">{t("deskUnavailable")}</p>}
    </aside>
    <section className="workspace">
      <div className="thread-header">
        <button className="icon-button mobile-back" onClick={() => setThreadOpen(false)} aria-label={t("back")}>
          <ChevronLeft />
        </button>
        <span className="avatar">L</span>
        <div className="thread-title">
          <h2>Lin</h2>
          <span>{day.format(new Date(selected.createdAt))}</span>
        </div>
        <div className="header-actions">
          <button className="icon-button" onClick={openSearch} aria-haspopup="dialog" aria-label={t("search")}>
            <Search size={19} />
          </button>
        </div>
      </div>
      <div className="thread-body">
        {history.slice(start, start + 10).map(item => {
          const own = item.senderId === "Alex";
          const current = item.id === selected.id;
          return <article key={item.id} className={own ? "message own" : "message"}
            aria-current={current} ref={current ? selectedRow : undefined}>
            {!own && <span className="avatar">L</span>}
            <div className="message-content">
              <div className="bubble"><p>{body(item, locale)}</p></div>
              <div className="message-meta">
                {item.favorite && policy?.favorites !== 0 && <Bookmark size={13} aria-label={t("favorites")} />}
                {item.senderId} · {time.format(new Date(item.createdAt))} · {item.text}
              </div>
            </div>
          </article>;
        })}
      </div>
    </section>
    <dialog className="modal" ref={search} aria-labelledby="lookup-title">
      <button className="icon-button" aria-label={t("close")} onClick={() => search.current?.close()}><X size={18} /></button>
      <h2 id="lookup-title">{t("search")}</h2>
      {lookup("search")}
    </dialog>
  </div>;
}

createRoot(document.getElementById("lookup-root")!).render(<Preview />);
