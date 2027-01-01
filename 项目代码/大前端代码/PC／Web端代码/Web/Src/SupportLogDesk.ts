// Created by Jobs on 2026年12月30日，星期三.

import { buildLogQuery, emptyFilters, serviceLabel } from "./SupportLogFilters";

export type View = { id: string; name: string; services: string[] };
export type Entry = {
  at: string; service: string; level: "error" | "warn"; status: number;
  code: string; traceId: string; durationMs: number;
  client?: string; version?: string; userId?: string; action?: string;
};
export type Group = Pick<Entry, "service" | "code" | "status" | "traceId"> & { count: number; lastAt: string };
export type Page = {
  items: Entry[]; nextBefore: number; total: number; buckets: number[];
  from: string; to: string; oldestAt: string; limited: boolean;
  stats?: { warn: number; error: number; users: number; services: number; previous?: number;
    groups: Group[]; rankings: { service: string; count: number }[]; seenAt?: string };
};
export type Words = Record<string, string>;
export const scenes = ["login", "send", "upload", "sync", "account", "rate", "server", "network"];
export const clients = ["web", "ios", "android", "harmony", "macos", "windows", "cli"];
export const initial = { ...emptyFilters, scene: "", client: "", version: "", user: "", minutes: 15, from: "", to: "" };
export type SearchState = typeof initial;
export type Drill = (filter: Partial<SearchState>) => void;
export const fields = ["scene", "service", "status", "level", "client", "version", "user", "query"] as const;
export const period = (minutes: number) => minutes === -1 ? "today" : minutes ? "last" + minutes : "custom";
const aliases: Record<string, string> = {
  "登录不上": "login", "无法登录": "login", "登不上": "login", "登录": "login", "发不出消息": "send",
  "消息发不出去": "send", "发送失败": "send", "图片发送失败": "upload", "图片上传失败": "upload",
  "收不到消息": "sync", "消息不同步": "sync", "被限流": "rate", "限流": "rate", "服务不可用": "server",
};
export function prepare(input: SearchState, view: View, w: Words, locale: string, advanced: boolean, admin: boolean) {
  let next = { ...input, user: input.user.trim(), version: input.version.trim() };
  const text = next.query.trim();
  if (advanced && text) {
    const key = text.toLowerCase();
    const service = view.services.find(s => [s, serviceLabel(locale, s).toLowerCase()].includes(key));
    const scene = scenes.find(s => s === key || w[s].toLowerCase() === key) ?? (Object.hasOwn(aliases, key) ? aliases[key] : "");
    if (service) next = { ...next, service, query: "" };
    else if (scene) next = { ...next, ...emptyFilters, scene };
    else if (admin && /^(?:@\S+|\+\d{6,15})$/.test(text)) next = { ...next, user: text, query: "" };
    else if (/^[45]xx$/i.test(text)) next = { ...next, query: "", status: "", level: text[0] === "4" ? "warn" : "error" };
  }
  if (next.scene === "network" && (/^\d+$/.test(next.query.trim()) || next.level)) next.scene = "";
  if (/^network_error$/i.test(next.query.trim()) && advanced) {
    next = { ...next, scene: "network", query: "", status: "", level: "" };
  }
  const { filters, query, error } = buildLogQuery(next, view.services);
  const state = { ...next, ...filters };
  const invalid = (state.version && !/^[a-zA-Z0-9._+-]{1,32}$/.test(state.version))
    || (state.user && (!admin || new TextEncoder().encode(state.user).length > 256));
  const extra = Object.fromEntries(["scene", "client", "version", "user"].flatMap(k => {
    const value = state[k as keyof SearchState];
    return value ? [[k, value]] : [];
  }));
  return { state, query, extra, error: invalid ? "invalidExtra" : error };
}

export function localTime(value: number) {
  const date = new Date(value);
  return new Date(value - date.getTimezoneOffset() * 60_000).toISOString().slice(0, -1);
}
export function absoluteRange(from: number, to: number) {
  const now = Date.now();
  return { minutes: 0, from: localTime(Math.max(now - 86400000 + 2000, from)), to: localTime(Math.min(to, now)) };
}

export function chip(key: typeof fields[number], f: SearchState, w: Words, locale: string) {
  switch (key) {
    case "service": return serviceLabel(locale, f.service);
    case "scene": return w[f.scene];
    case "level": return f.level === "error" ? "5xx" : "4xx";
    case "status": return "HTTP " + f.status;
    case "user": return w.user + " · " + f.user;
    case "version": return w.version + " · " + f.version;
    default: return f[key];
  }
}
export function description(f: SearchState, w: Words, locale: string) {
  const range = f.minutes ? w[period(f.minutes)] : [f.from, f.to].map(s => s.replace("T", " ").slice(0,19)).join(" – ");
  return [range, ...fields.filter(k => f[k]).map(k => chip(k, f, w, locale))].join(" · ");
}

export function remember(previous: SearchState[], f: SearchState, max = 10) {
  return [f, ...previous.filter(s => !equalQuery(s, f))].slice(0, max);
}
export const equalQuery = (a: SearchState, b: SearchState) =>
  (Object.keys(initial) as (keyof SearchState)[]).every(key => a[key] === b[key]);

// 仅持久化固定选项。用户、自由输入及具体时间留在当前页面。
export function reusable(f: SearchState) {
  return !f.user && !f.query && !f.version && !!f.minutes && (!f.status || /^[45]\d\d$/.test(f.status));
}
export function savedFilters(key: string, view: View): SearchState[] {
  if (!key) return [];
  try {
    const rows: SearchState[] = JSON.parse(localStorage.getItem(key) ?? "[]");
    return rows.filter(f => f && Object.keys(f).length === Object.keys(initial).length
      && fields.every(k => typeof f[k] === "string") && reusable(f)
      && [...scenes, ""].includes(f.scene) && [...clients, ""].includes(f.client)
      && [5,15,30,60,360,1440,-1].includes(f.minutes) && !f.from && !f.to
      && ["", "warn", "error"].includes(f.level) && (!f.service || view.services.includes(f.service))
    ).slice(0, 12);
  } catch { return []; }
}
