# TASK_29 resolved review findings

## Original four findings

- Parenthesize the entire Boolean right-hand side in executable SML,
  preserving its intended parsing and logic.
- Include every loaded Thread alias and the ConcIsaLib dependency mapping
  in compilation dependencies.
- Restore the full sorted `prior_entries` snapshot rather than a cropped
  probe snapshot, preserving all captured entries and original failures.
- Use an independent real UNIT child owner with explicit registration,
  signal fences/masks, bounded retirement, genuine wait/RSS receipts and
  clean successors. Foreign ownership cannot license child cleanup.

## Later ownership and failure repairs

SML fixture groups retain an opaque descriptor for the exact kernel PID
object through signaling, leader/member reap and resistant-tail retirement.
Numeric-only group retirement refuses; inherited foreign owners and stale
exported capabilities fail before launch effects. Raw PID/FD/exception
registration precedes failable handoff. Retry retains acquired authority;
uncertain close detaches it before the single close, preventing later
operations on a recycled descriptor. Real resistant-tail and inherited-owner
controls exercise these boundaries.

Acquisition tokens are published before failable allocation/I/O, and release
ledgers are prepared before irreversible effects. First failure remains the
cause; later cleanup or restoration failures remain secondary. Public
measurement, cache preparation and fixture preparation share typed service
retirement, and incomplete retirement cannot certify success. Python child
signaling ends at genuine exact-child reap; inherited output writers have
bounded drain and invalidate an observation if they do not close.

Nullable generations are validated before arithmetic, preserving failed raw
observations instead of raising an unrelated TypeError. Optional runtime
arguments default to an empty list, are validated before resource acquisition,
launch without a shell and appear in both sealed and raw identity. The native
fixture's fixed512 profile is explicit; production defaults, selector
constants, assertions and task scope are preserved.

The [complete and calibrated reviews](REVIEW_29.md#result) found no remaining
actionable source issue. The final extended run passed both lifecycle workers
and the real readiness fixtures. Temporary validation-helper packaging repairs
were reviewed separately and are not part of Main's implementation delta or
additional task acceptance gates.
