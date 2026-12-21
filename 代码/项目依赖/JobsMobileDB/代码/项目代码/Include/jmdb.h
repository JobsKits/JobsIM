//  jmdb.h
//  JobsMobileDB
//
//  Created by Jobs on 2026年12月15日，星期二.
//

#ifndef JOBS_MOBILE_DB_H
#define JOBS_MOBILE_DB_H
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define JMDB_ABI 1
typedef struct {
    char *data;
    size_t size;
} jmdb_result;

/* Blocking. Keep input valid through return. Output is UTF-8, not NUL terminated.
   On allocation failure data is NULL: resolve any outstanding operation by ID. */
__attribute__((visibility("default")))
jmdb_result jmdb_call(uint32_t abi, const char *json, size_t size);

__attribute__((visibility("default")))
void jmdb_free(jmdb_result result);

#ifdef __cplusplus
}
#endif
#endif
