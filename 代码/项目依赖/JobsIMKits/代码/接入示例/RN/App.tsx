import React, { useMemo, useState } from 'react'
import { Button, KeyboardAvoidingView, Platform, useColorScheme, View } from 'react-native'
import { SafeAreaProvider, SafeAreaView } from 'react-native-safe-area-context'
import { JobsIMDirectChatView, JobsIMChatRoomView, type ChatTarget, type ChatMessage } from '@jobs/im-kits'

function example(kind: ChatTarget['kind']): ChatTarget {
  const history = new Map<string, ChatMessage>()
  const title = kind === 'direct' ? '顾问' : '项目组'
  history.set('hello', { id: 'hello', conversationId: kind, senderId: 'peer', senderName: '小林',
    text: kind === 'direct' ? '你好，有什么可以帮你？' : '欢迎加入项目组' })
  return {
    title, kind, conversationId: kind, currentUserId: 'me',
    transport: {
      async listMessages() { return [...history.values()] },
      async sendText(conversationId, text, clientMsgId) {
        const receipt = history.get(clientMsgId) ??
          { id: 'sent-' + clientMsgId, conversationId, senderId: 'me', text, clientMsgId }
        history.set(clientMsgId, receipt)
        return receipt
      }
    }
  }
}

export default function App() {
  const [group, setGroup] = useState(false)
  const dark = useColorScheme() === 'dark'
  const targets = useMemo(() => ({ direct: example('direct'), group: example('group') }), [])
  return <SafeAreaProvider>
    <SafeAreaView style={{ flex: 1, backgroundColor: dark ? '#111821' : 'white' }}>
      <KeyboardAvoidingView style={{ flex: 1 }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
        <View style={{ flexDirection: 'row', gap: 12, padding: 12 }}>
          <Button title="单聊" disabled={!group} onPress={() => setGroup(false)} />
          <Button title="聊天室" disabled={group} onPress={() => setGroup(true)} />
        </View>
        {group ? <JobsIMChatRoomView target={targets.group} /> : <JobsIMDirectChatView target={targets.direct} />}
      </KeyboardAvoidingView>
    </SafeAreaView>
  </SafeAreaProvider>
}
