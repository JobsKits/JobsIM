// Created by Jobs on 2026年12月23日，星期三.

export const limits = ["search", "favorites"] as const;
export type Limit = typeof limits[number];
export type Level = { name: string; search: number; favorites: number };
export type Assignment = { userId: string; level: number; expiresAt: string | null };
export type Draft = { maxLevel: number; levels: Level[]; assignments: Assignment[] };
export type Policy = Draft & {
  version: string;
  enabled: Record<Limit, boolean>;
  history: { version: string; actorId: string; activatedAt: string }[];
};
export type Preview = { effective: Level[]; affectedUsers: number; previewId: string };
export const uuid = /^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/;
const version = (value: string) => typeof value === "string" && /^\d{1,19}$/.test(value);

export function validPolicy(value: Policy) {
  return value && version(value.version) && Number.isInteger(value.maxLevel) &&
    value.maxLevel >= 1 && value.maxLevel <= 100 && Array.isArray(value.levels) &&
    value.levels.length === value.maxLevel + 1 && value.levels.every(row =>
      row && typeof row.name === "string" && limits.every(key => Number.isInteger(row[key]))) &&
    limits.every(key => typeof value.enabled?.[key] === "boolean") &&
    Array.isArray(value.assignments) && value.assignments.every(item =>
      item && uuid.test(item.userId) && Number.isInteger(item.level) && item.level >= 0 &&
      item.level <= value.maxLevel && (item.expiresAt === null || Number.isFinite(Date.parse(item.expiresAt)))) &&
    Array.isArray(value.history) && value.history.every(item =>
      item && version(item.version) && typeof item.actorId === "string" && Number.isFinite(Date.parse(item.activatedAt)));
}

export function validPreview(value: Preview, draft: Draft) {
  return value && typeof value.previewId === "string" && value.previewId.length > 0 &&
    Number.isSafeInteger(value.affectedUsers) && value.affectedUsers >= 0 &&
    Array.isArray(value.effective) && value.effective.length === draft.maxLevel + 1 &&
    value.effective.every((row, index) => row && row.name === draft.levels[index].name &&
      limits.every(key => Number.isInteger(row[key]) && (row[key] === 0 || (row[key] >= 100 && row[key] <= 200))));
}

// 仅回填历史等级，不能复活过期或已撤回的用户授权。
export function fromHistory(live: Policy, history: Policy): Draft {
  return {
    maxLevel: history.maxLevel,
    levels: history.levels.map((level, index) => ({
      ...level,
      search: live.enabled.search ? level.search : live.levels[index]?.search ?? 0,
      favorites: live.enabled.favorites ? level.favorites : live.levels[index]?.favorites ?? 0,
    })),
    assignments: live.assignments,
  };
}

export function resize(draft: Draft, maxLevel: number) {
  const levels = [...draft.levels];
  while (levels.length <= maxLevel) levels.push({ name: String(levels.length), search: 0, favorites: 0 });
  return { ...draft, maxLevel, levels };
}

export function inheritance(levels: Level[]) {
  const prior = { search: { value: 100, source: -1 }, favorites: { value: 100, source: -1 } };
  return levels.map((level, index) => {
    const inherited = { ...prior };
    for (const key of limits) {
      if (level[key] > prior[key].value && level[key] <= 200 && Number.isInteger(level[key])) {
        prior[key] = { value: level[key], source: index };
      }
    }
    return inherited;
  });
}

export function draftError(live: Policy, draft: Draft) {
  const previous = new Map(live.assignments.map(item => [item.userId, item]));
  const inherited = inheritance(draft.levels);
  if (draft.levels.slice(0, draft.maxLevel + 1).some((row, index) =>
    !row.name.trim() || [...row.name.trim()].length > 40 || /\p{Cc}/u.test(row.name) ||
    limits.some(key => row[key] !== 0 && (!Number.isInteger(row[key]) ||
      row[key] < Math.max(101, inherited[index][key].value) || row[key] > 200)))) return "membershipInvalid";
  for (const item of draft.assignments) {
    if (item.level < 0 || item.level > draft.maxLevel) return "membershipMigration";
    const prior = previous.get(item.userId);
    if (item.level > 0 && item.expiresAt && (prior?.expiresAt !== item.expiresAt || prior.level !== item.level) &&
      !(Date.parse(item.expiresAt) > Date.now())) return "membershipDate";
  }
  return "";
}

export function localTime(iso: string | null) {
  if (!iso) return "";
  const date = new Date(iso);
  return new Date(+date - date.getTimezoneOffset() * 60000).toISOString().slice(0, 16);
}
