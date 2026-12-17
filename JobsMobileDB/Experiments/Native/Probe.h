#pragma once

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct {
    uint8_t *data;
    size_t size;
} Bytes;

// With no path, only measure ownership transfer. A write returns a copy after COMMIT.
Bytes probe(uint32_t abi, const uint8_t *data, size_t size, const char *path, int fail);
void release_probe(Bytes result);

#ifdef __cplusplus
}
#endif
