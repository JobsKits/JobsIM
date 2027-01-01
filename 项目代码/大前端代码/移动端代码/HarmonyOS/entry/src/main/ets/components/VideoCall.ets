import common from '@ohos.app.ability.common';
import abilityAccessCtrl, { Permissions } from '@ohos.abilityAccessCtrl';
import { webview } from '@kit.ArkWeb';
import { Api } from '../Data/Api';
import { ApiFailure } from '../Data/Models';

export interface CallSummary {
  id: string;
  conversationId: string;
  direction: string;
  state: string;
}

export interface ActiveCall {
  call: CallSummary | null;
}

interface CallRequest {
  conversationId?: string;
}

interface ProxyLocation {
  scheme: string;
  host: string;
  port: string;
  path: string;
}

export class VideoCallBridge {
  static readonly webOrigin: string = 'https://jobsim-call.invalid';
  private callId: string = '';
  private ended: boolean = false;
  private conversation: string;
  private api: Api;
  private dismiss: () => void;
  readonly isCurrent: () => boolean;
  readonly endpoint: string;
  readonly page: string;
  readonly permission: string;

  constructor(conversation: string, locale: string, incoming: boolean, api: Api,
    isCurrent: () => boolean, dismiss: () => void) {
    this.conversation = conversation;
    this.api = api;
    this.isCurrent = isCurrent;
    this.dismiss = dismiss;
    this.endpoint = VideoCallBridge.webOrigin + '/rtc-call/';
    this.page = this.endpoint + '?conversationId=' + encodeURIComponent(conversation) +
      '&locale=' + encodeURIComponent(locale) + (incoming ? '&incoming=1' : '');
    const scope: ProxyLocation = {
      scheme: 'https', host: 'jobsim-call.invalid', port: '443', path: '/rtc-call/'
    };
    this.permission = '{"javascriptProxyPermission":{"urlPermissionList":[' + JSON.stringify(scope) + ']}}';
  }

  static readonly script: string = `
    if (window.top === window) {
      window.JobsIMCallBridge = Object.freeze({
        async request(path, method, body) {
          const raw = await window.JobsIMArkCall.request(path, method, JSON.stringify(body ?? {}));
          const result = JSON.parse(raw);
          if (result.error) throw new Error(result.error);
          return result.value;
        },
        close() { window.JobsIMArkCall.close(); }
      });
    }
  `;

  async request(path: string, method: string, body: string): Promise<string> {
    try {
      if (this.ended || !this.isCurrent() || body.length > 100000 || (method !== 'GET' && method !== 'POST')) {
        throw new Error('CALL_SCOPE_MISMATCH');
      }
      const active = method === 'GET' && path === '/calls/active';
      const create = method === 'POST' && path === '/calls' &&
        (JSON.parse(body) as CallRequest).conversationId === this.conversation;
      const ice = method === 'GET' && path === '/calls/ice?conversationId=' + this.conversation;
      const callPath = '/calls/' + this.callId;
      const action = this.callId.length > 0 && (method === 'GET' && path === callPath || method === 'POST' &&
        ['accept', 'answer', 'reject', 'hangup', 'heartbeat'].some((name: string) => path === callPath + '/' + name));
      if (!active && !create && !ice && !action) { throw new Error('CALL_SCOPE_MISMATCH'); }
      const result = await this.api.request<Object>(path, method, method === 'POST' ? body : '');
      if (this.ended || !this.isCurrent()) {
        if (create) {
          const late = result as CallSummary;
          if (late.conversationId === this.conversation) { this.hangup(late.id); }
        }
        throw new Error('CALL_SCOPE_MISMATCH');
      }
      if (active) {
        const call = (result as ActiveCall).call;
        if (!call || call.conversationId !== this.conversation) { return '{"value":{"call":null}}'; }
        this.callId = call.id;
      } else if (create) {
        const call = result as CallSummary;
        if (call.conversationId !== this.conversation) { throw new Error('CALL_SCOPE_MISMATCH'); }
        this.callId = call.id;
      }
      return '{"value":' + JSON.stringify(result) + '}';
    } catch (error) {
      const code = error instanceof ApiFailure ? error.code : 'CALL_REQUEST_FAILED';
      return '{"error":' + JSON.stringify(code) + '}';
    }
  }

  fetchResource(path: string): Promise<ArrayBuffer> {
    if (this.ended || !this.isCurrent()) { return Promise.reject(new Error('CALL_SCOPE_MISMATCH')); }
    return this.api.rtcShellResource(path);
  }

  close(): void {
    this.end();
    this.dismiss();
  }

  end(): void {
    this.ended = true;
    const id = this.callId;
    this.callId = '';
    if (id.length > 0) { this.hangup(id); }
  }

  private hangup(id: string): void {
    if (/^[0-9a-f-]{36}$/i.test(id)) {
      this.api.request<Object>('/calls/' + id + '/hangup', 'POST', '{}').catch(() => {});
    }
  }
}

@Component
export struct VideoCall {
  bridge?: VideoCallBridge;
  @Prop titleText: string = '';
  @Prop closeText: string = '';
  @Prop errorText: string = '';
  @State loadFailed: boolean = false;
  private controller: webview.WebviewController = new webview.WebviewController();

  aboutToDisappear(): void {
    this.bridge?.end();
    try { this.controller.deleteJavaScriptRegister('JobsIMArkCall'); } catch (_) {}
  }

  private async allowCapture(request: PermissionRequest): Promise<void> {
    const bridge = this.bridge;
    const origin = request.getOrigin();
    if (!bridge || !bridge.isCurrent() || (origin !== VideoCallBridge.webOrigin && origin !== VideoCallBridge.webOrigin + '/')) {
      request.deny();
      return;
    }
    const resources = request.getAccessibleResource();
    const permissions: Permissions[] = [];
    for (const resource of resources) {
      if (resource === 'TYPE_VIDEO_CAPTURE') { permissions.push('ohos.permission.CAMERA'); }
      else if (resource === 'TYPE_AUDIO_CAPTURE') { permissions.push('ohos.permission.MICROPHONE'); }
    }
    if (permissions.length === 0 || permissions.length !== resources.length) {
      request.deny();
      return;
    }
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const result = await abilityAccessCtrl.createAtManager().requestPermissionsFromUser(context, permissions);
      if (bridge.isCurrent() && result.authResults.length === permissions.length &&
          result.authResults.every((status: number) => status === 0)) {
        request.grant(resources);
        return;
      }
    } catch (_) {}
    request.deny();
  }

  private loadResource(request: WebResourceRequest): WebResourceResponse {
    const response = new WebResourceResponse();
    const bridge = this.bridge;
    const url = request.getRequestUrl();
    let path = '';
    let mime = 'text/plain';
    if (bridge?.page === url) {
      path = '/rtc-call/';
      mime = 'text/html';
    } else if (url === VideoCallBridge.webOrigin + '/Logo.svg') {
      path = '/Logo.svg';
      mime = 'image/svg+xml';
    } else if (url.startsWith(VideoCallBridge.webOrigin + '/assets/')) {
      path = url.slice(VideoCallBridge.webOrigin.length);
      if (!/^\/assets\/[A-Za-z0-9_.-]+\.(?:css|js)$/.test(path)) { path = ''; }
      mime = path.endsWith('.css') ? 'text/css' : 'text/javascript';
    }
    response.setResponseMimeType(mime);
    response.setResponseEncoding('UTF-8');
    response.setResponseHeader([
      { headerKey: 'Cache-Control', headerValue: 'no-store' },
      { headerKey: 'X-Content-Type-Options', headerValue: 'nosniff' },
      { headerKey: 'Content-Security-Policy', headerValue: "default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; media-src 'self' blob:; frame-src 'none'; base-uri 'none'; form-action 'none'" },
      { headerKey: 'Permissions-Policy', headerValue: 'camera=(self), microphone=(self), geolocation=()' },
    ]);
    if (!bridge || !path || request.getRequestMethod() !== 'GET') {
      response.setResponseCode(403);
      response.setReasonMessage('Forbidden');
      response.setResponseData('');
      return response;
    }
    response.setResponseIsReady(false);
    bridge.fetchResource(path).then((bytes: ArrayBuffer) => {
      if (!bridge.isCurrent()) { throw new Error('CALL_SCOPE_MISMATCH'); }
      response.setResponseCode(200);
      response.setReasonMessage('OK');
      response.setResponseData(bytes);
    }).catch(() => {
      response.setResponseCode(502);
      response.setReasonMessage('Bad Gateway');
      response.setResponseData('');
      if (this.bridge === bridge && bridge.isCurrent()) { this.loadFailed = true; }
    }).finally(() => { response.setResponseIsReady(true); });
    return response;
  }

  build() {
    Column() {
      Row({ space: 12 }) {
        Text(this.titleText).layoutWeight(1).fontSize(20).fontColor('#F3F8F5')
        Button(this.closeText).onClick(() => this.bridge?.close())
      }.padding(12).width('100%')
      if (this.bridge && !this.loadFailed) {
        Web({ src: this.bridge.page, controller: this.controller })
          .javaScriptAccess(true)
          .fileAccess(false)
          .javaScriptProxy({
            object: this.bridge,
            name: 'JobsIMArkCall',
            methodList: ['close'],
            asyncMethodList: ['request'],
            permission: this.bridge.permission,
            controller: this.controller
          })
          .javaScriptOnDocumentStart([{ script: VideoCallBridge.script, scriptRules: [VideoCallBridge.webOrigin] }])
          .onInterceptRequest((event: OnInterceptRequestEvent) => this.loadResource(event.request))
          .onLoadIntercept((event: OnLoadInterceptEvent) => event.data.getRequestUrl() !== this.bridge?.page)
          .onPermissionRequest((event: OnPermissionRequestEvent) => { this.allowCapture(event.request); })
          .onErrorReceive((event: OnErrorReceiveEvent) => {
            if (event.request.isMainFrame()) { this.loadFailed = true; }
          })
          .layoutWeight(1)
          .width('100%')
      } else {
        Text(this.errorText).fontColor('#F3F8F5').padding(20)
      }
    }.width('100%').height('100%').backgroundColor('#101914').padding({ top: 24 })
  }
}
