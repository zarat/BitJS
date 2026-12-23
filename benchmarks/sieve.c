#include "common.h"
int main(void) {
    int64_t n;
    if (scanf("%" SCNd64, &n) != 1 || n < 0 || n > 5000000) return 1;
    uint8_t *composite = calloc(5000001, sizeof(uint8_t));
    if (!composite) return 1;
    int64_t p = 2;
    while (p*p <= n) {
        if (AT(composite,p,5000001) == 0) {
            int64_t j = p*p;
            while (j <= n) {
                AT(composite,j,5000001) = 1;
                j += p;
            }
        }
        p++;
    }
    int64_t count = 0, i = 2;
    while (i <= n) {
        if (AT(composite,i,5000001) == 0) count++;
        i++;
    }
    printf("%" PRId64 "\n", count);
    free(composite);
    return 0;
}
