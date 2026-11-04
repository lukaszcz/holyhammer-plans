/* Monotonic time for prover deadlines.  A negative result is an error. */
#define _POSIX_C_SOURCE 200809L
#include <time.h>

double hh_monotonic_seconds(void)
{
#if defined(CLOCK_MONOTONIC)
  struct timespec ts;
  if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0)
    return -1.0;
  return (double)ts.tv_sec + (double)ts.tv_nsec / 1000000000.0;
#else
  return -1.0;
#endif
}
