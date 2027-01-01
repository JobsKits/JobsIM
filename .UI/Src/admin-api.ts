// 本页内存中的样例接口。没有默认网络回退，未映射的动作显示不可用。
import { ApiError, createLogSample } from "../../.官网/Src/log-samples.js";
import { editionSettings } from "./admin-edition";

export { ApiError };

const owner = { revision: 1, auth: { deploymentId: "preview" } };
export const authSnapshot = () => owner;
export const authSnapshotCurrent = (value: unknown) => value === owner;
export const json = (method: string, data: unknown) => ({ method, body: JSON.stringify(data) });

const start = Date.now();
const time = (minutes: number) => new Date(start - 60000 * minutes).toISOString();
const uuid = (n: number) => "a" + String(n).padStart(7, "0") + "-0100-4000-8000-" + String(n).padStart(12, "0");
const names = ["JobsIM", "Lin", "Alex", "周帆", "Vera", "Tenzin", "Léa", "Celia", "水野", "姜晓", "Martin", "Jin"];
const accounts = Array.from({ length: 36 }, (_, i) => ({
  id: uuid(i + 1),
  username: ["admin", "lin", "alex"][i] ?? "member" + (i + 1),
  displayName: names[i] ?? "",
  admin: i === 0,
  state: i === 4 ? "banned" : "active",
  version: "1",
  registeredAt: time(16 + i * 775),
  online: i % 3 !== 1,
}));
export const actor = accounts[0];
export type Edition = {
  features: Record<string, boolean>;
  notify?: (features: Record<string, boolean>) => void;
  request?: (path: string, method: string, params: URLSearchParams, data: unknown, features: Record<string, boolean>) => unknown;
};
const edition: Edition = editionSettings(accounts, ApiError);
const features: Record<string, boolean> = {
  groups: true, media: true, search: true, reactions: true, favorites: true, pins: true,
  registration: true, email_otp: false, sms_otp: false, registration_captcha: false,
  ...edition.features,
};
const versions = Object.fromEntries(Object.keys(features).map(key => [key, "1"]));
let splash: { contentType: string; data: string } | null = null;

function monitor() {
  const roles = ["gateway", "identity", "directory", "conversation", "message", "media", "control", "journal", "governance", "sync"];
  const registered = accounts.length;
  const online = accounts.filter(person => person.online).length;
  return {
    checkedAt: new Date().toISOString(),
    users: { registered, online, offline: registered - online },
    services: roles.map((role, i) => ({
      role,
      status: role === "message" ? "overloaded" : role === "sync" ? "failed" : "healthy",
      stage: role === "message" ? "pool" : role === "sync" ? "jetstream" : "ok",
      latencyMs: [6, 9, 11, 13, 320, 42, 8, 12, 17, 700][i],
    })),
  };
}

// 模拟管理员尚未配置公司视图的实例，独立客服演示仍按各自的视图查询。
const logRequest = createLogSample(accounts);

const reports = ["群内重复发布推广信息", "昵称与他人相似", "未经同意添加好友"].map((reason, i) => ({
  id: uuid(301 + i), reason, state: ["pending", "reviewed", "dismissed"][i], version: "1",
  reporterId: accounts[1 + i].id, targetId: accounts[4 + i].id, targetUserId: accounts[4 + i].id, targetType: "user",
}));

type Attachment = { id: string; name: string; size: number };
type Message = { id: string; text: string; own: boolean; createdAt: string; attachments?: Attachment[] };
const files = new Map<string, { name: string; chunks: Blob[] }>();
const inbox = new Map<string, Message[]>([
  [uuid(101), [{ id: uuid(201), text: "可以在手机和电脑上同时使用吗？", own: false, createdAt: time(3) }]],
  [uuid(102), [{ id: uuid(202), text: "How can I change my display name?", own: false, createdAt: time(15) }]],
]);

export async function apiBytes(path: string) {
  const file = files.get(path.split("/").at(-1)!);
  if (file) return new Blob(file.chunks);
  throw new ApiError(404, "NOT_FOUND");
}
export const apiBoundedBytes = apiBytes;

function contact(path: string, params: URLSearchParams, { body, method }: RequestInit) {
  const [, , , thread, action, id, , index] = path.split("/");
  if (!thread) {
    return { items: [...inbox].map(([id, messages]) => {
      const last = messages.at(-1)!;
      return { id, waiting: !last.own, updatedAt: last.createdAt };
    }).sort((a, b) => b.updatedAt.localeCompare(a.updatedAt)) };
  }
  const messages = inbox.get(thread);
  if (!messages) throw new ApiError(404, "NOT_FOUND");
  if (action === "history") return { items: messages };
  if (action === "attachments" && method === "DELETE") return files.delete(id);
  if (action === "attachments" && body instanceof Blob) {
    const file = files.get(id) ?? { name: params.get("name")!, chunks: [] };
    file.chunks[Number(index)] = body;
    files.set(id, file);
    return;
  }
  if (action === "reply") {
    const { text, clientId, attachments } = JSON.parse(String(body));
    messages.push({
      id: clientId, text, own: true, createdAt: new Date().toISOString(),
      attachments: attachments.map((id: string) => {
        const file = files.get(id)!;
        return { id, name: file.name, size: file.chunks.reduce((sum, blob) => sum + blob.size, 0) };
      }),
    });
    return { id: clientId };
  }
  throw new ApiError(404, "NOT_FOUND");
}

function route(input: string, options: RequestInit) {
  const [path, query] = input.split("?");
  const params = new URLSearchParams(query);
  const method = options.method ?? "GET";
  const data = typeof options.body === "string" ? JSON.parse(options.body) : {};
  if (path.startsWith("/support/logs/")) return logRequest(path, data);
  switch (path) {
    case "/admin/monitor": return monitor();
    case "/admin/users":
    case "/admin/users/registered": {
      const q = params.get("q")?.trim().toLowerCase().replace(/^@/, "") || "";
      const all = accounts.filter(user => [user.username, user.id, user.displayName].some(value => value.toLowerCase().includes(q)));
      const offset = (Number(params.get("page") || 1) - 1) * 20;
      return { total: all.length, items: path === "/admin/users" ? all : all.slice(offset, offset + 20) };
    }
    case "/capabilities": return { features: { ...features }, versions: { ...versions } };
    case "/auth/step-up": return { authorizationId: "preview-" + data.requestId };
    case "/splash": return { deploymentId: owner.auth.deploymentId, image: splash };
    case "/admin/splash": splash = method === "DELETE" ? null : data; return;
    case "/admin/reports": return {
      items: reports.filter(report => (["reporterId", "targetUserId"] as const).every(key =>
        !params.get(key) || params.get(key)!.toLowerCase() === report[key])).map(report => ({ ...report })),
    };
  }
  if (path.startsWith("/admin/website-contact")) return contact(path, params, options);
  if (path.startsWith("/admin/membership") && edition.request) {
    return edition.request(path, method, params, data, features);
  }
  if (path.startsWith("/capabilities/") && method === "PUT") {
    const name = path.split("/")[2];
    if (!Object.hasOwn(versions, name) || versions[name] !== data.expectedVersion) throw new ApiError(409, "VERSION_CONFLICT");
    features[name] = data.enabled;
    versions[name] = String(Number(versions[name]) + 1);
    if (name === "search" || name === "favorites") edition.notify?.(features);
    return { name, version: versions[name], enabled: data.enabled, requestId: data.requestId };
  }
  if (path.startsWith("/admin/users/") && path.endsWith("/state") && method === "PATCH") {
    const account = accounts.find(row => row.id === path.split("/")[3]);
    if (!account || account.admin) throw new ApiError(403, "FORBIDDEN");
    Object.assign(account, {
      state: data.state, stateBeforeTombstone: account.state,
      online: account.online && data.state === "active", version: String(Number(account.version) + 1),
    });
    return;
  }
  if (path.startsWith("/admin/reports/")) {
    const report = reports.find(row => row.id === path.split("/")[3]);
    if (!report) throw new ApiError(404, "NOT_FOUND");
    if (method === "PATCH") {
      report.state = data.state;
      report.version = String(Number(report.version) + 1);
      return;
    }
    return { report: { ...report }, includesWholeConversation: false, evidence: [], selectedMessages: [] };
  }
  throw new ApiError(404, "NOT_FOUND");
}

export async function api(input: string, options: RequestInit = {}) {
  options.signal?.throwIfAborted();
  return route(input, options);
}
