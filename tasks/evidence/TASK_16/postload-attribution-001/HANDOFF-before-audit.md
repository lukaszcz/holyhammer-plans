# TASK16 — prototype and unresolved acceptance criterion

TASK16 is not complete. The current learned-only design and bounded prototype
are documented in `task16-current/src/holyhammer/README-persistence-design.md`
and the [final prototype report](../evidence/TASK_16/current-prototype-010/REPORT.md).
The measured path does not include the required portable context authority or
public restart. Do not advance TASK17 as though the normal-startup acceptance
criterion had been established.

The selected representation stores learned document and premise identities,
complete proof sets and all provenance, with no baseline library. The original
HH16P001 prototype mischarged unequal-length provenances delivered in a
different order from sorted serialization; its historical sample is preserved
but superseded. HH16P009 uses a fixed reference base and charges each actual
framed origin. Its 17 narrow checks pass provenance ordering, CRC corruption,
inactive/absent binding, trusted rebind, quota preservation and neutral goal
canonicality. Its current R/M trial passes exact exposed entries, quota usage,
premise counts and DF after rebinding to a second fixture context and back.

| Observations | Wire bytes | Save s | Fixture context s | Load and rebind s |
| ---: | ---: | ---: | ---: | ---: |
| 1024 | 11863502 | 0.201821 | 2.132488 | 3.371269 |
| 8192 | 108318795 | 1.759155 | 1.964821 | 32.614432 |

Save includes file sync, read-back, rename and parent sync, but the prototype
helper lacks exclusive temp creation and phase-aware post-rename errors. One
same-process sample, unknown OS cache/interference, explicit trusted fixture
authority. Adding the entire M context and load to TASK15 MaSh's retained cold
statistics leaves at least 8.937835362 s projected headroom, without credit for
replaced work. This does not measure or bound portable witness/bootstrap,
public integration or tail costs; it is not a normal-startup budget pass.

The proposed portable design requires hashing the exact bytes consumed by a
one-read, transactional import decoder, an initial-heap witness, and a trusted
canonical local mutation lineage that distinguishes retirement/recreation and
binding changes. Fresh replay must reestablish equivalent lineage and current
objects before rebinding. No such complete facility is implemented. The
[separate witness scan](../evidence/TASK_16/witness-live-001/RESULT.md) covers
only session-local named-theory metadata/pointer inventory, not portable
SHA-256, bootstrap, local lineage or full local DB enumeration. `DB.listDB_in`
does not expose its separate local/reverse maps. Unknown or unobserved contexts
must remain inactive; fixture descriptor strings are not portable authority.
Snapshot bytes must be trusted from an authorized save; CRC does not prove
proof authenticity.

The [final report](../evidence/TASK_16/current-prototype-010/REPORT.md) lists
remaining parser bounds/canonicality, descriptor/version handling, witness,
load fencing, publication fault and lifecycle coverage. The full certificate
and startup path must be implemented and measured before acceptance. Historic
v23 reports used a different 27,587-candidate population and identity model;
their referenced temporary runtime is absent and their completion claims do
not establish current results. All owned temporary overlays/checkpoints from
the current prototype runs were removed. Prior samples and failures remain.

The subsequent [HH16P011 candidate](../evidence/TASK_16/current-prototype-012/REPORT.md)
passed 25 focused checks, including a deterministic forced `%%genvar%%` binder
collision, typed errors for CRC-preserving descriptor/table corruptions, and
mixed-group retention and re-save. It adds sorted versioned fixture descriptor
tables, bounded work/expanded bytes and a private active/inert separation.
It is frozen for independent review; no R/M measurement was run. Its
fixture-string authority is not the missing portable certificate, and its
private re-save does not incorporate subsequent updates to the projection.

The reviewed 012 candidate's active HOL constructor error classification was
corrected in [HH16P012 / epoch 013](../evidence/TASK_16/current-prototype-013/REPORT.md).
Its 27 focused tests pass, including checksum-valid active missing-constant
and invalid-constant-instance cases. The 200M prototype counter meters only
instrumented operations, not all library work or allocation. The candidate passed independent source review and its single fixed R/M
timing is recorded below.

The reviewed candidate's [single fixed R/M timing](../evidence/TASK_16/current-prototype-013/TIMING-REPORT.md)
passed exact back-rebind checks. At M it used 108,286,043 bytes; save took
1.934713 s, fixture-context construction 1.824292 s, and load/rebind
34.046880 s. Adding all measured context and load to current TASK15 MaSh's
retained M cold statistics leaves a minimum projected 7.645916362 s. This is
not a complete startup-budget pass: the portable authority, public restart and
unmetered work remain unmeasured. The single process does not establish tail
behavior. The task-owned timing overlay was removed after the run.

A later [metered-restore prototype](../evidence/TASK_16/current-prototype-015/REPORT.md)
passed 29 narrow checks, including forced restore-work exhaustion and hook
recovery. Its metering is a candidate estimate, not comprehensive CPU/RSS or
OOM protection; it has not had an R/M run or independent review.

A [restricted two-process integration fixture](../evidence/TASK_16/authority-integration-003/REPORT.md)
reactivated a real imported-TRUTH observation with reserved private subject
`@hh16.private.v1/foo`, held a same-pointer public global-name observation
inactive, and rejected private rebinding and Context mutation followed by
restore. It assumes a trusted initial heap, pinned bool.dat, private executor,
serialized access and trusted saved bytes. It consumed the earlier pinned
namespace witness with a known swallowed-Interrupt defect; cancellation was
not tested. It does not establish the public global-namespace workflow, full
portable authority or normal-startup budget. Independent review is pending.

Review correction for the restricted integration fixture: its consumed older
namespace witness has three interruption defects, not only the previously
listed swallowed Interrupt: `bind` and `initialize` also lack interruption
atomicity. The successful fixed-path run did not test cancellation. The amended
integration report preserves its previous wording separately and does not
attribute the agent's later namespace fix to the old evidence.

The [epoch 016 restore-hook correction](../evidence/TASK_16/current-prototype-016/REPORT-corrected.md)
passed 32 focused checks, including a real self-thread Interrupt while the hook
was installed, cleanup of the restore/byte-budget hooks, and a subsequent
successful load. Installation and restoration are masked while actual work
uses the safe form of the caller's interrupt attributes. In particular,
`InterruptAsynch` becomes `InterruptAsynchOnce`; the focused test used
`private_interrupts` and did not exercise an original `InterruptAsynch`
caller. It remains a serialized prototype requiring independent review; no R/M timing or production fencing
claim follows from this regression.

The epoch 016 [corrected report](../evidence/TASK_16/current-prototype-016/REPORT-corrected.md)
clarifies that `with_attributes` applies `safe_interrupts`. The original
frozen plan, report, source hashes and test output remain unchanged; exact
preservation of `InterruptAsynch` was not implemented or tested.

The [corrected restricted fixture](../evidence/TASK_16/authority-integration-004/REPORT.md)
uses reviewed namespace-lineage-003 and metered codec epoch016. Its two fresh
processes reactivated the real imported-TRUTH observation, kept a same-pointer
public global-name record inactive, and passed injected post-entry bind
Interrupt/failure rollback and witness-load interruption/failure checks. The
trusted initial-heap, pinned root, private executor and trusted-file
assumptions remain; this is not general authority or public restart evidence.
The earlier defective witness run remains unchanged. A single fixed R/M timing
plan for epoch016 is frozen separately; its fixture does not measure portable
witness or public startup, and no such timing has yet run.

The fixed epoch016 M restore subsequently failed its 2GiB expanded-byte guard;
see its [failure report](../evidence/TASK_16/current-prototype-016/TIMING-REPORT.md).
The reviewed-parser epoch013 M timing above is historical and does not apply to
the metered codec. The new [cache candidate](../evidence/TASK_16/current-prototype-018/REPORT.md)
retains the same explicit guards and passes separate near-128MiB and 1024
shared-premise focused fixtures. It is frozen for independent review; no
8192-row rerun or startup acceptance is claimed.

Review of epoch018 found repeated full-string restore charges and unmetered
long-prefix order comparisons. The new [epoch019 candidate](../evidence/TASK_16/current-prototype-019/REPORT.md)
uses verified string-table IDs for order, meters remaining string comparisons,
and caches repeated immutable long-string pairs. Its 40 focused checks include
1024 small documents sharing one 1MiB theorem identity, 1024 documents using
two distinct 256KiB common-prefix names, the near-128MiB payload case, typed
comparison-budget failure and interrupt-hook cleanup. The 2GiB guard is not
raised. Independent review is pending; no R/M timing or complete startup claim
is made, and the earlier M Resource failure remains authoritative for epoch016.
