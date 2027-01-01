import { test } from 'node:test'
import assert from 'node:assert/strict'
import { ChatSession } from './session.ts'

const message = { id: 'hello', senderId: 'peer', conversationId: 'room', text: 'Hi' }
const receipt = (conversationId, text, clientMsgId) => ({
  id: 'out', senderId: 'me', conversationId, text, clientMsgId
})
function mount(overrides = {}) {
  const target = { kind: 'group', conversationId: 'room', currentUserId: 'me',
    transport: { listMessages: async () => [message, message], sendText: receipt, ...overrides } }
  const changes = []
  const chat = new ChatSession(target, value => changes.push(value))
  return { chat, changes, view: () => changes.at(-1) }
}

test('合并历史，拒绝空白、超长和重复点击', async () => {
  const { chat, view } = mount()
  await chat.refresh()
  await chat.send(' ')
  await chat.send('x'.repeat(4001))
  assert.equal(view().messages.length, 1)
  await Promise.all([chat.send(' hello '), chat.send('duplicate')])
  assert.deepEqual(view().messages.map(row => row.text), ['Hi', 'hello'])
})

test('超时重试复用原请求并核对回执', async () => {
  const attempts = []
  const { chat, view } = mount({ sendText: async (...args) => {
    attempts.push(args)
    if (attempts.length === 1) throw Error('timeout')
    return receipt(...args)
  } })
  await chat.send('test')
  assert.equal(view().state, 'sendFailed')
  await chat.retry()
  assert.deepEqual(attempts[0], attempts[1])
  assert.equal(view().state, 'ready')
  assert.equal(view().messages.length, 1)
})

test('错人、错会话、错请求或历史 ID 冲突时保留待发', async () => {
  for (const bad of [{ senderId: 'other' }, { conversationId: 'other' }, { clientMsgId: 'bad' }, { id: 'hello' }]) {
    const { chat, view } = mount({ sendText: async (...args) => ({ ...receipt(...args), ...bad }) })
    await chat.refresh()
    await chat.send('test')
    assert.equal(view().pending.text, 'test')
    assert.equal(view().messages.length, 1)
  }
})

test('刷新只接收本人、同会话的原请求，旧快照不串入新界面', async () => {
  let row
  const { chat, view } = mount({
    sendText: async (...args) => { row = receipt(...args); throw Error('lost response') },
    listMessages: async () => [row]
  })
  await chat.send('one')
  row.senderId = 'other'
  await chat.refresh()
  assert.equal(view().state, 'sendFailed')
  row.senderId = 'me'
  await chat.refresh()
  assert.equal(view().state, 'ready')
  assert.equal(view().pending, undefined)
  row.conversationId = 'wrong'
  await chat.refresh()
  assert.equal(view().state, 'loadFailed')
  assert.equal(view().messages[0].conversationId, 'room')
})

test('忽略旧加载与关闭后的回调', async () => {
  const resolvers = []
  const { chat, view, changes } = mount({ listMessages: () => new Promise(r => resolvers.push(r)) })
  const first = chat.refresh()
  const second = chat.refresh()
  resolvers[1]([message])
  resolvers[0]([])
  await Promise.all([first, second])
  assert.equal(view().messages.length, 1)
  const third = chat.refresh()
  chat.close()
  const count = changes.length
  resolvers[2]([])
  await third
  await chat.send('late')
  assert.equal(changes.length, count)
})
