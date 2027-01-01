// Created by Jobs on 2026年12月31日，星期四.
import { guardCompletedErasure } from "./AccountDeletionCleanup";
import { storageDatabase } from "./StorageDatabase";
import {
  authorization, createKeys, openEnvelope, requireValid, seal, verifyDevice,
  type Device, type LocalKeys, type VerifiedDevice, type ChatFile,
} from "./E2EEProtocol";
import type { Conversation, Message, Space } from "./types";

type Request = <T>(path: string, init?: RequestInit) => Promise<T>;
type RecordSet = { local: LocalKeys; pins: Record<string, string[]>; history: Record<string, Device> };
export type DevicePreview = { local: Device; personal: Device[]; chat: Device[]; missing: string[] };
type Roster = { items: Device[]; missing: string[] };
const post = (data: unknown) => ({ method: "POST", body: JSON.stringify(data) });
const fingerprint = (device: Device) => device.kid + "." + device.encryptionKey;
const keyFor = (namespace: string) => "e2ee-v1|" + namespace.split("|").slice(0, 3).join("|");

function deviceStorage(namespace: string, create?: LocalKeys, change?: (record: RecordSet) => void) {
  return storageDatabase.then(db => new Promise<RecordSet | undefined>((resolve, reject) => {
    const write = create || change;
    const tx = db.transaction("spaces", write ? "readwrite" : "readonly", { durability: "strict" });
    const store = tx.objectStore("spaces"), key = keyFor(namespace);
    guardCompletedErasure(store, namespace);
    const read = store.get(key);
    let current: RecordSet | undefined, failure: unknown;
    read.onsuccess = () => {
      try {
        current = read.result;
        if (!current && create) current = { local: create, history: {}, pins: {} };
        if (current && write) {
          change?.(current);
          store.put(current, key);
        }
      } catch (error) { failure = error; tx.abort(); }
    };
    tx.oncomplete = () => resolve(current);
    tx.onabort = () => reject(failure ?? tx.error ?? Error("E2EE_STORAGE"));
  }));
}

export class PrivateChat {
  private readonly userId: string;
  private readonly namespace: string;
  private readonly request: Request;
  private readonly current: () => boolean;
  private readonly resolved = new Map<string, Promise<VerifiedDevice>>();
  private reading?: Promise<RecordSet>;

  constructor(namespace: string, request: Request, current: () => boolean) {
    this.userId = namespace.split("|")[2];
    this.namespace = namespace;
    this.request = request;
    this.current = current;
  }

  private check() {
    if (!this.current()) throw new DOMException("Context changed", "AbortError");
  }
  private async read() {
    this.check();
    const state = await deviceStorage(this.namespace);
    this.check();
    if (state) {
      requireValid(state.local.userId === this.userId && !state.local.sign.extractable && !state.local.decrypt.extractable);
      return state;
    }
    const fresh = await createKeys(this.userId);
    this.check();
    // Concurrent tabs converge on the first committed key pair.
    const value = await deviceStorage(this.namespace, fresh);
    requireValid(value);
    this.check();
    return value;
  }
  private async record() {
    const state = await (this.reading ??= this.read());
    this.check();
    return state;
  }
  private async change(update: (record: RecordSet) => void) {
    const local = (await this.record()).local;
    const record = await deviceStorage(this.namespace, undefined, state => {
      this.check();
      requireValid(local.kid === state.local.kid);
      update(state);
    });
    requireValid(record);
    this.reading = Promise.resolve(record);
    this.check();
  }
  async enroll() {
    const { local } = await this.record();
    const { encryptionKey, signingKey, proof } = local;
    const device = await this.request<Device>("/e2ee/devices", post({ encryptionKey, signingKey, proof }));
    this.check();
    await verifyDevice(device);
    requireValid(device.userId === local.userId && device.kid === local.kid && encryptionKey === device.encryptionKey);
    this.check();
    return device;
  }
  private async roster(conversation: Conversation) {
    this.check();
    const roster = await this.request<Roster>("/conversations/" + encodeURIComponent(conversation.id) + "/e2ee", { cache: "no-store" });
    this.check();
    requireValid(Array.isArray(roster.items) && Array.isArray(roster.missing));
    const expected = new Set([...conversation.memberIds, this.userId]);
    const actual = new Set([...roster.items.map(d => d.userId), ...roster.missing]);
    requireValid(actual.size === expected.size && [...actual].every(id => expected.has(id)) &&
      roster.items.every(d => d.status === "active") &&
      new Set(roster.items.map(d => d.kid)).size === roster.items.length, "E2EE_CHANGED");
    const verified = await Promise.all(roster.items.map(verifyDevice));
    const { local } = await this.record();
    if (!roster.missing.includes(this.userId))
      requireValid(roster.items.some(d => d.kid === local.kid && d.encryptionKey === local.encryptionKey), "E2EE_PENDING");
    this.check();
    return { ...roster, verified };
  }
  async inspect(conversation?: Conversation): Promise<DevicePreview> {
    const local = await this.enroll();
    const { items } = await this.request<{ items: Device[] }>("/e2ee/devices", { cache: "no-store" });
    requireValid(items.every(d => d.userId === local.userId) && items.some(d => d.kid === local.kid));
    await Promise.all(items.map(verifyDevice));
    this.check();
    const roster = conversation && local.status === "active" ? await this.roster(conversation) : undefined;
    return { local, personal: items, chat: roster?.items ?? [], missing: roster?.missing ?? [] };
  }
  async authorize(target: Device, action: "approve" | "revoke") {
    const signed = await authorization((await this.record()).local, target, action);
    this.check();
    const result = await this.request<{ ok: boolean }>("/e2ee/authorize", post(signed));
    requireValid(result.ok === true);
    this.check();
  }
  private async pin(active: Device[], confirmed: boolean) {
    const groups = new Map<string, string[]>();
    for (const d of active) {
      const keys = groups.get(d.userId) ?? [];
      keys.push(fingerprint(d));
      groups.set(d.userId, keys);
    }
    await this.change(state => {
      for (const [id, keys] of groups) {
        keys.sort();
        const old = state.pins[id];
        if (!confirmed) {
          if (old) requireValid(JSON.stringify(old) === JSON.stringify(keys), "E2EE_CHANGED");
          else if (id === this.userId) requireValid(keys.length === 1 && keys[0].startsWith(state.local.kid + "."), "E2EE_CHANGED");
        }
        state.pins[id] = keys;
      }
      for (const device of active) state.history[device.kid] = device;
    });
  }
  async confirmRoster(conversation: Conversation, preview: DevicePreview) {
    const list = await this.roster(conversation);
    const compare = (devices: Device[]) => JSON.stringify(devices.map(d => d.userId + "." + fingerprint(d)).sort());
    requireValid(!list.missing.length && compare(list.items) === compare(preview.chat), "E2EE_CHANGED");
    await this.pin(list.items, true);
  }
  async protect(conversation: Conversation, message: Message, file?: ChatFile) {
    requireValid(conversation.id === message.conversationId && message.senderId === this.userId && message.type === "text");
    const device = await this.enroll();
    requireValid(device.status === "active", device.status === "pending" ? "E2EE_PENDING" : "E2EE_REVOKED");
    const roster = await this.roster(conversation);
    requireValid(!roster.missing.length, "E2EE_MISSING");
    await this.pin(roster.items, false);
    const { local } = await this.record();
    const wire = await seal(local, roster.verified, message, message.text, file);
    this.check();
    return wire;
  }
  private async signer(kid: string) {
    const state = await this.record();
    if (state.local.kid === kid) return verifyDevice({ ...state.local, status: "active" });
    if (state.history[kid]) return verifyDevice(state.history[kid]);
    const device = await this.request<Device>("/e2ee/keys/" + kid, { cache: "no-store" });
    this.check();
    requireValid(device.kid === kid && device.status === "active" && device.userId !== this.userId);
    const verified = await verifyDevice(device);
    requireValid(!state.pins[device.userId] || state.pins[device.userId].includes(fingerprint(device)), "E2EE_CHANGED");
    return verified;
  }
  async open(message: Message): Promise<Message> {
    if (message.deleted || message.contentUnavailable || message.forwardUnavailable || typeof message.text !== "string") return message;
    if (!message.text.startsWith("JIM1.")) return { ...message, e2eeState: "legacy" };
    try {
      requireValid(message.type === "text" && !message.attachmentId && !message.forwarded);
      const state = await this.record();
      let sender: Device | undefined;
      const { text, file } = await openEnvelope(state.local, message, message.text, async kid => {
        let stored = this.resolved.get(kid);
        if (!stored) {
          stored = this.signer(kid);
          this.resolved.set(kid, stored);
        }
        const signer = await stored.catch(error => { this.resolved.delete(kid); throw error; });
        sender = signer.device;
        return signer;
      });
      requireValid(sender);
      if (sender.userId !== this.userId && !state.history[sender.kid]) await this.pin([sender], false);
      this.check();
      return { ...message, text, e2eeFile: file, e2eeState: "verified", e2eeWire: message.text };
    } catch {
      this.check();
      return { ...message, text: "", attachmentId: undefined, attachmentURL: undefined, e2eeState: "locked", e2eeWire: message.text };
    }
  }
  async openSpace(space: Space) {
    const messages: Space["messages"] = {};
    for (const [id, rows] of Object.entries(space.messages)) {
      const output: Message[] = [];
      for (let i = 0; i < rows.length; i += 10) {
        output.push(...await Promise.all(rows.slice(i, i + 10).map(row => row.e2eeState === "verified" ? row :
          this.open(row.e2eeWire ? { ...row, text: row.e2eeWire } : row))));
      }
      messages[id] = output;
    }
    return { ...space, messages };
  }
}

// Keep legacy outboxes, side channels and result probes from uploading plaintext.
export function requireProtectedWrite(path: string, options: RequestInit) {
  const route = path.split("?")[0], method = (options.method ?? "GET").toUpperCase();
  if (route === "/search") throw Error("E2EE_REQUIRED");
  if (method === "GET" || method === "HEAD") return;
  if (/^\/conversations\/[^/]+\/(messages|message-results)$/.test(route)) {
    requireValid(method === "POST" && typeof options.body === "string", "E2EE_REQUIRED");
    const body = JSON.parse(options.body);
    const allowed = new Set(["clientMsgId", "restoreEpoch", "type", "text", "sendAdmission", "mentionedUserIds", "mentionAll", "replyToId"]);
    requireValid(body?.type === "text" && Object.keys(body).every(key => allowed.has(key)) &&
      typeof body.text === "string" && body.text.length <= 900 * 1024 && /^JIM1\.[\w-]{1,2048}\.[\w-]+\.[\w-]{342}$/.test(body.text), "E2EE_REQUIRED");
  }
  if (method === "PATCH" && /^\/messages\/[^/]+$/.test(route) ||
      /^\/conversations\/[^/]+\/draft(?:-results)?$/.test(route) ||
      /^\/media(?:$|\/video-uploads(?:\/|$)|\/upload-results$)/.test(route) ||
      route === "/sync/migrations") throw Error("E2EE_REQUIRED");
}
