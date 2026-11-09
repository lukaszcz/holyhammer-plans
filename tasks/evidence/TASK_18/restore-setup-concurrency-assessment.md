# Restore setup concurrency assessment

Read-only assessment of A at 3091176a80155426c52db9154d3ed978a5b3b5e3.
Do not mechanically swap the current fork_join branches. No concurrency
implementation, native run or new source inventory was performed.

Current `A/src/holyhammer/hhNBData.sml:275–289` runs prepare_full before
forking numeric compilation against acquisition. Its signature at
`A/src/holyhammer/hhNBData.sig:17–30` explicitly guarantees acquisition in
the caller, worker-first exception precedence, joined completion and a
freshness check before return. `A/src/AI/sml_inspection/smlParallel.sml:45–82`
starts a masked worker with broadcast interrupts disabled, captures both
outcomes, joins, then releases the worker outcome before the caller outcome.
Moving acquisition into that worker changes thread/callback demand and
exception precedence. Starting it before preparation also calls acquisition
on preparation failures that currently never demand it.

Context reads alone are not the obstacle: `A/src/prekernel/Context.sml:8–26`
documents immutable snapshots and lock-free reads; lines 90–109 implement the
global snapshot/serial and guarded writes. Nevertheless, full preparation is
not the existing numeric-only worker contract. `hhNBData.sml:59–80` invokes
captured_input; the fallback in `A/src/holyhammer/hhLearnDelta.sml:686–711`
can force the same captured statement suspension used by decoding when the
supplied theorem object differs from the winning captured object. Actual
`A/src/portableML/poly/Susp.sml:13–18` has neither locking nor an evaluating
state: two threads can execute a thunk concurrently. The matcher adds a
scoped request/adoption state to those same facts. The trusted mash population
usually takes the pointer-identical fast path, but that must become an enforced
private contract before overlapping HOL preparation and decoding. Preparation
also consults live DB/current-symbol metadata (`hhNBData.sml:175–248`).

The least-risk future option is to retain caller-thread acquisition, perform
binding/purity/dependency capture serially, and overlap only feature extraction
from frozen goals and an explicit immutable Context plus numeric compilation.
`A/src/AI/machine_learning/mlFeature.sml:503–537` already supplies explicit
Context-based symbol lookup. Such a split would need exact feature parity,
no shared fact-memo/codec/compiler callbacks, bounded worker ownership and
unchanged failure/publication behavior. `A/src/holyhammer/holyHammer.sml:607–680`
must still join before attach/publication and retain its freshness/transaction
checks. This is an option requiring separate design and tests, not an approved
patch or public API change.

The existing-image E diagnostic and M014 are single observations, not isolated
CPU costs or timing acceptance. Their restore scalars (about 4.266 s empty and
12.685 s nonempty) support prioritizing nonempty restoration rather than a new
setup-overlap implementation. Full performance acceptance remains pending.

Here A is MAIN/.agent-files/task18-lifecycle. Source references above are to
that finite already-reviewed integration tree, not origin/develop's older
kernel sources.
