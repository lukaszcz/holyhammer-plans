#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdlib.h>
#include <sys/time.h>
#include <unistd.h>

int gettimeofday(struct timeval *tv, void *zone)
{
  static int (*actual)(struct timeval *, void *);
  const char *marker = getenv("HH_TEST_CLOCK_MARKER");
  if (!actual) actual = dlsym(RTLD_NEXT, "gettimeofday");
  int result = actual(tv, zone);
  if (!result && marker && access(marker, F_OK) == 0) tv->tv_sec += 100;
  return result;
}
