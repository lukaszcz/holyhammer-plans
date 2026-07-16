# Phase 0 baseline: runs C and A

Status: TASK_08 complete. Run B is deliberately reserved for TASK_11.

## Protocol and standing deviations

Runs C and A measure the pre-Phase-1 HolyHammer pipeline on the full corpus
resolved from this checkout. They use the legacy registry entries and legacy
premise-selection parameters, with 32 theory workers and kernel reconstruction.
The recorded runs are unsampled (`sample = 1`). Raw journals, run headers, and
generated reports are preserved under `src/holyhammer/eval/phase0-c/` and
`src/holyhammer/eval/phase0-a/`.

The historical pins E 2.0, Z3 4.0, and Vampire 4.2.2 are not available for
arm64 Linux. These measurements therefore exercise the shipped legacy
invocations and pipeline parameters on available modern binaries. They do not
recreate the 2019 binary or hardware environment.

Z3 is included. Ordinary Z3 4.11.2 rejects `-tptp`, but its separately built
upstream TPTP frontend is installed here as `z3_tptp` 4.11.2.0. The registry
maps the old monolithic invocation to that frontend's supported command line:
`-c`, `-smt.pull_nested_quantifiers:true`, `-t:<seconds>`, and
`-file:<problem>`. The obsolete `ELIM_QUANTIFIERS` option has no corresponding
modern frontend option and is omitted. This is an explicit invocation-level
compatibility deviation; the chainy/KNN32/export/reconstruction pipeline
parameters remain the Run A parameters.

Upstream keeps this frontend under
[`examples/tptp`](https://github.com/Z3Prover/z3/tree/master/examples/tptp).
Its README instructs builders to first build Z3, then run `make examples` in
the build directory; that produces the standalone `tptp` executable and
requires the installed or build-tree Z3 shared library at runtime. The local
opam package performs the equivalent direct compile of `tptp5.cpp` and
`tptp5.lex.cpp`, installing the result as `z3_tptp`.

## Results

The generated percentages use attempted goals as the denominator. “Attempted”
excludes `BrokenDeps` cells; “proved” is an external prover theorem result and
“reconstructed” is a successful kernel replay. The table also computes the
whole-corpus percentages, making comparison with the published 2019 row
explicit rather than silently changing denominator.

| Run / condition | Goals | Attempted | Proved | P% attempted | P% all | Reconstructed | R% attempted | R% all | Prover p50 / p90 / max (s) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| 2019 Gauthier anchor: E, human deps, 5 s | 12,069 | 12,069 | 3,675 | 30.40 | 30.40 | 3,430 | 28.40 | 28.40 | not reported |
| C: bushy / Deps / E legacy / 5 s | 24,721 | 21,022 | 7,785 | 37.03 | 31.49 | 6,842 | 32.55 | 27.68 | 0.139 / 1.016 / 5.840 |
| A: chainy / KNN128 / E legacy / 10 s | 24,721 | 24,721 | 6,419 | 25.97 | 25.97 | 5,516 | 22.31 | 22.31 | 0.539 / 4.621 / 11.907 |
| A: chainy / KNN96 / Vampire legacy / 10 s | 24,721 | 24,721 | 6,516 | 26.36 | 26.36 | 5,519 | 22.33 | 22.33 | 0.355 / 2.715 / 10.342 |
| A: chainy / KNN32 / Z3 TPTP / 10 s | 24,721 | 24,721 | 3,442 | 13.92 | 13.92 | 2,990 | 12.09 | 12.09 | 0.178 / 0.587 / 11.261 |
| A portfolio union | 24,721 | 24,721 | 7,763 | 31.40 | 31.40 | 6,663 | 26.95 | 26.95 | 0.334 / 3.197 / 11.907 |

### Run A unique contributions

| Prover | Unique proved | Unique reconstructed |
|---|---:|---:|
| E legacy | 849 | 800 |
| Vampire legacy | 857 | 742 |
| Z3 TPTP | 277 | 220 |

### Run B (TASK_11)

TASK_11 will add the modernized 10 s and 30 s Run B rows and the cross-run
comparison here after TASK_09 removes the legacy wiring.

## Provenance

Both run headers resolve 253 theories and 24,721 theorem goals; 202 theories
were recovered by the `Theory.dat` coverage scan in addition to `SRCFILES`.
The complete per-theory names, theorem counts, and `Dep` stamps are embedded in
each `run.json`, rather than duplicated in this report.

| Run | Date / host | HOL commit | Prover binary | Version | SHA-256 |
|---|---|---|---|---|---|
| C | 2026-07-16 07:24 UTC / `ip-172-31-20-100` | `6792756b607e552988100d8c73211877dc23f91b` | `/home/lukasz/.local/bin/eprover` | 3.2.5-ho | `3a471eff44535f9ac18f3f80e48fbce7589922d79e493c1baa8545ae449b3ebc` |
| A | 2026-07-16 08:52 UTC / `ip-172-31-20-100` | `4426256ce21ac3dd8e2a3b5c9968844d1cbfedb0` | `/home/lukasz/.local/bin/eprover` | 3.2.5-ho | `3a471eff44535f9ac18f3f80e48fbce7589922d79e493c1baa8545ae449b3ebc` |
| A | 2026-07-16 08:52 UTC / `ip-172-31-20-100` | `4426256ce21ac3dd8e2a3b5c9968844d1cbfedb0` | `/home/lukasz/.local/bin/vampire` | 5.0.1 | `765c5aa84bf7333e3ed6e7936a5f44eec832777c00ac0ab5ee3b0aadf65c44de` |
| A | 2026-07-16 08:52 UTC / `ip-172-31-20-100` | `4426256ce21ac3dd8e2a3b5c9968844d1cbfedb0` | `/home/lukasz/.opam/default/bin/z3_tptp` | 4.11.2.0 | `87645fa166fabc778eb83f0e17caa77db052b9620b90190db713a8e799f7613d` |

The C commit contains the correctness fixes found by the preflight. The A
commit adds only longest-theory-first queue ordering, reducing the one-worker
tail without changing any cell configuration or measurement semantics.

## Interpretation

The 2019 row is a useful anchor, not a controlled head-to-head result: this
corpus is over twice as large and the modern E binary and current checkout
differ from the historical environment. Run C is the closest protocol match.
On the all-goal denominator it is 1.09 percentage points above the historical
proved rate but 0.72 points below its reconstructed rate. Its higher
attempted-goal rates exclude 3,699 `BrokenDeps` goals (14.96% of this corpus),
so they must not be compared directly with the published whole-corpus rates.
Run A is the honest shipped three-prover/KNN pipeline baseline for later
comparison with Run B. Its portfolio proves 31.40% and reconstructs 26.95% of
all goals: respectively 0.09 and 0.73 percentage points below Run C. Relative
to the 2019 anchor, the proved rate is 1.00 point higher and the reconstructed
rate 1.45 points lower, subject to the binary, corpus, and hardware deviations
above. Vampire has the strongest individual proved count, while all three
provers contribute unique solves. In particular, the standalone Z3 TPTP path
adds 277 uniquely proved and 220 uniquely reconstructed goals, so it is a
meaningful portfolio component rather than merely a successful smoke test.

## Validation

- Preflight samples for C and all three A conditions completed without error.
- Full C contains exactly 24,721 distinct condition cells. Re-invocation
  exited successfully without changing aggregate journal SHA-256
  `17cdaa74bfab221cead31a29a6de567a8688b44b0d22d3a743ef57eedcea185e`.
- Full A contains exactly 24,721 cells for each of its three conditions
  (74,163 total), with no duplicate `(goal_id, condition)` keys. Re-invocation
  exited successfully without changing aggregate journal SHA-256
  `a448fa2b0bb3e4f977df1d6fab4b0ec7cd0f936251714b2e3367000320247069`.
- Full C and A journals contain no `Error`, `LoadFailure`, or `RunFailure`
  cells.
- `report.md` and `summary.json` were generated for both full runs.
- Re-invoking each full run leaves its journal byte-for-byte unchanged,
  demonstrating resume completeness.
