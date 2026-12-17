// Created by Jobs on 2026年12月17日，星期四.
const assert = require("node:assert/strict");
const { randomUUID, randomBytes, createHash, X509Certificate } = require("node:crypto");
const fs = require("node:fs");
const path = require("node:path");
const https = require("node:https");

async function checkHostTeacher(chromium, receipt) {
  const marker = path.join(path.dirname(receipt), "host-chat-debug-owner");
  assert.equal(fs.readFileSync(marker, "utf8").trim(), "jobsim-host-chat-debug-v1");
  const {url, caFile, bearer} = JSON.parse(fs.readFileSync(receipt, "utf8"));
  assert.match(url, /^https:\/\/127\.0\.0\.1:\d+$/);
  const ca = fs.readFileSync(caFile);
  const post = (body, expected = 200, route = "/api/host-chat") => new Promise((resolve, reject) => {
    const headers = {"Content-Type": "application/json"};
    if (route === "/api/host-chat") headers.Authorization = "Bearer " + bearer;
    const req = https.request(url + route, {ca, method: "POST", headers}, response => {
      let data = "";
      response.on("data", chunk => { data += chunk; });
      response.on("end", () => {
        try {
          const result = JSON.parse(data);
          assert.equal(response.statusCode, expected, (body.action || route) + ": " + (result.error?.code || response.statusCode));
          resolve(result);
        } catch (error) { reject(error); }
      });
    });
    req.setTimeout(12000, () => req.destroy(Error("Gateway timeout")));
    req.on("error", reject);
    req.end(JSON.stringify(body));
  });

  const host = {actor_id:"admin", peer_id:randomUUID()};
  const command = {...host, action:"register_teacher", client_id:randomUUID()};
  await post({...command, actor_id:"customer"}, 403);
  const teacher = await post(command);
  const username = teacher.peer_username, password = teacher.initial_password;
  assert.match(username, /^jt_[0-9a-f]{24}$/);
  assert.ok(password?.length >= 15);
  const replay = await post(command);
  assert.equal(replay.peer_user_id, teacher.peer_user_id);
  assert.equal("initial_password" in replay, false);
  await post({...command, client_id:randomUUID()}, 409);
  const verify = {...host, action:"verify_teacher", username};
  assert.equal((await post({...host, action:"lookup"})).initial_password_required, "true");
  await post({...verify, password}, 403);
  await post({...host, action:"open"}, 403);
  const login = {username, password, requestId:randomUUID(), deviceName:"Test"};
  const denied = await post(login, 403, "/api/auth/login");
  assert.equal(denied.error.code, "INITIAL_PASSWORD_REQUIRED");
  assert.equal("token" in denied, false);
  const cert = new X509Certificate(fs.readFileSync(path.join(path.dirname(caFile), "server.crt")));
  const pin = createHash("sha256").update(cert.publicKey.export({format:"der", type:"spki"})).digest("base64");
  const browser = await chromium.launch({
    args: ["--ignore-certificate-errors-spki-list=" + pin],
    executablePath: process.env.BROWSER_EXECUTABLE || "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
  });
  try {
    const page = await browser.newPage({locale:"zh-CN", viewport:{width:390, height:844}});
    page.setDefaultTimeout(12000);
    await page.goto(url+"/");
    const user = page.locator('input[name="username"]');
    await page.locator('.auth-entry-actions .primary, input[name="username"]').first().waitFor();
    if (!await user.isVisible()) await page.locator(".auth-entry-actions .primary").click();
    await user.fill(username);
    await page.locator('input[name="password"]').fill(password);
    const submit = page.locator("form .primary");
    await submit.click();
    const next = page.locator('input[name="initialNewPassword"]');
    const confirmation = page.locator('input[name="initialConfirmation"]');
    await next.waitFor();
    assert.ok((await page.context().cookies()).every(cookie => !cookie.name.includes("jobsim_session")));
    await next.fill(password);
    await confirmation.fill(password);
    await submit.click();
    assert.ok(await next.isVisible());
    const newPassword = randomBytes(24).toString("base64url");
    await next.fill(newPassword);
    await confirmation.fill(newPassword);
    const result = page.waitForResponse(response => /\/api\/auth\/(login|reauthenticate)$/.test(response.url()));
    await submit.click();
    const response = await result;
    if (!response.ok()) throw Error((await response.json()).error?.code || "first login rejected");
    await user.waitFor({state:"hidden"});
    assert.ok((await page.context().cookies()).some(cookie => cookie.name.includes("jobsim_session")));
    assert.ok(!await page.evaluate(secrets => secrets.some(secret =>
      JSON.stringify(localStorage).includes(secret) || JSON.stringify(sessionStorage).includes(secret)), [password, newPassword]));
    await post({...verify, password}, 401);
    await post({...login, requestId:randomUUID()}, 401, "/api/auth/login");
    const authorized = await post({...verify, password:newPassword});
    assert.equal(authorized.peer_user_id, teacher.peer_user_id);
    assert.equal(authorized.initial_password_required, "false");
    assert.equal((await post({...host, action:"lookup"})).initial_password_required, "false");
    assert.ok(!("token" in authorized) && !("initial_password" in authorized));
    const conversation = await post({...host, action:"open"});
    assert.ok(conversation.conversation_id);
    const assigned = await post({actor_id:"customer", peer_id:host.peer_id, action:"open", assigned_pair:true});
    assert.ok(assigned.conversation_id);
    const loginAgain = await post({...login, requestId:randomUUID(), password:newPassword}, 200, "/api/auth/login");
    assert.ok(loginAgain.token && loginAgain.user.id === teacher.peer_user_id);
    const renamed = await page.evaluate(async ({token, username}) => {
      const response = await fetch("/api/me/username", {
        method:"PATCH", credentials:"omit", headers: {"Content-Type":"application/json", Authorization:"Bearer " + token},
        body: JSON.stringify({expectedUsername: username, username: "other_name", requestId: crypto.randomUUID()}),
      });
      return (await response.json()).error?.code;
    }, {token:loginAgain.token, username});
    assert.equal(renamed,"HOST_TEACHER_USERNAME_BOUND");
  } finally {
    await browser.close();
  }
}
module.exports = { checkHostTeacher };
