#include <stdint.h>
#include <inttypes.h>
#include <stdio.h>
int64_t fib(int64_t n) {
    if (n < 2) return n;
    return fib(n - 1) + fib(n - 2);
}
int main(void) {
    int64_t n;
    if (scanf("%" SCNd64, &n) != 1) return 1;
    printf("%" PRId64 "\n", fib(n));
    return 0;
}
