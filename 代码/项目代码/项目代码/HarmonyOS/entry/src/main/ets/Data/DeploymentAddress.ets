import url from '@ohos.url';
import { SyncJSON } from './SyncProtocol';

export class DeploymentAddress {
  static readonly maxBytes: number = 64 * 1024;

  static parse(text: string): string {
    return DeploymentAddress.origin(SyncJSON.parse(text).get('url').string());
  }

  static connectionDraft(raw: string): string {
    return DeploymentAddress.origin(raw.trim().replace(/^http:\/\//i, 'https://'));
  }

  private static origin(raw: string): string {
    const address = raw.trim();
    const parts = /^https:\/\/(\[[0-9a-f:.]+\]|[a-z0-9.-]+)(?::([0-9]+))?\/?$/i.exec(address);
    if (!parts) { throw new Error('INVALID_DEPLOYMENT_ADDRESS'); }
    const parsed = url.URL.parseURL(address);
    const port = parts[2];
    if (!parsed.hostname || (port && (Number(port) < 1 || Number(port) > 65535))) {
      throw new Error('INVALID_DEPLOYMENT_ADDRESS');
    }
    return 'https://' + parts[1].toLowerCase() + (port ? ':' + String(Number(port)) : '');
  }
}
