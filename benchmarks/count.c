#include <stdint.h>
#include <inttypes.h>
#include <stdio.h>
int main(void) {
    int64_t n, i = 0;
    if (scanf("%" SCNd64, &n) != 1) return 1;
    while (i < n) {
        i++;
    }
    printf("%" PRId64 "\n", i);
    return 0;
}
