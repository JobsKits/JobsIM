// Created by Jobs on 2026年12月12日，星期六.
import { useEffect, useState } from "react";

export type MentionToken = { start: number; end: number; query: string };

const labels: Record<string, readonly [string, string]> = {
  "zh-CN": ["位置", "重新发送"], "zh-TW": ["位置", "重新傳送"],
  en: ["Location", "Resend"], ja: ["位置情報", "再送信"],
  fr: ["Position", "Renvoyer"], es: ["Ubicación", "Reenviar"],
  de: ["Standort", "Erneut senden"], ru: ["Местоположение", "Отправить снова"],
  ko: ["위치", "다시 보내기"], bo: ["གནས་ཡུལ།", "བསྐྱར་དུ་གཏོང་བ།"],
};

export function chatFeedbackLabel(locale: string, key: "location" | "resend"): string {
  return (labels[locale] ?? labels.en)[key === "location" ? 0 : 1];
}

export function inlineMentionAt(value: string, caret: number): MentionToken | null {
  const before = value.slice(0, caret);
  const match = /(?:^|[\s\p{P}])@([\p{L}\p{N}_.-]*)$/u.exec(before);
  if (!match) return null;
  const start = caret - match[1].length - 1;
  const following = /^[\p{L}\p{N}_.-]*/u.exec(value.slice(caret))?.[0] ?? "";
  return { start, end: caret + following.length, query: match[1].toLocaleLowerCase() };
}

export function containsInlineMention(value: string, name: string): boolean {
  const escaped = name.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
  return new RegExp("(?:^|[\\s\\p{P}])@" + escaped + "(?![\\p{L}\\p{N}_.-])", "u").test(value);
}

const recallWindowMilliseconds = 5 * 60 * 1000;

export function recallRemaining(createdAt: string, now = Date.now()): number {
  const start = Date.parse(createdAt);
  return Number.isFinite(start) ? Math.ceil(Math.max(0, Math.min(
    recallWindowMilliseconds,
    start + recallWindowMilliseconds - now,
  )) / 1000) : 0;
}

export function RecallConfirmation({ createdAt, recall, cancel, onRecall, onCancel }: {
  createdAt: string;
  recall: string;
  cancel: string;
  onRecall: () => void;
  onCancel: () => void;
}) {
  const [remaining, setRemaining] = useState(() => recallRemaining(createdAt));
  useEffect(() => {
    const update = () => setRemaining(recallRemaining(createdAt));
    update();
    const timer = window.setInterval(update, 250);
    document.addEventListener("visibilitychange", update);
    return () => {
      window.clearInterval(timer);
      document.removeEventListener("visibilitychange", update);
    };
  }, [createdAt]);
  const countdown = Math.floor(remaining / 60) + ":" + String(remaining % 60).padStart(2, "0");
  return <div className="recall-actions">
    <button type="button" className="recall-confirm" disabled={!remaining} onClick={() => {
      if (recallRemaining(createdAt)) onRecall();
    }}>{recall} {countdown}</button>
    <button type="button" className="recall-cancel" onClick={onCancel}>{cancel}</button>
  </div>;
}
