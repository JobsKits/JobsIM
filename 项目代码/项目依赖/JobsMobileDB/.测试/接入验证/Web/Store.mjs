import { openDatabase } from '@jobs/mobile-db'

const schema = {
  path: 'first-note.db',
  scope: 'FirstNote',
  migrations: [['CREATE TABLE note(id TEXT PRIMARY KEY, body TEXT NOT NULL)']],
  statements: {
    add: { sql: 'INSERT INTO note VALUES(?,?)', args: 'tt', cols: '' },
    latest: { sql: 'SELECT id,body FROM note ORDER BY rowid DESC LIMIT 1', args: '', cols: 'tt' },
    count: { sql: 'SELECT count(*) FROM note', args: '', cols: 'i' }
  }
}

// Each click uses a new connection. Replaying keeps both the operation ID and body.
export async function note(action, text) {
  const db = await openDatabase(schema)
  try {
    let replay = false
    if (action !== 'read') {
      const [id, body] = action === 'write'
        ? [crypto.randomUUID(), text]
        : (await db.read('latest')).rows[0]
      const steps = [{ stmt: 'add', values: [id, body], changes: 1 }]
      const receipt = await db.write(id, steps)
      replay = receipt.replay
      if (action === 'replay' && !replay) throw new Error('receipt')
    }
    const [[, body] = []] = (await db.read('latest')).rows
    const [[count]] = (await db.read('count')).rows
    return { body, count: count.i, replay, engine: db.engine, version: db.version }
  } finally {
    await db.close()
  }
}
