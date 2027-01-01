const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const Module = require('node:module');
const { ApiFailure } = require(process.env.JOBS_IM_HARMONY_HOST_MODELS);

function fixture() {
  const calls = [], opened = [], closed = [];
  let fileBody = '';
  let stamp = 'original-family', token = 'original-at', refreshes = 0, rejections = 0;
  let respond = async request => ({ statusCode: 200, headers: {}, body: new ArrayBuffer(1), toString: () => JSON.stringify({ ok: true }) });
  class Request { constructor(url, method, headers, body) { Object.assign(this, { url, method, headers, body }); } }
  const rcp = { Request, MultipartForm: class { constructor(fields) { this.fields = fields; } }, createSession: configuration => ({
    fetch: async request => { calls.push({ request, configuration }); return respond(request); }, close: () => closed.push(true)
  }) };
  const file = { OpenMode: { READ_ONLY: 0, CREATE: 1, WRITE_ONLY: 2, TRUNC: 4 },
    openSync: path => { opened.push(path); fileBody = ''; return { fd: 1 }; }, statSync: () => ({ size: 4 }),
    readSync: (fd, buffer) => buffer.byteLength, readTextSync: () => fileBody,
    writeSync: (fd, buffer) => { fileBody += new TextDecoder().decode(buffer); return buffer.byteLength; }, closeSync: () => {} };
  const compiled = process.env.JOBS_IM_HARMONY_HOST_API;
  const module = new Module(compiled);
  module.filename = compiled;
  const nativeRequire = Module.createRequire(compiled);
  module.require = id => {
    if (id === '@kit.RemoteCommunicationKit') return { rcp };
    if (id === '@ohos.file.fs') return { default: file };
    if (id === '@ohos.security.cryptoFramework') {
      return { default: { createMd: () => { throw Error('Unexpected digest in authentication fixture'); } } };
    }
    return nativeRequire(id);
  };
  module._compile(fs.readFileSync(compiled, 'utf8'), compiled);
  const hooks = { stamp: () => stamp, before: async original => { assert.equal(original, stamp); return token; },
    refresh: async old => { assert.equal(old, 'original-at'); refreshes++; token = 'rotated-at'; return token; }, rejected: async () => { rejections++; } };
  const api = new module.exports.Api('https://instance.example.test', 'unused-at', '/private/instance-ca.pem', hooks);
  return { api, calls, opened, closed, get refreshes() { return refreshes; }, get rejections() { return rejections; },
    set respond(value) { respond = value; }, set stamp(value) { stamp = value; } };
}
function expired() { return { statusCode: 401, toString: () => JSON.stringify({ error: { code: 'ACCESS_EXPIRED' } }) }; }

test('business JSON, attachment and avatar share one expiry coordination path', async () => {
  for (const run of [api => api.request('/me'), api => api.download('/messages/original/attachment'), api => api.avatar('/private/avatar', 'same-request', '7', { check() {} })]) {
    const f = fixture();
    f.respond = async request => request.headers.Authorization === 'Bearer original-at' ? expired() : ({ statusCode: 200, headers: { 'content-type': 'application/octet-stream' }, body: new ArrayBuffer(3), toString: () => '{"ok":true}' });
    await run(f.api);
    assert.equal(f.refreshes, 1); assert.equal(f.calls.length, 2); assert.equal(f.closed.length, 2);
    assert.equal(f.calls[1].request.headers.Authorization, 'Bearer rotated-at');
    assert.equal(f.calls[0].configuration.requestConfiguration.transfer.autoRedirect, false);
    assert.deepEqual(f.calls[0].configuration.requestConfiguration.security.remoteValidation, { filePath: '/private/instance-ca.pem' });
    if (f.calls[0].request.body?.fields?.requestId) assert.equal(f.calls[1].request.body.fields.requestId, 'same-request');
  }
});
test('old poster is authenticated but chat uploads and cleartext writes stop before transport', async () => {
  const f = fixture();
  const family = '11774ec9-35d4-47a7-8a38-395fe3119eba';
  const id = 'bc8c18f8-46a1-4a2d-a94a-9081192043f7';
  await f.api.download('/media/' + id + '/poster');
  const chunk = new ArrayBuffer(2);
  await assert.rejects(f.api.chatVideoRequest('/' + id + '?offset=4', 'PUT', family, chunk, 'application/octet-stream', () => true), /E2EE_REQUIRED/);
  await assert.rejects(f.api.upload('/private/file'), /E2EE_REQUIRED/);
  for(const [route,verb] of [['/conversations/x/messages','POST'],['/conversations/x/message-results','POST'],
      ['/messages/x','PATCH'],['/conversations/x/draft','PUT'],['/conversations/x/draft-results','POST'],['/search?q=test','GET']]) {
    await assert.rejects(f.api.request(route,verb,JSON.stringify({method:'PUT',type:'text',text:'unsealed'})), /E2EE_REQUIRED/);
  }
  await assert.rejects(f.api.migration('/sync/migrations','POST','{}',family), /E2EE_REQUIRED/);
  assert.equal(f.calls[0].request.url, 'https://instance.example.test/api/media/' + id + '/poster');
  assert.equal(f.calls[0].request.headers.Authorization, 'Bearer original-at');
  await assert.rejects(f.api.chatVideoRequest('/../other', 'PUT', family, chunk, 'application/octet-stream', () => true));
  await assert.rejects(f.api.chatVideoRequest('/' + id + '?offset=4', 'PUT', family, chunk, 'application/octet-stream', () => false));
  assert.equal(f.calls.length, 1);
});
test('streamed video retries the same private path after explicit access expiry', async () => {
  const f = fixture();
  const path = '/media/bc8c18f8-46a1-4a2d-a94a-9081192043f7';
  f.respond = async request => {
    if (request.headers.Authorization === 'Bearer original-at') {
      request.destination(new TextEncoder().encode('{"error":{"code":"ACCESS_EXPIRED"}}').buffer);
      return { statusCode: 401, headers: {}, toString: () => '' };
    }
    request.destination(new ArrayBuffer(8));
    return { statusCode: 200, headers: { 'content-type': 'video/mp4', 'content-length': '8' }, toString: () => '' };
  };
  assert.equal(await f.api.downloadChatVideo(path, '/private/video', () => true), 'video/mp4');
  assert.equal(f.refreshes, 1);
  assert.deepEqual(f.calls.map(call => call.request.url), Array(2).fill('https://instance.example.test/api' + path));
  assert.equal(f.calls[1].request.headers.Authorization, 'Bearer rotated-at');
  assert.deepEqual(f.opened, ['/private/video', '/private/video']);
});
test('retired API binding stops before file read and network', async () => {
  const f = fixture(); f.stamp = 'new-device';
  await assert.rejects(f.api.upload('/private/file'));
  assert.equal(f.opened.length, 0); assert.equal(f.calls.length, 0);
});
test('late successful business response cannot cross a new session namespace', async () => {
  const f = fixture(); f.respond = async () => { f.stamp = 'new-device'; return { statusCode: 200, toString: () => '{"old":true}' }; };
  await assert.rejects(f.api.request('/me'), /SESSION_SCOPE_CHANGED/); assert.equal(f.refreshes, 0);
});
test('transport unknown never consumes a refresh token or silently repeats a write', async () => {
  const f = fixture(); f.respond = async () => { throw Error('transport fixture'); };
  await assert.rejects(f.api.request('/messages', 'POST', '{"clientMsgId":"original"}'), error => error instanceof ApiFailure && error.code === 'TRANSPORT_UNKNOWN');
  assert.equal(f.calls.length, 1); assert.equal(f.refreshes, 0); assert.equal(f.rejections, 0);
});
test('public initial authentication never attaches an existing access token', async () => {
  const f = fixture(); await f.api.request('/auth/reauthenticate', 'POST', '{}');
  assert.equal(f.calls.length, 1); assert.equal(f.calls[0].request.headers.Authorization, undefined); assert.equal(f.refreshes, 0);
});

test('registration requests have no session while profile binding uses the signed-in family', async () => {
  const f = fixture()
  for (const path of ['/auth/captcha', '/auth/contact/send', '/auth/contact/verify', '/me/contact-bindings/challenges']) {
    await f.api.request(path, 'POST', '{}')
  }
  assert.deepEqual(f.calls.map(call => call.request.headers.Authorization), [undefined, undefined, undefined, 'Bearer original-at'])
})

test('native visitor support uses instance trust and isolated consultation cookies only', async () => {
  const f = fixture()
  const value = '__Secure-jobsim_consultation_' + 'a'.repeat(16) + '=' + 'b'.repeat(43)
  f.respond = async () => ({ statusCode: 201, headers: {'set-cookie': [value+'; Secure; HttpOnly']}, toString: ()=>'{}' })
  await f.api.visitor('', '{}')
  await f.api.visitor('/history')
  await f.api.visitor('/messages', '{}')
  assert.deepEqual(f.calls.map(call=>call.request.headers.Cookie), [undefined,value,value])
  for(const call of f.calls) {
    assert.equal(call.request.headers.Authorization,undefined)
    assert.equal(call.request.headers.Origin,'https://instance.example.test')
    assert.equal(call.request.headers['X-JobsIM-Website'],'contact')
    assert.equal(call.configuration.requestConfiguration.transfer.autoRedirect,false)
    assert.equal(call.configuration.requestConfiguration.security.remoteValidation.filePath,'/private/instance-ca.pem')
  }
  await assert.rejects(f.api.visitor('/auth/register'))
  await f.api.request('/me')
  assert.equal(f.calls[3].request.headers.Cookie, undefined)
})
