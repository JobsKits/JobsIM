// Created by Jobs on 2026年12月30日，星期三.
import { test } from "node:test";
import assert from "node:assert/strict";
import { createLogSample, demoViews } from "../../../../.官网/Src/log-samples.js";

const query = "/support/logs/query";
const timeline = "/support/logs/timeline";
const ops = "/support/logs/ops";
const chat = { viewId: "chat", minutes: 15 };
const instance = { viewId: "@instance", minutes: 15 };
const sampleUsers = ["JobsIM", "Lin", "Alex", "周帆", "Vera"].map((displayName, index) => ({
  displayName, username: "member" + index, id: "a0000000-0000-4000-8000-" + String(index).padStart(12, "0"),
}));

test("按视图、场景、客户端和时段生成明细、统计及分布", () => {
  const sample = createLogSample();
  const result = sample(query, chat);
  assert.equal(result.total, 4);
  assert.equal(new Set(result.items.map(r => r.traceId.slice(-8))).size, result.total);
  assert.equal(result.stats.error, 1);
  assert.equal(result.stats.warn, 3);
  assert.equal(result.stats.services, 3);
  assert.equal(result.stats.users, 3);
  assert.equal(result.stats.previous, 0);
  assert.equal(result.buckets.length, 12);
  assert.equal(result.buckets.reduce((a, b) => a + b), result.total);
  assert.deepEqual(result.stats.rankings[0], {service:"message", count:2});
  for (const row of result.items) assert.ok(!("person" in row || "userId" in row));
  const faults = sample(query, { ...chat, minutes:60, scene:"send", client:"web", version:"1.0.0", query:"service:message AND status:503" });
  assert.equal(faults.total, 2);
  assert.equal(faults.stats.groups.length, 1);
  assert.equal(faults.stats.groups[0].count, 2);
  assert.equal(faults.stats.groups[0].traceId, faults.items[0].traceId);
  assert.equal(sample(query, { ...chat, scene:"server", client:"android" }).total, 0);
  assert.equal(sample(query, { ...chat, scene:"rate" }).total, 2);
  assert.equal(sample(query, { ...chat, scene:"upload" }).total, 1);
  const time = Date.parse(faults.items[0].at);
  const resultAtTime = sample(query, { ...chat, minutes:0, from:new Date(time).toISOString(), to:new Date(time + 1).toISOString() });
  assert.equal(resultAtTime.total, 1);
  assert.equal(sample(query, { ...chat, minutes:1440 }).stats.previous, undefined);
  assert.throws(() => sample(query, { ...chat, minutes:10 }), {status:400});
  assert.throws(() => sample(query, { ...chat, query:"status:404 AND status:503" }), {status:400});
});

test("客户端断网事件独立查询，不混入网关、工单或辅助分析", () => {
  const sample = createLogSample();
  const result = sample(query, { ...chat, scene:"network" });
  assert.equal(result.total, 1);
  assert.equal(result.stats.warn, 1);
  assert.equal(result.stats.error, 0);
  const { traceId, status, code } = result.items[0];
  assert.equal(status, 0);
  assert.equal(code, "NETWORK_ERROR");
  assert.equal(sample(query, { ...chat, query:"traceId:" + traceId }).total, 0);
  assert.equal(sample(query, { ...chat, scene:"network", query:"level:warn AND code:NETWORK_ERROR" }).total, 1);
  assert.equal(sample(query, { ...chat, scene:"network", query:"status:503" }).total, 0);
  const {events} = sample(timeline, {viewId:"chat", traceId});
  assert.deepEqual(events.map(event => event.source), ["client"]);
  for (const action of ["create","analyze"]) {
    assert.throws(() => sample(ops, {viewId:"chat", traceId, action}), {status:404});
  }
});

test("客服不能读取账号信息或其他视图的事件，时间线限本次请求", () => {
  const sample = createLogSample();
  demoViews("chat", "account")[0].services.push("identity");
  assert.throws(() => sample(query, instance), {status:403});
  assert.throws(() => sample(query, { ...chat, user:"Lin" }), {status:403});
  assert.throws(() => sample(query, { ...chat, query:"service:identity" }), {status:403});
  const {traceId} = sample(query, chat).items[0];
  const {events} = sample(timeline, {viewId:"chat", traceId});
  assert.ok(events.every(event => event.traceId === traceId && event.service !== "identity"));
  assert.deepEqual(events.map(event => event.source), ["service","gateway","client"]);
  assert.deepEqual(events.map(event => event.service), ["conversation","message","message"]);
  assert.throws(() => sample(timeline, {viewId:"account", traceId}), {status:404});
  for (const action of ["ack","resolve","configure"]) assert.throws(() => sample(ops, {viewId:"chat", action}), {status:403});
  const action = {viewId:"chat", traceId, action:"create"};
  const ticket = sample(ops, action).tickets[0];
  assert.deepEqual(sample(ops, action).tickets, [ticket]);
  assert.deepEqual(sample(ops, {viewId:"account", action:"list"}).tickets, []);
  const advice = sample(ops, {...action, action:"analyze", language:"zh-CN"});
  assert.equal(advice.aiEnabled, false);
  assert.equal(advice.source, "rules");
  assert.match(advice.analysis, /排查码/);
  assert.deepEqual(createLogSample()(ops, {viewId:"chat", action:"list"}).tickets, []);
});

test("管理员可用完整身份线索关联异常、核对前后五分钟事件、配置告警并关闭工单", () => {
  const admin = createLogSample(sampleUsers);
  const access = admin("/support/logs/access");
  assert.equal(access.admin, true);
  assert.equal(access.advanced, true);
  assert.equal(access.aiEnabled, false);
  for (const user of ["@", "@Lin", "lin", "Member1", "@Member1", "+1 202-555-0101"]) {
    assert.equal(admin(query, { ...instance, user }).total, 0);
  }
  const userId = sampleUsers[1].id;
  for (const user of ["Lin", "member1", "@member1", userId, "+12025550101"]) {
    const result = admin(query, { ...instance, user });
    assert.equal(result.total, 3);
    assert.ok(result.items.every(item => item.userId === userId));
    assert.doesNotMatch(JSON.stringify(result), /Lin|member1|5550101/);
  }
  const {viewId} = instance;
  const {traceId} = admin(query, { ...instance, scene:"send" }).items[0];
  const {events} = admin(timeline, {viewId, traceId});
  assert.ok(events.some(event => event.status === 0 && event.code === "NETWORK_ERROR"));
  assert.ok(events.some(event => event.service === "identity" && event.action === "authorize"));
  assert.ok(events.some(event => event.service === "media" && event.traceId !== traceId));
  assert.deepEqual(events.map(e => e.at), events.map(e => e.at).sort());
  const manage = (action, fields) => admin(ops, {viewId, action, ...fields});
  const ticket = manage("create", {traceId}).tickets[0];
  assert.equal(manage("resolve", {id:ticket.id}).tickets[0].resolved, true);
  assert.equal(manage("list").threshold, 0);
  assert.throws(() => manage("configure", {threshold:-1}), {status:400});
  const alerts = manage("configure", {threshold:1}).alerts;
  const message = alerts.find(item => item.service === "message");
  assert.equal(message.count, 1);
  manage("ack", {id:message.id});
  assert.equal(message.acknowledged, false);
  assert.equal(manage("list").alerts.find(item => item.id === message.id).acknowledged, true);
});
