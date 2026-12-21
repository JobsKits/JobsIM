import React, { useEffect, useRef, useState } from 'react'
import { Button, FlatList, StyleSheet, Text, TextInput, useColorScheme, View } from 'react-native'
import { ChatSession, type ChatTarget, type Snapshot } from './session'
export type { ChatMessage, ChatTarget, Transport } from './session'

type Props = { target: ChatTarget, onClose?: () => void }

export function JobsIMDirectChatView(props: Props) {
  if (props.target.kind !== 'direct') throw Error('Expected direct conversation')
  return <Panel {...props} />
}

export function JobsIMChatRoomView(props: Props) {
  if (props.target.kind !== 'group') throw Error('Expected group conversation')
  return <Panel {...props} />
}

function Panel({ target, onClose }: Props) {
  const dark = useColorScheme() === 'dark'
  const color = dark ? '#f1f5f9' : '#122039'
  const accent = dark ? '#5eead4' : '#086358'
  const session = useRef<ChatSession | null>(null)
  const [draft, setDraft] = useState('')
  const [result, setResult] = useState<{ target: ChatTarget, value: Snapshot }>()
  // 父组件应在切换会话时传入新的 target，旧内容在 effect 清理前也不得闪现。
  const active = result?.target === target
  const view: Snapshot = active ? result.value : { messages: [], state: 'loading' }
  useEffect(() => {
    const chat = new ChatSession(target, value => setResult({ target, value }))
    session.current = chat
    setDraft('')
    void chat.refresh()
    return () => {
      chat.close()
      session.current = null
    }
  }, [target])
  const list = useRef<FlatList>(null)
  const ready = view.state === 'ready'
  return <View style={[styles.panel, { backgroundColor: dark ? '#111821' : '#f7f9fc' }]}>
    <View style={styles.row}>
      <Text numberOfLines={1} style={[styles.heading, { color }]}>{target.title}</Text>
      <Button title="刷新" color={accent} disabled={!active || view.state === 'sending'}
        onPress={() => void session.current?.refresh()} />
      {onClose && <Button title="关闭" color={accent} onPress={onClose} />}
    </View>
    <FlatList ref={list} data={view.messages} keyExtractor={row => row.id}
      onContentSizeChange={() => list.current?.scrollToEnd({ animated: false })}
      renderItem={({ item }) => {
        const own = item.senderId === target.currentUserId
        return <View style={[styles.bubble, { alignSelf: own ? 'flex-end' : 'flex-start',
          backgroundColor: own ? '#09675e' : dark ? '#25354a' : '#e1eaf4' }]}>
          {!own && target.kind === 'group' &&
            <Text style={{ color: accent }}>{item.senderName || item.senderId}</Text>}
          <Text selectable style={{ color: own ? 'white' : color }}>{item.text}</Text>
        </View>
      }} />
    {view.pending && <Text style={{ color }}>{view.pending.text}</Text>}
    {view.state === 'sendFailed' &&
      <Button color={accent} title="发送失败，重试" onPress={() => void session.current?.retry()} />}
    {view.state === 'loadFailed' && <Text style={{ color }}>读取失败，请刷新</Text>}
    {view.state === 'sending' && <Text style={{ color }}>正在发送…</Text>}
    <View style={styles.row}>
      <TextInput style={[styles.input, { color }]} placeholderTextColor={dark ? '#a3b6ce' : '#526579'}
        editable={ready} maxLength={4000} accessibilityLabel="消息" placeholder="输入消息"
        value={active ? draft : ''} onChangeText={setDraft} />
      <Button color={accent} title="发送" disabled={!ready || !draft.trim()} onPress={() => {
        void session.current?.send(draft)
        setDraft('')
      }} />
    </View>
  </View>
}

const styles = StyleSheet.create({
  panel: { flex: 1, padding: 14, gap: 12 },
  row: { flexDirection: 'row', alignItems: 'center', gap: 8 },
  heading: { flex: 1, fontWeight: '600', fontSize: 20 },
  bubble: { borderRadius: 14, maxWidth: '86%', marginVertical: 5, padding: 12 },
  input: { flex: 1, borderColor: '#7891a6', borderWidth: 1, borderRadius: 10, padding: 12 }
})
