# TASK08 initial freshness selftest runner

This draft runs the uninstrumented HolyHammer selftest against the pinned
TASK08 source, with a private overlay over the retained TASK05 runtime. It
copies and verifies the full candidate source delta, rebuilds the changed
machine-learning and HolyHammer dependencies and the fresh-load fixture,
checks the loader graph before and after the real selftest, and requires the
TASK08 and public-proof markers. It records clean process ownership and
resource checks. It does not by itself establish the full integration build.

This is an initial diagnostic, not a completed TASK08 acceptance run.
