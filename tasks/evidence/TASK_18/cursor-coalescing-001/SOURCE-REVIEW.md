Independent cursor/policy source review: approved; no findings.

SOURCE.json SHA-256:
`c9ef3074052eb0241c554b1964b9237e03c7b4008a00b15b293d189fcf99c3e9`.
Declared pins, retained eleven-file base and exact patch match. The ordinary
translator, character loop, prefetch and eager attachment path remain
unchanged. Four explicit opt-in factories preserve the source_reader record
shape. Root/holyhammer AGENTS and TASK18 constraints were considered.

The coalesced attachment owns copied consumed old-span bytes, bounded at
4096 bytes and therefore at most 4096 nonempty fragments. CharVector.tabulate
copies rather than retaining backing-string views. Current ordinary-span
backlog is explicitly excluded from that queue bound. Concatenation adds at
most one 4096-byte transient payload. State publication is one ref update;
queue ownership is cleared before invoking delivery. Shared span replacement
and consumed-index reset occur together under protect. A busy guard rejects
reentrant drains and resets after failure. Ordinary prefetch remains outside
the observer work/protection seams; no extra read-ahead or per-prefetch flush
was added.

Queue copying, concatenation, advance/drain logic and guarded transitions run
through attached work; attachment/policy setup uses source_setup. Authorized
queries retain source_work(raw_callback), while mutations, pre-evaluation,
boundaries, completion and EOF retain their drains. The existing first-cause
latch, independent abort/end/violation cleanup and exception priority remain.
After a forward failure, cleanup may attempt drainage but cannot publish
later chunks or success. Consumed-before-delivery state prevents replay.

Explicit policy ownership uses only ref-compatible Weak APIs and the reviewed
private callback holder. Defaults, unregistered bundles and direct eager
behavior remain conservative; live-owner and collection tests are included.
HH's sink/query bundle satisfies the documented private-bookkeeping contract.
Actual c98 MePo seed code is byte-identical outside the HH installer change.

The 101 prepared checks retain the original 53 frontend checks and the prior
strict-fewer/policy assertions. New queue tests cover exact 4095/4096/4097
boundaries, oversized spans, explicit barriers, late/once-only attachment,
reentrancy, pre/post protected transitions, work/delivery/prefetch failures,
Interrupt recovery and all four factories. Real QUse tests cover live-owner
GC, namespace mutation and evaluation barriers. HH lineage and independent
abort/no-publication checks exercise the actual observer. Source seams target
the real queue/transition code in isolated copies rather than replacement
implementations.

No native process, build, inventory or qualification was run by this review.
Actual core compilation, all 101 checks and final integration remain required.
This source approval establishes no timing gain or whole TASK18 acceptance.
