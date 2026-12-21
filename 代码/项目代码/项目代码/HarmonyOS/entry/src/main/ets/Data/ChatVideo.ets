// ChatVideo.ets
// JobsIM
// Created by Jobs on 2026年12月12日，星期六.

import fs from '@ohos.file.fs';
import { Api } from './Api';
import { ApiFailure, ChatVideoResponse } from './Models';

export class ChatVideoUpload {
  private static chunkSize: number = 2 * 1024 * 1024;
  readonly id: string;
  readonly source: string;
  readonly size: number;
  readonly name: string;
  paused: boolean = false;
  progress: number = 0;

  constructor(id: string, source: string, size: number, name: string) {
    this.id = id;
    this.source = source;
    this.size = size;
    this.name = name;
  }

  async upload(api: Api, family: string, conversation: string, poster: ArrayBuffer,
    current: () => boolean, progressChanged: () => void): Promise<string> {
    for (let retry = 0; retry <= 3; retry++) {
      try {
        return await this.perform(api, family, conversation, poster, current, progressChanged);
      } catch (error) {
        if (!current() || retry >= 3 || !(error instanceof ApiFailure) ||
            ![0, 408, 429, 502, 503, 504].includes(error.status)) { throw error as Error; }
        await new Promise<void>((resolve) => { setTimeout(() => resolve(), (retry + 1) * 1000); });
      }
    }
    throw new Error('VIDEO_UPLOAD_TRANSPORT');
  }

  private async waitToUpload(current: () => boolean): Promise<void> {
    while (this.paused && current()) {
      await new Promise<void>((resolve) => { setTimeout(() => resolve(), 120); });
    }
    if (!current()) { throw new Error('VIDEO_UPLOAD_STOPPED'); }
  }

  private readOffset(reply: ChatVideoResponse): number {
    const offset = Number(reply.received);
    if (reply.requestId !== this.id || reply.size !== String(this.size) || !/^\d+$/.test(reply.received) ||
        !Number.isSafeInteger(offset) || offset < 0 || offset > this.size) { throw new Error('VIDEO_UPLOAD_RESPONSE'); }
    return offset;
  }

  private async perform(api: Api, family: string, conversation: string, poster: ArrayBuffer,
    current: () => boolean, progressChanged: () => void): Promise<string> {
    const path = '/' + this.id;
    const body = JSON.stringify({ requestId: this.id, conversationId: conversation, size: String(this.size), name: this.name });
    await this.waitToUpload(current);
    let reply = await api.chatVideoRequest('', 'POST', family, body, 'application/json', current);
    let offset = this.readOffset(reply);
    this.progress = offset / this.size;
    progressChanged();
    if (reply.state !== 'committed') {
      await this.waitToUpload(current);
      await api.chatVideoRequest(path + '/poster', 'POST', family, poster, 'image/jpeg', current);
      const file = fs.openSync(this.source, fs.OpenMode.READ_ONLY);
      try {
        fs.lseek(file.fd, offset);
        while (offset < this.size) {
          await this.waitToUpload(current);
          const length = Math.min(ChatVideoUpload.chunkSize, this.size - offset);
          const bytes = new ArrayBuffer(length);
          if (await fs.read(file.fd, bytes) !== length || !current()) { throw new Error('VIDEO_UPLOAD_INCOMPLETE'); }
          reply = await api.chatVideoRequest(path + '?offset=' + offset.toString(), 'PUT', family, bytes,
            'application/octet-stream', current);
          const next = this.readOffset(reply);
          if (next < offset + length) { throw new Error('VIDEO_UPLOAD_RESPONSE'); }
          if (next !== offset + length) { fs.lseek(file.fd, next); }
          offset = next;
          this.progress = offset / this.size;
          progressChanged();
        }
      } finally { fs.closeSync(file); }
      await this.waitToUpload(current);
      reply = await api.chatVideoRequest(path + '/finish', 'POST', family, undefined, 'application/json', current);
    }
    if (this.readOffset(reply) !== this.size || reply.state !== 'committed' || !reply.id ||
        !/^[0-9a-f-]{36}$/i.test(reply.id)) { throw new Error('VIDEO_UPLOAD_RESPONSE'); }
    return reply.id;
  }
}
