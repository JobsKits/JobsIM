type SyncSocket = Pick<WebSocket, "protocol" | "onopen" | "onmessage" | "onerror" | "onclose" | "close">;
export type SyncPullResult = { blocked?: boolean; retryAfterMs?: number; hasMore?: boolean };

const protocol = "jobsim-sync-v1";
const fallbackInterval = 3_000;
const liveRecheckInterval = 30_000;
const upgradeTimeout = 10_000;
const uuid = /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

export function syncSocketFactory(location: Location, familyId: string) {
  if (location.protocol !== "https:" || !uuid.test(familyId) || typeof WebSocket === "undefined") return;
  const url = new URL("/api/sync/live", location.href);
  url.protocol = "wss:";
  return () => new WebSocket(url, [protocol, "jobsim-family." + familyId]);
}

function isWake(data: unknown): boolean {
  if (typeof data !== "string" || data.length > 128) return false;
  try {
    const value = JSON.parse(data);
    return value !== null && value.type === "sync_available" && value.version === 1 && Object.keys(value).length === 2;
  } catch {
    return false;
  }
}

type Options = {
  isCurrent: () => boolean;
  pull: (signal: AbortSignal) => Promise<SyncPullResult>;
  connect?: () => SyncSocket;
  onReconnect?: () => void;
};

export function createLiveSync({ isCurrent, pull, connect, onReconnect }: Options) {
  let active = false;
  let disposed = false;
  let blocked = false;
  let running: AbortController | undefined;
  let pending: { promise: Promise<void>; settle: () => void } | undefined;
  let socket: SyncSocket | undefined;
  let socketOpenedAt: number | undefined;
  let polls: ReturnType<typeof setTimeout> | undefined;
  let continuation: ReturnType<typeof setTimeout> | undefined;
  let reconnect: ReturnType<typeof setTimeout> | undefined;
  let upgrade: ReturnType<typeof setTimeout> | undefined;
  let lossCheck: Promise<void> | undefined;
  let failures = 0;
  let retryAt = 0;

  const enabled = () => active && !disposed && !blocked && isCurrent();

  function closeSocket() {
    clearTimeout(upgrade);
    if (!socket) return;
    socket.onopen = socket.onmessage = socket.onerror = socket.onclose = null;
    socket.close();
    socket = undefined;
    socketOpenedAt = undefined;
  }

  function clearPending() {
    pending?.settle();
    pending = undefined;
  }

  function pause() {
    active = false;
    clearTimeout(continuation);
    continuation = undefined;
    clearTimeout(polls);
    clearTimeout(reconnect);
    reconnect = undefined;
    lossCheck = undefined;
    closeSocket();
    running?.abort();
    clearPending();
  }

  function schedulePoll(interval: number) {
    clearTimeout(polls);
    if (!enabled()) return;
    const untilRetry = Math.max(0, retryAt - Date.now());
    polls = setTimeout(() => {
      void request();
      schedulePoll(socketOpenedAt === undefined ? fallbackInterval : liveRecheckInterval);
    }, Math.min(2_147_483_647, Math.max(interval, untilRetry)));
  }

  async function drain() {
    if (!enabled() || running || !pending) return;
    const job = pending;
    pending = undefined;
    const abort = new AbortController();
    running = abort;
    try {
      const result = await pull(abort.signal);
      if (!enabled() || abort.signal.aborted) return;
      if (result.blocked) {
        blocked = true;
        pause();
      } else if (result.retryAfterMs !== undefined) {
        retryAt = Date.now() + Math.max(fallbackInterval, result.retryAfterMs);
        clearPending();
        schedulePoll(fallbackInterval);
      } else if (result.hasMore) {
        // Give rendering and account changes a turn before reacquiring the stream lock.
        clearPending();
        continuation = setTimeout(() => {
          continuation = undefined;
          void request();
        }, 50);
      }
    } catch {
      // A failed pull leaves the next bounded polling attempt available.
    } finally {
      running = undefined;
      job.settle();
      void drain();
    }
  }

  function request(): Promise<void> {
    if (!enabled() || continuation !== undefined || Date.now() < retryAt) return Promise.resolve();
    if (!pending) {
      let settle = () => {};
      const promise = new Promise<void>(resolve => { settle = resolve; });
      pending = { promise, settle };
    }
    const promise = pending.promise;
    void drain();
    return promise;
  }

  function scheduleReconnect() {
    if (!connect || !enabled() || reconnect !== undefined) return;
    const cap = Math.min(30_000, 1_000 * 2 ** Math.min(failures++, 5));
    const delay = Math.max(Math.floor(Math.random() * cap), retryAt - Date.now());
    reconnect = setTimeout(() => {
      reconnect = undefined;
      open();
    }, Math.min(2_147_483_647, delay));
  }

  function open() {
    if (!connect || socket || lossCheck || !enabled()) return;
    if (Date.now() < retryAt) {
      scheduleReconnect();
      return;
    }
    let attempt: SyncSocket;
    try {
      attempt = connect();
    } catch {
      scheduleReconnect();
      return;
    }
    socket = attempt;
    const current = () => socket === attempt && enabled();
    const lost = () => {
      if (!current()) return;
      const openedAt = socketOpenedAt;
      if (openedAt !== undefined && Date.now() - openedAt >= liveRecheckInterval) failures = 0;
      closeSocket();
      schedulePoll(fallbackInterval);
      if (openedAt === undefined) scheduleReconnect();
      else {
        const check = request();
        lossCheck = check;
        void check.then(() => {
          if (lossCheck !== check) return;
          lossCheck = undefined;
          scheduleReconnect();
        });
      }
    };
    upgrade = setTimeout(lost, upgradeTimeout);
    attempt.onopen = () => {
      if (!current()) return;
      if (attempt.protocol !== protocol) {
        lost();
        return;
      }
      clearTimeout(upgrade);
      socketOpenedAt = Date.now();
      onReconnect?.();
      void request();
      schedulePoll(liveRecheckInterval);
    };
    attempt.onmessage = event => {
      if (current() && socketOpenedAt !== undefined && isWake(event.data)) void request();
    };
    attempt.onerror = attempt.onclose = lost;
  }

  return {
    request,
    pause,
    resume() {
      if (active || disposed || blocked || !isCurrent()) return;
      active = true;
      onReconnect?.();
      void request();
      open();
      schedulePoll(fallbackInterval);
    },
    online() {
      if (!enabled()) return;
      onReconnect?.();
      void request();
      if (reconnect === undefined) open();
    },
    dispose() {
      disposed = true;
      pause();
    },
  };
}
