/** Run against the exact binary delivered to Web hosts. */
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { performance } from 'node:perf_hooks';

const module = new WebAssembly.Module(readFileSync(new URL('../Dist/remote.wasm', import.meta.url)));
assert.deepEqual(WebAssembly.Module.imports(module), []);
const api = new WebAssembly.Instance(module).exports;
const { jr_new: create, jr_start: start, jr_state: state, jr_request: request, jr_deny: deny,
  jr_grant: grant, jr_accept: accept, jr_revoke: revoke, jr_stop: stop, jr_free: free,
  jr_map: map, jr_pixel: pixel } = api;

const h = create();
assert(h > 0);
assert.equal(state(h, 0), 0);
assert.equal(request(h), 0);
assert.equal(grant(h, 0, 1), 0);
assert.equal(start(h), 1);
assert.equal(start(h), 1);
assert.equal(state(h, 0), 1);
assert.equal(request(h), 1);
assert.equal(state(h, 0), 2);
assert.equal(deny(h), 1);
assert.equal(grant(h, 1, 100), 0);
assert.equal(request(h), 1);
for (const [now, ttl] of [[NaN, 1], [Infinity, 1], [-1, 1], [0, NaN], [0, Infinity], [0, 0], [0, -1], [0, 3600001]]) {
  assert.equal(grant(h, now, ttl), 0);
}
const first = grant(h, 10, 20);
assert(first > 0);
assert.equal(grant(h, 11, 20), 0);
assert.equal(state(h, 11), 3);
assert.equal(accept(h, first, 0, 11), 0);
assert.equal(accept(h, first, 2, 11), 1);
assert.equal(accept(h, first, 2, 11), 0);
assert.equal(accept(h, first, 1, 11), 0);
assert.equal(accept(h, first, 3, 30), 0);
assert.equal(state(h, 30), 1);
for (const now of [0, NaN, Infinity, 80]) {
  assert.equal(request(h), 1);
  const id = grant(h, 40, 40);
  assert(id > first);
  assert.equal(accept(h, id, 1, now), 0);
  assert.equal(state(h, 41), 1);
}
request(h);
const second = grant(h, 50, 20);
assert(second > first);
assert.equal(accept(h, first, 7, 51), 0);
assert.equal(accept(h, second, 1, 52), 1);
assert.equal(revoke(h), 1);
assert.equal(state(h, 53), 1);
assert.equal(accept(h, second, 2, 54), 0);
assert.equal(stop(h), 1);
assert.equal(stop(h), 1);
assert.equal(state(h, 55), 0);
assert.equal(free(h), 1);
assert.equal(free(h), 0);
assert.equal(start(h), 0);
assert.equal(start(0), 0);
assert.equal(start(-1), 0);

const handles = Array.from({ length: 256 }, () => create());
assert(handles.every(v => v > 0));
assert.equal(new Set(handles).size, 256);
assert.equal(create(), 0);
assert.equal(start(h), 0);
const grants = handles.map(v => { start(v); request(v); return grant(v, 1, 500); });
assert.equal(new Set(grants).size, 256);
assert(!grants.includes(0));
for (const [i, v] of handles.entries()) {
  assert.equal(accept(v, grants[(i + 1) % 256], 1, 1), 0);
  assert.equal(accept(v, grants[i], 1, 2), 1);
  assert.equal(free(v), 1);
}
for (const [v, size] of [[-1, 4], [1, 0], [5, 4], [NaN, 1], [1, Infinity]]) {
  assert.equal(map(v, size), -1);
}
assert.equal(map(1, 4), 0.25);
assert.equal(pixel(0, 10), 0);
assert.equal(pixel(0.25, 8), 2);
assert.equal(pixel(1, 8), 7);
assert.equal(pixel(1.5, 3), -1);
assert.equal(pixel(0.5, 0), -1);
assert.equal(pixel(NaN, 5), -1);

const runs = 100000;
const events = 20;
const t0 = performance.now();
let accepted = 0;
let blocked = 0;
for (let i = 0; i < runs; i++) {
  const handle = create();
  start(handle);
  request(handle);
  const revision = grant(handle, 0, 500);
  for (let n = 1; n <= events; n++) {
    accepted += accept(handle, revision, n, n);
  }
  revoke(handle);
  blocked += 1 - accept(handle, revision, events + 1, events + 1);
  stop(handle);
  assert.equal(free(handle), 1);
}
const elapsedMs = Number((performance.now() - t0).toFixed(2));
assert.equal(accepted, runs * events);
assert.equal(blocked, runs);
console.log(JSON.stringify({ runtime: process.version, target: 'wasm', runs, accepted, blocked, elapsedMs }));
