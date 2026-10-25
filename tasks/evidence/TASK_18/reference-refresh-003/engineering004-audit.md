# Independent benchmark-004 audit — VALID FAILURE

**512 candidate decisions: 511 pass, 1 fail. Reference validity: 66/66 pass.**
All 57 measured processes and all 57 original independent-validator receipts
are valid. This is not noise, an invalid epoch, engineering reacceptance, final
certification, or task completion. No task status or checker/source was changed.

Paths below are relative to `.agent-files/`. Evidence/report root **H** is
`tasks/evidence/TASK_18/reference-refresh/`; artifact root **B** is
`artifacts/task31/reference-refresh/`. Machine-readable companion:
**H/engineering004-audit.json**. Detailed results are retained in
`engineering004-audit-data.json`, `engineering004-per-row.json`, and
`engineering004-independent-arithmetic.json` under H.

## Result and independently recomputed arithmetic

| Failing decision | Value |
| --- | --- |
| Arm | R / MePo |
| Boundary / goal | warm / `transfer/right_unique_EQ` |
| Statistic | nearest-rank p95 |
| Candidate | **0.091163 s**, 60 individual calls, rank 57 |
| Reference | **0.056317 s**, 180 individual calls, rank 171 |
| Ratio | **1.6187474474847736917804570555960012074506809666708** |
| Allowed candidate ceiling | **0.0619487 s** = 1.10 × reference |

Independent arithmetic does not call checker comparison/statistics helpers.
It reconstructs every decision, including sample counts, Decimal50 medians,
nearest-rank p95, exact inequality, ratio and ceiling; all fields equal the
frozen report. No float percentile, rounding allowance, filtering or GC
subtraction is used. Coverage:

- 16 arms × (4 pooled cold + 16 per-goal warm + 12 first-goal cold) = **512**.
- 3 reference block pairs × (2 cold + 8 warm boundaries) × 2 statistics = 60;
  3 first-goal rotations × 2 cold boundaries = 6; total **66**, all passing.
- 48 candidates + 9 references = **57 fresh, unshared processes**. Schedule is
  3 reference / 24 candidate / 3 reference / 24 candidate / 3 reference.
- Every process has one cold call and 20 × 8 ordered warm calls: **57 cold,
  9,120 warm**. Each candidate arm has three cold observations and 60 warm
  calls/goal; the pooled references have nine cold and 180 warm calls/goal.
- Candidate order is forward/reverse/forward, rotations 0/1/2; reference blocks
  contain the same three rotations. No logical arm or slow row disappears.

The failing p95 is a retained actual observation in slot-43, round 19. Other
high observations in the same arm/goal remain present; no causal diagnosis is
inferred from their placement. Stable references plus a failing candidate gate
is a **valid FAILURE** under `tasks/REFERENCE_REFRESH.md`. Do not discard it
as noise or rerun unchanged code/baseline, reorder trials, or alter thresholds
for a better result. A later comparison requires an implementation fix and a
new frozen epoch with affected validation; this audit authorizes no launch.

## Receipts, full semantics, resources and clocks

The frozen controller re-read all retained bytes, and the frozen independent
raw validator was additionally replayed **in-process for every one of 57 rows**.
No native child or validator subprocess was launched during this audit.
`subprocess.Popen` was replaced by a raising guard before controller imports;
there were zero attempted calls. This is full raw validation, not acceptance
of normalized booleans alone:

- Every ranking of every cold/warm call equals the qualified independent
  fixture, with all identity/control fields and exact call order checked.
- All nine fresh reference corpus exports are compared with the qualified
  native corpus: context, features, admitted/native order, dependencies,
  goal features, neighbors and rankings. Only rejected namespace-alias traversal
  order is normalized by name, as in the frozen validator; admitted order and
  every semantic field remain exact. Fixed retained audit bytes are bound.
- All 24 learned processes use actual E/R/G/M checkpoint file restore, with
  prefixes 0/1,024/4,096/8,192, exact complete learned-state projections and
  one capture; ordinary methods skip learning and have zero captures.
  Candidate preimport isolation and unchanged final hook clocks are checked.
- Original validator outputs equal the newly reconstructed receipts exactly.
  Raw logs, output hashes, start records, commands/environments, resources,
  `.done` hashes and completion inventory all verify.
- **399 row files** (seven per slot), all **401 completion inventory entries**
  (rows plus analysis/execution), and nine separate corpus exports are retained.
  Raw row files total 2,544,129,103 bytes; corpus exports 830,645,199 bytes.

Start records precede child launch; child exit precedes independent validation;
validation exit precedes the next slot's immutable start. All processes exit 0,
with no timeout, interruption, OOM, overlap or deadline violation. Both children
and validators remain within 600 seconds and 8 GiB RSS. Frozen heap is 4096 MiB
min=max with one GC thread. Observed maximum RSS: child **4,736,056 KiB**,
validator **2,073,724 KiB**. Lowest retained preflight available memory:
**34,294,050,816 bytes**; disk: **11,448,291,328 bytes**, both above 8 GiB.
Execution used **2,611.458941106 seconds** of 4,200, leaving
**1,588.541058894 seconds**. Per-slot figures are in `engineering004-per-row.json`.

Clock accounting was checked against complete-newline receipt offsets and
monotonic stamps, not incomplete-line arrival or process exit. Let L be launch,
E entry reception, F flushed full first-result reception, B saved bootstrap,
S setup, H import hook, P post-import work. The charged boundaries are:

- parent = (F − L) + B;
- postload = (E − L) + S + B + H + P.

Ordinary imports remain in parent; hook/bootstrap work is charged at the
appropriate boundaries. Restore/rank are nested within P, not added twice.
Driver subtotal equals S+B+H+P within the frozen 1 microsecond + 1e-9 relative
printer tolerance, but actual components are charged with no tolerance
subtraction. Delayed entry reception is not misused as a lower bound on driver
timer start. Nesting, individual warm clocks, total elapsed bounds and serial
resource transcripts all pass. Driver inspection confirms actual individual
public calls, no warm ranking cache/batch division, no forced GC/save/reset,
and post-timing-only learned diagnostic formatting.

## Source, runtime and consumed fixed-input provenance

| Identity | SHA256 / revision |
| --- | --- |
| Candidate revision | `aa88cdfe87b14ef4dd166fa2e37172c5f9c0a5dd` |
| Natural reference revision | `cccaa27d7099cbadc886983020cbe745db7793f3` |
| benchmark config | `24d01663e4428204a5f94e965886703efa5c54c8ae4dfa0e98fe0081d19e5fea` |
| frozen manifest | `20ef8ef44429e0ac175795fd355980e58bca009152838305d50bfd4b28718386` |
| original completion | `9eff375100c06a0c1d67ad51d2a2bed4af43c78c3236e04c5bc86e2b27a4352b` |
| qualified fixture | `8708c4cb094c6dd6c6d008111ed69655a3170024cfb761da85222e86f63b2fd8` |

All **25,389 frozen file identities** were rehashed, including tools, source,
heaps, kernel/theories, inputs, checkpoints, semantic oracles, controls and
actually executed host runtime dependencies. Every slot's six declared closure
identities were independently reconstructed from canonical path/hash maps.
Candidate/reference share kernel, input, resource and instrumentation identities;
role-specific source/runtime differences and four distinct checkpoints are
explicit, not silently equated. Unshared per-role closure counts:

| Closure | Candidate | Reference |
| --- | ---: | ---: |
| source | 5,027 | 344 |
| runtime | 15,855 | 16,952 |
| kernel | 807 | 807 |
| inputs | 8,245 | 8,245 |
| checkpoint | 1 | 1 |
| controls | 4 | 4 |

All nine original fixed files match `semantics.HASHES`: corpus audit,
observations, candidates, goals, theories, and E/R/G/M deltas. The relocated
`inputs/paths.txt` is separately frozen, not falsely equated to an old absolute
path file. Exact hashes for all ten files are in the JSON report. Read-only
wrapper mounts bind frozen payloads over runtime aliases, use per-slot writable
scratch only, and select the declared ordinary reference versus guarded
candidate-clock heap. The reference calls natural `create_thmdata`, true goal
features and `thmknn_wdep`; no slow TSV ranking adapter or learned denominator.

Re-read **19,571 engineering-002 qualification-seal entries**, including 1,819
symlink targets, and 58 external evidence identities. The prior full semantic
qualification is reused by identity, not rerun: 16 public arms, 128 independent
rankings, original checked-proof prefixes and original independent oracle.
The integration seal's 40 files and seven external identities also verify.
Applicable broad-build/main/persistence evidence is retained; no unnecessary
build or native test was repeated here. The namespace integration report's
previously documented missing outer timing/exit receipt is not reconstructed.

Two predeclared harness supersessions need explicit handling: engineering-002's
old candidate template and controller differ from the later benchmark tools.
Their original bytes remain verified under `retained-sources-v2/`; the new bytes
are frozen in benchmark-004 and sealed by `controller-integration-seal-004`.
The candidate difference was independently inverted and equals exactly the two
IntInf counter formatting corrections plus post-timing chunked JSON emission.
No product, oracle, state, input or acceptance arithmetic substitution is made.
This is not a blanket assertion that every old external live path is unchanged.

## Frozen exports and completed zero-launch restart

Executed the **frozen** `benchmark-004/tools/controller.py` entry points in the
same guarded Python interpreter, with these arguments:

```
verify B/benchmark-004
normalize B/benchmark-004 --output engineering004-audit-normalized.json
run B/benchmark-004
```

All returned **1**, meaning valid candidate FAIL, not harness invalidity.
The frozen checker CLI over the NEW normalized export also returned 1 and
reproduced the original report exactly. `run` exercised the actual completed
restart branch with Popen disabled: zero launches, including zero validators.
All original first-receipt hashes were identical before and after, as were
analysis, execution, completion and frozen files. New exports never overwrite
`normalized.json`, original analysis, or first receipts. Detailed invocations
are in `engineering004-audit.py`; NEW outputs are `engineering004-frozen-*`,
`engineering004-first-receipts.json`, and the epoch's
`engineering004-audit-normalized.json`.

Audit-only failed continuations remain in `engineering004-audit-run-00{1,2,3}.log`:
first, the audit assumed every seal entry was a regular file; second, it tried
to parse intentionally empty normalize stdout; third, strict old live-tool
comparison encountered the documented supersessions above. None invalidates
benchmark rows. The completed 57-row semantic/arithmetic evidence from attempt
001 was reused, not expensively regenerated. Corrected continuation 004 passes;
no frozen checker/source or evidence was altered to obtain that result.

## Retention, disk and explicit coverage gaps

`benchmark-003` remains **INVALID**, with four starts, all original frozen
assets and 28 sealed entries read back using its own old frozen controller.
Original completion hash is
`54b78dc78ec0821547bd5adeee1dfdba2dc09779fbe8163be6504dc515871854`.
The failed candidate compilation and its three preceding reference rows are
not removed, repurposed or relabelled as benchmark-004 observations.

Retained-only predecessor verification also ran, with Popen disabled:
**8,904 primary files, eight archives, 21,085 file members and 1,317,729,972
uncompressed member bytes** read back. All manifests, member inventories,
location maps, legacy supplement and semantic arithmetic verify against the
unchanged first readback/final seal. Additional legacy files remain retained.
Historical TASK22 remains **503/560 pass, 57/560 fail**. No history is repaired
by this fresh comparison.

No compression, deletion, donor cleanup or duplicate copying was performed.
At audit readback, free disk was **10,671,910,912 bytes** (~9.94 GiB).
**Headroom subsequently FAILED at closure:** the report publisher observed
**6,973,833,216 bytes** (~6.50 GiB), below the 8 GiB floor by 1,616,101,376
bytes; the next disk read was lower still. This does not retroactively alter
passing per-trial resource receipts, but it blocks further resource-consuming
work. Preserve raw logs, failed003, consumed source/runtime closure, checkpoints
and original receipts. Stop storage-heavy follow-up pending external headroom;
do not delete those assets or compress while another test is active. Existing
uncompressed retained assets/hardlinks are local same-filesystem retention,
**not off-host backup**; compression is not required to call the existing local
byte inventory verified.

**Acceptance/coverage gaps (no task complete):**

1. **Engineering latency failure:** the R/MePo warm p95 gate above remains open.
   Passing semantics/resources/reference checks do not waive it.
2. **Current-runtime R4:** retained volatile-Duplicate provenance/save-refusal
   logs have 50 historical OKs, but the old TASK22 closure lacks **124 generated
   objects plus one old foundation log**. The separate older repair heap is also
   unavailable (1 of 1,293 legacy identities); 26 old reference originals remain
   recorded lost. Source similarity, archive integrity and 117 lifecycle OKs do
   not recover executable closure or prove current R4. Regenerate the affected
   absent/existing volatile provenance, duplicate non-mutation and save-refusal
   controls on the actual current frozen runtime; retain complete new receipts.
3. **Actual final documented user workflow:** previous eleven-process/117-OK
   lifecycle coverage is real but does not substitute for running the final
   documented workflow on the eventual accepted frozen implementation/runtime.
   Exercise and retain that workflow after relevant implementation changes;
   check documentation against what was actually run.
4. **Downstream/final protocol:** TASK11/18 reacceptance has not passed; TASK22
   reconciliation and TASK23+ acceptance remain blocked. This three-process/arm
   engineering screen earns no final 24-process/arm certification sample credit.
5. **Storage headroom:** closure free space is below the fixed 8 GiB floor.
   External capacity or separately coordinated safe storage management is needed
   before more resource-consuming work; this audit neither deletes preserved
   evidence nor authorizes compression during another test.

No goal/task was marked complete and no follow-up native run was authorized.
