import type { ApiError, Edition } from "./admin-api";

// 基础版仅使用公共管理能力。
export function editionSettings(_accounts: { id: string }[], _error: typeof ApiError): Edition {
  return { features: {} };
}
