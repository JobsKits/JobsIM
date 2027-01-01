import type { Message, Space } from "./types";
import { loadSpace } from "./storage";
import {
  SyncProtocolError, checkSyncBinding, checkSyncValidation, parseSyncChanges,
  parseSyncManifest, parseSyncPage, syncCounter, syncID, syncRecord, syncRefKey,
  type SyncBinding, type SyncManifest, type SyncPage, type SyncProjection, type SyncSchema,
} from "./SyncProtocol";
import {
  beginSyncSnapshot, bindSyncStream, commitSyncProjection, ensureSyncState,
  markSyncPending, restrictSyncProjection, selectSyncSchema, stageSyncManifest, stageSyncPage,
  type DurableSyncState, type OutboxProof, type SyncIdentity, type SyncMaterializer,
} from "./SyncStore";
export type { OutboxProof } from "./SyncStore";

export type DurableSyncOptions = {
  namespace: string;
  binding: SyncIdentity;
  request: <T>(path: string, options?: RequestInit, timeout?: number) => Promise<T>;
  isCurrent: () => boolean;
  signal?: AbortSignal;
  isTransportFailure?: (error: unknown) => boolean;
  materialize: SyncMaterializer;
  reconcileOutbox?: (candidates: readonly Message[]) => Promise<OutboxProof[]>;
  onCatchUp?: () => void;
  onRestriction?: (reason: string) => void;
};
export type DurableSyncResult = { space: Space; position: string; snapshotId: string; hasMore: boolean };

const running = new Map<string, { promise: Promise<DurableSyncResult>; isCurrent: () => boolean }>();
const jsonBody = (body: unknown): RequestInit => ({ method: "POST", body: JSON.stringify(body) });
const codeOf = (error: unknown) => error !== null && typeof error === "object" && "code" in error && typeof error.code === "string" ? error.code : "SYNC_UNAVAILABLE";
function assertCurrent(options: DurableSyncOptions) {
  if (options.signal?.aborted || !options.isCurrent()) throw new SyncProtocolError("SYNC_CONTEXT_CHANGED");
}
async function reconcile(options: DurableSyncOptions): Promise<OutboxProof[]> {
  if (!options.reconcileOutbox) return [];
  assertCurrent(options);
  const candidates = (await loadSpace(options.namespace)).outbox;
  assertCurrent(options);
  const proofs = await options.reconcileOutbox(candidates);
  assertCurrent(options);
  return proofs;
}
const obsoleteCodes = new Set([
  "SNAPSHOT_EXPIRED", "SNAPSHOT_INVALIDATED", "SYNC_SNAPSHOT_EXPIRED",
  "SYNC_SNAPSHOT_INVALIDATED", "SYNC_PAGE_NOT_INSTALLABLE", "SYNC_PERMISSION_CHANGED",
]);

async function registered(options: DurableSyncOptions, selfSupported: boolean): Promise<DurableSyncState> {
  const original = await ensureSyncState(options.namespace, options.binding, options.isCurrent);
  if (original.protocolSchema === "2" && !selfSupported) throw new SyncProtocolError("SYNC_CAPABILITY_REQUIRED");
  const state = await selectSyncSchema(options.namespace, options.binding, original, selfSupported ? "2" : "1", options.isCurrent);
  if (state.guardGeneration !== original.guardGeneration) options.onRestriction?.("SYNC_BASELINE_REQUIRED");
  const schema = state.protocolSchema ?? "1";
  assertCurrent(options);
  const reply = syncRecord(await options.request<unknown>("/sync/device", {
    method: "PUT", body: JSON.stringify({ requestId: state.registrationRequestId, storeGeneration: state.storeGeneration, ...(schema === "2" ? { schemaVersion: schema } : {}) }),
  }));
  assertCurrent(options);
  for (const [key, value] of Object.entries(options.binding)) {
    if (reply[key] !== value) throw new SyncProtocolError("SYNC_CONTEXT_CHANGED");
  }
  if (reply.storeGeneration !== state.storeGeneration || reply.qualification !== "transport_only" || reply.qualifiedAck !== false) throw new SyncProtocolError("SYNC_INVALID_RESPONSE");
  if (schema === "2" && reply.schemaVersion !== "2") throw new SyncProtocolError("SYNC_UNSUPPORTED_SCHEMA");
  return bindSyncStream(options.namespace, options.binding, state, syncID(reply.streamId), options.isCurrent);
}

async function run(options: DurableSyncOptions): Promise<DurableSyncResult> {
  assertCurrent(options);
  const bootstrap = syncRecord(await options.request<unknown>("/bootstrap"));
  assertCurrent(options);
  if (bootstrap.deploymentId !== options.binding.scopeId || bootstrap.restoreEpoch !== options.binding.restoreEpoch) throw new SyncProtocolError("SYNC_CONTEXT_CHANGED");
  const features = syncRecord(bootstrap.features);
  if (features.authoritative_sync !== true) throw new SyncProtocolError("SYNC_CAPABILITY_REQUIRED");
  if (features.sync_self_state === true && features.sync_jetstream !== true) throw new SyncProtocolError("SYNC_CAPABILITY_REQUIRED");
  let state = await registered(options, features.sync_self_state === true);
  const schema: SyncSchema = state.protocolSchema ?? "1";
  const suffix = schema === "2" ? "&schemaVersion=2" : "";
  const binding: SyncBinding = { ...options.binding, storeGeneration: state.storeGeneration, streamId: state.streamId! };
  const context = syncRecord(await options.request<unknown>("/sync/context" + (schema === "2" ? "?schemaVersion=2" : "")));
  assertCurrent(options);
  checkSyncBinding(context, binding);
  if (context.qualification !== "transport_only" || context.qualifiedAck !== false || context.afterReceiptEnabled !== false) throw new SyncProtocolError("SYNC_INVALID_RESPONSE");
  let observedHead = BigInt(syncCounter(context.head));
  if (typeof context.permissionGeneration !== "string" || !/^[0-9a-f]{64}$/.test(context.permissionGeneration)) throw new SyncProtocolError("SYNC_INVALID_RESPONSE");
  if (schema === "2") {
    const coverage = syncRecord(context.coverage), included = coverage.included;
    if (coverage.schemaVersion !== "2" || !Array.isArray(included) || !["own_font_preference", "own_conversation_views", "own_read_points", "own_read_observation_metadata"].every(kind => included.includes(kind))) throw new SyncProtocolError("SYNC_COVERAGE_REQUIRED");
  }

  const baseline = !state.cursor || !!state.restriction || state.permissionGeneration !== context.permissionGeneration;
  if (state.permissionGeneration && state.permissionGeneration !== context.permissionGeneration) {
    await restrictSyncProjection(options.namespace, options.binding, "SYNC_PERMISSION_CHANGED", options.isCurrent, true);
    options.onRestriction?.("SYNC_PERMISSION_CHANGED");
    state = await ensureSyncState(options.namespace, options.binding, options.isCurrent);
  }

  let manifest: SyncManifest | undefined;
  const projections: SyncProjection[] = [];
  const verifiedPages: { value: SyncPage; referenceEnvelope: string }[] = [];
  let classificationWatermark = state.classificationWatermark ?? "0";
  if (baseline || state.catchingUp || observedHead > BigInt(state.position)) {
    options.onCatchUp?.();
    state = await markSyncPending(options.namespace, options.binding, state.guardGeneration, options.isCurrent);
  }
  if (baseline) {
    state = await beginSyncSnapshot(options.namespace, options.binding, options.isCurrent);
    const intent = state.snapshotIntent!;
    const rawManifest = await options.request<unknown>("/sync/snapshots", jsonBody(intent));
    assertCurrent(options);
    manifest = parseSyncManifest(rawManifest, binding, schema);
    state = await stageSyncManifest(options.namespace, options.binding, manifest, intent.requestId, options.isCurrent);
    const seen = new Set<string>();
    for (let page = 0; page < manifest.pageManifest.length; page++) {
      const raw = await options.request<unknown>("/sync/snapshots/" + manifest.snapshotId + "/pages/" + page);
      assertCurrent(options);
      const value = await parseSyncPage(raw, manifest, page);
      assertCurrent(options);
      for (const ref of value.refs) {
        const key = syncRefKey(ref);
        if (seen.has(key)) throw new SyncProtocolError("SYNC_DUPLICATE_REFERENCE");
        seen.add(key);
      }
      const referenceEnvelope = syncRecord(raw).referenceEnvelope as string;
      await stageSyncPage(options.namespace, options.binding, manifest, value, referenceEnvelope, options.isCurrent);
      verifiedPages.push({ value, referenceEnvelope });
      projections.push(...value.items);
    }
    const validation = await options.request<unknown>("/sync/snapshots/" + manifest.snapshotId + "/validate", jsonBody({ pageDigests: manifest.pageManifest.map(page => page.digest) }));
    assertCurrent(options);
    classificationWatermark = checkSyncValidation(validation, manifest);
  }

  // A validated snapshot still needs a current delta. Use the committed guard for each next page.
  let cursor = manifest?.boundaryToken ?? state.cursor!;
  let position = manifest?.boundary ?? state.position;
  let guard = state.guardGeneration;
  const permission = manifest?.permissionGeneration ?? state.permissionGeneration!;
  const deadline = performance.now() + 2_000;
  const seenCursors = new Set([cursor]);
  if (!manifest && state.catchingUp && state.previousCursor) seenCursors.add(state.previousCursor);
  for (let page = 1; ; page++) {
    assertCurrent(options);
    const raw = await options.request<unknown>("/sync/changes?cursor=" + encodeURIComponent(cursor) + "&limit=500" + suffix);
    assertCurrent(options);
    const delta = await parseSyncChanges(raw, position, binding.restoreEpoch, permission, schema);
    assertCurrent(options);
    if (BigInt(delta.head) < observedHead) throw new SyncProtocolError("SYNC_CONTINUITY_GAP");
    observedHead = BigInt(delta.head);
    if (delta.hasMore) options.onCatchUp?.();
    if ((delta.hasMore && delta.position === position) ||
        (delta.position !== position && seenCursors.has(delta.cursor))) throw new SyncProtocolError("SYNC_NO_PROGRESS");
    const outboxProofs = delta.hasMore ? [] : await reconcile(options);
    const first = page === 1 && manifest !== undefined;
    const items = delta.items.flatMap(item => item.kind === "reference" ? [item.projection] : []);
    const result = await commitSyncProjection({
      namespace: options.namespace, identity: options.binding, binding,
      manifest: first ? manifest : undefined, verifiedPages: first ? verifiedPages : undefined,
      expectedCursor: cursor, expectedGuardGeneration: guard,
      cursor: delta.cursor, position: delta.position, permissionGeneration: delta.permissionGeneration,
      classificationWatermark, projections: first ? [...projections, ...items] : items,
      events: delta.items, hasMore: delta.hasMore, outboxProofs,
      materialize: options.materialize, isCurrent: options.isCurrent,
    });
    assertCurrent(options);
    if (!delta.hasMore || page >= 8 || performance.now() >= deadline) {
      return { space: result.space, snapshotId: result.snapshotId, position: result.position, hasMore: delta.hasMore };
    }
    position = result.position;
    cursor = delta.cursor;
    guard = result.guardGeneration;
    seenCursors.add(cursor);
  }
}

export function runDurableSync(options: DurableSyncOptions): Promise<DurableSyncResult> {
  const existing = running.get(options.namespace);
  if (existing?.isCurrent()) return existing.promise;
  const promise = (async () => {
    if (!navigator.locks) throw new SyncProtocolError("SYNC_LOCK_UNAVAILABLE");
    return navigator.locks.request("jobsim-sync|" + options.namespace, { signal: options.signal }, async () => {
      assertCurrent(options);
      try { return await run(options); }
      catch (error) {
        const code = codeOf(error);
        const resumable = ["SYNC_NO_PROGRESS", "SYNC_STREAM_INCOMPLETE", "SYNC_EVENT_TOO_LARGE", "SYNC_METADATA_TOO_LARGE"].includes(code) ||
          (error instanceof Object && "status" in error && error.status === 429);
        if (options.isCurrent() && !options.signal?.aborted && !resumable && !options.isTransportFailure?.(error)) {
          try { await restrictSyncProjection(options.namespace, options.binding, code, options.isCurrent, obsoleteCodes.has(code)); }
          catch { /* Keep the original protocol failure; the UI must still hide cloud content. */ }
          options.onRestriction?.(code);
        }
        throw error;
      }
    });
  })();
  running.set(options.namespace, { promise, isCurrent: () => !options.signal?.aborted && options.isCurrent() });
  void promise.finally(() => { if (running.get(options.namespace)?.promise === promise) running.delete(options.namespace); }).catch(() => {});
  return promise;
}
