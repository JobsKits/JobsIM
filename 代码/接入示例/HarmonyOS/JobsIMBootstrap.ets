import { http } from '@kit.NetworkKit';

interface JobsIMBootstrap {
  protocolVersion: string;
  deploymentId: string;
  name: string;
}

// origin 只接收 HTTPS 源地址。应用需声明 ohos.permission.INTERNET。
export async function jobsIMServerName(origin: string, expectedID: string): Promise<string> {
  if (!/^https:\/\/[^/?#@\s]+$/.test(origin) || expectedID.length === 0) {
    throw new Error('请传入 HTTPS 服务地址和部署标识');
  }
  const client = http.createHttp();
  try {
    const response = await client.request(origin + '/api/bootstrap', {
      method: http.RequestMethod.GET,
      usingCache: false,
      connectTimeout: 8000,
      readTimeout: 8000,
      expectDataType: http.HttpDataType.STRING
    });
    if (response.responseCode !== 200 || typeof response.result !== 'string') {
      throw new Error('JobsIM HTTP ' + response.responseCode);
    }
    const info = JSON.parse(response.result) as JobsIMBootstrap;
    if (info.protocolVersion !== '1' || info.deploymentId !== expectedID ||
      typeof info.name !== 'string' || info.name.trim().length === 0) {
      throw new Error('协议版本、部署标识或名称无效');
    }
    return info.name;
  } catch (error) {
    if (error instanceof Error) {
      throw error;
    }
    throw new Error('JobsIM 服务请求失败');
  } finally {
    client.destroy();
  }
}
