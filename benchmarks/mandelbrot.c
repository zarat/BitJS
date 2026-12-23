#include "common.h"
int main(void) {
    int64_t n;
    if (scanf("%" SCNd64, &n) != 1 || n <= 0) return 1;
    int64_t y = 0, checksum = 0;
    while (y < n) {
        double cy = -1.25 + 2.5 * (double)y / (double)n;
        int64_t x = 0;
        while (x < n) {
            double cx = -2.0 + 3.0 * (double)x / (double)n;
            double zx = 0.0, zy = 0.0;
            int64_t itr = 0;
            while (itr < 256) {
                double xx = zx*zx;
                double yy = zy*zy;
                if (xx + yy > 4.0) break;
                double xy = zx*zy;
                zx = xx - yy + cx;
                zy = xy*2.0 + cy;
                itr++;
            }
            checksum += itr;
            x++;
        }
        y++;
    }
    printf("%" PRId64 "\n", checksum);
    return 0;
}
