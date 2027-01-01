// Created by Jobs on 2026年12月31日，星期四.
// Browser WebCrypto and the real React message paths, with isolated, in-memory API fixtures.
const { chromium } = require(process.env.JOBSIM_PLAYWRIGHT_MODULE || "playwright");
const { installChatFixture } = require("../会话接口夹具.cjs");
const { createHash, randomUUID, generateKeyPairSync, sign, verify, createPublicKey, privateDecrypt, publicEncrypt, randomBytes, createDecipheriv, createCipheriv } = require("node:crypto");
const assert = require("node:assert/strict");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path");
const { pathToFileURL } = require("node:url");

const web = path.resolve(__dirname, "../../../../项目代码/大前端代码/PC／Web端代码/Web");
const keyID = spki => createHash("sha256").update(Buffer.from(spki, "base64url")).digest("base64url");
const device = userId => {
  const pair = () => generateKeyPairSync("rsa", { modulusLength: 2048 });
  const encoded = key => key.publicKey.export({ type: "spki", format: "der" }).toString("base64url");
  const encryption = pair(), signing = pair(), encryptionKey = encoded(encryption), signingKey = encoded(signing);
  const proof = sign("sha256", Buffer.from(["JobsIM-device-v1", userId, encryptionKey, signingKey].join("\n")), signing.privateKey).toString("base64url");
  return { encryption, signing, row: { userId, encryptionKey, signingKey, proof, kid: keyID(signingKey), status: "active" } };
};
function peerReply(peer, devices, cid, mid, text) {
  const pack = value => Buffer.from(JSON.stringify(value)).toString("base64url");
  const head = pack({ alg: "RS256", typ: "JIM1", kid: peer.row.kid, cid, mid, uid: peer.row.userId });
  const protectedHeader = pack({ alg: "RSA-OAEP-256", enc: "A256GCM" });
  const raw = randomBytes(32), iv = randomBytes(12);
  const cipher = createCipheriv("aes-256-gcm", raw, iv);
  cipher.setAAD(Buffer.from(protectedHeader));
  const ciphertext = Buffer.concat([cipher.update(text), cipher.final()]).toString("base64url");
  const recipients = devices.map(row => {
    const key = createPublicKey({ key: Buffer.from(row.encryptionKey, "base64url"), format: "der", type: "spki" });
    const wrapped = publicEncrypt({ key, oaepHash: "sha256" }, raw);
    return { header: { kid: row.kid }, encrypted_key: wrapped.toString("base64url") };
  });
  const payload = pack({ protected: protectedHeader, iv: iv.toString("base64url"), recipients, ciphertext, tag: cipher.getAuthTag().toString("base64url") });
  const signed = head + "." + payload;
  return "JIM1." + signed + "." + sign("sha256", Buffer.from(signed), peer.signing.privateKey).toString("base64url");
}

function verifyForPeer(wire, peer, local) {
  const parts = wire.split(".");
  assert.equal(parts.length, 4);
  assert.equal(parts[0], "JIM1");
  const [, header, payload, signature] = parts;
  const publicKey = createPublicKey({ key: Buffer.from(local.signingKey, "base64url"), format: "der", type: "spki" });
  assert(verify("sha256", Buffer.from(header + "." + payload), publicKey, Buffer.from(signature, "base64url")));
  const data = JSON.parse(Buffer.from(payload, "base64url"));
  const recipient = data.recipients.find(r => r.header.kid === peer.row.kid);
  const key = privateDecrypt({ key: peer.encryption.privateKey, oaepHash: "sha256" }, Buffer.from(recipient.encrypted_key, "base64url"));
  const aes = createDecipheriv("aes-256-gcm", key, Buffer.from(data.iv, "base64url"));
  aes.setAAD(Buffer.from(data.protected));
  aes.setAuthTag(Buffer.from(data.tag, "base64url"));
  return Buffer.concat([aes.update(Buffer.from(data.ciphertext, "base64url")), aes.final()]).toString("utf8");
}

async function testChat(browser, url, kind) {
  const context = await browser.newContext({ locale: "zh-CN" });
  const page = await context.newPage(), errors = [], writes = [];
  page.setDefaultTimeout(10000);
  page.on("pageerror", e => errors.push(e.message));
  const fixture = await installChatFixture(page, { featureOverrides: { groups: true, search: true, e2ee: true, e2ee_jim1: true } });
  const conversation = fixture.seed().conversations[0];
  conversation.kind = kind;
  if (kind === "group") conversation.memberIds.push(randomUUID());
  const actor = fixture.session.user;
  const peers = conversation.memberIds.slice(1).map(device);
  let local, extra;
  const own = device(actor.id);
  own.row.status = "pending";
  await page.route("**/api/**", async route => {
    const req = route.request(), path = new URL(req.url()).pathname;
    const reply = json => route.fulfill({ json });
    if (req.method() !== "GET" || path === "/api/search") writes.push({ path, url: req.url(), body: req.postData() ?? "" });
    if (path === "/api/e2ee/devices") {
      if (req.method() === "POST") {
        const data = req.postDataJSON();
        assert.deepEqual(Object.keys(data).sort(), ["encryptionKey", "proof", "signingKey"]);
        local = { ...data, userId: actor.id, status: "active", kid: keyID(data.signingKey) };
        return reply(local);
      }
      return reply({ items: [local, own.row] });
    }
    if (path === "/api/e2ee/authorize") {
      const body = req.postDataJSON();
      const key = createPublicKey({ key: Buffer.from(local.signingKey, "base64url"), format: "der", type: "spki" });
      const input = ["JobsIM-authorize-v1", actor.id, local.kid, own.row.kid, body.action, own.row.encryptionKey].join("\n");
      assert(verify("sha256", Buffer.from(input), key, Buffer.from(body.proof, "base64url")));
      own.row.status = body.action === "approve" ? "active" : "revoked";
      return reply({ ok: true });
    }
    if (path === "/api/conversations/" + conversation.id + "/e2ee") {
      return reply({ items: [local, ...peers.map(p => p.row), ...(extra ? [extra.row] : []), ...(own.row.status === "active" ? [own.row] : [])], missing: [] });
    }
    await route.fallback();
  });
  try {
    await page.goto(url);
    const input = page.locator(".composer textarea");
    await input.waitFor();
    await page.locator(".e2ee-legacy").first().waitFor();
    const unique = "密谈 " + randomUUID();
    const posted = () => page.waitForResponse(response => response.url().endsWith(conversation.id + "/messages") && response.request().method() === "POST");
    await input.fill(unique);
    await Promise.all([posted(), page.locator(".send-button").click()]);
    await page.locator(".thread-body .bubble").getByText(unique, { exact: true }).waitFor();
    await page.locator(".thread-body .message-retry").waitFor({ state: "detached" });
    const accepted = fixture.messages.at(-1);
    for (const peer of peers) assert.equal(verifyForPeer(accepted.text, peer, local), unique);
    const firstKid = local.kid;
    const incoming = "回信 " + randomUUID(), replyId = randomUUID();
    const reply = peerReply(peers[0], [local, ...peers.map(peer => peer.row)], conversation.id, replyId, incoming);
    // A second copy under a different client ID must stay locked.
    for (const clientMsgId of [replyId, randomUUID()]) {
      const sequence = String(fixture.messages.length + 1);
      fixture.messages.push({ ...accepted, id: randomUUID(), senderId: peers[0].row.userId, clientMsgId, text: reply, sequence });
      conversation.cursor = sequence;
    }
    await page.reload();
    await page.locator(".thread-body .bubble").getByText(unique, { exact: true }).waitFor();
    assert.equal(local.kid, firstKid);
    await page.locator(".thread-body .bubble").getByText(incoming, { exact: true }).waitFor();
    await page.locator(".thread-body .bubble").getByText(/此设备无法验证或解密/).waitFor();
    await page.locator(".thread-header .header-actions button").nth(1).click();
    await page.locator("input[name=q]").fill(unique);
    await page.locator("input[name=q]").press("Enter");
    await page.locator(".search-results").getByText(unique, { exact: true }).waitFor();
    await page.keyboard.press("Escape");

    const fileName = "confidential-" + randomUUID() + ".txt";
    await Promise.all([posted(), page.locator(".composer input[type=file]").first().setInputFiles({ name: fileName, mimeType: "text/plain", buffer: Buffer.from(unique) })]);
    await page.locator(".e2ee-download").waitFor();
    const content = verifyForPeer(fixture.messages.at(-1).text, peers[0], local);
    assert(content.startsWith("\0JIMFILE1."));
    const attachment = JSON.parse(content.slice("\0JIMFILE1.".length));
    assert.equal(attachment.name, fileName);
    assert.equal(Buffer.from(attachment.data, "base64url").toString("utf8"), unique);
    const count = fixture.messages.length;
    await page.locator(".composer input[type=file]").first().setInputFiles({ name: fileName, mimeType: "text/plain", buffer: Buffer.alloc(256 * 1024 + 1) });
    await page.getByText(/1 字节到 256 KiB/).waitFor();
    extra = device(peers[0].row.userId);
    await input.fill(unique);
    await page.locator(".send-button").click();
    await page.getByText(/设备列表已变化/).waitFor();
    assert.equal(fixture.messages.length, count);
    await page.locator(".thread-header .header-actions button").first().click();
    await page.locator(".e2ee-panel").getByText("已核对全部指纹").click();
    await page.locator(".e2ee-panel [role=status]").waitFor();
    for (const action of ["批准新设备", "撤销授权"]) {
      const button = page.locator(".e2ee-panel button").filter({ hasText: action });
      await button.click();
      await button.click();
      await page.locator(".e2ee-panel [role=status]").waitFor();
    }
    assert.equal(own.row.status, "revoked");
    await page.setViewportSize({ width: 390, height: 844 });
    assert(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth));
    assert(!writes.some(r => r.body.includes(unique) || r.body.includes(incoming) || r.body.includes(fileName) || r.path === "/api/search" || r.path.startsWith("/api/media")));
    assert.deepEqual(errors, []);
    console.log(kind, "WebCrypto ↔ node:crypto, locked replay, re-open, local search, encrypted file, size limit, pin changes, approval and revocation passed");
  } catch (error) {
    console.error("Failed UI state", kind, errors, (await page.locator("body").textContent()).slice(-650), writes.map(r => r.path).slice(-20));
    throw error;
  } finally { await context.close(); }
}

async function testProtocol(browser, url) {
  const page = await browser.newPage();
  await page.route("**/api/**", route => route.abort());
  await page.goto(url);
  const outcome = await page.evaluate(async () => {
    const { createKeys, verifyDevice, seal, openEnvelope } = await import("/Src/E2EEProtocol.ts");
    const { requireProtectedWrite } = await import("/Src/E2EE.ts");
    const uid = () => crypto.randomUUID();
    const a = await createKeys(uid()), b = await createKeys(uid());
    const ver = x => verifyDevice({ ...x, status: "active" });
    const targets = [await ver(a), await ver(b)];
    const binding = { senderId: a.userId, conversationId: uid(), clientMsgId: uid() };
    const text = "你好 🔐";
    const wire = await seal(a, targets, binding, text);
    const open = (value, row) => openEnvelope(b, row, value, async () => targets[0]);
    const { persistableSpace, queueMessage, loadSpace } = await import("/Src/storage.ts");
    const { emptySpace } = await import("/Src/types.ts");
    const waiting = { ...binding, type: "text", text, pending: true, e2eeWire: wire, e2eeFile: { name: text } };
    const space = { ...emptySpace(), messages: { chat: [waiting] }, outbox: [waiting] };
    if (JSON.stringify(persistableSpace(space)).includes(text)) throw Error("Outbox view includes plaintext");
    const key = uid();
    await queueMessage(key, space, waiting);
    const reloaded = await loadSpace(key);
    if (JSON.stringify(reloaded).includes(text) || reloaded.outbox[0].e2eeWire !== wire) throw Error("Outbox storage mismatch");
    const denials = [
      () => requireProtectedWrite("/conversations/1/messages", { method: "POST", body: JSON.stringify({ type: "text", text: wire, appendedPlaintext: text }) }),
      () => crypto.subtle.exportKey("pkcs8", a.sign), () => crypto.subtle.exportKey("pkcs8", b.decrypt),
      () => open(wire, { ...binding, clientMsgId: uid() }), () => open(wire, { ...binding, conversationId: uid() }),
      () => open(wire, { ...binding, senderId: uid() }), () => open(wire + "A", binding),
      () => ver({ ...b, encryptionKey: a.encryptionKey }), () => seal(a, targets, binding, "x".repeat(16385)),
      () => seal(a, targets, binding, "\0JIMFILE1.{}"),
      ...["/conversations/1/messages", "/conversations/1/message-results", "/conversations/1/draft",
        "/conversations/1/draft-results", "/media", "/media/video-uploads", "/sync/migrations"].map(path =>
          () => requireProtectedWrite(path, { method: "POST", body: JSON.stringify({ text }) })),
      () => requireProtectedWrite("/messages/1", { method: "PATCH" }),
      () => requireProtectedWrite("/search?q=needle", {}),
    ];
    for (const deny of denials) {
      let rejected = false;
      try { await deny(); } catch { rejected = true; }
      if (!rejected) throw Error("Unexpected acceptance " + deny);
    }
    return { plain: (await open(wire, binding)).text, random: await seal(a, targets, binding, text) !== wire, denials: denials.length };
  });
  assert.deepEqual(outcome, { plain: "你好 🔐", random: true, denials: 19 });
  await page.close();
  console.log("Envelope roundtrip and 19 negative checks passed");
}

(async () => {
  const { createServer } = await import(pathToFileURL(path.join(web, "node_modules/vite/dist/node/index.js")).href);
  const vite = await createServer({ root: web, configFile: false, publicDir: "Public", cacheDir: fs.mkdtempSync(path.join(os.tmpdir(), "JobsIM-E2EE-")), server: { host: "127.0.0.1", port: 0, watch: null, hmr: false } });
  let browser;
  try {
    await vite.listen();
    const url = "http://127.0.0.1:" + vite.httpServer.address().port;
    browser = await chromium.launch({ headless: true, executablePath: process.env.BROWSER_EXECUTABLE || "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" });
    await testProtocol(browser, url);
    for (const kind of ["direct", "group"]) await testChat(browser, url, kind);
  } finally { await browser?.close(); await vite.close(); }
})().catch(error => { console.error(error); process.exitCode = 1; });
