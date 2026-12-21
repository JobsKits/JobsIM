import assert from 'node:assert/strict';
import test from 'node:test';
import { ChatKind, ChatSession } from '../src/main/ets/ChatSession.ts';

function deferred() {
  let resolve;
  let reject;
  const value = new Promise((accept, fail) => {
    resolve = accept;
    reject = fail;
  });
  return { value, resolve, reject };
}

function harness() {
  const histories = [];
  const sends = [];
  const transport = {
    listMessages(conversationId) {
      const request = deferred();
      histories.push({ conversationId, ...request });
      return request.value;
    },
    sendText(conversationId, text, clientMsgId) {
      const request = deferred();
      sends.push({ conversationId, text, clientMsgId, ...request });
      return request.value;
    },
  };
  let count = 0;
  return {
    histories,
    sends,
    session: new ChatSession(() => `local-${++count}`, () => {}),
    direct: { kind: ChatKind.Direct, conversationId: 'd', currentUserId: 'me', transport },
    group: { kind: ChatKind.Group, conversationId: 'g', currentUserId: 'me', title: '协作', transport },
  };
}

function message(conversationId, id, senderId = 'peer', clientMsgId) {
  return { conversationId, id, senderId, clientMsgId, senderName: '同事', text: id };
}

test('identity conflicts reject the whole page and preserve the original retry', async () => {
  const { session, direct, histories, sends } = harness();
  session.bind(direct, ChatKind.Direct);
  const peer = message('d', 'existing');
  histories[0].resolve([peer]);
  await histories[0].value;
  const revision = session.messageRevision;
  assert.equal(session.send('original'), true);
  const own = message('d', 'saved', 'me', sends[0].clientMsgId);
  let refresh = session.refresh();
  histories[1].resolve([own, { ...own, senderId: 'peer' }]);
  await refresh;
  assert.equal(session.loadFailed, true);
  assert.equal(session.messageRevision, revision);
  assert.equal(session.pending.clientMsgId, own.clientMsgId);
  assert.deepEqual(session.messages, [peer]);
  sends[0].resolve({ ...own, id: peer.id });
  await sends[0].value;
  assert.equal(session.pending.failed, true);
  session.retry();
  assert.equal(sends[1].clientMsgId, own.clientMsgId);
  sends[1].resolve(own);
  await sends[1].value;
  refresh = session.refresh();
  histories[2].resolve([{ ...own, clientMsgId: 'other' }]);
  await refresh;
  assert.equal(session.loadFailed, true);
  assert.deepEqual(session.messages, [peer, own]);
  refresh = session.refresh();
  histories[3].resolve([peer, own]);
  await refresh;
  assert.equal(session.loadFailed, false);
  assert.equal(session.pending, undefined);
  assert.deepEqual(session.messages, [peer, own]);
});

test('the transport cannot bypass UTF-8 limits or submit an empty request id', async () => {
  const { session, direct, histories, sends } = harness();
  session.bind(direct, ChatKind.Direct);
  histories[0].resolve([]);
  await histories[0].value;
  assert.equal(session.canSend('🙂'.repeat(4096)), true);
  assert.equal(session.send('🙂'.repeat(4096) + 'a'), false);
  assert.equal(session.send('字'.repeat(5462)), false);
  const blank = new ChatSession(() => ' ', () => {});
  blank.bind(direct, ChatKind.Direct);
  assert.equal(blank.send('test'), false);
  assert.equal(sends.length, 0);
  histories[1].resolve([]);
  await histories[1].value;
});

test('large history supports indexed reads across 1,000 receipts and a reopen', async () => {
  const { session, group, histories, sends } = harness();
  session.bind(group, ChatKind.Group);
  const rows = Array.from({ length: 10000 }, (_, index) => message('g', 'h' + index));
  histories[0].resolve(rows);
  await histories[0].value;
  const first = session.messages;
  for (let index = 0; index < 1000; index++) {
    const revision = session.messageRevision;
    assert.equal(session.send('text'), true);
    assert.equal(session.messageRevision, revision);
    const own = message('g', 's' + index, 'me', sends[index].clientMsgId);
    sends[index].resolve(own);
    await sends[index].value;
    assert.equal(session.messageCount, 10001 + index);
    assert.equal(session.messageAt(10000 + index).id, own.id);
  }
  assert.equal(session.messageAt(9999).id, 'h9999');
  assert.equal(first.length, 10000);
  session.close();
  assert.equal(session.messageCount, 0);
  session.bind(group, ChatKind.Group);
  histories[1].resolve(rows);
  await histories[1].value;
  assert.deepEqual(session.messages, first);
});

test('rejects a wrong target, validates and deduplicates room histories', async () => {
  const { session, direct, group, histories } = harness();
  assert.equal(session.bind(group, ChatKind.Direct), false);
  assert.equal(session.bind(direct, ChatKind.Group), false);
  assert.equal(histories.length, 0);
  assert.equal(session.bind(group, ChatKind.Group), true);
  assert.deepEqual(histories.map((item) => item.conversationId), ['g']);
  const row = message('g', 'first');
  histories[0].resolve([row, row]);
  await histories[0].value;
  assert.deepEqual(session.messages, [row]);
  const refresh = session.refresh();
  histories[1].resolve([message('g', 'new'), message('d', 'crossed')]);
  await refresh;
  assert.deepEqual(session.messages, [row]);
  assert.equal(session.loadFailed, true);
});

test('retries the original send and only accepts a matching server receipt', async () => {
  const { session, direct, histories, sends } = harness();
  session.bind(direct, ChatKind.Direct);
  histories[0].resolve([]);
  assert.equal(session.send('  '), false);
  assert.equal(session.send('hello'), true);
  assert.equal(session.send('held'), false);
  sends[0].reject(new Error('connection lost'));
  await assert.rejects(sends[0].value);
  assert.equal(session.pending.failed, true);
  session.retry();
  session.retry();
  assert.equal(sends.length, 2);
  assert.equal(sends[1].clientMsgId, sends[0].clientMsgId);
  assert.equal(sends[1].text, sends[0].text);
  sends[1].resolve(message('d', 'forged', 'other', sends[1].clientMsgId));
  await sends[1].value;
  assert.equal(session.pending.failed, true);
  assert.deepEqual(session.messages, []);
  session.retry();
  const saved = message('d', 'saved', 'me', sends[2].clientMsgId);
  sends[2].resolve(saved);
  await sends[2].value;
  assert.equal(session.pending, undefined);
  assert.deepEqual(session.messages, [saved]);
  const refresh = session.refresh();
  histories[1].resolve([saved]);
  await refresh;
  assert.deepEqual(session.messages, [saved]);
});

test('switching targets and closing discard late history and sends', async () => {
  const { session, direct, group, histories, sends } = harness();
  session.bind(direct, ChatKind.Direct);
  session.send('old');
  session.bind(group, ChatKind.Group);
  histories[0].resolve([message('d', 'old-history')]);
  sends[0].resolve(message('d', 'old-receipt', 'me', sends[0].clientMsgId));
  await Promise.all([histories[0].value, sends[0].value]);
  assert.deepEqual(session.messages, []);
  assert.equal(session.loading, true);
  session.send('room');
  session.close();
  histories[1].resolve([message('g', 'room-history')]);
  sends[1].resolve(message('g', 'room-receipt', 'me', sends[1].clientMsgId));
  await Promise.all([histories[1].value, sends[1].value]);
  assert.deepEqual(session.messages, []);
  assert.equal(session.pending, undefined);
  assert.equal(session.loading, false);
  assert.equal(session.send('after close'), false);
});

test('history acknowledges only our send and suppresses its late failure', async () => {
  const { session, direct, histories, sends } = harness();
  session.bind(direct, ChatKind.Direct);
  assert.equal(session.send('accepted as the connection drops'), true);
  const original = sends[0].clientMsgId;
  const other = message('d', 'other', 'peer', original);
  histories[0].resolve([other]);
  await histories[0].value;
  assert.equal(session.pending.clientMsgId, original);
  const saved = message('d', 'saved', 'me', original);
  const refresh = session.refresh();
  histories[1].resolve([other, saved]);
  await refresh;
  assert.equal(session.pending, undefined);
  assert.equal(session.send('a later send'), true);
  sends[0].reject(new Error('the original receipt was lost'));
  await assert.rejects(sends[0].value);
  assert.equal(session.pending.clientMsgId, sends[1].clientMsgId);
  assert.deepEqual(session.messages, [other, saved]);
});

test('validated snapshots fill gaps in order, shrink and clear history', async () => {
  const { session, direct, histories } = harness();
  session.bind(direct, ChatKind.Direct);
  const first = message('d', '1');
  const middle = message('d', '2');
  const last = message('d', '3');
  histories[0].resolve([first, last]);
  await histories[0].value;
  assert.deepEqual(session.messages, [first, last]);
  for (const page of [[first, middle, last], [middle, last], []]) {
    const refresh = session.refresh();
    histories.at(-1).resolve(page);
    await refresh;
    assert.deepEqual(session.messages, page);
    assert.equal(session.loadFailed, false);
  }
});

test('history stays ahead of a send acknowledged before the initial list', async () => {
  const { session, direct, histories, sends } = harness();
  session.bind(direct, ChatKind.Direct);
  session.send('new');
  const sent = message('d', 'sent', 'me', sends[0].clientMsgId);
  sends[0].resolve(sent);
  await sends[0].value;
  assert.deepEqual(session.messages, [sent]);
  const old = message('d', 'old');
  histories[0].resolve([old]);
  await histories[0].value;
  assert.deepEqual(session.messages, [old, sent]);
  const refresh = session.refresh();
  const intervening = message('d', 'intervening');
  histories[1].resolve([old, intervening, sent]);
  await refresh;
  assert.deepEqual(session.messages, [old, intervening, sent]);
});
