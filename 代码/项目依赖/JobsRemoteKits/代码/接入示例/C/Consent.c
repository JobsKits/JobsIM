// 仅验证本地会话，不读取屏幕或注入系统事件。时间为单调毫秒测试值。
#include "JobsRemoteKits.h"
#include <stdio.h>

int main(void) {
    const uint32_t id = jr_new();
    if (id == 0) return 1;
    int ok = jr_start(id) && jr_request(id) && jr_deny(id) && jr_request(id);
    const uint32_t grant = ok ? jr_grant(id, 100, 500) : 0;
    ok = grant && jr_accept(id, grant, 1, 101)
        && !jr_accept(id, grant, 1, 102)
        && jr_revoke(id) && !jr_accept(id, grant, 2, 103);
    jr_stop(id);
    jr_free(id);
    puts(ok ? "JobsRemoteKits consent OK" : "JobsRemoteKits consent failed");
    return ok ? 0 : 1;
}
