// Created by Jobs on 2026年12月12日，星期六.
import { useEffect, useRef, useState, type ReactNode } from "react";
import { ChevronDown, ChevronLeft, ChevronRight, ChevronUp } from "lucide-react";
import { api, apiBytes } from "./api";
import { authSnapshot, authSnapshotCurrent } from "./AuthSession";

interface AvatarHistoryItem {
  id: string;
  avatarURL: string;
  avatarThumbnailURL?: string;
  contentType: string;
}

const historyLabels: Record<string, [string, string, string]> = {
  "zh-CN": ["头像历史", "上一张头像", "下一张头像"],
  "zh-TW": ["頭像歷史", "上一張頭像", "下一張頭像"],
  en: ["Avatar history", "Previous avatar", "Next avatar"],
  ja: ["アバター履歴", "前のアバター", "次のアバター"],
  fr: ["Historique des avatars", "Avatar précédent", "Avatar suivant"],
  es: ["Historial de avatares", "Avatar anterior", "Avatar siguiente"],
  de: ["Avatarverlauf", "Vorheriger Avatar", "Nächster Avatar"],
  ru: ["История аватаров", "Предыдущий аватар", "Следующий аватар"],
  ko: ["프로필 사진 기록", "이전 사진", "다음 사진"],
  bo: ["མགོ་པར་གྱི་ལོ་རྒྱུས།", "སྔ་མ།", "རྗེས་མ།"],
};

const isAvatarPath = (value: string | undefined): value is string =>
  !!value && /^\/api\/avatars\/[A-Za-z0-9_-]+$/.test(value);

export function ProfileAvatarHistory({ children, enabled, locale, label }: {
  children: ReactNode; enabled: boolean; locale: string; label(key: string): string;
}) {
  const [expanded, setExpanded] = useState(false);
  const [items, setItems] = useState<AvatarHistoryItem[]>([]);
  const [index, setIndex] = useState(0);
  const [loading, setLoading] = useState(false);
  const [asset, setAsset] = useState<{ path: string; url: string; video: boolean }>();
  const [unavailablePath, setUnavailablePath] = useState("");
  const gesture = useRef<{ pointer: number; x: number; y: number } | undefined>(undefined);
  const consumed = useRef(false);
  const current = items[index];
  const path = current && (current.contentType.startsWith("video/") ? current.avatarURL : current.avatarThumbnailURL || current.avatarURL);
  const [title, previous, next] = historyLabels[locale] ?? historyLabels.en;

  useEffect(() => {
    if (!enabled || !expanded) return;
    const controller = new AbortController(), identity = authSnapshot();
    const active = () => !controller.signal.aborted && authSnapshotCurrent(identity);
    setLoading(true);
    void api<{ items: AvatarHistoryItem[] }>("/me/avatar/history", { signal: controller.signal })
      .then(value => {
        if (active()) setItems(value.items.filter(item => isAvatarPath(item.avatarURL)));
      })
      .catch(() => {
        if (active()) setItems([]);
      })
      .finally(() => {
        if (active()) setLoading(false);
      });
    return () => controller.abort();
  }, [enabled, expanded]);

  useEffect(() => {
    if (!enabled || !expanded || !isAvatarPath(path)) return;
    const controller = new AbortController(), identity = authSnapshot();
    let url = "";
    setUnavailablePath("");
    const clear = () => {
      if (authSnapshotCurrent(identity)) return;
      if (url) URL.revokeObjectURL(url);
      setAsset(undefined);
      setUnavailablePath(path);
    };
    window.addEventListener("jobsim-auth-required", clear);
    void apiBytes(path.slice(4), { signal: controller.signal }).then(blob => {
      if (controller.signal.aborted || !authSnapshotCurrent(identity)) return;
      if (!blob.type.startsWith("image/") && !blob.type.startsWith("video/")) {
        setUnavailablePath(path);
        return;
      }
      url = URL.createObjectURL(blob);
      setAsset({ path, url, video: blob.type.startsWith("video/") });
    }).catch(() => { if (!controller.signal.aborted) setUnavailablePath(path); });
    return () => {
      controller.abort();
      window.removeEventListener("jobsim-auth-required", clear);
      if (url) URL.revokeObjectURL(url);
    };
  }, [enabled, expanded, path]);

  useEffect(() => {
    if (!enabled || !expanded || items.length < 2 || items.some(item => item.contentType.startsWith("video/")) ||
      window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    const timer = window.setInterval(() => setIndex(value => (value + 1) % items.length), 5000);
    return () => window.clearInterval(timer);
  }, [enabled, expanded, items]);

  const toggle = (value: boolean) => {
    setExpanded(value);
    setIndex(0);
    setItems([]);
    setAsset(undefined);
  };
  const step = (delta: number) => {
    if (items.length > 1) setIndex(value => (value + delta + items.length) % items.length);
  };
  if (!enabled) return children;
  return <div className="profile-avatar-history" onPointerDown={event => {
    if (!event.isPrimary || event.button !== 0) return;
    consumed.current = false;
    gesture.current = { pointer: event.pointerId, x: event.clientX, y: event.clientY };
  }} onPointerCancel={() => { gesture.current = undefined; }} onPointerUp={event => {
    const start = gesture.current;
    gesture.current = undefined;
    if (!start || start.pointer !== event.pointerId) return;
    const x = event.clientX - start.x, y = event.clientY - start.y;
    if (Math.max(Math.abs(x), Math.abs(y)) < 26) return;
    consumed.current = true;
    if (Math.abs(y) > Math.abs(x)) {
      if (expanded && y < 0) toggle(false);
      if (!expanded && y > 0) toggle(true);
    } else if (expanded) step(x < 0 ? 1 : -1);
  }} onClickCapture={event => {
    if (!consumed.current || event.detail === 0) return;
    event.stopPropagation();
    consumed.current = false;
  }}>
    {children}
    <button className="avatar-history-toggle" type="button" aria-expanded={expanded}
      onClick={() => toggle(!expanded)}>
      {expanded ? <ChevronUp size={18} aria-hidden="true" /> : <ChevronDown size={18} aria-hidden="true" />}
      {title}
    </button>
    {expanded && <div className="avatar-history-window" aria-label={title} role="region">
      {asset && asset.path === path ? asset.video ?
        <video key={asset.url} src={asset.url} muted autoPlay playsInline loop aria-label={title} /> :
        <img src={asset.url} alt={title} draggable={false} /> :
        <span role="status">{label(path && unavailablePath === path ? "contentUnavailable" : loading || path ? "working" : "noResults")}</span>}
      {items.length > 1 && <div className="avatar-history-steps">
        <button type="button" aria-label={previous} onClick={() => step(-1)}><ChevronLeft /></button>
        <span>{index + 1} / {items.length}</span>
        <button type="button" aria-label={next} onClick={() => step(1)}><ChevronRight /></button>
      </div>}
    </div>}
  </div>;
}
