// Created by Jobs on 2026年12月17日，星期四.
import { useLayoutEffect, useRef, type PointerEvent } from "react";

type Point = { x: number; y: number };
const labels: Record<string, string> = {
  zh: "切换大小画面", "zh-TW": "切換大小畫面", en: "Swap video views", ja: "映像を入れ替える",
  fr: "Permuter les vidéos", es: "Intercambiar vídeos", de: "Videos tauschen", ko: "영상 전환",
  ru: "Поменять видео местами", bo: "བརྙན་རིས་བརྗེ་བ།",
};

// Keep both video elements mounted. Position the hit area and its matching picture together.
export function CallVideoGestures({ locale, live, swap }: {
  locale: string;
  live: boolean;
  swap: () => void;
}) {
  const button = useRef<HTMLButtonElement>(null);
  const drag = useRef<{ id: number; start: Point; offset: Point } | undefined>(undefined);
  const position = useRef<Point | undefined>(undefined);
  const dragged = useRef(false);
  const label = labels[locale] ?? labels[locale.split("-")[0]] ?? labels.en;

  function place(point?: Point) {
    const target = button.current;
    const screen = target?.parentElement;
    if (!target || !screen) return;
    const area = screen.getBoundingClientRect();
    const rect = target.getBoundingClientRect();
    const controls = screen.querySelector(".call-controls")!.getBoundingClientRect();
    const identity = screen.querySelector(".call-identity")!.getBoundingClientRect();
    const style = getComputedStyle(screen);
    const left = parseFloat(style.paddingLeft);
    const right = Math.max(left, area.width - parseFloat(style.paddingRight) - rect.width);
    const top = parseFloat(style.paddingTop) + (live ? 0 : 38);
    const bottom = Math.max(top, controls.top - area.top - rect.height - 12);
    const x = Math.min(right, Math.max(left, point?.x ?? right));
    const minY = live && x < identity.right - area.left + 8 ? identity.bottom - area.top + 10 : top;
    const y = Math.min(bottom, Math.max(minY, point?.y ?? top));
    screen.style.setProperty("--preview-x", x + "px");
    screen.style.setProperty("--preview-y", y + "px");
    if (point) position.current = { x, y };
  }

  useLayoutEffect(() => {
    const target = button.current!;
    const screen = target.parentElement!;
    const resize = () => place(position.current);
    const observer = new ResizeObserver(resize);
    for (const node of [screen, target, screen.querySelector(".call-controls"), screen.querySelector(".call-identity")]) {
      if (node) observer.observe(node);
    }
    window.addEventListener("resize", resize);
    resize();
    return () => {
      observer.disconnect();
      window.removeEventListener("resize", resize);
      screen.style.removeProperty("--preview-x");
      screen.style.removeProperty("--preview-y");
    };
  }, [live]);

  function down(event: PointerEvent<HTMLButtonElement>) {
    if (!event.isPrimary || event.button !== 0) return;
    const target = event.currentTarget;
    target.setPointerCapture(event.pointerId);
    const bounds = target.getBoundingClientRect();
    drag.current = {
      id: event.pointerId, start: { x: event.clientX, y: event.clientY },
      offset: { x: event.clientX - bounds.left, y: event.clientY - bounds.top },
    };
    dragged.current = false;
  }

  function move(event: PointerEvent<HTMLButtonElement>) {
    const gesture = drag.current;
    if (!gesture || gesture.id !== event.pointerId) return;
    if (!dragged.current && Math.hypot(event.clientX - gesture.start.x, event.clientY - gesture.start.y) < 6) return;
    dragged.current = true;
    const area = event.currentTarget.parentElement!.getBoundingClientRect();
    place({ x: event.clientX - area.left - gesture.offset.x, y: event.clientY - area.top - gesture.offset.y });
  }

  return <>
    {live && <button className="call-main-hit" type="button" data-action="restore"
      aria-label={label} onClick={swap} tabIndex={-1} />}
    <button className="call-preview-hit" type="button" data-action="swap" aria-label={label}
      aria-disabled={!live} ref={button} onPointerDown={down} onPointerMove={move}
      onLostPointerCapture={() => { drag.current = undefined; }}
      onClick={event => {
        if (live && (!dragged.current || event.detail === 0)) swap();
        dragged.current = false;
      }} />
  </>;
}
