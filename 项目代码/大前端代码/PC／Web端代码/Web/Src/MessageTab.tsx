// Created by Jobs on 2026年12月12日，星期六.
import { CheckCheck, MessageCircle } from "lucide-react";
import { useEffect, useRef, useState } from "react";
import { loadIntent, saveIntent } from "./storage";

export type UnreadSnapshot = Record<string, { count: number; ids: string[]; generation?: string }>;

export function outerUnread(current: UnreadSnapshot, dismissed: UnreadSnapshot) {
  return Object.entries(current).reduce((total, [id, row]) => {
    const prior = dismissed[id];
    if (!prior || prior.generation !== row.generation) return total + row.count;
    const previous = new Set(prior.ids);
    const fresh = row.ids.filter(message => !previous.has(message)).length;
    return total + Math.min(row.count, Math.max(fresh, row.count - prior.count));
  }, 0);
}

export function MessageTab({ namespace, snapshot, active, label, actionLabel, onSelect, onError }: {
  namespace: string; snapshot: UnreadSnapshot; active: boolean; label: string; actionLabel: string;
  onSelect(): void; onError(error: unknown): void;
}) {
  const [seen, setSeen] = useState<UnreadSnapshot>({});
  const [loaded, setLoaded] = useState(false);
  const [open, setOpen] = useState(false);
  const trigger = useRef<HTMLButtonElement>(null);
  const menu = useRef<HTMLButtonElement>(null);
  const container = useRef<HTMLDivElement>(null);
  const timer = useRef(0);
  const start = useRef<{x: number; y: number} | undefined>(undefined);
  const consumed = useRef(false);
  const mounted = useRef(true);
  const changed = useRef(false);
  const feedback = useRef<AudioContext | null>(null);
  const count = loaded ? outerUnread(snapshot, seen) : 0;
  const stop = () => { window.clearTimeout(timer.current); start.current = undefined; };

  useEffect(() => {
    mounted.current = true;
    if (namespace) void loadIntent<UnreadSnapshot>(namespace, "message-tab-dismissed").then(value => {
      if (mounted.current && !changed.current && value) setSeen(value);
    }).catch(error => { if (mounted.current) onError(error); })
      .finally(() => { if (mounted.current) setLoaded(true); });
    return () => {
      mounted.current = false;
      stop();
      void feedback.current?.close().catch(() => {});
      feedback.current = null;
    };
  }, [namespace]);
  useEffect(() => {
    if (!open) return;
    menu.current?.focus({ preventScroll: true });
    const outside = (e: PointerEvent) => {
      if (e.target instanceof Node && !container.current?.contains(e.target)) setOpen(false);
    };
    const escape = (e: KeyboardEvent) => {
      if (e.key === "Escape") { setOpen(false); trigger.current?.focus(); }
    };
    document.addEventListener("pointerdown", outside);
    document.addEventListener("keydown", escape);
    return () => {
      document.removeEventListener("pointerdown", outside);
      document.removeEventListener("keydown", escape);
    };
  }, [open]);
  function activateAudio() {
    try {
      const audio = feedback.current ?? new AudioContext();
      feedback.current = audio;
      if (audio.state === "suspended") void audio.resume().catch(() => {});
      return audio;
    } catch { return null; }
  }
  function show() {
    stop();
    if (open || consumed.current) return;
    consumed.current = true;
    setOpen(true);
    navigator.vibrate?.(20);
    try {
      const audio = activateAudio();
      if (!audio) return;
      const tone = audio.createOscillator(), gain = audio.createGain();
      tone.frequency.value = 660;
      gain.gain.setValueAtTime(0.045, audio.currentTime);
      gain.gain.exponentialRampToValueAtTime(0.001, audio.currentTime + 0.08);
      tone.connect(gain).connect(audio.destination);
      tone.onended = () => { tone.disconnect(); gain.disconnect(); };
      tone.start(); tone.stop(audio.currentTime + 0.08);
    } catch { /* Feedback availability depends on browser and device settings. */ }
  }
  return <div className="message-tab-wrap" ref={container}>
    <button type="button" className={"icon-button " + (active ? "active" : "")} ref={trigger}
      aria-label={label} aria-current={active ? "page" : undefined} aria-haspopup="menu" aria-expanded={open}
      aria-describedby={count ? "messages-tab-count" : undefined} title={label}
      onContextMenu={e => { e.preventDefault(); show(); }}
      onPointerDown={e => {
        if (!e.isPrimary) return;
        stop(); consumed.current = false;
        if (e.button !== 0) return;
        activateAudio();
        start.current = {x: e.clientX, y: e.clientY};
        timer.current = window.setTimeout(show, 520);
      }}
      onPointerMove={e => {
        if (start.current && Math.hypot(e.clientX - start.current.x, e.clientY - start.current.y) > 10) stop();
      }}
      onPointerUp={stop} onPointerCancel={stop} onPointerLeave={stop}
      onKeyDown={e => { if (e.key === "ContextMenu" || (e.shiftKey && e.key === "F10")) { e.preventDefault(); consumed.current = false; show(); } }}
      onClick={e => {
        if (consumed.current && e.detail) { consumed.current = false; return; }
        setOpen(false); onSelect();
      }}>
      <MessageCircle size={22} />{count > 0 && <span className="tab-count" id="messages-tab-count">{count}</span>}
    </button>
    {open && <div className="message-tab-menu" role="menu" aria-label={label}>
      <button type="button" role="menuitem" ref={menu} onClick={async () => {
        changed.current = true;
        try {
          await saveIntent(namespace, "message-tab-dismissed", snapshot);
          if (!mounted.current) return;
          setSeen(snapshot);
          setOpen(false);
          trigger.current?.focus({preventScroll:true});
        } catch (error) { if (mounted.current) onError(error); }
      }}><CheckCheck size={17} />{actionLabel}</button>
    </div>}
  </div>;
}
