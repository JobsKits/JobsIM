import { useEffect, useLayoutEffect, useRef, useState, type MouseEvent, type ReactNode } from "react";
import {
  ArrowLeft, Bell, Check, ChevronDown, ChevronRight, CircleHelp, Eclipse, Eye, Globe,
  HardDrive, LockKeyhole, Palette, Type, UserRound,
} from "lucide-react";
import { languageFlags, languages } from "./i18n";
import "./SettingsWorkspace.css";

const categories = [
  { page: "appearance", heading: "settingsAppearance", mobileHeading: "settingsBasic", icon: Palette },
  { page: "privacy", heading: "settingsPrivacy", mobileHeading: "settingsPrivacy", icon: LockKeyhole },
  { page: "account", heading: "settingsAccount", mobileHeading: "settingsAccount", icon: UserRound },
  { page: "storage", heading: "settingsStorage", mobileHeading: "settingsStorage", icon: HardDrive },
  { page: "connection", heading: "settingsConnection", mobileHeading: "settingsConnection", icon: CircleHelp },
] as const;

type Category = typeof categories[number]["page"];
const detailCategories = {
  language: "appearance", security: "account", password: "account", deletion: "account",
  data: "storage", export: "storage", migration: "storage", drafts: "storage", receipts: "storage",
} as const;
type Detail = keyof typeof detailCategories;
export type SettingsPage = "overview" | Category | Detail;
type Navigate = (page: SettingsPage | null) => void;

const narrowScreen = "(max-width: 700px), (max-width: 1000px) and (hover: none) and (pointer: coarse)";
const settingsPages = new Set<string>(["overview", ...categories.map(({ page }) => page), ...Object.keys(detailCategories)]);

function settingsURL(page: SettingsPage | null): string {
  const url = new URL(location.href);
  if (page) url.searchParams.set("settings", page);
  else url.searchParams.delete("settings");
  return url.pathname + url.search + url.hash;
}

function currentPage(): SettingsPage | null {
  if (location.pathname !== "/") return null;
  const page = new URLSearchParams(location.search).get("settings");
  return page && settingsPages.has(page) ? page as SettingsPage : null;
}

export function useSettingsNavigation() {
  const [page, setPage] = useState(currentPage);
  const [mobile, setMobile] = useState(() => matchMedia(narrowScreen).matches);
  useEffect(() => {
    const media = matchMedia(narrowScreen);
    const onResize = () => setMobile(media.matches);
    const onHistory = () => setPage(currentPage());
    media.addEventListener("change", onResize);
    window.addEventListener("popstate", onHistory);
    return () => {
      media.removeEventListener("change", onResize);
      window.removeEventListener("popstate", onHistory);
    };
  }, []);

  const navigate: Navigate = (next) => {
    const previous = currentPage();
    if (next !== previous) {
      history.pushState({ ...history.state, jobsimSettingsFrom: previous }, "", settingsURL(next));
      setPage(next);
    }
  };
  const back: Navigate = (fallback) => {
    const previous = history.state?.jobsimSettingsFrom;
    if (previous === fallback || (fallback === "appearance" && previous === "overview")) {
      history.back();
    } else {
      history.replaceState({ ...history.state, jobsimSettingsFrom: undefined }, "", settingsURL(fallback));
      setPage(fallback);
    }
  };
  return { page, mobile, navigate, back };
}

function follow(event: MouseEvent<HTMLAnchorElement>, page: SettingsPage, navigate: Navigate) {
  if (event.button || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
  event.preventDefault();
  navigate(page);
}

export function SettingsRow({ icon, label, value, page, navigate, href, onClick,
  disabled, arrow, danger }: {
  icon: ReactNode; label: string; value?: string; page?: SettingsPage; navigate?: Navigate;
  href?: string; onClick?: () => void; disabled?: boolean; arrow?: boolean; danger?: boolean;
}) {
  const className = "settings-row" + (danger ? " settings-row-danger" : "");
  const content = <>
    <span className="settings-row-icon" aria-hidden="true">{icon}</span>
    <span className="settings-row-label">{label}</span>
    {value && <span className="settings-row-value">{value}</span>}
    {(page || href || arrow) && <ChevronRight className="settings-row-chevron" size={17} aria-hidden="true" />}
  </>;
  if (page && navigate) return <a className={className} href={settingsURL(page)} onClick={event => follow(event, page, navigate)}>{content}</a>;
  if (href) return <a className={className} href={href} target="_blank" rel="noopener">{content}</a>;
  return <button className={className} type="button" onClick={onClick} disabled={disabled}>{content}</button>;
}

const themes = ["system", "light", "dark"];
const sizes = ["small", "normal", "large"] as const;
type FontControls = { value: string; busy: boolean; change: (size: string) => void; retry?: () => void; retryLabel: string; hint?: string };

type Props = {
  navigation: ReturnType<typeof useSettingsNavigation>;
  label: (key: string) => string;
  identity: ReactNode;
  theme: string;
  setTheme: (theme: string) => void;
  language: string;
  setLanguage: (language: string) => void;
  font: FontControls;
  notifications: boolean;
  notificationsBusy: boolean;
  toggleNotifications: () => void;
  previews: boolean;
  togglePreviews: () => void;
  privacy: ReactNode;
  account: ReactNode;
  data: ReactNode;
  connection: ReactNode;
  details: Record<Exclude<Detail, "language">, { title: string; content: ReactNode; rows?: boolean }>;
};

export default function SettingsWorkspace({ navigation, label: t, identity, theme, setTheme, language, setLanguage,
  font, notifications, notificationsBusy, toggleNotifications, previews, togglePreviews,
  privacy, account, data, connection, details }: Props) {
  const { page, mobile, navigate, back } = navigation;
  const [collapsed, setCollapsed] = useState<Partial<Record<Category, boolean>>>({});
  const content = useRef<HTMLDivElement>(null);
  const heading = useRef<HTMLHeadingElement>(null);
  const scrollPositions = useRef(new Map<SettingsPage | null, number>());
  const fontSheet = useRef<HTMLDialogElement>(null);
  const activeDetail = page && Object.hasOwn(detailCategories, page) ? page as Detail : null;
  const category = activeDetail ? detailCategories[activeDetail] : page && page !== "overview" ? page as Category : "appearance";
  const overview = mobile && page === "overview";
  const selectedCategory = categories.find(item => item.page === category) ?? categories[0];
  const detail = activeDetail && activeDetail !== "language" ? details[activeDetail] : null;
  const detailTitle = activeDetail === "language" ? t("settingsLanguage") : detail?.title;
  const title = overview ? t("settings") : detailTitle ?? t(mobile ? selectedCategory.mobileHeading : selectedCategory.heading);

  useLayoutEffect(() => {
    content.current?.scrollTo(0, scrollPositions.current.get(page) ?? 0);
    heading.current?.focus({ preventScroll: true });
  }, [page]);

  const parentPage = () => {
    if (activeDetail === "password" || activeDetail === "deletion") return "security";
    if (activeDetail && category === "storage" && activeDetail !== "data") return mobile ? "data" : "storage";
    if (activeDetail) return mobile ? "overview" : category;
    return mobile && !overview ? "overview" : null;
  };

  const languageValue = (code: string) => code === "system" ? t("system") : languages[code] ?? languages["zh-CN"];
  const languageList = <div className="settings-group-body settings-language-list">
    {["system", ...Object.keys(languages)].map(code => <button className="settings-row" key={code} type="button"
      aria-pressed={language === code} onClick={() => { setLanguage(code); back(parentPage()); }}>
      <span className="settings-row-icon" aria-hidden="true">{code === "system" ? <Globe size={19} /> : languageFlags[code]}</span>
      <span className="settings-row-label">{languageValue(code)}</span>
      {language === code && <Check className="settings-row-chevron" size={18} aria-hidden="true" />}
    </button>)}
  </div>;
  const rows: Record<Category, ReactNode> = {
    appearance: <>
      <SettingsRow icon={<Eclipse />} label={t("settingsTheme")} value={t(theme)}
        onClick={() => setTheme(themes[(themes.indexOf(theme) + 1) % themes.length])} />
      <SettingsRow icon={<Globe />} label={t("settingsLanguage")} value={languageValue(language)} page="language" navigate={navigate} />
      <SettingsRow icon={<Type />} label={t("font")} value={t(font.value)} arrow onClick={() => fontSheet.current?.showModal()} />
      <SettingsRow icon={<Bell />} label={t("notifications")} value={t(notifications ? "on" : "off")}
        disabled={notificationsBusy} onClick={toggleNotifications} />
      <SettingsRow icon={<Eye />} label={t("notificationPreview")} value={t(previews ? "on" : "off")} onClick={togglePreviews} />
    </>,
    privacy,
    account,
    storage: mobile ? <SettingsRow icon={<HardDrive />} label={t("settingsTools")} page="data" navigate={navigate} /> : data,
    connection,
  };

  return <div className="settings-workspace">
    <header className="settings-header">
      <button className="icon-button settings-back" type="button" aria-label={t("back")} onClick={() => back(parentPage())}>
        <ArrowLeft size={21} aria-hidden="true" />
      </button>
      <h2 ref={heading} tabIndex={-1}>{mobile ? title : t("settings")}</h2>
    </header>
    <div className="settings-content" tabIndex={0} role="region" aria-label={t("settings")} ref={content}
      onScroll={event => scrollPositions.current.set(page, event.currentTarget.scrollTop)}>
      <div className="settings-layout">
        {!mobile && <aside className="settings-sidebar">
          {identity}
          <nav className="settings-navigation" aria-label={t("settings")}>
            {categories.map(({ page: key, heading, icon: Icon }) => <a key={key} className="settings-category"
              aria-current={category === key ? "page" : undefined} href={settingsURL(key)} onClick={event => follow(event, key, navigate)}>
              <Icon size={19} aria-hidden="true" /><span>{t(heading)}</span>
            </a>)}
          </nav>
        </aside>}
        <div className="settings-main">
          {!mobile && <h3 className="settings-desktop-title">{title}</h3>}
          {activeDetail ? <section className={detail?.rows || activeDetail === "language" ? "settings-group" : "settings-detail"}>
            {activeDetail === "language" ? languageList : detail?.rows ? <div className="settings-group-body">{detail.content}</div> : detail?.content}
          </section> : (overview ? categories : [selectedCategory]).map(item => {
            const expanded = !overview || !collapsed[item.page];
            return <section className="settings-group" key={item.page}>
              {overview && <button type="button" className="settings-group-toggle" aria-expanded={expanded}
                aria-controls={`settings-group-${item.page}`} onClick={() => setCollapsed(previous => ({ ...previous, [item.page]: expanded }))}>
                {t(item.mobileHeading)}<ChevronDown size={16} aria-hidden="true" />
              </button>}
              <div className="settings-group-body" id={`settings-group-${item.page}`} hidden={!expanded}>{rows[item.page]}</div>
            </section>;
          })}
        </div>
      </div>
    </div>
    <dialog className="settings-font-sheet" aria-labelledby="settings-font-heading" ref={fontSheet}>
      <header>
        <h3 id="settings-font-heading">{t("font")}</h3>
        <button type="button" className="primary" onClick={() => fontSheet.current?.close()}>{t("settingsDone")}</button>
      </header>
      <div className="settings-font-options">
        {sizes.map(size => <button key={size} type="button" className="settings-row" disabled={font.busy}
          aria-pressed={font.value === size} onClick={() => { if (font.value !== size) font.change(size); }}>
          <span className="settings-row-label settings-font-sample" data-font={size}>{t(size)}</span>
          {font.value === size && <Check className="settings-row-chevron" size={18} aria-hidden="true" />}
        </button>)}
      </div>
      {font.hint && <p className="settings-group-feedback">{font.hint}</p>}
      {font.retry && <div className="settings-font-actions">
        <button type="button" className="secondary" disabled={font.busy} onClick={font.retry}>{font.retryLabel}</button>
      </div>}
    </dialog>
  </div>;
}
