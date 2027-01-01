// Created by Jobs on 2026年12月30日，星期三.

import { serviceCatalog } from "../../../../../.官网/translations.js";

type Filters = { service: string; status: string; level: string; query: string };
type Query = { filters: Filters; query: string; error?: "invalidStatus" | "invalidCode" | "available" };
export const emptyFilters: Filters = { service: "", status: "", level: "", query: "" };
export const quickKeys = ["all", "warn", "error", "401", "403", "429", "503"] as const;

export function serviceLabel(locale: string, id: string) {
  return (serviceCatalog[locale] ?? serviceCatalog.en)[id]?.[0] ?? id;
}

export function quickLabel(labels: Record<string, string>, key: typeof quickKeys[number]) {
  if (key === "all") return labels.all;
  if (key === "warn" || key === "error") return labels[key] + (key === "warn" ? " 4xx" : " 5xx");
  return key + " " + labels["http" + key];
}

export function activeQuick(filters: Filters) {
  return filters.status || filters.level || "all";
}

// 分组与具体状态互斥。手动改状态或点快捷项时，覆盖搜索框里尚未提交的数字。
export function editStatus(filters: Filters, status: string) {
  const query = /^\d+$/.test(filters.query.trim()) ? "" : filters.query;
  return { ...filters, status, level: "", query };
}

export function pickQuick(filters: Filters, key: typeof quickKeys[number]) {
  const level = key === "warn" || key === "error" ? key : "";
  return { ...editStatus(filters, level || key === "all" ? "" : key), level };
}

// 只把校验过的字段发给既有只读接口，正式端和演示共用这一步。
export function buildLogQuery(input: Filters, services: string[]): Query {
  const text = input.query.trim();
  const filters = /^\d+$/.test(text) ? editStatus(input, text) : input;
  const { service, status, level, query } = filters;
  const terms: string[] = [];
  if (service) {
    if (!services.includes(service)) return { filters, query: "", error: "available" };
    terms.push("service:" + service);
  }
  if (status) {
    if (!/^[45]\d{2}$/.test(status)) return { filters, query: "", error: "invalidStatus" };
    terms.push("status:" + status);
  } else if (level === "warn" || level === "error") {
    terms.push("level:" + level);
  }
  let traceId = "", code = "";
  for (const value of query.trim().split(/\s+/)) {
    if (!value) continue;
    if (!traceId && /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(value)) traceId = value;
    else if (!code && /^[a-z][a-z0-9_]{0,63}$/i.test(value)) code = value.toUpperCase();
    else return { filters, query: "", error: "invalidCode" };
  }
  if (code) terms.push("code:" + code);
  if (traceId) terms.push("traceId:" + traceId);
  return { filters, query: terms.join(" AND ") };
}
