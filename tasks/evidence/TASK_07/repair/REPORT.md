# TASK07 repair — accepted direct public kNN

Branch `task07-direct-repair`, base `997c898f8`, target develop.
`W=/tmp/holyhammer-task07-repair`; `E=/tmp/holyhammer-task07-repair-evidence`.

All TASK07 criteria and its reopened integrated kNN screen pass. No final/all-method/M3/persistence certification is claimed.

## Exact semantics and integration

- The ordinary configured `hh_goal` path still chooses work before setup; standalone and configured kNN use the original scorer/dependency resolver.
- Natural population/order/aliases, weights and complete outputs agree exactly: 27,587 full-profile rows, 29,376 raw bindings, 1,567 alias groups. All six full audits have the original `7da77c6b…b6f480` SHA256.
- Final public fixture: 5,332 candidates; natural/replacement audits byte-identical `75300ca3…f8ac62`, identical to the original TASK07 fixture. Exact TSV export keeps duplicates/aliases. The standalone reference fixture has 5,301 candidates because its support theory is absent; no same-context population difference or normalization is hidden.
- Preserve exact requested counts (including zero), explicit theorem data, score-only input-sensitive heap ties, live one-level dependencies and same-order name deduplication. Real hermetic ATP processes and kernel/Metis reconstruction exercise ordinary public/prover integration.
- Context-key ancestor reuse and current/namespace refresh stay intact. Only shared-cache misses use the existing exact feature helper; hits retain earlier alpha-equivalent representatives. No learning data, restore, worker, service or candidate platform is initialized.

## Fixed engineering screen

Same 279 theories/eight goals/n128; three fresh processes per route, twenty real ordered warm rounds (60 calls/goal/route). All 120 Decimal50 median/p95 inequalities pass against TASK15 natural3, TASK13 natural3 and TASK09 natural24 separately, never pooled or selected after results.

| Route | Parent median/p95 s | Postload median/p95 s | Worst warm median/p95 ratio vs primary reference |
| --- | ---: | ---: | ---: |
| configured | 17.380176/17.458056 | 1.544530/1.544777 | 1.006752/0.991986 |
| standalone | 17.410218/17.449261 | 1.530965/1.535694 | 0.998028/1.027984 |

Primary reference parent median/p95: 15.925517/15.933698s. Worst cold ratio across every denominator: 1.095669. Worst warm ratio across every denominator: 1.031162. All raw per-goal values and exact arithmetic are retained in `E/screen-v3/analysis.json` and [coverage.json](coverage.json).

Heaps are genuinely maxheap=minheap4096MiB/one GC thread inside parent clocks. Frozen resource observations show 32GiB cgroup, no CPU quota. Whole-process RSS 4,371,052–4,372,272KiB includes the reserved arena and audits; GNU I/O and proc snapshots are in raw receipts. Per-component RSS/I/O are unsupported. Historical reference time/affinity differences are disclosed, not final reference-noise controls.

## Commands / passing coverage

Use [run.sh](run.sh) native aliases. Full fixed protocol and reuse audit: [PREFLIGHT-v3.md](PREFLIGHT-v3.md). Product/tests/runtime stayed frozen during each harness.

- Root `bin/build -t --seq=tools/sequences/upto-parallel`: exit0, `E/broad-v3-final.log`, including six shared-cache regressions.
- `src/holyhammer`: `../../bin/Holmake --maxheap=2048 HOLSELFTESTLEVEL=1`, then final documented `../../bin/hol --gcthreads=1 --maxheap=2048 run selftest`: exit0, 11,173 assertions/fourteen export goldens (`directory-v3.log`, `workflow.log`). Audit artifacts retained with `HHTASK07_AUDIT`.
- `gate-count` and `gate-isolation`: `../../../bin/Holmake --maxheap=2048`; `../../../bin/hol --gcthreads=1 --maxheap=2048 run selftest`: 1,050 independent count/TFIDF/admission/immutability/public checks and 1,149 current-body no-learning read barriers, including negative controls.
- `reference`: `../../../../bin/Holmake --maxheap=1024`; `../../../../bin/hol --gcthreads=1 --maxheap=1024 run selftest`: 12 checks; `python3 -B -m unittest -v test_driver`: six checks.
- Final ML native selftest after EOF-only style cleanup: six shared-cache checks pass (`ml-workflow.log`), plus ordinary ML training tests.
- Directory `h4pedant -v . ../AI/machine_learning`: exit0 (`style-v3.log`). `git diff --check`: pass.
- `screen-v3.py freeze`, `run`, `seal`: exit0. `analyze` independently recomputes every output/gate and verifies frozen identities. Restart `run` starts no additional process; subsequent `analyze` verifies all original receipt/raw bytes unchanged (`verify-restart.log`).

## Failed attempts, reuse and scratch

V1 transient tree counters and V2 hash counters FAILED cold gates; V2 also failed warm tails. All twelve observations, raw identities, sources and exact copied runtimes remain at E/screen*, E/failed-runtime*. They are neither noise-filtered nor retried. The final simpler integer counter discards both experiments. The measured necessary change is exact shared-cache-miss extraction; no selector was substituted.

The first broad build stopped at inherited/generated line-length violations. Two comment/test lines and reversible instrumentation whitespace were wrapped; completed diagnostic sources moved to E/profile-source. No support/algorithm semantics changed. Earlier directory-wide pedant failures and unsupported file-argument attempt are retained, not represented as passes. The earlier final-EOF blank line was outside the consumed selection graph and removed; the actual ML selftest was then exercised again.

The additive feature API is audited by [feature_extension.py](feature_extension.py): removing only the declared addition recovers BOTH pinned files byte for byte. Original default extraction/cache behavior and all TacticToe callers stay unchanged. Broad validation was rerun because shared ML compiled source changed; the unchanged natural reference graph and unrelated earlier evidence were reused, not gratuitously rebuilt.

Retain W/E, both failed runtimes, all attempts, fixed inputs, final source archive, sealed plans/receipts/audits and public fixtures for replay and TASK09 reacceptance. No owned worker remains. Only the owned completed profile directory is removed from W; its sources/logs and generator remain retained. No predecessor runtime/worker/store/scratch was changed. TASK13 composite repairs and TASK15 all-method acceptance remain separate, not claimed complete by this repair.
