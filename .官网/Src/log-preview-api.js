// Created by Jobs on 2026年12月30日，星期三.
import { ApiError, createLogSample } from "./log-samples.js";

export { ApiError };
export const json = (method, data) => ({ method, body: JSON.stringify(data) });

// 每个页面只有一块客服演示。离开该页或切换分期时清除当前操作。
let current;
export function openLogSample() {
  const session = createLogSample();
  current = session;
  return () => { if (current === session) current = undefined; };
}

export async function api(path, options = {}) {
  options.signal?.throwIfAborted();
  if (!current) throw new ApiError(403, "FORBIDDEN");
  return current(path, options.body && JSON.parse(options.body));
}
