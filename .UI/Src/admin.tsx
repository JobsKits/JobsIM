import { useEffect, useState } from "react";
import { createRoot } from "react-dom/client";
import { X } from "lucide-react";
import "../../项目代码/大前端代码/PC／Web端代码/Web/Src/styles.css";
import { languages, translate } from "../../项目代码/大前端代码/PC／Web端代码/Web/Src/i18n";
import AdminWorkspace from "../../项目代码/大前端代码/PC／Web端代码/Web/Src/AdminWorkspace";
import AdminPanel from "../../项目代码/大前端代码/PC／Web端代码/Web/Src/AdminPanel";
import AdminWebsiteContact from "../../项目代码/大前端代码/PC／Web端代码/Web/Src/AdminWebsiteContact";
import { actor } from "./admin-api";
import "./admin.css";

const html = document.documentElement;
const localeOfPage = () => Object.hasOwn(languages, html.lang) ? html.lang : "zh-CN";
const noop = () => {};

function Preview() {
  const [locale, setLocale] = useState(localeOfPage);
  const [notice, setNotice] = useState("");
  useEffect(() => {
    const observer = new MutationObserver(() => setLocale(localeOfPage()));
    observer.observe(html, { attributes: true, attributeFilter: ["lang"] });
    return () => observer.disconnect();
  }, []);
  useEffect(() => {
    if (!notice) return;
    const timer = window.setTimeout(() => setNotice(""), 3500);
    return () => clearTimeout(timer);
  }, [notice]);
  const t = (key: string) => translate(locale, key);
  return <div className="app admin-entry">
    <AdminWorkspace preview t={t} locale={locale} language={locale} theme={html.dataset.theme || "light"}
      onLocale={noop} onTheme={noop} onSignIn={noop} onSignOut={noop}
      user={actor} booted blocked={false} reportsEnabled websiteContactEnabled>
      {section => section === "website-contact" ?
        <AdminWebsiteContact t={t} locale={locale} canWrite /> :
        <AdminPanel t={t} actorId={actor.id} workspaceSection={section} canWrite reportsEnabled
          requiresAdminOTP={false} onFeatures={noop} onNotice={setNotice} />}
    </AdminWorkspace>
    {notice && <div className="toast" role="status">
      <span>{notice}</span>
      <button aria-label={t("close")} onClick={() => setNotice("")}><X size={16} /></button>
    </div>}
  </div>;
}

createRoot(document.getElementById("admin-root")!).render(<Preview />);
