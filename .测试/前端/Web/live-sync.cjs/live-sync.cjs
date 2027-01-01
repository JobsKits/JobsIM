// Created by Jobs on 2026年11月24日，星期二.
const assert = require("node:assert/strict");
const { test } = require("node:test");
const path = require("node:path");
const { pathToFileURL } = require("node:url");

const source = name => import(pathToFileURL(path.resolve(__dirname, "../../../../项目代码/大前端代码/PC／Web端代码/Web/Src", name)).href);
const flush = () => new Promise(resolve => setImmediate(resolve));
const deferred = () => {
  let finish;
  const promise = new Promise(resolve => { finish = resolve; });
  return { promise, finish };
};
const validWake = '{"type":"sync_available","version":1}';

function mockSocket(protocol = "jobsim-sync-v1") {
  return { protocol, closed: false, onopen: null, onmessage: null, onclose: null, onerror: null, close() { this.closed = true; } };
}

test("same-origin WSS offers family binding and no query or fragment", async t => {
  const { syncSocketFactory } = await source("LiveSync.ts");
  const family = "9af12535-e9b0-4234-bafb-b7a492dcbc33";
  const factory = t.mock.method(globalThis, "WebSocket", function (url, protocols) { return { url, protocols }; });
  assert.equal(syncSocketFactory(new URL("http://localhost:5173/app"), family), undefined);
  assert.equal(syncSocketFactory(new URL("https://localhost:5173/app"), "old-family"), undefined);
  const socket = syncSocketFactory(new URL("https://localhost:5173/app?history=1#messages"), family)();
  assert.equal(socket.url.href, "wss://localhost:5173/api/sync/live");
  assert.deepEqual(socket.protocols, ["jobsim-sync-v1", "jobsim-family." + family]);
  assert.equal(factory.mock.callCount(), 1);
});

test("open and a burst of validated hints request one follow-up to active authority fetch", async t => {
  const { createLiveSync } = await source("LiveSync.ts");
  const socket = mockSocket(), pulls = [];
  const channel = createLiveSync({ isCurrent: () => true, connect: () => socket, pull: signal => {
    const fetch = deferred();
    pulls.push({ ...fetch, signal });
    return fetch.promise;
  } });
  t.after(channel.dispose);
  channel.resume();
  socket.onopen();
  for (let index = 0; index < 25; index++) socket.onmessage({ data: validWake });
  assert.equal(pulls.length, 1);
  pulls[0].finish({});
  await flush();
  assert.equal(pulls.length, 2);
  pulls[1].finish({});
  await flush();
  for (const data of ["{", new Blob([validWake]), '{"type":"sync_available","version":2}', '{"type":"sync_available","version":1,"cursor":"999"}']) socket.onmessage({ data });
  assert.equal(pulls.length, 2);
});

test("losing foreground closes socket, aborts pull, and fences a late old callback", async t => {
  const { createLiveSync } = await source("LiveSync.ts");
  const sockets = [], pulls = [];
  const channel = createLiveSync({ isCurrent: () => true, pull: signal => {
    const fetch = deferred();
    pulls.push({ ...fetch, signal });
    return fetch.promise;
  }, connect: () => { const socket = mockSocket(); sockets.push(socket); return socket; } });
  t.after(channel.dispose);
  channel.resume();
  const obsolete = sockets[0].onopen;
  channel.pause();
  assert.ok(sockets[0].closed && pulls[0].signal.aborted);
  channel.resume();
  obsolete();
  assert.equal(pulls.length, 1);
  pulls[0].finish({ blocked: true });
  await flush();
  assert.equal(pulls.length, 2);
  assert.equal(sockets.length, 2);
  assert.ok(!pulls[1].signal.aborted);
  pulls[1].finish({});
});

test("terminal authority response closes the context, including after resume and network events", async t => {
  const { createLiveSync } = await source("LiveSync.ts");
  const pull = t.mock.fn(async () => ({ blocked: true }));
  const socket = mockSocket();
  const connect = t.mock.fn(() => socket);
  const channel = createLiveSync({ isCurrent: () => true, pull, connect });
  t.after(channel.dispose);
  channel.resume();
  await flush();
  assert.ok(socket.closed);
  channel.resume();
  channel.online();
  await channel.request();
  assert.equal(pull.mock.callCount(), 1);
  assert.equal(connect.mock.callCount(), 1);
});

test("unsupported protocol and silent transport retain bounded HTTPS polling", async t => {
  const { createLiveSync } = await source("LiveSync.ts");
  t.mock.timers.enable({ apis: ["setTimeout", "Date"], now: 10_000 });
  t.mock.method(Math, "random", () => 0.75);
  const sockets = [];
  const pull = t.mock.fn(async () => ({}));
  const channel = createLiveSync({ isCurrent: () => true, pull, connect: () => { const socket = mockSocket("unexpected"); sockets.push(socket); return socket; } });
  t.after(channel.dispose);
  channel.resume();
  await flush();
  sockets[0].onopen();
  assert.ok(sockets[0].closed);
  t.mock.timers.tick(749);
  assert.equal(sockets.length, 1);
  t.mock.timers.tick(1);
  assert.equal(sockets.length, 2);
  t.mock.timers.tick(2250);
  await flush();
  assert.equal(pull.mock.callCount(), 2);
});

test("Retry-After suppresses hints and bounded polling until its time", async t => {
  const { createLiveSync } = await source("LiveSync.ts");
  t.mock.timers.enable({ apis: ["setTimeout", "Date"], now: 10_000 });
  const pull = t.mock.fn(async () => ({ retryAfterMs: 10_000 }));
  const socket = mockSocket();
  const channel = createLiveSync({ isCurrent: () => true, pull, connect: () => socket });
  t.after(channel.dispose);
  channel.resume();
  socket.onopen();
  await flush();
  socket.onmessage({ data: validWake });
  t.mock.timers.tick(9999);
  assert.equal(pull.mock.callCount(), 1);
  t.mock.timers.tick(1);
  await flush();
  assert.equal(pull.mock.callCount(), 2);
});

test("healthy transport still reconciles joined streams and revalidates after loss", async t => {
  const { createLiveSync } = await source("LiveSync.ts");
  t.mock.timers.enable({ apis: ["setTimeout", "Date"], now: 10_000 });
  let blocked = false;
  const pull = t.mock.fn(async () => ({ blocked }));
  const socket = mockSocket();
  const connect = t.mock.fn(() => socket);
  const channel = createLiveSync({ isCurrent: () => true, pull, connect });
  t.after(channel.dispose);
  channel.resume();
  socket.onopen();
  await flush();
  assert.equal(pull.mock.callCount(), 2);
  t.mock.timers.tick(29_999);
  assert.equal(pull.mock.callCount(), 2);
  t.mock.timers.tick(1);
  await flush();
  assert.equal(pull.mock.callCount(), 3);
  blocked = true;
  socket.onclose();
  await flush();
  assert.equal(pull.mock.callCount(), 4);
  t.mock.timers.tick(99_999);
  assert.equal(connect.mock.callCount(), 1);
});

test("new messages count unique appended authority IDs, retaining edits and dropping revoked IDs", async () => {
  const { appendedMessageIds } = await source("ThreadViewport.ts");
  const row = (id, seq, attributes = {}) => ({ id, sequence: seq, ...attributes });
  const prior = [row("old", "9007199254740993"), row("pending", "9999999999999999999", { pending: true })];
  const newMessage = row("new", "9007199254740994");
  const current = [row("backfill", "9007199254740992"), row("old", "9007199254740993", { version: "2" }), newMessage, newMessage, row("inaccessible", "9007199254740995", { contentUnavailable: true })];
  const unseen = appendedMessageIds(prior, current, new Set());
  assert.deepEqual([...unseen], ["new"]);
  const removed = [...current.filter(value => value.id !== "new"), { ...newMessage, deleted: true }];
  assert.equal(appendedMessageIds(current, removed, unseen).size, 0);
  assert.equal(appendedMessageIds([], current, new Set()).size, 0);
});

test("new message prompt localizes singular, plural and counts", async () => {
  const { newMessagesLabel } = await source("ThreadViewport.ts");
  assert.equal(newMessagesLabel("zh-CN", 2), "有 2 条新消息");
  assert.equal(newMessagesLabel("en", 1), "1 new message");
  assert.equal(newMessagesLabel("en", 2), "2 new messages");
  assert.equal(newMessagesLabel("ru", 22), "22 новых сообщения");
  for (const locale of ["zh-CN", "zh-TW", "bo", "en", "ja", "fr", "es", "de", "ru", "ko"]) assert.match(newMessagesLabel(locale, 3), /3/);
});

test("unfinished rounds yield, coalesce wakes and stop at an account boundary", async t => {
  const { createLiveSync } = await source("LiveSync.ts");
  t.mock.timers.enable({ apis: ["setTimeout", "Date"], now: 10_000 });
  let pulls = 0, current = true;
  const sync = createLiveSync({ isCurrent: () => current, pull: async () => {
    pulls++;
    return { hasMore: true };
  } });
  t.after(sync.dispose);
  sync.resume();
  for (let i=0; i<12; i++) void sync.request();
  await flush();
  t.mock.timers.tick(49);
  assert.equal(pulls, 1);
  t.mock.timers.tick(1);
  await flush();
  assert.equal(pulls, 2);
  current = false;
  t.mock.timers.tick(60_000);
  assert.equal(pulls, 2);
});
