#include <stdint.h>
#include <inttypes.h>
#include <stdio.h>
static int64_t inc(int64_t x) { return x+1; }
static int64_t square(int64_t x) { return x*x; }
int main(void) {
    int64_t n, sum=0;
    if (scanf("%" SCNd64, &n)!=1) return 1;
    for (int64_t i=0;i<n;i++) sum=sum+inc(i)+square(i&1023);
    printf("%" PRId64 "\n",sum);
    return 0;
}
