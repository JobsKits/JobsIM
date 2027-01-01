// Created by Jobs on 2026年12月1日，星期二.
const { randomUUID } = require("node:crypto");

async function installChatFixture(page, { signedIn = true, featureOverrides = {} } = {}) {
  const actor = { id: randomUUID(), username: "chat_fixture", displayName: "Jobs" };
  const peer = { id: randomUUID(), username: "lin_fixture", displayName: "林间" };
  const conversation = {
    id: randomUUID(), kind: "group", title: "界面测试会话",
    ownerId: actor.id, memberIds: [actor.id, peer.id], cursor: "2",
    sendAdmission: "fixture-admission",
  };
  const features = { auth_refresh: true, send_admission: true, media: true, ...featureOverrides };
  const session = {
    user: actor, deviceId: randomUUID(), familyId: randomUUID(), restoreEpoch: "1",
    sourceContextId: "personal", refreshGeneration: "0",
    accessExpiresAt: new Date(Date.now() + 600_000).toISOString(),
    idleExpiresAt: new Date(Date.now() + 1_200_000).toISOString(),
    absoluteExpiresAt: new Date(Date.now() + 1_800_000).toISOString(),
  };
  const bootstrap = { deploymentId: randomUUID(), restoreEpoch: "1", features };
  const messages = [];
  const uploads = new Map();
  const media = new Map();
  const addMessage = (body, senderId, date = new Date()) => {
    const value = {
      id: randomUUID(), conversationId: conversation.id, senderId,
      clientMsgId: body.clientMsgId ?? randomUUID(), type: body.type ?? "text",
      text: body.text ?? "", attachmentId: body.attachmentId,
      createdAt: date.toISOString(), updatedAt: date.toISOString(),
      version: "1", contentVersion: "1", sequence: String(messages.length + 1),
      deleted: false, reactions: [], pinned: false, favorite: false,
    };
    messages.push(value);
    conversation.cursor = value.sequence;
    conversation.updatedAt = value.updatedAt;
    return value;
  };
  addMessage({ text: "昨天的消息用于测试聊天日期分组。" }, peer.id, new Date(Date.now() - 172_800_000));
  addMessage({ text: "今天的消息由测试接口提供。" }, actor.id);
  const path = "/api/conversations/" + conversation.id;
  await page.route("**/api/**", async route => {
    const request = route.request();
    const url = new URL(request.url());
    const method = request.method();
    const respond = (json, status = 200) => route.fulfill({ status, json });
    const missing = (code = "FIXTURE_ROUTE_UNAVAILABLE", status = 404) => respond({ error: { code } }, status);
    if (url.pathname === "/api/health") return respond({ status: "ok", service: "gateway" });
    if (url.pathname === "/api/bootstrap") return respond(bootstrap);
    if (url.pathname === "/api/auth/context") return signedIn ? respond(session) : missing("AUTH_REQUIRED", 401);
    if (!signedIn) return missing("AUTH_REQUIRED", 401);
    if (url.pathname === "/api/auth/logout") {
      signedIn = false;
      return respond({});
    }
    if (url.pathname === "/api/auth/csrf") return respond({ csrfToken: "fixture-csrf" });
    if (url.pathname === "/api/capabilities") return respond({ features });
    if (url.pathname === "/api/contacts") return respond({ items: [peer], requests: [] });
    if (url.pathname === "/api/conversations") return respond({ items: [conversation] });
    if (url.pathname === path) return respond(conversation);
    if (url.pathname === path + "/members") return respond({ items: [actor, peer] });
    if (url.pathname === path + "/messages" && method === "GET") {
      const after = Number(url.searchParams.get("after") ?? "0");
      return respond({ items: messages.filter(value => Number(value.sequence) > after), cursor: conversation.cursor });
    }
    if ((url.pathname === path + "/messages" || url.pathname === path + "/message-results") && method === "POST") {
      const body = request.postDataJSON();
      const accepted = messages.find(row => row.clientMsgId === body.clientMsgId);
      if (accepted) return respond(accepted);
      if (url.pathname.endsWith("/message-results")) return missing("MESSAGE_NOT_FOUND");
      if (body.sendAdmission !== conversation.sendAdmission) return missing("SEND_ADMISSION_REQUIRED", 409);
      return respond(addMessage(body, actor.id));
    }
    if (url.pathname.startsWith("/api/messages/")) {
      const message = messages.find(row => row.id === url.pathname.slice("/api/messages/".length));
      return message ? respond(message) : missing("MESSAGE_NOT_FOUND");
    }
    if (url.pathname === "/api/media/capabilities") {
      return respond({
        protocol: "stable-upload-v1", supported: true, resultPath: "/api/media/upload-results",
        maxBytes: "67108864", maxRequestBytes: "68157440",
      });
    }
    if (url.pathname === "/api/media/upload-results") {
      const result = uploads.get(request.postDataJSON().requestId);
      return result ? respond(result) : missing("UPLOAD_NOT_FOUND");
    }
    if (url.pathname === "/api/media" && method === "POST") {
      const form = await new Response(request.postDataBuffer(), { headers: request.headers() }).formData();
      const file = form.get("file");
      const id = randomUUID();
      const receipt = {
        id, protocol: "stable-upload-v1", requestId: form.get("requestId"),
        uploadState: "committed", url: "/api/media/" + id,
        size: file.size, name: file.name, contentType: file.type, sha256: form.get("sha256"),
      };
      uploads.set(receipt.requestId, receipt);
      media.set(id, { body: Buffer.from(await file.arrayBuffer()), contentType: file.type });
      return respond(receipt);
    }
    if (url.pathname.startsWith("/api/media/")) {
      const bytes = media.get(url.pathname.slice("/api/media/".length));
      return bytes ? route.fulfill(bytes) : missing("MEDIA_NOT_FOUND");
    }
    return missing();
  });
  return {
    messages, session, deploymentId: bootstrap.deploymentId,
    setSignedIn(value) { signedIn = value; },
    seed: () => ({ conversations: [conversation], messages: { [conversation.id]: messages }, cursors: {}, drafts: {}, outbox: [] }),
  };
}

module.exports = { installChatFixture };
