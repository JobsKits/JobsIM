// Created by Jobs on 2026年12月23日，星期三.

import { api, ApiError, json } from "./api";
import { authSnapshotCurrent, type AuthSnapshot } from "./AuthSession";

export type AdminWrite = {
  requestId: string;
  payload: Record<string, unknown>;
  authorizationId?: string;
  checkingResult?: boolean;
};

export function uncertainAdminRequest(error: unknown, action?: string): boolean {
  return error instanceof TypeError || error instanceof SyntaxError ||
    (error instanceof DOMException && error.name === "TimeoutError") ||
    (error instanceof ApiError && ([502, 503, 504].includes(error.status) ||
      (action === "membership.publish" && error.status === 500 && error.code === "INTERNAL")));
}

// 重试使用同一份原单和授权，跨登录边界时不再发起后续步骤。
export async function sendAdminWrite<T>(
  op: { action: string; targetId: string; path: string; method: string },
  operation: AdminWrite, owner: AuthSnapshot, otp: string | undefined,
  authorized: () => void, signal?: AbortSignal,
): Promise<T> {
  const submit = async <R>(path: string, options: RequestInit) => {
    signal?.throwIfAborted();
    if (!authSnapshotCurrent(owner)) throw new DOMException("Session changed", "AbortError");
    if (op.action !== "capability.update" && op.action !== "membership.publish") return api<R>(path, options);
    try {
      return await api<R>(path, { ...options, signal }, 12000);
    } catch (error) {
      if (!uncertainAdminRequest(error, op.action) || !authSnapshotCurrent(owner) || signal?.aborted) throw error;
      return api<R>(path, { ...options, signal }, 12000);
    }
  };
  if (!operation.authorizationId) {
    const proof = await submit<{ authorizationId: string }>("/auth/step-up", json("POST", {
      action: op.action, targetId: op.targetId, requestId: operation.requestId, otp, payload: operation.payload,
    }));
    if (!proof?.authorizationId || typeof proof.authorizationId !== "string") throw new SyntaxError("Invalid authorization");
    operation.authorizationId = proof.authorizationId;
    authorized();
  }
  return submit<T>(op.path, json(op.method, {
    ...operation.payload, requestId: operation.requestId, stepUpId: operation.authorizationId,
  }));
}
