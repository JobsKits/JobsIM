import nativeDB from 'libjmdb_demo.so';

interface DemoRequest {
  dir: string;
  action: string;
  account: string;
  page: number;
}

export interface DemoMessage {
  id: number;
  body: string;
  state: string;
}

export interface DemoResponse {
  ok: boolean;
  verified: boolean;
  error?: string;
  version: string;
  engine: string;
  count: number;
  pending: number;
  sent: number;
  elapsedMs: number;
  page: number;
  rows: DemoMessage[];
}

export class Demo {
  static async execute(directory: string, account: string, action: string, page: number = 0): Promise<DemoResponse> {
    const request: DemoRequest = { dir: directory, account: account, action: action, page: page };
    return JSON.parse(await nativeDB.run(JSON.stringify(request))) as DemoResponse;
  }
}
