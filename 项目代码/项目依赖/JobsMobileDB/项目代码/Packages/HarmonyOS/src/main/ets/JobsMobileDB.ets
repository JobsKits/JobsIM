import nativeDB from 'libjmdb_demo.so'

interface Reply {
  ok: boolean
  handle?: string
  error?: string
}

interface CloseRequest {
  op: string
  handle: string
}

export class JobsMobileDB {
  private opening: Promise<string>
  private closed: boolean = false
  private closing?: Promise<string>

  constructor(openJSON: string) {
    const config = JSON.parse(openJSON) as Record<string, Object>
    if (config['op'] !== 'open') {
      throw new Error('Expected an open request')
    }
    this.opening = nativeDB.call(openJSON)
  }

  async ready(): Promise<string> {
    const info = await this.opening
    if (this.closed) {
      throw new Error('Database closed')
    }
    return info
  }

  async execute(json: string): Promise<string> {
    const command = JSON.parse(json) as Record<string, Object>
    if (command['op'] === 'open' || command['op'] === 'close') {
      throw new Error('Use the constructor or close()')
    }
    const info = await this.ready()
    const lease = JSON.parse(info) as Reply
    if (!lease.ok || lease.handle === undefined) {
      return info
    }
    if (this.closed) {
      throw new Error('Database closed')
    }
    command['handle'] = lease.handle
    const result = await nativeDB.call(JSON.stringify(command))
    if (this.closed) {
      throw new Error('Closed during execution. Resolve by operation ID.')
    }
    return result
  }

  close(): Promise<string> {
    this.closed = true
    if (!this.closing) {
      this.closing = this.release()
    }
    return this.closing
  }

  private async release(): Promise<string> {
    const info = await this.opening
    const lease = JSON.parse(info) as Reply
    if (!lease.ok || lease.handle === undefined) {
      return info
    }
    const command: CloseRequest = { op: 'close', handle: lease.handle }
    try {
      return await nativeDB.call(JSON.stringify(command))
    } catch (err) {
      this.closing = undefined
      throw err as Error
    }
  }
}
