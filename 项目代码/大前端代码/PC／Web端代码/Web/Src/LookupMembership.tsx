// Created by Jobs on 2026年12月23日，星期三.
import { useEffect, useState } from "react";
import { api } from "./api";

type Status = {
  name: string;
  level: number;
  search: number;
  favorites: number;
};

type PageKind = "search" | "favorites";

const labels: Record<string, [string, string]> = {
  "zh-CN": ["免费等级", "每页条数"],
  "zh-TW": ["免費等級", "每頁筆數"],
  bo: ["རིན་མེད་རིམ་པ།", "ཤོག་ངོས་རེའི་གྲངས།"],
  en: ["Free level", "Items per page"],
  ja: ["無料レベル", "1ページの件数"],
  fr: ["Niveau gratuit", "Éléments par page"],
  es: ["Nivel gratuito", "Elementos por página"],
  de: ["Kostenlose Stufe", "Einträge pro Seite"],
  ru: ["Бесплатный уровень", "Записей на странице"],
  ko: ["무료 등급", "페이지당 항목 수"],
};

export function useLookupMembership(kind: PageKind, locale?: string) {
  const [status, setStatus] = useState<Status>();
  const [size, setSize] = useState(50);
  const enabled = !!locale;
  useEffect(() => {
    if (!enabled) {
      setStatus(undefined);
      setSize(50);
      return;
    }
    let disposed = false;
    let loading = false;
    const refresh = async () => {
      if (loading || document.hidden) return;
      loading = true;
      try {
        const next = await api<Status>("/me/membership", { cache: "no-store" }, 5000);
        if (disposed) return;
        const valid =
          typeof next.name === "string" &&
          Number.isInteger(next.level) && next.level >= 0 && next.level <= 100 &&
          Number.isInteger(next[kind]) && next[kind] >= 100 && next[kind] <= 200;
        setStatus(valid ? next : undefined);
        setSize(last => valid && (last === next[kind] || last <= 100) ? last : 50);
      } catch {
        // The extension never gates the original search or favorites request.
        if (!disposed) {
          setStatus(undefined);
          setSize(50);
        }
      } finally {
        loading = false;
      }
    };
    void refresh();
    const timer = setInterval(refresh, 50000);
    document.addEventListener("visibilitychange", refresh);
    return () => {
      disposed = true;
      clearInterval(timer);
      document.removeEventListener("visibilitychange", refresh);
    };
  }, [enabled, kind]);

  const [tier, perPage] = labels[locale ?? "en"] ?? labels.en;
  const limit = enabled && status ? size : 50;
  const reset = () => {
    setStatus(undefined);
    setSize(50);
  };
  const control = (busy: boolean, reload: (value: number) => void) =>
    enabled && status ? (
      <div className="lookup-membership">
        <span>{tier} {status.level}{status.name !== String(status.level) && <> · <bdi>{status.name}</bdi></>}</span>
        <label>
          {perPage}
          <select
            value={limit}
            disabled={busy}
            onChange={event => {
              const value = Number(event.currentTarget.value);
              setSize(value);
              reload(value);
            }}
          >
            <option>50</option>
            <option>100</option>
            {status[kind] > 100 && <option>{status[kind]}</option>}
          </select>
        </label>
      </div>
    ) : null;
  return { limit, reset, control };
}
