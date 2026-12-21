#ifndef JOBS_REMOTE_KITS_H
#define JOBS_REMOTE_KITS_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

enum {
    JR_IDLE = 0,
    JR_VIEWING = 1,
    JR_REQUESTED = 2,
    JR_CONTROL = 3,
    JR_CAPACITY = 256
};

/* One handle per authenticated peer and shared surface. Never transmit handles. */
uint32_t jr_new(void);                  /* Zero if unavailable. */
uint32_t jr_free(uint32_t handle);
uint32_t jr_start(uint32_t handle);     /* After the sharer's local confirmation. */
uint32_t jr_request(uint32_t handle);
uint32_t jr_deny(uint32_t handle);
uint32_t jr_revoke(uint32_t handle);
uint32_t jr_stop(uint32_t handle);

/* Supply monotonic local milliseconds. Only the sharer grants control.
   TTL must be in (0, 3600000]. The grant ID is a revision, not a secret. */
uint32_t jr_grant(uint32_t handle, double now_ms, double ttl_ms);
uint32_t jr_state(uint32_t handle, double now_ms);
uint32_t jr_accept(uint32_t handle, uint32_t grant, uint32_t sequence, double now_ms);

/* On the visible image, after removing letterboxing. Invalid values return -1. */
double jr_map(double offset, double extent);
int32_t jr_pixel(double ratio, uint32_t size);

#ifdef __cplusplus
}
#endif
#endif
