import { draftError, inheritance, type Draft, type Policy } from "../../项目代码/大前端代码/PC／Web端代码/Web/Src/AdminMembershipPolicy";
import type { ApiError, Edition } from "./admin-api";

function effective(draft: Draft, enabled: Policy["enabled"]) {
  const prior = inheritance(draft.levels);
  return draft.levels.map((item, i) => ({
    name: item.name,
    search: enabled.search ? item.search || prior[i].search.value : 0,
    favorites: enabled.favorites ? item.favorites || prior[i].favorites.value : 0,
  }));
}

// Alex 与 Web 的查找页面共用演练身份。版本、分配和试算结果只在当前文档有效。
export function editionSettings(accounts: { id: string }[], ErrorType: typeof ApiError): Edition {
  const [admin, lin, alex] = accounts;
  const baseline = { name: "0", search: 0, favorites: 0 };
  const older: Draft = {
    maxLevel: 2,
    levels: [baseline, { name: "1", search: 110, favorites: 110 }, { name: "2", search: 130, favorites: 130 }],
    assignments: [{ userId: lin.id, level: 1, expiresAt: null }, { userId: alex.id, level: 2, expiresAt: null }],
  };
  let live: Draft = {
    ...older,
    levels: [baseline, { name: "1", search: 120, favorites: 120 }, { name: "2", search: 150, favorites: 150 }],
  };
  const versions = new Map([["1", older], ["2", live]]);
  const revision = (version: string, at: number) => ({ version, actorId: admin.id, activatedAt: new Date(at).toISOString() });
  const history = [revision("2", Date.now() - 3600000), revision("1", Date.now() - 86400000)];
  let preview: { id: string; until: number; values: string } | undefined;
  let expiry: number | undefined;

  function notify(features: Record<string, boolean>) {
    clearTimeout(expiry);
    const assigned = live.assignments.find(item => item.userId === alex.id);
    const until = assigned?.expiresAt ? Date.parse(assigned.expiresAt) : Infinity;
    const level = assigned && until > Date.now() ? assigned.level : 0;
    if (level && Number.isFinite(until)) {
      expiry = window.setTimeout(() => notify(features), Math.min(2147483647, until - Date.now()));
    }
    const { name, search, favorites } = effective(live, { search: features.search, favorites: features.favorites })[level];
    if (window.parent !== window) {
      window.parent.postMessage({ type: "jobsim-preview-membership", level, levelName: name, search, favorites }, "*");
    }
  }

  return {
    features: { membership_policy: true },
    notify,
    request(path, method, params, body, features) {
      const enabled = { search: features.search, favorites: features.favorites };
      const version = String(versions.size);
      const current: Policy = { ...live, version, enabled, history };
      if (method === "GET") {
        const wanted = params.get("version") || version;
        const draft = versions.get(wanted);
        if (!draft) throw new ErrorType(404, "NOT_FOUND");
        return { ...draft, version: wanted, enabled, history: history.slice(0, 50) };
      }
      const { expectedVersion, maxLevel, levels, assignments, previewId } =
        body as Draft & { expectedVersion: string; previewId?: string };
      if (expectedVersion !== version) throw new ErrorType(409, "VERSION_CONFLICT");
      const next = { maxLevel, levels, assignments };
      const error = draftError(current, next);
      if (error || assignments.some(item => item.level && !accounts.some(user => user.id === item.userId))) {
        throw new ErrorType(400, "INVALID_MEMBERSHIP");
      }
      const values = JSON.stringify({ ...next, enabled });
      if (method === "POST" && path.endsWith("/preview")) {
        const prior = effective(live, enabled);
        const updated = effective(next, enabled);
        const affectedUsers = assignments.filter(item => {
          const previous = live.assignments.find(row => row.userId === item.userId);
          return !previous || previous.level !== item.level || previous.expiresAt !== item.expiresAt ||
            JSON.stringify(prior[item.level]) !== JSON.stringify(updated[item.level]);
        }).length;
        preview = { values, id: crypto.randomUUID(), until: Date.now() + 600000 };
        return { effective: updated, affectedUsers, previewId: preview.id };
      }
      if (method !== "PUT" || !preview || previewId !== preview.id || preview.values !== values || preview.until <= Date.now()) {
        throw new ErrorType(409, "MEMBERSHIP_PREVIEW_REQUIRED");
      }
      live = { ...next, assignments: assignments.filter(item => item.level > 0) };
      const published = String(versions.size + 1);
      versions.set(published, live);
      history.unshift(revision(published, Date.now()));
      preview = undefined;
      notify(features);
      return { version: published };
    },
  };
}
