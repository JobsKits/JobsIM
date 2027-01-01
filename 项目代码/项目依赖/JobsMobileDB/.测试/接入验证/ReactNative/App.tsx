import React, { useEffect, useRef, useState } from 'react'
import { Button, Text, useColorScheme, View } from 'react-native'
import { SafeAreaProvider, SafeAreaView } from 'react-native-safe-area-context'
import { requireNativeModule } from 'expo'

const database = requireNativeModule<{ run(input: string): Promise<string> }>('JobsMobileDBDemo')
const steps = ['seed', 'send', 'reopen', 'ack', 'reopen'] as const

export default function App() {
  const dark = useColorScheme() === 'dark'
  const [status, setStatus] = useState('只在本应用账号 A 写入明文测试数据。')
  const [busy, setBusy] = useState(false)
  const generation = useRef(0)
  const running = useRef(false)
  useEffect(() => () => { generation.current++ }, [])

  async function verify() {
    if (running.current) return
    const version = generation.current
    running.current = true
    setBusy(true)
    try {
      const results: string[] = []
      for (const action of steps) {
        const raw = await database.run(JSON.stringify({ action, account: 'A', page: 0 }))
        if (generation.current !== version) return
        const data = JSON.parse(raw)
        if (!data.ok || !data.verified) throw Error(action)
        results.push([action, data.count, data.pending, data.sent].join('  ·  '))
        if (results.length === steps.length &&
            (data.count !== 1001 || data.pending !== 0 || data.sent !== 1)) throw Error('reopen')
      }
      setStatus('动作  ·  总条数  ·  待发  ·  已发送\n' + results.join('\n'))
    } catch (err) {
      if (generation.current === version) {
        setStatus('校验失败，请检查本地原生模块与演示数据。' + String(err))
      }
    } finally {
      running.current = false
      if (generation.current === version) setBusy(false)
    }
  }

  const color = dark ? '#edf3ff' : '#152540'
  return <SafeAreaProvider>
    <SafeAreaView style={{ flex: 1, backgroundColor: dark ? '#101a28' : '#f4f8ff' }}>
      <View style={{ flex: 1, padding: 24, gap: 24 }}>
        <Text style={{ color, fontSize: 26, fontWeight: '600' }}>JobsMobileDB</Text>
        <Text selectable accessibilityLiveRegion="polite" style={{ color, lineHeight: 30 }}>{status}</Text>
        <Button disabled={busy} title={busy ? '正在验证…' : '写入、重开并确认'} onPress={verify} />
      </View>
    </SafeAreaView>
  </SafeAreaProvider>
}
