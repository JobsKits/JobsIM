import { systemDateTime } from '@kit.BasicServicesKit';
import * as core from 'libjobs_remote_kits.so';

function nowMs(): number {
  return systemDateTime.getUptime(systemDateTime.TimeType.STARTUP);
}

// approved 仅由共享方在本机选择。返回值表示演练结果，不代表授予了控制权。
export function checkConsent(approved: boolean): boolean {
  const id = core.jr_new();
  if (id === 0) {
    return false;
  }
  try {
    if (core.jr_start(id) !== 1 || core.jr_request(id) !== 1) {
      return false;
    }
    if (!approved) {
      return core.jr_deny(id) === 1 && core.jr_state(id, nowMs()) === 1;
    }
    const grant = core.jr_grant(id, nowMs(), 30000);
    return grant !== 0 && core.jr_accept(id, grant, 1, nowMs()) === 1 &&
      core.jr_accept(id, grant, 1, nowMs()) === 0 &&
      core.jr_revoke(id) === 1 && core.jr_accept(id, grant, 2, nowMs()) === 0;
  } finally {
    core.jr_stop(id);
    core.jr_free(id);
  }
}
