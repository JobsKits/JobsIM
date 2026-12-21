// Created by Jobs on 2026年12月12日，星期六.
import { ChevronDown, Star } from "lucide-react";
import { useEffect, useRef, useState, type ReactNode } from "react";
import type { User } from "./types";
import { loadIntent, saveIntent } from "./storage";

const labels: Record<string, [string, string, string, string]> = {
  "zh-CN": ["星标朋友", "设为星标朋友", "取消星标", "当前用户"],
  "zh-TW": ["星標朋友", "設為星標朋友", "取消星標", "目前使用者"],
  en: ["Starred friends", "Star contact", "Unstar contact", "Current user"],
  ja: ["スター付きの友だち", "スターを付ける", "スターを外す", "現在のユーザー"],
  fr: ["Contacts favoris", "Ajouter aux favoris", "Retirer des favoris", "Utilisateur actuel"],
  es: ["Contactos destacados", "Destacar contacto", "Quitar destacado", "Usuario actual"],
  de: ["Markierte Kontakte", "Kontakt markieren", "Markierung entfernen", "Aktueller Nutzer"],
  ru: ["Избранные контакты", "Добавить в избранное", "Удалить из избранного", "Текущий пользователь"],
  ko: ["즐겨찾기 친구", "즐겨찾기에 추가", "즐겨찾기 해제", "현재 사용자"],
  bo: ["སྐར་རྟགས་གྲོགས་པོ།", "སྐར་རྟགས་འགོད།", "སྐར་རྟགས་སུབ།", "ད་ལྟའི་སྤྱོད་མཁན།"],
};

function ContactRow({ contact, children, menuLabel, toggle, open }: {
  contact: User; children: ReactNode; menuLabel?: string; toggle(): void; open(): void;
}) {
  const [menu, setMenu] = useState(false);
  const container = useRef<HTMLDivElement>(null);
  const button = useRef<HTMLButtonElement>(null);
  const menuButton = useRef<HTMLButtonElement>(null);
  const timer = useRef(0);
  const pointer = useRef<{ x: number; y: number } | undefined>(undefined);
  const consumed = useRef(false);
  const stop = () => {
    window.clearTimeout(timer.current);
    pointer.current = undefined;
  };
  const show = () => {
    if (!menuLabel) return;
    consumed.current = true;
    stop();
    setMenu(true);
  };
  useEffect(() => () => window.clearTimeout(timer.current), []);
  useEffect(() => {
    if (!menu) return;
    menuButton.current?.focus({ preventScroll: true });
    const outside = (event: PointerEvent) => {
      if (event.target instanceof Node && !container.current?.contains(event.target)) setMenu(false);
    };
    document.addEventListener("pointerdown", outside);
    return () => document.removeEventListener("pointerdown", outside);
  }, [menu]);
  return <div className="contact-directory-row" ref={container}>
    <button type="button" className="contact-row" ref={button} data-contact-id={contact.id}
      aria-haspopup={menuLabel ? "menu" : undefined} aria-expanded={menuLabel ? menu : undefined}
      onPointerDown={event => {
        stop();
        consumed.current = false;
        if (menuLabel && event.isPrimary && event.button === 0) {
          pointer.current = { x: event.clientX, y: event.clientY };
          timer.current = window.setTimeout(show, 520);
        }
      }}
      onPointerUp={stop} onPointerCancel={stop} onPointerLeave={stop}
      onPointerMove={event => {
        if (pointer.current && Math.hypot(event.clientX - pointer.current.x, event.clientY - pointer.current.y) > 10) stop();
      }}
      onContextMenu={event => {
        if (!menuLabel) return;
        event.preventDefault();
        show();
      }}
      onKeyDown={event => {
        if (menuLabel && (event.key === "ContextMenu" || event.shiftKey && event.key === "F10")) {
          event.preventDefault();
          show();
        }
      }}
      onClick={event => {
        if (consumed.current && event.detail) {
          consumed.current = false;
          return;
        }
        setMenu(false);
        open();
      }}>{children}</button>
    {menu && <div className="contact-star-menu" role="menu" onKeyDown={event => {
      if (event.key === "Escape") {
        setMenu(false);
        button.current?.focus({ preventScroll: true });
      }
    }}>
      <button type="button" role="menuitem" ref={menuButton} onClick={() => { setMenu(false); toggle(); }}>
        <Star size={16} aria-hidden="true" />{menuLabel}
      </button>
    </div>}
  </div>;
}

export function ContactDirectoryRows({ scope, locale, contacts, filtered, self, showSelf, render, open, report }: {
  scope: string; locale: string; contacts: User[]; filtered: User[]; self?: User; showSelf: boolean;
  render(contact: User): ReactNode; open(contact: User): void; report(error: unknown): void;
}) {
  const [stars, setStars] = useState<string[]>([]);
  const [expanded, setExpanded] = useState(true);
  const [loaded, setLoaded] = useState(false);
  const saving = useRef(false);
  const current = useRef(true);
  const [sectionLabel, starLabel, unstarLabel, ownLabel] = labels[locale] ?? labels.en;
  useEffect(() => {
    current.current = true;
    void loadIntent<string[]>(scope, "contact-local-stars").then(value => {
      if (current.current && Array.isArray(value)) setStars(value.filter(id => typeof id === "string"));
    }).catch(error => { if (current.current) report(error); })
      .finally(() => { if (current.current) setLoaded(true); });
    return () => { current.current = false; };
  }, [scope]);
  async function toggle(id: string) {
    if (!loaded || saving.current || id === self?.id || !contacts.some(contact => contact.id === id)) return;
    const next = stars.includes(id) ? stars.filter(value => value !== id) : [...stars, id];
    saving.current = true;
    try {
      await saveIntent(scope, "contact-local-stars", next);
      if (current.current) setStars(next);
    } catch (error) {
      if (current.current) report(error);
    } finally {
      saving.current = false;
    }
  }
  const starred = filtered.filter(contact => contact.id !== self?.id && stars.includes(contact.id));
  const starCount = contacts.filter(contact => contact.id !== self?.id && stars.includes(contact.id)).length;
  const normal = filtered.filter(contact => contact.id !== self?.id && !stars.includes(contact.id));
  const row = (contact: User, localStar = false) =>
    <ContactRow key={contact.id} contact={contact} menuLabel={localStar ? unstarLabel : starLabel}
      toggle={() => { void toggle(contact.id); }} open={() => open(contact)}>
      {render(contact)}
    </ContactRow>;
  return <>
    <button type="button" className={"new-contact contact-stars-heading" + (starCount ? "" : " empty")}
      aria-expanded={expanded} onClick={() => setExpanded(value => !value)}>
      <Star size={19} fill={starCount ? "currentColor" : "none"} aria-hidden="true" />
      <span>{sectionLabel} ({starCount})</span>
      <ChevronDown size={16} aria-hidden="true" className={expanded ? "is-open" : ""} />
    </button>
    {expanded && starred.map(contact => row(contact, true))}
    {self && showSelf && <ContactRow key={self.id} contact={self} toggle={() => {}} open={() => open(self)}>
      {render(self)}<span className="contact-current-account">{ownLabel}</span>
    </ContactRow>}
    {normal.map(contact => row(contact))}
  </>;
}
