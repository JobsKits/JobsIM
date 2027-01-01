// Created by Jobs on 2026年12月30日，星期三.

import { version as packageVersion } from "../package.json";
import { authBlocked, authProtocol, authRecovery, authSnapshot, authSnapshotCurrent, authStorageValid, type AuthSnapshot } from "./AuthSession";

const configured = (import.meta.env as { VITE_JOBSIM_VERSION?: string }).VITE_JOBSIM_VERSION;
const digest = new URL(import.meta.url).pathname.match(/\/assets\/index-([\w-]{6,24})\.js$/)?.[1];
const versionPattern = /^[A-Za-z0-9][A-Za-z0-9._+-]{0,31}$/;
export const webVersion = configured && versionPattern.test(configured) ? configured :
  digest ? "web-" + digest : versionPattern.test(packageVersion) ? packageVersion : "";
export const clientReportPath = "/support/logs/client";

type Business = {
  service: "message" | "conversation" | "media" | "sync" | "directory";
  action: "send" | "upload" | "sync" | "request";
};
type Report = { durationMs: number } & ({ traceId: string } | (Business & { at: string }));
type Post = (report: Report, owner: AuthSnapshot, signal: AbortSignal) => Promise<void>;
type Batch = {
  revision: number;
  context: AbortSignal;
  items: { report: Report; expires: number }[];
  sending: boolean;
};

function classification(path: string, method: string): Business | undefined {
  const route = path.split(/[?#]/, 1)[0];
  if (!/^\/(?:messages|conversations|media|contacts|sync)(?:\/[a-z0-9_-]+)*$/i.test(route)) return;
  const [, root, , operation] = route.split("/");
  switch (root) {
    case "messages": return { service: "message", action: "request" };
    case "conversations":
      if (operation === "location") return;
      if (operation === "messages" || operation === "message-results" || operation === "retention" || operation === "pins")
        return { service: "message", action: method === "POST" && route.endsWith("/messages") ? "send" : "request" };
      return { service: "conversation", action: "request" };
    case "media": return { service: "media", action: method === "POST" || method === "PUT" ? "upload" : "request" };
    case "contacts": return { service: "directory", action: "request" };
    case "sync": return { service: "sync", action: "sync" };
  }
}

export function mayReport(owner: AuthSnapshot) {
  return authProtocol() && !!owner.auth?.userId && !!owner.auth.familyId && authSnapshotCurrent(owner)
    && !authBlocked() && !authRecovery(owner.auth.familyId) && authStorageValid();
}

// Only anonymous categories and timings wait in memory. A new login or request context retires the queue.
export function clientReports(post: Post) {
  let batch: Batch | undefined;
  let expiry: number | undefined;
  function clear() {
    clearTimeout(expiry);
    batch = undefined;
  }
  function expire() {
    clearTimeout(expiry);
    if (!batch) return;
    const now = Date.now();
    batch.items = batch.items.filter(item => item.expires > now);
    if (batch.items.length)
      expiry = window.setTimeout(expire, Math.min(...batch.items.map(item => item.expires)) - now);
    else if (!batch.sending) clear();
  }
  async function drain(queue: Batch) {
    queue.sending = true;
    try {
      while (queue === batch && queue.items.length) {
        const owner = authSnapshot();
        if (queue.context.aborted || queue.revision !== owner.revision || !mayReport(owner)) {
          clear();
          break;
        }
        const item = queue.items.shift()!;
        if (item.expires <= Date.now()) continue;
        const signal = AbortSignal.any([queue.context, AbortSignal.timeout(4000)]);
        await post(item.report, owner, signal);
      }
    } finally {
      queue.sending = false;
      if (queue === batch) expire();
    }
  }
  function flush() {
    if (batch && !batch.sending) void drain(batch).catch(() => {});
  }
  function enqueue(report: Report, revision: number, context: AbortSignal) {
    if (!batch || batch.revision !== revision || batch.context !== context) {
      clear();
      batch = { revision, context, items: [], sending: false };
    }
    if (batch.items.length >= 12) batch.items.shift();
    batch.items.push({ report, expires: Date.now() + ("traceId" in report ? 4 : 55) * 60_000 });
    expire();
  }

  window.addEventListener("online", flush);
  window.addEventListener("jobsim-auth-required", clear);
  return {
    clear,
    observe(path: string, method: string, request: Promise<Response>, owner: AuthSnapshot,
            context: AbortSignal, signal: AbortSignal, caller?: AbortSignal | null) {
      const category = classification(path, method);
      if (!category || !owner.auth?.userId) return;
      const start = performance.now();
      const duration = () => Math.max(0, Math.min(300000, Math.round(performance.now() - start)));
      void request.then(response => {
        if (signal.aborted || context.aborted || !mayReport(owner)) return;
        if (response.ok) return flush();
        const traceId = response.headers.get("X-JobsIM-Trace-ID");
        if (response.status >= 400 && response.status <= 599 && traceId &&
            /^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$/i.test(traceId)) {
          enqueue({ traceId, durationMs: duration() }, owner.revision, context);
          flush();
        }
      }, error => {
        if (caller?.aborted || context.aborted || !mayReport(owner)) return;
        const timedOut = signal.aborted && signal.reason?.name === "TimeoutError";
        if (signal.aborted ? !timedOut : !(error instanceof TypeError || error?.name === "NetworkError")) return;
        enqueue({ ...category, at: new Date().toISOString(), durationMs: duration() }, owner.revision, context);
      }).catch(() => {});
    },
  };
}
