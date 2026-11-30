import type { Message } from "./types";

function creationOrder(message: Message): readonly [bigint, bigint] | undefined {
  if (message.pending) return;
  const epoch = message.creationEpoch ?? "1";
  const sequence = message.creationSequence ?? message.sequence;
  if (!/^[1-9]\d{0,19}$/.test(epoch) || !/^[1-9]\d{0,19}$/.test(sequence)) return;
  return [BigInt(epoch), BigInt(sequence)];
}

function follows(a: readonly [bigint, bigint], b: readonly [bigint, bigint]): boolean {
  return a[0] > b[0] || (a[0] === b[0] && a[1] > b[1]);
}

export function appendedMessageIds(previous: readonly Message[], current: readonly Message[], unseen: ReadonlySet<string>) {
  const previousIds = new Set(previous.map(row => row.id));
  let latest: ReturnType<typeof creationOrder>;
  for (const row of previous) {
    const point = creationOrder(row);
    if (point && (!latest || follows(point, latest))) latest = point;
  }
  const ids = new Set<string>();
  for (const row of current) {
    if (row.pending || row.deleted || row.contentUnavailable || row.forwardUnavailable) continue;
    const point = creationOrder(row);
    if (unseen.has(row.id) || (latest && point && follows(point, latest) && !previousIds.has(row.id))) ids.add(row.id);
  }
  return ids;
}

export type ThreadAnchor = { id: string; offset: number };

export function visibleThreadAnchor(box: HTMLElement): ThreadAnchor | undefined {
  const viewport = box.getBoundingClientRect();
  for (const row of box.querySelectorAll<HTMLElement>("article.message[id]")) {
    const bounds = row.getBoundingClientRect();
    if (bounds.bottom > viewport.top && bounds.top < viewport.bottom) return { id: row.id, offset: bounds.top - viewport.top };
  }
}

export function restoreThreadAnchor(box: HTMLElement, anchor: ThreadAnchor) {
  const row = box.ownerDocument.getElementById(anchor.id);
  if (row && box.contains(row)) box.scrollTop += row.getBoundingClientRect().top - box.getBoundingClientRect().top - anchor.offset;
}

export function newMessagesLabel(locale: string, count: number): string {
  const n = new Intl.NumberFormat(locale).format(count);
  if (locale === "ru") {
    const forms: Record<string, string> = { one: "новое сообщение", few: "новых сообщения", many: "новых сообщений" };
    return `${n} ${forms[new Intl.PluralRules(locale).select(count)] ?? forms.many}`;
  }
  const labels: Record<string, string> = {
    "zh-CN": `有 ${n} 条新消息`,
    "zh-TW": `有 ${n} 則新訊息`,
    bo: `འཕྲིན་གསར་ ${n} ཡོད།`,
    en: `${n} new ${count === 1 ? "message" : "messages"}`,
    ja: `新着メッセージ ${n} 件`,
    fr: `${n} ${count === 1 ? "nouveau message" : "nouveaux messages"}`,
    es: `${n} ${count === 1 ? "mensaje nuevo" : "mensajes nuevos"}`,
    de: `${n} ${count === 1 ? "neue Nachricht" : "neue Nachrichten"}`,
    ko: `새 메시지 ${n}개`,
  };
  return labels[locale] ?? labels.en;
}
