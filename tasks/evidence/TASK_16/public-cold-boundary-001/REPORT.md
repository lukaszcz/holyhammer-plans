# Kernel-base startup candidate

This frozen candidate uses the retained patched `hol.state0`, with exactly two
reader events at its initial boundary. The ordinary TASK05 `hol.state` contains
all 44 names from the later patched `hol.state` ledger, and loading PublicMain
from that later heap added no events. Those 44 ordinary imports belong to base
startup, but their added authority-specific hashes were precomputed, not free.

Starting the public modules directly from `hol.state0` changes event order and
the required original 286-event seal fails (preflight0.log). The fixed-order
real-import replay restores the original first 44 names; replay.log shows 44
before public modules, 286 after the fixed theory loop and the expected trusted
bootstrap root. This replay charges those 42 remaining baseline theory reads,
parses and SHA hashes to the process instead of loading a prewarmed full heap.
It is controlled experimental replay, not a production startup integration.

small.log records a real one-observation public restore, ranking, check,
resolve and negative/oracle tests using that same two-event heap and replay.
runner-selftest.log covers the integrated bwrap marker, clock, errors, cleanup
and descendant policy. `cold-main` is compiled and fixed but the M trial has
not run. The two saved kernel event hash costs are still excluded, and full
startup/authority remains prototypical. See TIMING-PLAN.md for the boundaries
and restrictions. Baseline comparison demonstrates theory-name presence only,
not exact byte or binding equality across heaps.

The timing receipt includes a recursively traced set of 856 existing loader
references rooted at consumer-main, plus explicit kernel, public entry and
fixture identities. This static traversal encountered 26 unresolved generated,
synthetic or already-loaded reference paths; it is not a proof of an exhaustive
runtime dependency manifest. The trusted runtime tree and reader seal remain
assumptions, and both receipt checks must pass around any trial.
