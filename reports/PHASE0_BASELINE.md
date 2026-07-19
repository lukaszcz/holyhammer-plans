# Phase 0 baseline: runs C, A, and B

Status: TASK_08 runs C/A and TASK_11 Run B complete.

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

Run B measures the post-TASK_09 registry-driven pipeline on the same resolved
corpus.  Its six conditions use chainy export, KNN128 for E and
Zipperposition, KNN96 for Vampire, the modern `e`, `vampire`, and
`zipperposition` registry entries, kernel reconstruction, and both 10 s and
30 s timeouts.  The full run is unsampled (`sample = 1`) with 32 theory
workers; no slices, tuning, or format changes are included.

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

Z3 is included only in Run A because that run records the legacy shipped
three-prover portfolio.  It is deliberately excluded from Run B, where
Zipperposition is the third prover specified by the modern registry protocol.
This A/B membership change is part of the planned modernization measurement,
so the portfolio delta must be interpreted as the combined wiring-and-prover
change rather than as an isolated binary upgrade.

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
| B: chainy / KNN128 / E / 10 s | 24,721 | 24,721 | 6,469 | 26.17 | 26.17 | 5,551 | 22.45 | 22.45 | 0.530 / 4.367 / 11.681 |
| B: chainy / KNN96 / Vampire / 10 s | 24,721 | 24,721 | 8,256 | 33.40 | 33.40 | 6,961 | 28.16 | 28.16 | 0.300 / 2.359 / 10.278 |
| B: chainy / KNN128 / Zipperposition / 10 s | 24,721 | 24,721 | 3,405 | 13.77 | 13.77 | 3,009 | 12.17 | 12.17 | 1.684 / 7.183 / 10.097 |
| B 10 s portfolio union | 24,721 | 24,721 | 8,886 | 35.95 | 35.95 | 7,575 | 30.64 | 30.64 | 0.458 / 4.781 / 11.681 |
| B: chainy / KNN128 / E / 30 s | 24,721 | 24,721 | 7,243 | 29.30 | 29.30 | 6,170 | 24.96 | 24.96 | 0.636 / 11.804 / 31.934 |
| B: chainy / KNN96 / Vampire / 30 s | 24,721 | 24,721 | 8,798 | 35.59 | 35.59 | 7,353 | 29.74 | 29.74 | 0.335 / 4.022 / 30.023 |
| B: chainy / KNN128 / Zipperposition / 30 s | 24,721 | 24,721 | 4,215 | 17.05 | 17.05 | 3,706 | 14.99 | 14.99 | 3.393 / 16.740 / 30.014 |
| **B 30 s portfolio union (gate-trajectory seed)** | **24,721** | **24,721** | **9,507** | **38.46** | **38.46** | **8,050** | **32.56** | **32.56** | **0.566 / 10.774 / 31.934** |

### Run A unique contributions

| Prover | Unique proved | Unique reconstructed |
|---|---:|---:|
| E legacy | 849 | 800 |
| Vampire legacy | 857 | 742 |
| Z3 TPTP | 277 | 220 |

### Run B unique contributions

Unique counts are computed separately within each timeout portfolio.  A
prover can therefore have a different unique reconstructed count from its
unique proved count: those are unions over different success predicates.

| Timeout | Prover | Unique proved | Unique reconstructed |
|---|---|---:|---:|
| 10 s | E | 494 | 466 |
| 10 s | Vampire | 2,359 | 1,946 |
| 10 s | Zipperposition | 10 | 19 |
| 30 s | E | 506 | 476 |
| 30 s | Vampire | 2,210 | 1,804 |
| 30 s | Zipperposition | 13 | 21 |

### Modernization delta: B 10 s versus A

The like-timeout portfolio comparison uses the common 24,721-goal denominator.
Because B replaces A's Z3 condition with Zipperposition as well as exercising
the post-TASK_09 registry wiring, this is the planned combined
wiring-and-prover modernization delta, not an isolated binary comparison.

| Metric | A 10 s | B 10 s | B - A |
|---|---:|---:|---:|
| Proved | 7,763 (31.402451%) | 8,886 (35.945148%) | **+1,123 (+4.542696 pp)** |
| Reconstructed | 6,663 (26.952793%) | 7,575 (30.641964%) | **+912 (+3.689171 pp)** |

The B 30 s portfolio row is the Phase 0 gate-trajectory seed required by the
parent plan: 9,507 proved (38.457182%) and 8,050 reconstructed (32.563408%).
It records the starting trajectory; it is not by itself the later Phase 8
claim of decisively beating the historical gate under a standing protocol.

## Provenance

All three run headers resolve 253 theories and 24,721 theorem goals; 202 theories
were recovered by the `Theory.dat` coverage scan in addition to `SRCFILES`.
The complete per-theory names, theorem counts, and `Dep` stamps are embedded in
each `run.json`, rather than duplicated in this report.  Canonicalized header
comparison confirms that the complete ordered `corpus` arrays are identical
across C, A, and B (SHA-256
`9f2da1109b1c64cf27d697a68cad9e26fb11c84a441cce62d7befc53260cabd5`),
as are the `added_from_dat` arrays (SHA-256
`d0c823a48d4e48b3268326d583263511d01441dd492ffeda1a2bab86e3ac4745`).

| Run | Date / host | HOL commit | Prover binary | Version | SHA-256 |
|---|---|---|---|---|---|
| C | 2026-07-16 07:24 UTC / `ip-172-31-20-100` | `6792756b607e552988100d8c73211877dc23f91b` | `/home/lukasz/.local/bin/eprover` | 3.2.5-ho | `3a471eff44535f9ac18f3f80e48fbce7589922d79e493c1baa8545ae449b3ebc` |
| A | 2026-07-16 08:52 UTC / `ip-172-31-20-100` | `4426256ce21ac3dd8e2a3b5c9968844d1cbfedb0` | `/home/lukasz/.local/bin/eprover` | 3.2.5-ho | `3a471eff44535f9ac18f3f80e48fbce7589922d79e493c1baa8545ae449b3ebc` |
| A | 2026-07-16 08:52 UTC / `ip-172-31-20-100` | `4426256ce21ac3dd8e2a3b5c9968844d1cbfedb0` | `/home/lukasz/.local/bin/vampire` | 5.0.1 | `765c5aa84bf7333e3ed6e7936a5f44eec832777c00ac0ab5ee3b0aadf65c44de` |
| A | 2026-07-16 08:52 UTC / `ip-172-31-20-100` | `4426256ce21ac3dd8e2a3b5c9968844d1cbfedb0` | `/home/lukasz/.opam/default/bin/z3_tptp` | 4.11.2.0 | `87645fa166fabc778eb83f0e17caa77db052b9620b90190db713a8e799f7613d` |
| B | 2026-07-17 09:23 UTC / `ip-172-31-20-100` | `0c83c19fd53195cb621495a1e966eaaa53f08882` | `/home/lukasz/.local/bin/eprover` | 3.2.5-ho | `3a471eff44535f9ac18f3f80e48fbce7589922d79e493c1baa8545ae449b3ebc` |
| B | 2026-07-17 09:23 UTC / `ip-172-31-20-100` | `0c83c19fd53195cb621495a1e966eaaa53f08882` | `/home/lukasz/.local/bin/vampire` | 5.0.1 | `765c5aa84bf7333e3ed6e7936a5f44eec832777c00ac0ab5ee3b0aadf65c44de` |
| B | 2026-07-17 09:23 UTC / `ip-172-31-20-100` | `0c83c19fd53195cb621495a1e966eaaa53f08882` | `/home/lukasz/.local/bin/zipperposition` | 2.1 | `a5962fd8f986ec73cdf2ff80ab5aab7758dd4059464a0d55d57fa2200bd7d7f8` |

The C commit contains the correctness fixes found by the preflight. The A
commit adds only longest-theory-first queue ordering, reducing the one-worker
tail without changing any cell configuration or measurement semantics.  The
B commit is post-TASK_09 and uses the registry-driven modern prover entries.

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

Run B's modernized 10 s portfolio improves on A by 1,123 proved goals and 912
kernel reconstructions, or 4.54 and 3.69 percentage points respectively.  It
also exceeds the closest protocol-match C row by 4.46 proved points and 2.96
reconstructed points on the whole-corpus denominator.  Vampire is the
strongest individual B prover and contributes most of the portfolio-unique
successes, while E and Zipperposition both add non-zero unique results.  At
30 s the union rises by a further 621 proved goals and 475 reconstructions
over B 10 s, reaching 38.46% proved and 32.56% reconstructed.  Those 30 s
numbers are 8.06 and 4.16 points above the 2019 anchor, but the corpus,
binaries, checkout, and hardware differ, so this report records a trajectory
seed rather than a controlled historical replication or final gate verdict.

## Validation

Journal manifest digests below are computed from the repository root with
`sha256sum src/holyhammer/eval/<run>/journal/*.jsonl | sha256sum`.  Thus each
digest covers the lexically ordered per-file SHA-256 values and their relative
paths; it is not an order-dependent concatenation of raw journal bytes.

- Preflight samples for C and all three A conditions completed without error.
- Every displayed C/A condition count, attempted-goal percentage, latency
  quantile, portfolio union, and unique contribution was reconciled against
  the corresponding generated `summary.json`; whole-corpus percentages and
  interpretation deltas were independently recomputed from the raw counts.
- The B preflight used `sample = 500` and produced exactly 48 distinct goals
  for each of its six required conditions (288 unique `(goal_id, condition)`
  cells), with no `Error`, `LoadFailure`, or `RunFailure` SZS statuses.  Its
  generated `summary.json` is `hhEval-summary-v1` with six condition rows and
  exactly the `chainy/10s` and `chainy/30s` portfolio unions; `report.md` was
  generated successfully as well.  Its aggregate journal SHA-256 is
  `e7e71e93b3acfae8ca5440c32d34a46c2adda1e6f430d3a108eb8f18f72c1aac`.
- Full C contains exactly 24,721 distinct condition cells. Re-invocation
  exited successfully without changing aggregate journal SHA-256
  `ef7d3ecc8de4aad871f12e117933d275d0063fa577d2627db0b809756392b2c9`.
- Full A contains exactly 24,721 cells for each of its three conditions
  (74,163 total), with no duplicate `(goal_id, condition)` keys. Re-invocation
  exited successfully without changing aggregate journal SHA-256
  `a448fa2b0bb3e4f977df1d6fab4b0ec7cd0f936251714b2e3367000320247069`.
- Full C and A journals contain no `Error`, `LoadFailure`, or `RunFailure`
  cells.
- Full B contains exactly 24,721 cells for each of its six conditions
  (148,326 total), 24,721 distinct goals with multiplicity six, and no
  duplicate `(goal_id, condition)` keys.  A complete raw-record audit found
  zero invalid conditions, zero missing reconstruction keys, zero
  infrastructure errors, and zero semantic reconstruction-state violations.
  Its 5,636 non-null journal errors are all failed kernel reconstructions of
  external `Theorem` results, not evaluation infrastructure failures.
- Full B's generated `summary.json` is `hhEval-summary-v1` with 229 theory
  rows, the six required condition rows, and exactly the `chainy/10s` and
  `chainy/30s` portfolio unions.  Every B result displayed above was
  reconciled to that summary, and the B-vs-A deltas were independently
  recomputed from the raw counts and common goal denominator.
- Full B's driver exited 0 and generated both `report.md` and `summary.json`.
  Exact re-invocation with `HHEVAL_EXPNAME=phase0-b` also exited 0 without
  emitting evaluation-cell output.  Before and after that invocation the
  aggregate journal SHA-256 was identically
  `58854983a37a935ed8b83ee3934fc1dffbbdfe611ed2ce2fefa624f882d7dbf7`,
  demonstrating complete, byte-for-byte resume idempotence.
- `report.md` and `summary.json` were generated for all three full runs.
- Re-invoking each full run leaves its journal byte-for-byte unchanged,
  demonstrating resume completeness across C, A, and B.
