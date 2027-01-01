export type Value = string | number | null | { i: string } | { b: string }
export type Schema = {
  path: string
  scope: string
  migrations: string[][]
  statements: Record<string, { sql: string, args: string, cols: string }>
}
export type Database = {
  version: string
  engine: string
  read(stmt: string, values?: Value[], limit?: number): Promise<{ rows: Value[][], more: boolean }>
  write(id: string, steps: { stmt: string, values: Value[], changes?: number }[]): Promise<{ replay: boolean }>
  resolve(id: string): Promise<{ found: boolean }>
  close(): Promise<unknown>
}
export function openDatabase(config: Schema, base?: string): Promise<Database>
export function loadDemo(base?: string): Promise<{
  mount(element: HTMLElement, project: string, locale: string): () => void
  runDemo(request: { account: 'A' | 'B', action: string, page?: number }, project: string): Promise<unknown>
}>
