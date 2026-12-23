#include "common.h"
int64_t a[300000];
void quick(int64_t lo, int64_t hi) {
    if (lo < hi) {
        int64_t pivot = AT(a,hi,300000);
        int64_t i = lo, j = lo;
        while (j < hi) {
            if (AT(a,j,300000) < pivot) {
                int64_t tmp = AT(a,i,300000);
                AT(a,i,300000) = AT(a,j,300000);
                AT(a,j,300000) = tmp;
                i++;
            }
            j++;
        }
        int64_t tmp = AT(a,i,300000);
        AT(a,i,300000) = AT(a,hi,300000);
        AT(a,hi,300000) = tmp;
        quick(lo, i-1);
        quick(i+1, hi);
    }
}
int main(void) {
    int64_t n;
    if (scanf("%" SCNd64, &n) != 1 || n<0 || n>300000) return 1;
    int64_t s=1, i=0;
    while (i<n) {
        s=(s*48271)%2147483647;
        AT(a,i,300000)=s%1000000;
        i++;
    }
    quick(0,n-1);
    int sorted=1;
    int64_t sum=0;
    i=0;
    while(i<n) {
        if(i>0) {
            if(AT(a,i,300000)<AT(a,i-1,300000)) sorted=0;
        }
        sum+=(i+1)*AT(a,i,300000);
        i++;
    }
    printf("%s\n%" PRId64 "\n",sorted?"true":"false",sum);
    return 0;
}
