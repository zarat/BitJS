#include "common.h"
int main(void) {
    int64_t n;
    if (scanf("%" SCNd64, &n) != 1 || n < 0 || n > 320) return 1;
    double *a = calloc(102400, sizeof(double));
    double *b = calloc(102400, sizeof(double));
    double *c = calloc(102400, sizeof(double));
    if (!a || !b || !c) return 1;
    int64_t t = 0;
    while (t < n*n) {
        AT(a,t,102400) = (double)((t * 13 + 7) % 19) * 0.125;
        AT(b,t,102400) = (double)((t * 17 + 3) % 23) * 0.125;
        t++;
    }
    int64_t i = 0;
    while (i < n) {
        int64_t j = 0;
        while (j < n) {
            double v = 0.0;
            int64_t k = 0;
            while (k < n) {
                v += AT(a,i*n+k,102400) * AT(b,k*n+j,102400);
                k++;
            }
            AT(c,i*n+j,102400) = v;
            j++;
        }
        i++;
    }
    double total = 0.0;
    t = 0;
    while (t < n*n) {
        total += AT(c,t,102400);
        t++;
    }
    printf("%" PRId64 "\n", (int64_t)(total * 64.0));
    free(a); free(b); free(c);
    return 0;
}
