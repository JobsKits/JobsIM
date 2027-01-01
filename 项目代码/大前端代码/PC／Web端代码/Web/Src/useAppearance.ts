// Created by Jobs on 2026年12月27日，星期日.

import { useEffect, useLayoutEffect, useState, useSyncExternalStore } from "react";
import { browserLanguage, languages } from "./i18n";

export function pref<T>(key: string, fallback: T): T {
  try {
    return JSON.parse(localStorage.getItem(key) ?? "null") ?? fallback;
  } catch {
    return fallback;
  }
}

export function rememberPreference(key: string, value: string | boolean) {
  try {
    localStorage.setItem(key, JSON.stringify(value));
  } catch {
    // 受限浏览器仍可在当前页切换，不要求持久化成功。
  }
}

function readLanguage(fallback: string) {
  const value = pref<unknown>("jobsim.locale", fallback);
  return typeof value === "string" && (value === "system" || Object.hasOwn(languages, value)) ? value : fallback;
}

function readTheme(): string {
  const value = pref<unknown>("jobsim.theme", "system");
  return value === "light" || value === "dark" ? value : "system";
}

function subscribeLanguage(update: () => void) {
  window.addEventListener("languagechange", update);
  return () => window.removeEventListener("languagechange", update);
}

export function useAppearance(standalone = false) {
  const fallback = standalone ? "system" : "zh-CN";
  const [language, setLanguage] = useState(() => readLanguage(fallback));
  const [theme, setTheme] = useState(readTheme);
  const systemLanguage = useSyncExternalStore(subscribeLanguage, browserLanguage);
  const locale = language === "system" ? systemLanguage : language;

  useLayoutEffect(() => {
    document.documentElement.lang = locale;
  }, [locale]);

  useLayoutEffect(() => {
    const media = matchMedia("(prefers-color-scheme: dark)");
    const apply = () => {
      document.documentElement.dataset.theme = theme === "system" ? (media.matches ? "dark" : "light") : theme;
    };
    apply();
    if (theme !== "system") return;
    media.addEventListener("change", apply);
    return () => media.removeEventListener("change", apply);
  }, [theme]);

  useEffect(() => {
    if (!standalone) rememberPreference("jobsim.locale", language);
  }, [standalone, language]);

  useEffect(() => {
    if (!standalone) rememberPreference("jobsim.theme", theme);
  }, [standalone, theme]);

  useEffect(() => {
    if (!standalone) return;
    // 独立找回和客服页跟随设置页，不把默认浏览器语言写回账号入口。
    const refresh = (event: StorageEvent) => {
      if (event.key === null || event.key === "jobsim.locale") setLanguage(readLanguage(fallback));
      if (event.key === null || event.key === "jobsim.theme") setTheme(readTheme());
    };
    window.addEventListener("storage", refresh);
    return () => window.removeEventListener("storage", refresh);
  }, [standalone, fallback]);

  return { language, locale, theme, setLanguage, setTheme };
}
