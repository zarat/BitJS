#include <stdint.h>
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#ifdef CHECK_BOUNDS
static inline int64_t index_checked(int64_t i, int64_t len) {
    if ((uint64_t)i >= (uint64_t)len) abort();
    return i;
}
#define AT(a,i,len) ((a)[index_checked((i),(len))])
#else
#define AT(a,i,len) ((a)[(i)])
#endif
