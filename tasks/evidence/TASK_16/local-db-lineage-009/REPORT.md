# Local DB lineage fixture with weak anchors

This is a bounded, caller-serialized prototype for a restricted observed
replay, not production or unrestricted ML authority. A fresh process recreated
an ordinary `save_thm` binding and two local DB entries; a current-context
witness resolved the actual saved proof, and a local-evidence fixture
reactivated an exactly matching one-observation codec state. The source
snapshot is bound to the witness lineage and snapshot SHA-256 in a trusted
fixture receipt. Separate fresh-process cases rejected an equal-looking
local proof after delete/recreate, an unsupported `bindl`, a known unobserved
namespace change, an exact `Context.restore`, and injected post-update failure
or `Interrupt`. See `save.log` and `load-*.log`.

A separate two-process PTY fixture used the actual patched HOL REPL and QUse
hooks. It reproduced a saved proof plus a QUse-created local entry under the
same lineage, preserved a normal script integer binding, and found the old
witness stale after delete/recreate. Its logs are `repl-save.log` and
`repl-load.log`. That PTY fixture verifies lineage and binding resolution; the
codec observation reactivation is established by the separate selftest, not
by a public HolyHammer installer or the PTY workflow.

`DB.local_bindings_in` enumerates the supplied Context's actual `localmap`,
including private entries and their full metadata; `DB.thy_in context "-"`
provides the named current-theory bindings. The prototype reconciles both
inventories against the actual DB mutation journal, including names, exact
live theorem pointers and metadata. It does not enumerate the DB reverse index
or claim that `listDB_in` covers `localmap`. Imported library theorems are not
copied into a second serialized baseline.

All DB changes use the private `upd_db` seam. While tracing, named puts and
deletes and local puts are journaled; `bindl` and export/purge are recorded as
unsupported and make capture fail closed. Mutation and journaling are wrapped
so that an exception, `Interrupt`, overflow or missing recorded event leaves
the journal unavailable. The test injects `Interrupt` explicitly after an
update; it does not claim to test every possible asynchronous interrupt point.
The actual mutation may already have occurred on failure, but no witness is
issued. `Context.restore` still returns the identical saved Context pointer; a
separate non-restorable counter conservatively rejects every restore after
lineage start. The combined observed-command/context fence detects the tested
restore, but this fixture does not isolate the restore counter from every other
possible invalidation cause.

The journal is limited to 65,536 events and 16 MiB of logical name/location
metadata. It retains weak references to fixed-size per-binding anchor refs,
not strong references to historical theorem graphs. Anchors for current
bindings live in the existing immutable DB Context slot; an obsolete anchor
can remain live only if an actual saved Context retains it. Capture fails
closed if a needed weak anchor is collected. The real-GC test confirmed the
journal was usable before full GC, the observed interpreter remained current,
and capture then failed; a separate deterministic cleared-weak-reference test
also passed. Oversized location metadata failed closed. The 64 MiB witness
encoding limit is conservative and the event count limits current tracked
anchors. These are logical structure/input limits, not a measured hard RSS
bound; `start_local_journal` currently constructs lists when checking for an
empty initial local segment, so very large pre-existing local maps are an
unbounded setup-cost limitation. The weak-reference mechanism is specific to
Poly/ML in this prototype.

Portable lineage is conditional on the already-sealed trusted reader root,
complete trusted installation and hook configuration, observed REPL/QUse
commands, deterministic replay with controlled external inputs, serialized
callers, immutable trusted fixture files and SHA-256 collision resistance.
Unreported raw global namespace/compiler/loader/hook bypass cannot be detected
and is unsupported. Equal-looking local declarations are accepted only under
that trusted replay lineage; normalized statement and visible tag/dependency
metadata alone do not authenticate arbitrary local kernel revision nonces.
The journal may conservatively reject legitimate workflows after an observed
Context.restore, a later import, export/purge, weak collection, or its bounds.
It starts only from an empty current-theory/local DB segment, cannot restart
within the same process, and does not integrate with the main all-binding
public startup provider. The local-evidence adapter handles only the fixed
single subject and imported premise, has no atomic public publication, and
requires its receipt and snapshot to remain trusted and immutable together.
The standalone selftest harness is trusted fixture control; the PTY test is
the actual observed REPL/QUse path.

The full affected `upto-parallel` build without `-t` succeeded in the private
runtime; its log is `../local-db-lineage-007/build.log`. It does not establish a
full style or selftest pass. The source patch and codec fixture modules were
built into the epoch 008 test heap (`../local-db-lineage-008/fixture-build.log`)
and the epoch 009 selftest was run from that heap. The earlier direct-weak
implementation failed to compile because Poly/ML weak pointers require refs;
its failure remains in `../local-db-lineage-006/build.log`. An earlier direct
`save_thm` rebind attempt correctly encountered HOL's duplicate-name behavior;
epoch 009 deletes and then recreates the binding. Source, scripts, pre-run
heap hash and logs are retained. `runtime-source-check.log` is a post-run
comparison; `pre-run.sha256` was recorded before the epoch 009 tests.
`SHA256SUMS` is a retrospective inventory, not a pre-run seal. The disposable
heap cannot be independently rehashed after cleanup.

The snapshot and three receipts (`fixture-*`) are small test outputs, not
credentials or evidence of a production security boundary. No maximum-state
or startup-performance test was run. The isolated runtime is owned by this
task and will be removed after the other agent's timed work exits; no other
runtime is modified.
