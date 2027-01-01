// Created by Jobs on 2026年12月30日，星期三.
// 每次进入模拟后台独立创建一份样例。客服没有实例视图，也不读取账号资料。
import { supportLogLabels } from "../../项目代码/大前端代码/PC／Web端代码/Web/Src/SupportLogLabels.ts";

export class ApiError extends Error {
  constructor(status, code) {
    super(code);
    this.status = status;
    this.code = code;
  }
}

const chat = ["message", "media", "conversation"];
const account = ["identity", "sync"];
const instance = ["identity", "directory", "conversation", "message", "media", "control", "governance", "sync"];
const minute = 60000;
const day = 1440 * minute;
const iso = stamp => new Date(stamp).toISOString();
const uuid = n => "00000000-0000-4000-8000-" + String(n).padStart(12, "0");
const samples = [
  // 距启动分钟、服务、HTTP、诊断码、耗时、动作、客户端、版本、模拟账号序号。
  [1, "message", 503, "DEPENDENCY_UNAVAILABLE", 320, "send", "web", "1.0.0", 1],
  [1.5, "message", 0, "NETWORK_ERROR", 5000, "send", "web", "1.0.0", 1],
  [2, "identity", 401, "UNAUTHORIZED", 18, "login", "android", "1.0.1", 1],
  [3, "media", 429, "RATE_LIMITED", 42, "upload", "web", "1.0.0", 1],
  [4, "identity", 503, "HTTP_503", 275, "login", "ios", "1.0.0", 2],
  [6, "sync", 503, "HTTP_503", 700, "sync", "ios", "1.0.0", 2],
  [7, "conversation", 403, "HTTP_403", 9, "request", "harmony", "1.1.0", 3],
  [11, "message", 429, "RATE_LIMITED", 28, "send", "windows", "1.0.0", 4],
  [24, "identity", 429, "RATE_LIMITED", 37, "account", "macos", "1.0.0", 1],
  [46, "message", 503, "DEPENDENCY_UNAVAILABLE", 610, "send", "web", "1.0.0", 1],
  [120, "sync", 429, "RATE_LIMITED", 55, "sync", "cli", "1.0.1", 4],
  [360, "media", 404, "HTTP_404", 20, "upload", "android", "1.0.1", 3],
];

const fields = {
  service: /^(identity|directory|conversation|message|media|control|governance|sync)$/,
  level: /^(error|warn)$/,
  status: /^[45]\d\d$/,
  code: /^[a-z][a-z0-9_]{0,63}$/,
  traceid: /^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$/,
};
function invalid() { throw new ApiError(400, "INVALID_QUERY"); }
function deny() { throw new ApiError(403, "FORBIDDEN"); }

function parse(query = "") {
  if (typeof query !== "string" || query.length > 512) invalid();
  if (!query.trim()) return [];
  const terms = new Map();
  for (const part of query.trim().toLowerCase().split(/\s+(?:and\s+)?/)) {
    const [key, value, extra] = part.split(":");
    if (extra !== undefined || !value || terms.has(key) || !Object.hasOwn(fields, key) || !fields[key].test(value)) invalid();
    terms.set(key, value);
  }
  return Array.from(terms, ([key, value]) => [key === "traceid" ? "traceId" : key, value]);
}

function statistics(rows, previous) {
  const groups = new Map(), rankings = new Map();
  const users = new Set();
  let error = 0;
  for (const { service, status, code, at, traceId, person } of rows) {
    if (status >= 500) error++;
    users.add(person);
    rankings.set(service, (rankings.get(service) ?? 0) + 1);
    const key = [service, status, code].join("/");
    if (!groups.has(key)) groups.set(key, { service, status, code, count: 0, lastAt: at, traceId });
    groups.get(key).count++;
  }
  const byCount = (a, b) => b.count - a.count;
  return {
    warn: rows.length - error, error, users: users.size, services: rankings.size, previous,
    groups: Array.from(groups.values()).sort(byCount),
    rankings: Array.from(rankings, ([service, count]) => ({ service, count })).sort(byCount),
    seenAt: iso(Date.now()),
  };
}

export function createLogSample(accounts) {
  const admin = !!accounts;
  const scope = admin ? { "@instance": instance } : { chat, account };
  const tickets = [], alerts = [];
  let threshold = 0;
  const start = Date.now();
  const entries = samples.map(([age, service, status, code, durationMs, action, client, version, person], index) => ({
    at: iso(start - age * minute), service, status, level: status >= 500 ? "error" : "warn",
    code, traceId: uuid(index + 1), durationMs, action, client, version, person,
  }));

  function query(data, allowed, visible) {
    const now = Date.now();
    const { minutes, scene, user, client, version } = data;
    if (![0, 5, 15, 30, 60, 360, 1440].includes(minutes)) invalid();
    if (scene && !["login", "send", "upload", "sync", "account", "rate", "server", "network"].includes(scene)) invalid();
    if (client && !["web", "ios", "android", "harmony", "macos", "windows", "cli"].includes(client)) invalid();
    if (version && !/^[0-9A-Za-z._+-]{1,32}$/.test(version)) invalid();
    if (user && (typeof user !== "string" || !user.trim() || user.includes("\0") || new TextEncoder().encode(user).length > 256)) invalid();
    const from = minutes ? now - minutes * minute : Date.parse(data.from);
    const to = minutes ? now : Date.parse(data.to);
    if (!(from >= now - day && from < to && to <= now)) invalid();
    const filters = parse(data.query);
    if (filters.some(([key, value]) => key === "service" && !allowed.includes(value))) deny();
    if (user && !admin) deny();
    const key = user?.trim();
    const matches = visible.filter(row => {
      if (client && client !== row.client || version && version !== row.version) return false;
      if ((row.status === 0) !== (scene === "network")) return false;
      if (scene === "rate" && row.status !== 429) return false;
      if (scene === "server" && row.status < 500) return false;
      if (scene && !["network", "rate", "server"].includes(scene) && row.action !== scene) return false;
      if (key) {
        const { id, username, displayName } = accounts[row.person];
        const phone = "+1202555010" + row.person;
        if (key.startsWith("@")) {
          if (key.slice(1) !== username) return false;
        } else if (id !== key.toLowerCase() && ![phone, username, displayName].includes(key)) return false;
      }
      return filters.every(([field, value]) => String(row[field]).toLowerCase() === value);
    });
    const inRange = (a, b) => matches.filter(row => Date.parse(row.at) >= a && Date.parse(row.at) < b);
    const rows = inRange(from, to);
    const previous = from * 2 - to >= now - day ? inRange(from * 2 - to, from).length : undefined;
    const buckets = Array(12).fill(0);
    for (const row of rows) buckets[Math.floor((Date.parse(row.at) - from) * 12 / (to - from))]++;
    return {
      from: iso(from), to: iso(to), oldestAt: iso(now - day), limited: false,
      buckets, total: rows.length, nextBefore: 0, stats: statistics(rows, previous),
      items: rows.map(({ person, ...item }) => admin ? { ...item, userId: accounts[person].id } : item),
    };
  }

  function timeline(row, visible, allowed) {
    const events = [];
    for (const item of visible) {
      const { person, service, action, code, durationMs, status, traceId, at } = item;
      const stamp = Date.parse(at);
      if (item !== row && (!admin || person !== row.person || Math.abs(stamp - Date.parse(row.at)) > 5 * minute)) continue;
      const event = { service, action, code, durationMs, status, traceId, at };
      if (!status) {
        events.push({ ...event, source: "client" });
        continue;
      }
      if (action === "send" && allowed.includes("identity")) {
        events.push({ source: "service", action: "authorize", traceId, at: iso(stamp - durationMs), service: "identity", status: 200, durationMs: 3 });
      }
      const target = action === "send" ? "conversation" : service;
      if (allowed.includes(target)) events.push({
        source: "service", service: target, action: "rpc", at: iso(stamp - 2), traceId, status, durationMs: durationMs - 6,
      });
      events.push({ ...event, source: "gateway" });
      events.push({ ...event, source: "client", at: iso(stamp + 12) });
    }
    return { events: events.sort((a, b) => a.at.localeCompare(b.at)) };
  }

  function ops(data, allowed, visible, entry) {
    const { action, id, language } = data;
    if (["ack", "resolve", "configure"].includes(action) && !admin) deny();
    if (action === "configure") {
      if (!Number.isInteger(data.threshold) || data.threshold < 0 || data.threshold > 10000) invalid();
      threshold = data.threshold;
    }
    const now = Date.now();
    for (const service of allowed) {
      const failures = visible.filter(row => row.service === service && row.status >= 500 && Date.parse(row.at) >= now - 5 * minute);
      if (!threshold || failures.length < threshold || alerts.some(item => item.service === service)) continue;
      alerts.push({ id: uuid(2000 + alerts.length), service, count: failures.length, at: iso(now), acknowledged: false });
    }
    let analysis;
    switch (action) {
      case "configure":
      case "list": break;
      case "ack": {
        const alert = alerts.find(item => item.id === id);
        if (!alert) throw new ApiError(404, "NOT_FOUND");
        alert.acknowledged = true;
        break;
      }
      case "resolve": {
        const ticket = tickets.find(item => item.id === id && allowed.includes(item.service));
        if (!ticket) throw new ApiError(404, "NOT_FOUND");
        ticket.resolved = true;
        break;
      }
      case "create": {
        const { traceId, service, status, code, at } = entry();
        if (!tickets.some(item => item.traceId === traceId)) {
          tickets.unshift({ id: uuid(1000 + tickets.length), at, traceId, service, status, code, resolved: false });
        }
        break;
      }
      case "analyze": {
        const { status } = entry();
        const hint = status >= 500 ? "serverHint" : status === 429 ? "rateHint" :
          status === 401 || status === 403 ? "authHint" : "clientHint";
        analysis = (supportLogLabels[language] ?? supportLogLabels.en)[hint];
        break;
      }
      default: invalid();
    }
    return {
      admin, aiEnabled: false, threshold,
      alerts: alerts.map(item => ({ ...item })).sort((a, b) => Number(a.acknowledged) - Number(b.acknowledged)),
      tickets: tickets.filter(item => allowed.includes(item.service)).sort((a, b) => Number(a.resolved) - Number(b.resolved)).map(item => ({ ...item })),
      ...(analysis && { analysis, source: "rules" }),
    };
  }

  return (path, data = {}) => {
    if (path === "/support/logs/access" && admin) {
      return { allowed: true, admin, advanced: true, aiEnabled: false,
        views: [{ id: "@instance", name: "JobsIM · HTTP 4xx / 5xx", services: [...instance] }] };
    }
    if (!Object.hasOwn(scope, data.viewId)) deny();
    const allowed = scope[data.viewId];
    const oldest = Date.now() - day;
    const visible = entries.filter(row => allowed.includes(row.service) && Date.parse(row.at) >= oldest);
    function entry() {
      const row = visible.find(item => item.traceId === data.traceId);
      if (!row || (!row.status && path !== "/support/logs/timeline")) throw new ApiError(404, "NOT_FOUND");
      return row;
    }
    if (path === "/support/logs/query") return query(data, allowed, visible);
    if (path === "/support/logs/timeline") return timeline(entry(), visible, allowed);
    if (path === "/support/logs/ops") return ops(data, allowed, visible, entry);
    throw new ApiError(404, "NOT_FOUND");
  };
}

export function demoViews(chatName, accountName) {
  return [{ id: "chat", name: chatName, services: [...chat] }, { id: "account", name: accountName, services: [...account] }];
}
