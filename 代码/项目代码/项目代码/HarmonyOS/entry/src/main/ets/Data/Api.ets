import { rcp } from '@kit.RemoteCommunicationKit';
import fs from '@ohos.file.fs';
import { AvatarTransfer } from './AvatarTransfer';
import cryptoFramework from '@ohos.security.cryptoFramework';
import { MediaResult, DownloadResult, ChatVideoResponse, AvatarOperation, AuthHooks, ApiFailure } from './Models';
import { ExportRules, ExportPrepared } from './ExportProtocol';
import { ExportSink } from './ExportFiles';
interface ServerError { code: string; }
interface ErrorResponse { error: ServerError; }
export interface ContactUploadScope {
  requestId: string;
  userId: string;
  deviceId: string;
  familyId: string;
  restoreEpoch: string;
}
interface ContactUploadResult {
  protocol: string;
  uploadState: string;
  requestId: string;
  id: string;
  sha256: string;
  size: number | string;
}
export class Api {
  private base: string;
  private token: string;
  private caPath: string;
  private hooks?: AuthHooks;
  private boundStamp: string = '';
  constructor(base: string, token: string = '', caPath: string = '', hooks?: AuthHooks) {
    this.base = base;
    this.token = token;
    this.caPath = caPath;
    this.hooks = hooks; this.boundStamp = hooks ? hooks.stamp() : '';
  }
  private session(timeout: number): rcp.Session {
    const security: rcp.SecurityConfiguration = this.caPath.length > 0 ? { remoteValidation: { filePath: this.caPath } } : { remoteValidation: 'system' };
    return rcp.createSession({ requestConfiguration: { security: security, transfer: { autoRedirect: false, timeout: { connectMs: 3500, transferMs: timeout } } } });
  }
  async rtcShellResource(path: string): Promise<ArrayBuffer> {
    if (path !== '/rtc-call/' && path !== '/Logo.svg' && !/^\/assets\/[A-Za-z0-9_.-]+\.(?:js|css)$/.test(path)) {
      throw new Error('CALL_RESOURCE_INVALID');
    }
    this.check();
    const session = this.session(15000);
    try {
      const result = await session.fetch(new rcp.Request(this.base + path, 'GET'));
      this.check();
      const bytes = result.body;
      if (result.statusCode !== 200 || !bytes || bytes.byteLength === 0 || bytes.byteLength > 8 * 1024 * 1024) {
        throw new Error('CALL_RESOURCE_UNAVAILABLE');
      }
      return bytes;
    } finally {
      session.close();
    }
  }
  private decode<T>(response: rcp.Response): T {
    const value = response.toString() ?? '{}';
    if (value.length > 2097152) { throw new Error('Response limit'); }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      let code = '';
      try { code = (JSON.parse(value) as ErrorResponse).error.code; } catch (_) {}
      const retry = response.headers?.['retry-after'] ?? response.headers?.['Retry-After'];
      throw new ApiFailure(response.statusCode, code || 'HTTP_ERROR', typeof retry === 'string' ? retry : '');
    }
    try { return JSON.parse(value.length > 0 ? value : '{}') as T; }
    catch (_error) { throw new ApiFailure(0, 'INVALID_RESPONSE'); }
  }
  private check(): void {
    if (this.hooks && this.boundStamp !== this.hooks.stamp()) { throw new Error('SESSION_SCOPE_CHANGED'); }
  }
  private async authorized<T>(operation: (token: string) => Promise<T>): Promise<T> {
    const hooks = this.hooks;
    if (!hooks) { return operation(this.token); }
    const stamp = this.boundStamp;
    let token = await hooks.before(stamp); this.check();
    try {
      const result = await operation(token); this.check(); return result;
    } catch (error) {
      this.check();
      if (!(error instanceof ApiFailure) || error.status !== 401) { throw error as Error; }
      if (error.code === 'ACCESS_EXPIRED') { token = await hooks.refresh(token, stamp); }
      else {
        const current = await hooks.before(stamp);
        if (current === token) { await hooks.rejected(token, stamp); throw error as Error; }
        token = current;
      }
      this.check();
      try { const result = await operation(token); this.check(); return result; }
      catch (second) {
        if (second instanceof ApiFailure && second.status === 401) { await hooks.rejected(token, stamp); }
        throw second as Error;
      }
    }
  }
  async request<T>(path: string, method: rcp.HttpMethod = 'GET', body: string = ''): Promise<T> {
    const publicPath = path.startsWith('/auth/contact/') || ['/bootstrap', '/auth/captcha', '/auth/register', '/auth/login', '/auth/refresh', '/auth/reauthenticate', '/auth/recover'].includes(path);
    if (publicPath) { return this.requestRaw<T>(path, method, body, ''); }
    return this.authorized<T>((token: string) => this.requestRaw<T>(path, method, body, token));
  }
  // Never attach an account token or reuse its cookies for an anonymous consultation.
  private consultation: string = '';
  async visitor<T>(path: string, body: string = ''): Promise<T> {
    if (!['', '/history', '/messages'].includes(path)) { throw new Error('INVALID_CONSULTATION_PATH'); }
    const session = this.session(7000);
    try {
      const headers: rcp.RequestHeaders = {
        'Origin': this.base, 'X-JobsIM-Website': 'contact', 'Content-Type': 'application/json', 'Accept': 'application/json'
      };
      if (this.consultation) { headers['Cookie'] = this.consultation; }
      const result = await session.fetch(new rcp.Request(this.base + '/api/website-contact' + path,
        body.length ? 'POST' : 'GET', headers, body.length ? body : undefined));
      const decoded = this.decode<T>(result);
      if (path === '') {
        const raw = result.headers?.['set-cookie'] ?? result.headers?.['Set-Cookie'];
        const cookie = (typeof raw === 'string' ? raw : raw?.[0] ?? '').split(';')[0];
        if (!/^__Secure-jobsim_consultation_[A-Za-z0-9_-]{16}=[A-Za-z0-9_-]{43}$/.test(cookie)) {
          throw new Error('CONSULTATION_UNAVAILABLE');
        }
        this.consultation = cookie;
      }
      return decoded;
    } finally { session.close(); }
  }
  private async requestRaw<T>(path: string, method: rcp.HttpMethod, body: string, token: string): Promise<T> {
    const session = this.session(5000);
    try {
      const headers: rcp.RequestHeaders = { 'Accept': 'application/json', 'Content-Type': 'application/json' };
      if (token.length > 0) { headers['Authorization'] = 'Bearer ' + token; }
      const request = new rcp.Request(this.base + '/api' + path, method, headers, body.length > 0 ? body : undefined);
      return this.decode<T>(await session.fetch(request));
    } catch (error) { if (error instanceof ApiFailure) { throw error; } throw new ApiFailure(0, 'TRANSPORT_UNKNOWN'); } finally { session.close(); }
  }
  async migration<T>(path: string, method: rcp.HttpMethod, body: string, store: string, current: () => boolean = () => true): Promise<T> {
    if (!/^[0-9a-f-]{36}$/.test(store) || !/^\/sync\/(migration-capabilities|migration-pairings|migration-pairing-results|migration-results|migrations(?:\/[0-9a-f-]{36}(?:\/(?:key|validate|installed|cancel))?)?)$/.test(path) || body.length > 128*1024*1024) { throw new Error('MIGRATION_INVALID'); }
    return this.authorized<T>(async (token: string) => {
      const session = this.session(120000);const timer=setInterval(()=>{if(!current()){session.close();}},100);
      try { if(!current()){throw new Error('MIGRATION_CONTEXT_CHANGED');}const request = new rcp.Request(this.base + '/api' + path,method,{ 'Authorization':'Bearer '+token,'X-JobsIM-Store-Generation':store,'Content-Type':'application/json','Accept':'application/json','Cache-Control':'no-store' },body || undefined); return this.decode<T>(await session.fetch(request)); }
      catch (error) { if (error instanceof ApiFailure) { throw error; } throw new ApiFailure(0,'MIGRATION_RESULT_UNKNOWN'); } finally { clearInterval(timer);session.close(); }
    });
  }
  async receipt<T>(path: string, method: rcp.HttpMethod, body: string, store: string, current: () => boolean = () => true): Promise<T> {
    if (!/^[0-9a-f-]{36}$/.test(store) || !/^\/sync\/(receipt-context(?:\?schemaVersion=[12])?|receipt-profiles\?schemaVersion=[12]&buildDigest=[0-9a-f]{64}|receipt-targets\/[0-9a-f-]{36}(?:\?schemaVersion=[12](?:&qualificationId=[0-9a-f-]{36})?)?|storage(?:-results)?|receipt-challenges|receipts|receipt-results|object-receipt-challenges|object-receipts|object-receipt-results)$/.test(path) || body.length > 32*1024) { throw new Error('RECEIPT_INVALID'); }
    return this.authorized<T>(async (token: string) => {
      const session = this.session(120000);const timer=setInterval(()=>{if(!current()){session.close();}},100);
      try { if(!current()){throw new Error('RECEIPT_CONTEXT_CHANGED');}const request = new rcp.Request(this.base + '/api' + path,method,{ 'Authorization':'Bearer '+token,'X-JobsIM-Store-Generation':store,'Content-Type':'application/json','Accept':'application/json','Cache-Control':'no-store' },body || undefined); return this.decode<T>(await session.fetch(request)); }
      catch (error) { if (error instanceof ApiFailure) { throw error; } throw new ApiFailure(0,'RECEIPT_RESULT_UNKNOWN'); } finally { clearInterval(timer);session.close(); }
    });
  }
  async migrationBytes(path: string, store: string, limit: number, current: () => boolean = () => true): Promise<Uint8Array> {
    if (!/^[0-9a-f-]{36}$/.test(store) || !/^\/(sync\/migrations\/[0-9a-f-]{36}\/capsule|media\/[0-9a-f-]{36}|messages\/[0-9a-f-]{36}\/attachment)$/.test(path) || !Number.isSafeInteger(limit) || limit < 1 || limit > 128*1024*1024+4096) { throw new Error('MIGRATION_INVALID'); }
    return this.authorized<Uint8Array>(async (token: string) => {
      const session = this.session(120000);const timer=setInterval(()=>{if(!current()){session.close();}},100);
      try {
        if(!current()){throw new Error('MIGRATION_CONTEXT_CHANGED');}const request = new rcp.Request(this.base + '/api' + path,'GET',{ 'Authorization':'Bearer '+token,'X-JobsIM-Store-Generation':store,'Cache-Control':'no-store' });
        request.configuration = { tracing: { httpEventsHandler: { onHeaderReceive: (headers: rcp.ResponseHeaders) => { const length=headers['content-length'];if(typeof length==='string' && /^\d+$/.test(length) && Number(length)>limit){session.close();throw new Error('MIGRATION_FILE_LIMIT');} } } } };
        const response=await session.fetch(request);if(response.statusCode!==200){this.decode<Object>(response);}const bytes=response.body??(response.headers['content-length']==='0'?new ArrayBuffer(0):undefined);if(!bytes || bytes.byteLength>limit){throw new Error('MIGRATION_FILE_LIMIT');}const length=response.headers['content-length'];if(length!==undefined&&(typeof length!=='string'||!/^\d+$/.test(length)||Number(length)!==bytes.byteLength)){throw new Error('MIGRATION_FILE_INCOMPLETE');}if(!current()){new Uint8Array(bytes).fill(0);throw new Error('MIGRATION_CONTEXT_CHANGED');}return new Uint8Array(bytes);
      }catch(error){if(error instanceof ApiFailure){throw error;}throw new ApiFailure(0,'MIGRATION_RESULT_UNKNOWN');}finally{clearInterval(timer);session.close();}
    });
  }
  async upload(uri: string, contentType: string = 'application/octet-stream', name: string = 'attachment'): Promise<MediaResult> {
    return this.authorized<MediaResult>((token: string) => this.uploadRaw(uri, token, contentType, name));
  }
  async uploadContactVerification(uri: string, name: string, contentType: string, scope: ContactUploadScope): Promise<string> {
    const file = fs.openSync(uri, fs.OpenMode.READ_ONLY);
    let bytes: ArrayBuffer;
    try {
      const size = fs.statSync(file.fd).size;
      if (size <= 0 || size > 25 * 1024 * 1024 || !/^(image|video)\//.test(contentType)) {
        throw new Error('CONTACT_VERIFICATION_INVALID');
      }
      bytes = new ArrayBuffer(size);
      if (fs.readSync(file.fd, bytes) !== size) { throw new Error('CONTACT_VERIFICATION_INVALID'); }
    } finally {
      fs.closeSync(file);
    }
    try {
      const hash = cryptoFramework.createMd('SHA256');
      await hash.update({ data: new Uint8Array(bytes) });
      const digest = Array.from((await hash.digest()).data).map((value: number) => value.toString(16).padStart(2, '0')).join('');
      return await this.authorized<string>(async (token: string) => {
        const session = this.session(30000);
        try {
          const fields: rcp.MultipartFormFields = {
            requestId: scope.requestId, userId: scope.userId, deviceId: scope.deviceId,
            familyId: scope.familyId, restoreEpoch: scope.restoreEpoch,
            name: name, size: bytes.byteLength.toString(), sha256: digest,
            file: { contentType: contentType, remoteFileName: name, contentOrPath: { content: bytes } }
          };
          const request = new rcp.Request(this.base + '/api/media/contact-verification', 'POST',
            { Authorization: 'Bearer ' + token }, new rcp.MultipartForm(fields));
          const result = this.decode<ContactUploadResult>(await session.fetch(request));
          if (result.protocol !== 'stable-upload-v1' || result.uploadState !== 'committed' ||
              result.requestId !== scope.requestId || result.sha256 !== digest ||
              String(result.size) !== String(bytes.byteLength) || !/^[0-9a-f-]{36}$/i.test(result.id)) {
            throw new Error('CONTACT_VERIFICATION_INVALID');
          }
          return result.id;
        } finally {
          session.close();
        }
      });
    } finally {
      new Uint8Array(bytes).fill(0);
    }
  }
  private async uploadRaw(uri: string, token: string, contentType: string, name: string): Promise<MediaResult> {
    const file = fs.openSync(uri, fs.OpenMode.READ_ONLY);
    let buffer: ArrayBuffer;
    try {
      const size = fs.statSync(file.fd).size;
      if (size > 25 * 1024 * 1024) { throw new Error('Attachment limit: 25 MiB'); }
      buffer = new ArrayBuffer(size);
      const read = fs.readSync(file.fd, buffer);
      if (read !== size) { throw new Error('Incomplete attachment'); }
    } finally { fs.closeSync(file); }
    const session = this.session(30000);
    try {
      const fields: rcp.MultipartFormFields = { file: { contentType: contentType, remoteFileName: name, contentOrPath: { content: buffer } } };
      const request = new rcp.Request(this.base + '/api/media', 'POST', { 'Authorization': 'Bearer ' + token }, new rcp.MultipartForm(fields));
      return this.decode<MediaResult>(await session.fetch(request));
    } catch (error) { if (error instanceof ApiFailure) { throw error; } throw new ApiFailure(0, 'TRANSPORT_UNKNOWN'); } finally { session.close(); }
  }
  async chatVideoRequest(tail: string, method: rcp.HttpMethod, family: string,
    body: string | ArrayBuffer | undefined, contentType: string, current: () => boolean): Promise<ChatVideoResponse> {
    if (!/^[0-9a-f-]{36}$/i.test(family) ||
        !/^(?:\/[0-9a-f-]{36}(?:\?offset=[0-9]+|\/(?:poster|finish))?)?$/i.test(tail)) {
      throw new Error('VIDEO_UPLOAD_INVALID');
    }
    return this.authorized<ChatVideoResponse>(async (token: string) => {
      if (!current()) { throw new Error('VIDEO_UPLOAD_STOPPED'); }
      const session = this.session(120000);
      const cancel = setInterval(() => { if (!current()) { session.close(); } }, 120);
      try {
        const headers: rcp.RequestHeaders = {
          Authorization: 'Bearer ' + token, 'X-JobsIM-Auth-Family': family, Accept: 'application/json',
          'Content-Type': contentType,
        };
        const path = this.base + '/api/media/video-uploads' + tail;
        const response = await session.fetch(new rcp.Request(path, method, headers, body));
        if (!current()) { throw new Error('VIDEO_UPLOAD_STOPPED'); }
        return this.decode<ChatVideoResponse>(response);
      } catch (error) {
        if (!current()) { throw new Error('VIDEO_UPLOAD_STOPPED'); }
        if (error instanceof ApiFailure) { throw error; }
        throw new ApiFailure(0, 'VIDEO_UPLOAD_TRANSPORT');
      } finally {
        clearInterval(cancel);
        session.close();
      }
    });
  }
  async downloadChatVideo(path: string, target: string, current: () => boolean): Promise<string> {
    if (!/^\/(?:media\/[0-9a-f-]{36}|messages\/[0-9a-f-]{36}\/attachment)$/i.test(path)) {
      throw new Error('Invalid private video resource path');
    }
    return this.authorized<string>(async (token: string) => {
      if (!current()) { throw new Error('VIDEO_DOWNLOAD_STOPPED'); }
      const file = fs.openSync(target, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
      const session = this.session(120000);
      const cancel = setInterval(() => { if (!current()) { session.close(); } }, 120);
      let size = 0;
      try {
        const request = new rcp.Request(this.base + '/api' + path, 'GET', {
          Authorization: 'Bearer ' + token, 'Cache-Control': 'no-store',
        });
        request.destination = (buffer: ArrayBuffer): void => {
          if (!current() || fs.writeSync(file.fd, buffer) !== buffer.byteLength) {
            throw new Error('VIDEO_DOWNLOAD_INCOMPLETE');
          }
          size += buffer.byteLength;
        };
        const response = await session.fetch(request);
        if (response.statusCode !== 200) {
          let code = '';
          if (size > 0 && size <= 2 * 1024 * 1024) {
            try { code = (JSON.parse(fs.readTextSync(target)) as ErrorResponse).error.code; } catch (_) {}
          }
          if (code) { throw new ApiFailure(response.statusCode, code); }
          this.decode<Object>(response);
          throw new ApiFailure(response.statusCode, 'VIDEO_DOWNLOAD_INVALID');
        }
        const mime = response.headers['content-type'];
        const length = response.headers['content-length'];
        if (!current() || size === 0 || typeof mime !== 'string' || !mime.startsWith('video/') ||
            (typeof length === 'string' && Number(length) !== size)) {
          throw new Error('VIDEO_DOWNLOAD_INCOMPLETE');
        }
        return mime;
      } finally {
        clearInterval(cancel);
        session.close();
        fs.closeSync(file);
      }
    });
  }
  async download(path: string): Promise<DownloadResult> {
    return this.authorized<DownloadResult>((token: string) => this.downloadRaw(path, token));
  }
  private async downloadRaw(path: string, token: string): Promise<DownloadResult> {
    const poster = /^\/media\/[0-9a-f-]{36}\/poster$/i.test(path);
    if (!poster && !/^\/(media|avatars)\/[A-Za-z0-9_-]+$/.test(path) && !/^\/messages\/[A-Za-z0-9_-]+\/attachment$/.test(path) &&
        !/^\/media\/contact-verification\/[0-9a-f-]{36}$/i.test(path)) { throw new Error('Invalid private resource path'); }
    const session = this.session(30000);
    try {
      const response = await session.fetch(new rcp.Request(this.base + '/api' + path, 'GET', { Authorization: 'Bearer ' + token }));
      if (response.statusCode < 200 || response.statusCode >= 300) { this.decode<Object>(response); }
      const data = response.body;
      if (!data || data.byteLength > (poster ? 512 * 1024 : 25 * 1024 * 1024)) { throw new Error('Attachment size limit'); }
      const mime = response.headers['content-type'];
      return { data: data, contentType: typeof mime === 'string' ? mime : 'application/octet-stream' };
    } catch (error) { if (error instanceof ApiFailure) { throw error; } throw new ApiFailure(0, 'TRANSPORT_UNKNOWN'); } finally { session.close(); }
  }
  async dataExport(job: string, ticket: string, sink: ExportSink, current: () => boolean): Promise<ExportPrepared> {
    if (!/^[0-9a-f-]{36}$/.test(job) || !/^[A-Za-z0-9_-]{16,256}$/.test(ticket)) { ExportRules.fail('EXPORT_FILE_INVALID'); }
    try {
      return await this.authorized<ExportPrepared>(async (token: string) => {
        if (!current()) { ExportRules.fail('EXPORT_CONTEXT_CHANGED'); }
        sink.reset(); const session = this.session(120000); let stopped = '';
        const timer = setInterval(() => { if (!current()) { stopped = 'EXPORT_CONTEXT_CHANGED'; session.close(); } }, 100);
        try {
          const request = new rcp.Request(this.base + '/api/me/data-exports/' + job + '/download', 'GET', { 'Authorization': 'Bearer ' + token, 'X-JobsIM-Download-Token': ticket, 'Accept': 'application/zip', 'Cache-Control': 'no-store' });
          request.destination = (bytes: ArrayBuffer) => { try { if (!current()) { ExportRules.fail('EXPORT_CONTEXT_CHANGED'); } sink.write(bytes); } catch (error) { stopped = (error as Error).message; session.close(); throw error as Error; } };
          request.configuration = { tracing: { httpEventsHandler: { onHeaderReceive: (headers: rcp.ResponseHeaders) => { const value = headers['content-length']; if (typeof value === 'string' && /^\d+$/.test(value) && Number(value) > ExportRules.limit) { stopped = 'EXPORT_FILE_LIMIT'; session.close(); } } } } };
          const response = await session.fetch(request);
          if (stopped) { throw new Error(stopped); }
          if (response.statusCode !== 200) { let code = 'EXPORT_DOWNLOAD_FAILED'; try { code = (JSON.parse(sink.errorText()) as ErrorResponse).error.code; } catch (_) {} throw new ApiFailure(response.statusCode, code); }
          const mime = response.headers['content-type']; const disposition = response.headers['content-disposition']; const length = response.headers['content-length'];
          if (typeof mime !== 'string' || mime.split(';')[0].trim().toLowerCase() !== 'application/zip' || typeof disposition !== 'string' || length !== undefined && (typeof length !== 'string' || !/^\d+$/.test(length))) { ExportRules.fail('EXPORT_FILE_INVALID'); }
          if (!current()) { ExportRules.fail('EXPORT_CONTEXT_CHANGED'); }
          return await sink.finish(job, ExportRules.fileName(disposition), typeof length === 'string' ? Number(length) : -1);
        } catch (error) { if (stopped) { throw new Error(stopped); } throw error as Error; }
        finally { clearInterval(timer); session.close(); }
      });
    } catch (error) { sink.dispose(); throw error as Error; }
  }
  async avatar(path: string, requestId: string, expectedVersion: string, job: AvatarTransfer): Promise<AvatarOperation> {
    return this.authorized<AvatarOperation>(async (token: string) => {
      job.check();
      const session = this.session(120000);
      job.abort = () => session.cancel();
      try {
        const fields: rcp.MultipartFormFields = {
          file: { remoteFileName: 'avatar', contentType: 'application/octet-stream', contentOrPath: path },
          requestId: requestId, expectedVersion: expectedVersion
        };
        job.submitted = true;
        const result = await session.fetch(new rcp.Request(this.base + '/api/me/avatar', 'POST',
          { Authorization: 'Bearer ' + token }, new rcp.MultipartForm(fields)));
        job.check();
        return this.decode<AvatarOperation>(result);
      } catch (error) {
        job.check();
        if (error instanceof ApiFailure) { throw error; }
        throw new ApiFailure(0, 'TRANSPORT_UNKNOWN');
      } finally { job.abort = undefined; session.close(); }
    });
  }
}
