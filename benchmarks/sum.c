#include <stdint.h>
#include <inttypes.h>
#include <stdio.h>
int main(void) {
    int64_t n, i = 0, sum = 0;
    if (scanf("%" SCNd64, &n) != 1) return 1;
    while (i < n) {
        sum += i;
        i++;
    }
    printf("%" PRId64 "\n", sum);
    return 0;
}
