#include <limits.h>
#include <time.h>

/* Harness-only: return nanoseconds from CLOCK_MONOTONIC, or -1 on error.
   Poly/ML's signed int may be narrower than C long; the caller also checks. */
long hh25_monotonic_ns(void)
{
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0 || ts.tv_sec < 0 ||
        ts.tv_sec > (LONG_MAX - ts.tv_nsec) / 1000000000L)
        return -1;
    return ts.tv_sec * 1000000000L + ts.tv_nsec;
}
