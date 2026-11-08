Source-only, awaiting independent review and root native grant. Reuse the
established unique /tmp top-level selftest harness, current A runtime and
four direct core loads (HOLSource.sig/sml then QUse.sig/sml). Preserve exact
fixture bytes after that prelude, not a nested use of the fixture. Bound each
normal Holmake build/run to120s and run with GC1/maxheap4096, explicit cwd,
HOLDIR=A and TMPDIR=/tmp; retain load metadata, source/runtime pins, logs,
start/exit/resources and actual stage readback before deleting owned tmp.
Stop at the first failure. No private prefix, tools, heaps or broad build.

Prepared cases, each in a separate process:
- quse-bulk-selftest.sml:35 checks (old17 +unchanged prior15 +liveGC and two barriers).
- source-cursor-selftest.sml:20 unchanged checks.
- quse-passive-selftest.sml:16 unchanged checks.
- coalesced-cursor-selftest.sml:21 new queue/API/fault checks.
- observer-chunk-selftest.sml:8 existing/prior HH lineage checks, freshstate0.
- coalesced-observer-failure-selftest.sml:1 freshstate0 abort/no-publication.
Total101. The last two use the established local hhAuthority/globalObserver/
localWitness input/dependency route. Load actual current-c98 holyHammer
caller source AFTER the eight HH oracle assertions, so dependency imports
do not change the trusted state0 bootstrap seal used by those assertions.
Both cursor fixtures need this WT's exact HOLSource.sml copied to their
HOLSource-under-test.sml. No fixture assertions or transformations adapted
according to execution results; this plan has no native pass claim.
