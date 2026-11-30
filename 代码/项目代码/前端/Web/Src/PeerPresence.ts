import { useEffect, useRef, useState } from "react";
import { api, json } from "./api";

type PresenceItem = { userId: string; online: boolean };
type Snapshot = { scope: string; statuses: ReadonlyMap<string, boolean> };
type Lease = { scope: string; next?: boolean; sending: boolean };

const heartbeatInterval = 30_000;
const statusInterval = 15_000;
const emptyStatuses: ReadonlyMap<string, boolean> = new Map();

export function usePeerPresence(
  scope: string,
  candidateKey: string,
  isCurrent: () => boolean,
): ReadonlyMap<string, boolean> {
  const lease = useRef<Lease>({ scope: "", sending: false });
  const [viewActive, setViewActive] = useState(false);
  const [snapshot, setSnapshot] = useState<Snapshot>({ scope: "", statuses: emptyStatuses });

  useEffect(() => {
    if (!scope) {
      lease.current = { scope: "", sending: false };
      setViewActive(false);
      return;
    }
    if (lease.current.scope !== scope) lease.current = { scope, sending: false };
    const currentLease = lease.current;
    const publish = async () => {
      currentLease.sending = true;
      try {
        while (currentLease.next !== undefined && lease.current === currentLease && isCurrent()) {
          const online = currentLease.next;
          currentLease.next = undefined;
          try {
            await api("/me/presence", {
              ...json("PATCH", { online }),
              keepalive: !online,
            }, 5000);
          } catch {
            // A lossy exit is covered by the service's lease expiry.
          }
        }
      } finally {
        currentLease.sending = false;
      }
    };
    const send = (online: boolean) => {
      if (!isCurrent()) return;
      currentLease.next = online;
      if (!currentLease.sending) void publish();
    };
    let active = false;
    let paused = false;
    const update = () => {
      const next = !paused && document.visibilityState === "visible" && document.hasFocus() && navigator.onLine;
      if (active === next) return;
      active = next;
      setViewActive(next);
      send(next);
    };
    const suspend = () => {
      paused = true;
      update();
    };
    const resume = () => {
      paused = false;
      update();
    };
    document.addEventListener("visibilitychange", update);
    window.addEventListener("focus", update);
    window.addEventListener("blur", update);
    window.addEventListener("online", update);
    window.addEventListener("offline", update);
    window.addEventListener("pagehide", suspend);
    window.addEventListener("pageshow", resume);
    const timer = window.setInterval(() => {
      if (active) send(true);
    }, heartbeatInterval);
    setViewActive(false);
    update();
    return () => {
      window.clearInterval(timer);
      document.removeEventListener("visibilitychange", update);
      window.removeEventListener("focus", update);
      window.removeEventListener("blur", update);
      window.removeEventListener("online", update);
      window.removeEventListener("offline", update);
      window.removeEventListener("pagehide", suspend);
      window.removeEventListener("pageshow", resume);
    };
  }, [scope, isCurrent]);

  useEffect(() => {
    if (!scope || !candidateKey) {
      setSnapshot({ scope, statuses: emptyStatuses });
      return;
    }
    if (!viewActive) return;
    const ids = candidateKey.split(",");
    const wanted = new Set(ids);
    const controller = new AbortController();
    let loading = false;
    const refresh = async () => {
      if (loading || controller.signal.aborted || !isCurrent()) return;
      loading = true;
      const batches: string[][] = [];
      for (let offset = 0; offset < ids.length; offset += 100) {
        batches.push(ids.slice(offset, offset + 100));
      }
      try {
        const responses = await Promise.all(batches.map(userIds => api<{ items: PresenceItem[] }>(
          "/contacts/presence",
          { ...json("POST", { userIds }), signal: controller.signal },
          5000,
        )));
        if (controller.signal.aborted || !isCurrent()) return;
        const statuses = new Map<string, boolean>();
        for (const { items } of responses) {
          for (const item of items) {
            if (wanted.has(item.userId) && typeof item.online === "boolean") statuses.set(item.userId, item.online);
          }
        }
        setSnapshot({ scope, statuses });
      } catch {
        if (controller.signal.aborted || !isCurrent()) return;
        // Only previously admitted contacts can fall back to the offline display.
        setSnapshot(previous => ({
          scope,
          statuses: previous.scope === scope
            ? new Map(Array.from(previous.statuses.keys()).filter(id => wanted.has(id)).map(id => [id, false]))
            : emptyStatuses,
        }));
      } finally {
        loading = false;
      }
    };
    void refresh();
    const timer = window.setInterval(() => void refresh(), statusInterval);
    return () => {
      window.clearInterval(timer);
      controller.abort();
    };
  }, [scope, candidateKey, viewActive, isCurrent]);

  if (snapshot.scope !== scope || !scope || !isCurrent()) return emptyStatuses;
  return navigator.onLine ? snapshot.statuses : new Map(Array.from(snapshot.statuses.keys()).map(id => [id, false]));
}
