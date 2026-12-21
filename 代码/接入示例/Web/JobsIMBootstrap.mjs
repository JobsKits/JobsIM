// 在 JobsIM 同源页面中调用。也可在 Node 中向本机示例网关发起请求。
export async function jobsIMServerName(expectedID, origin = location.origin) {
  const base = new URL(origin);
  if (base.protocol !== 'https:' && !(base.protocol === 'http:' && base.hostname === '127.0.0.1')) {
    throw new Error('需要 HTTPS 服务地址');
  }
  const response = await fetch(new URL('/api/bootstrap', base.origin), {
    credentials: 'omit',
    redirect: 'error',
    cache: 'no-store',
    signal: AbortSignal.timeout(8000),
  });
  if (response.status !== 200) throw new Error(`JobsIM HTTP ${response.status}`);
  const data = await response.json();
  if (!expectedID || data.protocolVersion !== '1' || data.deploymentId !== expectedID ||
      typeof data.name !== 'string' || !data.name.trim()) {
    throw new Error('协议版本、部署标识或名称无效');
  }
  return data.name;
}
