# Single replacement ready — benchmark-004

**No replacement matrix launched. No timing ratios inspected.**

This is the ONE replacement allowed by `tasks/REFERENCE_REFRESH.md`, not a
retry of a row in benchmark-003. Separate matrix launch authority is still
required. If benchmark-004 is invalid, stop and revisit preflight; do not
prepare benchmark-005 as another unchanged replacement.

## Observable reason and improvements

The first native matrix, `benchmark-003`, is permanently **INVALID**.
Reference slots 00–02 completed; candidate slot 03 failed compilation because
`hhNBData.capture_count : unit -> IntInf.int` was printed with `Int.toString`
in two places. No ratios were consulted. All original frozen assets, tools,
raw rows, validation logs and complete-receipt hashes were read back unchanged.
The checker/analysis bytes were hashed, not opened for timing decisions.

Improvements made before preparing the replacement:

1. Both capture counters now use `IntInf.toString` in `candidate.sml.in`.
2. Actual syntax/type/runtime qualification uses the **exact screen wrapper,
   templates, heaps, flags, checkpoint files and full validator**. Three serial
   processes: reference E/kNN, candidate E/kNN, candidate M/MeSh, rotation 0,
   one cold call and 20 ordered rounds of eight actual calls each.
3. Full learned snapshots are unchanged (M is 251,253,292 characters). JSON
   escaping is chunked at 65,536 characters AFTER all timed calls, avoiding
   unbounded escaping allocation. The independent validator accepted the exact
   snapshot and every ranking, not merely its digest or size.
4. Parent reception of the entry marker is an upper bound on its emission,
   not a lower bound on driver timer start. The impossible-interval check now
   uses parent launch as the lower bound. Charged parent/postload formulas,
   clocks, thresholds, order and timing statistics are **unchanged**. No receipt
   delay or printer tolerance is subtracted from charged time.
5. Receipt newline offsets are tracked directly from chunks; the controller
   does not repeatedly copy a growing unfinished 250 MB protocol line.
6. Public no-work guards retain `LearningSkipped` and zero captures for
   ordinary arms. Tests forbid unconditional `hh_learning_info/state`,
   `nb_library/model`, hidden GC/reset/save/prewarming, and replacement of the
   individual public calls. Learned diagnostics remain after timing and inside
   the learned-only branch; no new acquisition was added to ordinary trials.

No product source, ranking algorithm, learned semantics, checkpoint, public
restore path, semantic preparation, fixture, runtime, reference revision or
contract arithmetic changed. No library rebuild was warranted. Semantic
preparation remains pinned to candidate
`aa88cdfe87b14ef4dd166fa2e37172c5f9c0a5dd`; current `semantics.py` must still
match the fixture and v2 seal. The original template is separately retained
and verified against its old seal. Screen permits ONLY the two counter fixes
and the hash-pinned JSON emission formatting change; all other template drift
fails. The full independent validator was not weakened or edited.

## Explicit qualification failures, not matrix retries

All paths below are under `artifacts/task31/reference-refresh/`:

- `native-driver-qualification-001`: staging failed before a native launch;
  the old seal compared the corrected live template with the original hash.
  Its failure receipt/log remain. New screen code verifies original retained
  bytes and checks the precise formatting supersession independently.
- `native-driver-qualification-002`: reference raw validator passed, but
  normalization rejected driver time exceeding receipt-to-receipt time by
  about 0.286 ms. Delayed entry reception caused the invalid assertion.
- `native-driver-qualification-003`: reference and ordinary candidate passed;
  M/MeSh completed all 160 warm calls, then timed out during its huge
  post-timing snapshot formatting. The 600-second limit was NOT increased.
- **`native-driver-qualification-004/passed.json`**: all three cases complete,
  full raw validator and normalization pass; no failed row was overwritten,
  reused or selected out. The final readback independently revalidated all
  three raw outputs again, with subprocess launching disabled.

Exact commands retained in `native-driver-qualification-00{1,2,3,4}.py`,
`native-driver-stage-*.log`, `native-driver-run-*.log`, and each attempt's
plan/config/manifest/start/log/resource/validation receipts. Each attempt uses
its own NEW root. No attempt calls `controller.run` or a comparison checker.

## Frozen final configuration

Relative to `artifacts/task31/reference-refresh/`:

- Materials: **`controller-materials-005/`**
- Prepared, zero-start replacement: **`benchmark-004/`**
- Passing native qualification: `native-driver-qualification-004/`
- Runtime: `engineering-002/`; semantic preparation: `semantics-native-010/`
- Fixture: `engineering-002/qualified-fixture.json`
- Seals: `engineering-002/handoff.json`, `qualification-seal-v2.json`

`launch-preflight-004-v2.json` is the final detailed readback under
`tasks/evidence/TASK_18/reference-refresh/`. It records all 57 expanded
commands/environments/identities and binds the passing qualification config.
All final immutable assets equal those actually qualified, except the four
explicit root-bearing wrapper/.uo/path files, which differ ONLY by relocation.
Both drivers and all tools/validator bytes match exactly. Heap/method/control
settings and the 57-slot balanced schedule are unchanged.

| Identity | SHA256 |
| --- | --- |
| final config | `24d01663e4428204a5f94e965886703efa5c54c8ae4dfa0e98fe0081d19e5fea` |
| prepared manifest | `20ef8ef44429e0ac175795fd355980e58bca009152838305d50bfd4b28718386` |
| passing qualification config | `374a5fc192eda46b5d6fcb851d2cfb4d5a785ad764184ba59b0f2e537b22fed8` |
| passing qualification receipt | `6319e8c7022ffb91d5a67ac160d4929c13228576c2a7efa30139fc6144233fd7` |
| candidate template | `21af38d2abd713616f5627b1462dd060af9633da353e31bdbf5b4d8d1ba0c662` |

Fixed resources: minheap=maxheap **4096 MiB**, **one GC thread**, child and
validator timeout **600 seconds**, RSS ceiling **8 GiB**, available memory and
free disk floors **8 GiB**, hard serial epoch budget **4200 seconds**. These
are the passing qualification's resources/policy, unchanged in benchmark-004.

For cost planning only (not latency comparisons), actual qualification child
wall times were about 45 s reference, 26 s ordinary and 93 s M/MeSh; validators
about 6–8 s, plus about 8 s frozen inventory checks per process. The largest
learned diagnostic has materially greater cost than an ordinary process.
A planning model allowing 61 s/reference, 41 s/ordinary, 119 s/learned-M and
78 s/other learned process gives 3,651 seconds for the prescribed 9+24+24
processes, leaving 549 s for aggregate readback and variability. This is a
feasibility estimate, NOT a guarantee or new budget; unobserved arms remain
unmeasured. Stop on missing resources or the fixed deadline; no retries.

## Storage and validation

`retain_asset` copies live inputs. Only checked byte/mode-identical immutable
retained donors may be hardlinked; never chmod/write shared assets. Native
wrappers mount them read-only. `--reuse-assets` avoided another 8 GiB copy;
controller preparation links checked sealed material files directly.
`dedup-retained-004.py` additionally consolidated identical generated immutable
assets across NEW qualification/replacement roots, verifying all before and
after. `dedup-configs-004.py` linked four identical new config pairs. Neither
operation touched benchmark-003, its tools, historical raw logs or receipt
contents. This is same-filesystem local retention, NOT an off-host backup.

Final readback projected **9,166,077,855 bytes free** after the fixed
**4,620,054,625-byte** output allowance (including 1 GiB metadata reserve), above
the 8 GiB floor. Headroom is still limited and dynamic: do not run other
storage-heavy work; readback and per-child checks must remain passing.

`all-tests-007.log`: **97 tests pass**, including full synthetic 57-slot
no-retry/completed-zero-launch restart tests, counter typing, public no-work
leakage safeguards, deferred receipt clocks, and multi-MiB partial-line receipt
offsets. Actual M/MeSh native qualification additionally exercises exact
251 MB snapshot escaping/streaming, typing, public file restore and 20 rounds.
Earlier passing evidence remains applicable; no broad rebuild was repeated.

## Commands ready — not executed here

From this unchanged checkout:

```sh
H="$PWD/.agent-files/tasks/evidence/TASK_18/reference-refresh"
B="$PWD/.agent-files/artifacts/task31/reference-refresh"

# Read-only; no native child or ratios. Repeat before separate launch authority.
python3 -B "$H/launch-preflight-004.py"

# ONLY with matrix launch authority. This consumes the sole replacement.
python3 -B "$H/controller.py" run "$B/benchmark-004"
python3 -B "$H/controller.py" verify "$B/benchmark-004"
python3 -B "$H/controller.py" normalize "$B/benchmark-004" \
  --output normalized.json
python3 -B "$H/checker.py" "$B/benchmark-004/checker-manifest.json" \
  "$B/benchmark-004/normalized.json"
```

Materialize and prepare already succeeded (`screen-materialize-005.log`,
`controller-prepare-004.log`, `screen-readback-005.log`). Do not rerun exclusive
preparation, mutate frozen assets, or use benchmark-003's old launch script.
No matrix success, ratio result, engineering reacceptance or downstream task
completion is claimed by this qualification/preparation handoff.
