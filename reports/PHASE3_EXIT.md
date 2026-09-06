# Phase 3 exit-criteria audit

Date: 2026-09-06.  Final implementation/evidence source: HOL commit
`8d3a06346885071a5256b860c57846fc51d7d738` and its cryptographically
bound predecessor states.  TASK_13 changes to the main tree are
documentation only.

Status: Phase 3 exits under the owner-revised criteria.  The full-corpus F30
MeSh gate passes for both provers.  The paired 3,000-goal S30-v5 sample has
positive proved and reconstructed deltas with 95% confidence intervals wholly
above zero.  The fixed 128-goal K witness has zero post-reset prover spawns.
The investigated Vampire seen-shape check remains a visible failure and was
accepted by the owner; it is not relabelled as a pass.

Full-corpus S30-v5 totals were not measured.  This report makes no such total,
estimate, extrapolation, or corpus-wide claim.

## 1. Frozen schedule and anchor equivalence

The schedule has 24 slices.  Its first 16 slices are the frozen Phase 2 kNN
anchors; the eight appended slices use `mesh`, `mepo`, and `mash`.  The empty
global `filter` value preserves these table values.  `knn`, `mepo`, `mash`,
`mesh`, and `none` are validated overrides.  Filter identity participates in
ranking selection, exported-problem directories and keys, cache requests,
and journal-v4 rows.

Run P-v12 used schedule digest
`c6a797f0a951f09050f11bbef18f5a74e8b787c41fe0b5a238fd2eb66a20e299`.
Its final certificate is
`5785bdac3d5623f68ae980e3a9d089698b9c11b7e5babc90cab9d4e37512c346`.
The sampled preflight completed 384/384 F30 cells and all 48 S30-v5 goals
without a harness error.  It exercised every filter and the complete
24-slice, one-wave schedule.

Run A-v12 is the full-corpus, prover-free anchor derivation.  Its accepted
source is `aa669532a0ff8ccb32a3748a73ff8cda38ef2fcc` plus tracked-source
diff digest
`2c829ebde7d49e6cf9bd7a5d9961f80fc9aae18080272eea8f749054702dcd26`.
The terminal certificate, independent fold, and final acceptance digests are:

- `4a9f965a6571843a1b36abda51aa973e531ae20ecc42e68eaa9b0e10cf653660`;
- `8b2504def61b2395c59870fa600e2d5ea2986e3824fee0263194ba3aa554757a`;
- `3ddeed2ae8219688e5a59ef66e23c24b5b78aae07beecaf9356fae2e9e3e8313`.

The fold checked 229 canonical members, 24,721 goals, 16 slices, and 395,536
rows on each side.  All 197,768 historical first-eight rows and all 395,536
current rows have zero premise, command/request-key, internal-key, binding,
or row mismatches and zero prover spawns.  The selected-premise binding is
`39f0e65f2d726690c709ab36a4d71b571692c08c120ff25f63e6046a52698173`.
Thus every anchor is premise- and command-equivalent to Phase 2; no new
16-slice prover run is inferred from this derivation.

## 2. Full-corpus F30 ensemble gate

F30-v6 covers the exact 24,721-goal canonical inventory.  Each goal has one
cell for each of the eight fixed conditions.  The initial fold exposed 110
post-corpus goals in five loaded theorem databases; the accepted fold binds
the canonical inventory instead, excludes and accounts for all 110, and
neither drops nor reruns any canonical cell.

The measurement source is `1ba9e564f4856b3159361d41da90652ad8387b4b`
plus tracked `src/holyhammer` diff digest
`b4262e2ff6d59da9924577ee3de75fd2c842ae7edb599d08007deac9e842c333`.
The raw 3,212-journal inventory is
`30aa649a1da76d899a8e65ce9d69dc0b2157e76e66f0986e70a92c28cb681d67`.

The result, canonical-inventory certificate, shape investigation, and final
certificate digests are:

- `4e8756211c4fdf8e33fa165c215460cbacaff7d38f25f97445b5e85d21dd719d`;
- `8cbfff0962b4ff8e2456c6f4d72efa8756fa2e8aaecf34ac9206a2b4cd6c5e54`;
- `295c62f316c154b7c83f5053d5cf14ba3a3ce016b4ff34d648defc8f0a9bd37a`;
- `e8bc88e1a2dd6697d33807b34ccf00ead8d747083776c11aa240822051c6f531`.

| condition | goals | proved | reconstructed |
|---|---:|---:|---:|
| Vampire knn96 | 24,721 | 8,748 | 8,097 |
| Vampire mepo96 | 24,721 | 10,400 | 9,595 |
| Vampire mash96 | 24,721 | 9,599 | 8,902 |
| Vampire mesh96 | 24,721 | 10,870 | 10,083 |
| E knn128 | 24,721 | 7,133 | 6,707 |
| E mepo128 | 24,721 | 7,666 | 7,349 |
| E mash128 | 24,721 | 7,790 | 7,332 |
| E mesh128 | 24,721 | 8,332 | 7,917 |

MeSh is at least as high as every individual filter on both counts for
Vampire/96 and E/128.  The core F30 gate therefore passes.

### Seen/fresh shape and accepted exception

Journal v4 defines a goal as fresh when its statement mentions a constant
declared in its own theory, and seen otherwise.  The partition has 4,558 seen
and 20,163 fresh goals.

| prover/filter | seen P/R | fresh P/R |
|---|---:|---:|
| Vampire knn96 | 2,569 / 2,354 | 6,179 / 5,743 |
| Vampire mepo96 | 2,834 / 2,624 | 7,566 / 6,971 |
| Vampire mash96 | 2,726 / 2,513 | 6,873 / 6,389 |
| Vampire mesh96 | 2,961 / 2,722 | 7,909 / 7,361 |
| E knn128 | 2,374 / 2,163 | 4,759 / 4,544 |
| E mepo128 | 2,430 / 2,297 | 5,236 / 5,052 |
| E mash128 | 2,548 / 2,317 | 5,242 / 5,015 |
| E mesh128 | 2,612 / 2,396 | 5,720 / 5,521 |

Hard shape check (a), MaSh proved at least as many seen goals as MePo, passes
for E (`2,548 >= 2,430`) and fails for Vampire (`2,726 < 2,834`).  On the
4,558 paired Vampire goals, both filters prove 2,417, MePo alone proves 417,
MaSh alone proves 309, and neither proves 1,415.  The 108-goal deficit is not
a missing-row, pairing, or fold artifact.  It realizes the recorded risk that
a learner can lose to MePo for an individual prover.  The owner accepted this
failure without tuning because MeSh still wins the full-corpus core gate.  It
remains an explicit failed shape check and a Phase 8 input.

Direction check (b) passes for both provers.  MePo's proved-count ratio to
MaSh is higher on fresh than seen goals: `7,566/6,873` versus
`2,834/2,726` for Vampire, and `5,236/5,242` versus `2,430/2,548` for E.
The independently regenerated check has digest
`ed0960623f25a846d35a4a3ed7b6cc6f92fa589e8a8ea5ccad0b3d712ce1c3d1`.

## 3. Revised paired S30-v5 sample

The owner stopped the projected full-corpus run at its next atomic
certificate.  The sealed endurance frame contains 408 completed fixed-order
atoms, 3,119 goals, two valid empty atoms, and 410 attempts.  The sample is
the 3,000 lowest bytewise `SHA-256(goal_id)` values in that frame.  The
selection was sealed before the Phase 2 outcome join and reads no outcome or
timing field.  Each contributing atom is complete, so within-atom completion
speed cannot add a partial goal.  The selection, Phase 2 sample, and Phase 3
sample digests are:

- `9d0783edf3ce42e993b3eba1e0b206475a31cca57f8b89024f23c8076b0530d3`;
- `4c0da14d6a7e5054fe6976ba26cdce76244b0e4b28ff990768f55344a3b322a2`;
- `2f729aaed8b1c8055bfcb8ddf94e74d290b3b7fbf9cc88fa52c25a36359fbd34`.

The Phase 2 side is extracted from the accepted S30-v3 journal manifest
`d2b145c9a16710611dcb61acdfc8e0635fd8acc46259e9ac2bddda7ca50c3318`
and bound to A-v12.  The remediated verifier rejects compensated outcome
swaps even if downstream files are coherently resealed.

| outcome | S30-v3 | S30-v5 | wins / losses / ties | delta | paired 95% CI |
|---|---:|---:|---:|---:|---:|
| proved | 1,731 | 1,856 | 129 / 4 / 2,867 | +125 (+4.167%) | +3.428% to +4.905% |
| reconstructed | 1,221 | 1,714 | 497 / 4 / 2,499 | +493 (+16.433%) | +15.094% to +17.772% |

The exact-full-key paired result and revised sample certificate digests are
`f07711939e9f2003804d1a492085cd62f41462b8f1a6a986ff758ae9db23b875`
and `efd116c96f4eec9b2bc78fcccd2f9923b089e3a7948a21d17e4e624823dac38e`.

The interval is the normal 95% interval for the mean paired binary
difference, using sample variance.  The preregistered regression decision is
that a regression is statistically credible only when the entire interval
is below zero.  Both intervals are wholly above zero; the no-credible-
regression gate passes for proved and reconstructed outcomes.

The uncertainty is material.  The intervals describe paired variation in
the selected goals, and selection is outcome-independent only inside the
sealed 3,119-goal completed frame.  That frame is a stopped fixed-order
endurance prefix, not a probability sample of the complete corpus.  The
normal approximation also summarizes binary differences rather than giving
a per-theory or per-domain guarantee.  No conclusion here is extrapolated to
the unmeasured corpus remainder.

### Complete sampled-loss investigation

The retained loss table has digest
`6b065371b80406d5c874acd7d1d041dc5a8c791ecb41c0c463c2fa920fd7dfbd`.
These seven distinct goals account for every one of the four proved losses
and every one of the four reconstructed losses; one goal loses both.

| goal | P loss | R loss | Phase 2 observation | best S30-v5 observation |
|---|---|---|---|---|
| `HolSmt.r128` | no | yes | Vampire theorem, reconstructed | theorem; Metis reconstruction failed |
| `alist.alookup_distinct_reverse` | no | yes | Vampire theorem, reconstructed | theorem; Metis reconstruction failed |
| `bag.SUB_BAG_UNION_eliminate` | yes | yes | Vampire theorem, reconstructed | E `GaveUp` |
| `bar260.foo_component_equality` | yes | no | Vampire theorem, reconstruction failed | E `ContradictoryAxioms` |
| `bar260.foo_fupdfupds_comp` | yes | no | Vampire theorem, reconstruction failed | Vampire `ContradictoryAxioms` |
| `binary_ieee.flags_nchotomy` | no | yes | Vampire theorem, reconstructed | theorem; Metis reconstruction failed |
| `bitstring.el_field` | yes | no | Vampire theorem, reconstruction failed | Vampire `ContradictoryAxioms` |

No constant, fact count, slice, timeout, schedule, or sample was changed in
response to a loss.

### Eight appended slices: sampled evidence only

`winner P/R` counts goals whose recorded schedule winner was that slice and
was respectively an ATP theorem or reconstructed theorem.  `successes`
counts theorem slice cells.  `exclusive P/R` counts sampled goals for which
a new slice succeeded and all 16 anchors failed.  Anchor/new identity uses the
exact full schedule key, not journal-array or completion position, and a
whole-journal slice-row permutation reproduces the exact fold.  These are
overlapping, sample-only slice-attributed contribution counts, not distinct
goals or full-corpus totals.

| # | prover/filter/format/facts | winner P/R | successes | exclusive P/R |
|---:|---|---:|---:|---:|
| 17 | Vampire mesh FOF 96 | 247 / 232 | 1,519 | 77 / 65 |
| 18 | E mesh FOF 128 | 86 / 84 | 1,198 | 30 / 29 |
| 19 | Zipperposition mesh TH1 128 | 24 / 22 | 466 | 4 / 4 |
| 20 | Vampire mesh TX0 512 | 34 / 16 | 353 | 19 / 1 |
| 21 | E mepo FOF 512 | 37 / 35 | 811 | 9 / 9 |
| 22 | Vampire mepo FOF 1024 | 194 / 181 | 1,459 | 60 / 51 |
| 23 | E mash TX0- 128 | 23 / 19 | 364 | 5 / 3 |
| 24 | Vampire mash FOF 256 | 194 / 184 | 1,456 | 42 / 38 |

By filter, mesh contributes 391/354 winner P/R rows, 3,536 successes, and
130/99 anchor-exclusive P/R slice attributions; mepo contributes 231/216,
2,270, and 69/60; mash contributes 217/203, 1,820, and 47/41.  A goal may
contribute to several slice/filter sums when several new slices succeed while
all anchors fail; these overlapping sums are not unique-goal counts.

## 4. K cache witness and endurance provenance

K uses the first 128 goals in sealed sample-hash order, digest
`a385552c273b1a29e9014f55d199f849ad64c1b9b2a3883874677f0d928aaf79`.
An initially empty cache was seeded with all 24 schedule slices.  The seed's
3,153 spawns decompose into 3,072 prover cells and 81 explicit version probes
(three provers in each of 27 theory processes).

In every fresh paired process, all three prover versions were resolved before
the spawn counter was reset.  The producer proved that the fail-if-existing
roots `k-revised-v3/prime-cache-check` and `k-revised-v3/replay-witness` did
not exist and could not resume.  The post-reset prime and replay passes each
contain the exact 128 goals and all 3,072 cells, all marked cached, with
measured spawn totals zero and zero.  The physical cache has 3,048 files and
296,594 bytes; shared request keys account for the difference from logical
cells.  Its canonical manifest is byte-identical immediately before prime
and after replay:
`27bffb4224f2d8821c1b70b71b8545ee0a5d4744bdbab9fd7986ceef2ddc582d`.

The seed, prime, and replay journal digests are:

- `c498ad79576cac1b3d11270348b75f3bf7096a7b281a9f0686dfb3546815a723`;
- `e29e9fd51dafaf66768f0cb8687fa550d2b9f72993c748729a8714017752867e`;
- `dd6c3bf9a8a13bfb846f40d0751cca09dbbc9edf36cde0015e11b6349e76f531`.

The fresh-root proof, K certificate, and K terminal certificate are:

- `6effd75e9540ac7fd24498bd862c3c00cd76e79582fe12da1003e85c10dff1f8`;
- `2ee1c97097e654caf4511b775ef86e121d90979c118c5a73ebfe68615d86923b`;
- `ecee3f43e8d38810a96e40b5bf7e05b049c288e158c38d92c6ce00f461785e02`.

The single producing service invocation
`1d3f9b504d46431fb6ec1b8ff9ad13f0` ran 6,514.723355 seconds, consumed
60,462,719,148,000 CPU nanoseconds, peaked at 24,904,933,376 bytes, and used
zero swap.  The exact seed, finish, and current-wrapper scripts, the
fresh-root/non-resume proof, journals, cache snapshots, and terminal systemd
record are retained.

The stopped endurance service invocation is
`492dbc2b61504a1398ce8b33cbced19d`.  Structured records cover
96,806.352413 seconds (26 h 53 min 26.352413 s), 1,279,298,591,726,000 CPU
nanoseconds, an 85,072,396,288-byte peak, and zero swap.  There were exactly
two restart/resume events, at `borel-4-of-27` and `borel-14-of-27`, with
atom-journal continuity.  Their causes and statuses were not retained and
are unknown; this report asserts no numeric status.  The last certified atom
was `combin-5-of-7`.  The structured journal and terminal certificate are:

- `5e35c5ebd09c7bd9f484822ba0d172d8dac0434c173933deb987dbf2a4b5d7d5`;
- `186a7477550eb0699b11931aa7d680aa97be269b0f0b2356c376370eafa88482`.

The remediated semantic verifier derives every atom partition with the real
`hhEval.sample_hash` and `goal_partition` semantics, requires exact set
equality, and separately binds actual deterministic worker order.  It rejects
duplicate, missing, extra, cross-theory, malformed, and schedule-divergent
rows.  Anchor/new classification uses exact full schedule keys.  Reversing
all slice rows in every sample journal entry produces the identical fold;
wrong, duplicate, and missing keys fail closed.  Atom journals and
certificates use output-local partials and atomic
rename.  Cleanup canonicalizes the target and accepts only a direct child of
`/run/user/<uid>/holyhammer-phase3-task12`.  The recorded roots are
`/run/user/1003/holyhammer-phase3-task12/phase3-task12-s30v5-v5` and
`/run/user/1003/holyhammer-phase3-task12/k-revised-v3`; both were removed.
Broad paths and symlink escapes are negative-tested.

The compacted original wrapper cannot be recovered byte-for-byte, so no such
claim is made.  The retained executable-equivalent runtime bundle binds
source commit `c5db8bb9cb4399c871fb011cf4b1c523cbec8d27`, an empty allowed-diff
manifest, exact driver and schedule, HOL executable and heap, the three
provers, 3,023 compiled runtime artifacts, six artifacts for each of 229
target theories, and 42 host-runtime/tool dependencies.  It also exercises a
shuffled-order bounded fixture through restart, partition-set validation,
atomic copy-back, and cleanup.  Runtime-provenance and dependency-certificate
digests are:

- `76c0cb9b2b2f5d9ec3909e0c6e8819c5ff7efa64493fafbb8e1e11db540e1702`;
- `b57f8e0bfb1c1f95d976a95aebd072af3e4388493f7c8ea6aff56d6e60a3a200`.

The empty allowed-diff manifest is
`e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855`.
The HOL executable, heap, compiled-runtime, target-theory, and host-runtime
closure digests are respectively:

- `a5aede5eddd31e525a9efc89b7e5682226222a57481c084a8b7cfc8a38489db6`;
- `289fe0a08b348ae0d9c205fa36ca114f7f710932cb6cd7c7e97a7d6df69535b5`;
- `533bd035103ef41d480f0b7ad42ad248d1a2ff2a6503af98659c1c8e5da0008b`;
- `4aac9c7355b9ecce6bdae058eaa9d4e57b1b346d93b69ca14006542f466ea493`;
- `552b578a47d72e8d948d75b47b5d12e3787b78fd697d57597a9e50026eed3464`.

The prover closure binds E 3.2.5-ho
(`3a471eff44535f9ac18f3f80e48fbce7589922d79e493c1baa8545ae449b3ebc`),
Vampire 5.0.1
(`765c5aa84bf7333e3ed6e7936a5f44eec832777c00ac0ab5ee3b0aadf65c44de`),
and Zipperposition 2.1
(`a5962fd8f986ec73cdf2ff80ab5aab7758dd4059464a0d55d57fa2200bd7d7f8`).

An exact manifest of 224 matching user-owned `/tmp` roots records
10,255,043,655 apparent bytes, 19,383 files, and 2,743 directories.  Before
deletion, accepted TASK10--12 certificates/inventories and the TASK11/TASK12
frozen verifiers passed, the accepted trees contained no symlink, and an exact
path scan found no reference to any target.  All 224 explicit direct children
were removed; no matching root remains and unrelated entries were preserved.
The manifest and cleanup certificate digests are
`accf7d72bcc6127503933853465b7a8ba4fe9f225c92b5dd9926ff8c297c7a2e`
and `729a8fe5c8b8bb94b26f49573d6cd3d58e51e368196abecc8729083376ff98b8`.

The remaining 551 matching user-owned direct `/tmp` entries were exact-
manifested by path, type, size, and SHA-256: 521 regular files plus 30 empty
regular files, totalling 225,429,428 bytes.  The only three repository path
references were historical loop-log lines, not accepted dependencies.  All
551 entries were deleted, zero were retained, and a fresh all-types scan
found no matching residue.  Unrelated entries were preserved.  The file
manifest and combined cleanup-certificate digests are
`bc7f63b41366adfc9af1f90f30bd62852814ac64d983c2fdd77eca7d281183dd`
and `729a8fe5c8b8bb94b26f49573d6cd3d58e51e368196abecc8729083376ff98b8`.

The frozen verifier inventory is
`cb92e615e9c7b4cb3a75abe60414e62a478d649dc4e66121552c8d9960abcb19`.
The current final TASK_12 certificate is
`6db288614339c9260d8725894378b1d9a9729bba241885a3b535bf8f73a4aa0c`.
No superseded TASK_12 certificate is cited here.

## 5. Recorded Isabelle adaptations and Phase 8 seeds

The port deliberately records, rather than conceals, these differences:

- **P3-1:** `mash` combines the sparse-Naive-Bayes port with HOL4's existing
  kNN at 0.5/0.5, then performs thmknn-style dependency expansion.  The kNN
  leg is not Isabelle's dependency-propagating kNN.
- **P3-2:** both learners retain `mlFeature` unchanged.  NB uses a separate
  plain-IDF table and unit query-feature weights.  There are no new
  theory-name or `local` features and no Isabelle depth/breadth caps.
- **P3-3:** `mepo`, `mash`, and `mesh` over-request by 51/50 and then exclude
  induction facts.  `knn` remains untouched, including in every anchor.
- HOL4 has no TFree/TVar distinction, so MePo type variables all behave as
  wildcards.  There is no claset source for Intro/Elim and no pool-fact
  counterpart of Isabelle's Assum/Chained scopes; those bonuses never fire.
  Goal assumptions instead feed MePo's goal and chained-constant tables, and
  the 0.9 chained mesh channel is structurally present but empty.
- Simp stature comes from named ThmSetData `simp` deltas.  Anonymous simpset
  fragments and typebase-derived simplifications are not classified.  Def
  stature comes from DefnBase user definitions and DB `Def` rows.  Induction
  stature comes from TypeBase conclusion matching or the guarded name/shape
  heuristic.
- Visibility is enforced by pool restriction and the model is in-session.
  Persistent access graphs and learning from new hammer proofs remain later
  work.

Phase 8 should evaluate the Vampire seen-goal MaSh deficit; whether the
existing kNN leg should be upgraded; local/theory, chained, proximity, and
recent-proof feature channels; anonymous simp coverage; induction treatment
by target format; and the measured ranking/startup costs.  The sampled slice
table is also a tuning seed: new slices win often and contribute nonzero
anchor-exclusive slice attributions, but those overlapping attributions are
not unique-goal totals.  Their identities and budgets should be tested rather
than presumed optimal.  None of these observations changes a Phase 3
constant or gate result.

## 6. Exit-criteria checklist

### Criterion 1 — live per-slice filter

Status: met.

`hhConfig` validates the empty default plus all five public values;
`hhSlice` preserves table filters or applies a schedule-wide override;
`holyHammer` computes only the rankings required by the schedule; and
`hhSchedule` keys and routes filter-specific problems.  Named hermetic tests
include `filter vocabulary accepts`, `empty filter default keeps per-slice
filters`, `set filter overrides every per-slice table value`, `filter-only
problem keys and directories are distinct`, and `mixed-filter schedules
route their own rankings`.  P and K exercise the 24-slice schedule live.

### Criterion 2 — full-corpus F30 gate and shape

Status: core gate met; owner-accepted shape exception retained.

The full-corpus table in §2 proves MeSh at least as high as kNN, MePo, and
MaSh for both counts and both provers.  E passes hard shape check (a), and
both provers pass direction check (b).  Vampire fails (a),
`2,726 < 2,834`; the exhaustive paired investigation is retained and the
owner accepts the failure without tuning.  This is the only non-passing
diagnostic criterion and is not glossed as a pass.

### Criterion 3 — paired sample, K, and anchors

Status: met under the revised owner criterion.

Both paired 95% intervals in §3 lie wholly above zero; all seven distinct
loss goals are accounted for.  K has 3,072/3,072 cached cells and zero
post-reset spawns in both fresh passes.  A has zero mismatches and spawns for
the 16-anchor derivation.  The frame and uncertainty limits are explicit.
Full-corpus S30-v5 totals were not measured and cannot be claimed.

### Criterion 4 — induction exclusion and kNN preservation

Status: met.

Named tests `hhLearn uses exact 51/50 induction slack before exclusion`,
`hhLearn mepo rank excludes induction with refill`, the corresponding `mash`
and `mesh` tests, and `hhLearn production rank leaves knn and none untouched`
pass.  `hhLearn knn dispatch is byte-equal to thmknn_wdep` and A-v12 provide
the two independent kNN/anchor preservation checks.

### Criterion 5 — frozen machine-learning and TacticToe surfaces

Status: met.

`git diff 788f0b881 -- src/AI/machine_learning` is empty.  The path-restricted
TacticToe and `holyHammer.sig` diff is also empty.  The hermetic
`main_hh_lemmas returns scheduler suggestion lemmas` test passes, so the
`main_hh_lemmas : string -> thmdata -> goal -> string list option` contract
remains intact.

### Criterion 6 — soundness

Status: met.

Only reconstruction-verified suggestions cross the public boundary.  The
tests `failed reconstruction does not stop the schedule`, `only the
replayable reconstruction verifies`, `scheduler max_proofs one stops after
one verification`, and `unverified ATP proofs are reported with diagnostics`
pass.  The live smoke evidence retained from the earlier tasks covers the
Phase 2 soundness matrix plus every new ensemble filter; TASK_13's required
selftest is hermetic and does not depend on installed prover binaries.

### Criterion 7 — build, tests, style, reports

Status: met.

The final-tree commands on 2026-09-06 passed:

```text
cd src/holyhammer
../../bin/Holmake selftest.exe
HOL4_HAMMER_DIR=<fresh> HOL4_SCRATCH=<fresh>/scratch ./selftest.exe
cd ../..
bin/build -t --seq=tools/sequences/upto-parallel
tools/h4pedant/h4pedant -l src/holyhammer
git diff --check
```

The exact build ended with `Hol built successfully.`  The focused selftest
ran the complete HolyHammer hermetic suite.  The accepted TASK_10 harness
selftest, frozen F30 verifier selftest, and remediated TASK_12 semantic
verifier/selftest also passed; the TASK_12 verifier was run from `/tmp` and
reproduced the sealed sample and final evidence tree.  The h4pedant output was
empty.  `PHASE3_SCHEDULE.md` and this report are version-controlled.

## Overall result

Pass under the owner-revised Phase 3 criteria.  The implementation, anchor
equivalence, full-corpus F30 core gate, paired sampled S30-v5 non-regression
gate, K replay, soundness boundary, source freezes, build, tests, style, and
documentation are complete.  The Vampire seen-shape failure remains an
explicit owner-accepted exception and Phase 8 seed.  Full-corpus S30-v5
totals remain unmeasured and outside the claim set.
