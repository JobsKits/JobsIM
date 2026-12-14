// Created by Jobs on 2026年12月3日，星期四.

import webSocket from '@ohos.net.webSocket';

const protocol: string = 'jobsim-sync-v1';
const wake: string = '{"type":"sync_available","version":1}';

export class LiveSync {
  connected: boolean = false;
  private socket?: webSocket.WebSocket;
  private timer: number = -1;

  open(base: string, token: string, caPath: string, current: () => boolean,
    available: () => void, lost: () => void): void {
    if (!base.startsWith('https://')) { lost(); return; }
    let socket: webSocket.WebSocket;
    try {
      socket = webSocket.createWebSocket();
    } catch (_) {
      lost();
      return;
    }
    this.socket = socket;
    let opened = false;
    let approved = false;
    const active = (): boolean => this.socket === socket && current();
    const failure = (): void => {
      if (!active()) { return; }
      this.close();
      lost();
    };
    const ready = (): void => {
      if (!active() || !opened || !approved || this.connected) { return; }
      clearTimeout(this.timer);
      this.timer = -1;
      this.connected = true;
      available();
    };
    this.timer = setTimeout(failure, 10000);
    socket.on('headerReceive', (headers: webSocket.ResponseHeaders) => {
      if (!active()) { return; }
      const key = Object.keys(headers).find((name: string) => name.toLowerCase() === 'sec-websocket-protocol');
      const value = key ? headers[key] : undefined;
      approved = value === protocol || (Array.isArray(value) && value.length === 1 && value[0] === protocol);
      ready();
    });
    socket.on('open', (error) => {
      if (error) { failure(); return; }
      opened = true;
      ready();
    });
    socket.on('message', (error, value) => {
      if (!active()) { return; }
      if (error || value !== wake) { failure(); }
      else if (this.connected) { available(); }
    });
    socket.on('close', failure);
    socket.on('error', failure);
    const options: webSocket.WebSocketRequestOptions = {
      header: { 'Authorization': 'Bearer ' + token },
      protocol: protocol,
      caPath: caPath || undefined,
      skipServerCertVerification: false,
      pingInterval: 30,
      pongTimeout: 10
    };
    try {
      socket.connect('wss://' + base.slice('https://'.length) + '/api/sync/live', options)
        .then((ok: boolean) => { if (!ok) { failure(); } })
        .catch((_error: Error) => failure());
    } catch (_) { failure(); }
  }

  close(): void {
    clearTimeout(this.timer);
    this.timer = -1;
    this.connected = false;
    const socket = this.socket;
    this.socket = undefined;
    if (!socket) { return; }
    socket.off('open');
    socket.off('headerReceive');
    socket.off('message');
    socket.off('error');
    socket.off('close');
    socket.close().catch((_error: Error) => {});
  }
}
