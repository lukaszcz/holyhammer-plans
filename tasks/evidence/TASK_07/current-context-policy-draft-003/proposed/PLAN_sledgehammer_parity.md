# Plan: HolyHammer parity with Isabelle/HOL Sledgehammer

Status: approved decisions, 2026-07-14.
Owner: Łukasz.  Branch: `holyhammer` (tracking `origin/develop`).
All architectural decisions below (D1–D9) were made explicitly by the
owner on 2026-07-14; none are assistant defaults.  Minor items are
decided in this plan (marked "plan decision"); there are no open
design points.

**Phase 4 supersession:** the 2026-10-21 owner replacement decision retires
D5's build-base/journal/background-worker architecture for the replacement.
[PLAN_31_revised.md](PLAN_31_revised.md) and
[TASK_02 decisions](tasks/evidence/TASK_02/DECISIONS.md) govern that scope.
D4's kNN, MePo, NB/MaSh and MeSh remain supported. TASK_02 adopts agent-made
learning/save/concurrency/reset/incompatibility policies; no L1/D1–D5 approval
or A1 resume receipt is needed for local TASK_03–27. Evidence gates remain;
TASK_04 previously froze its measured protocol; its evidence and applicability
to current source require requalification without weakening that protocol.
The sandbox-scoped common contract retires host ownership/worker-stop and
exclusivity duties. Historical owner decisions above are not new approvals.
Other phases and historical owner approvals/results are not rewritten.

All paths are relative to the repo root; HolyHammer sources live in
`src/holyhammer/`, the ML infrastructure in `src/AI/`.

Related plans:

- `.agent-files/PLAN_structured_proofs_followup.md` — TSTP →
  structured HOL4 proof generation (Isar-proof-generation analog),
  split out per owner decision D7.
- `$PROJ_DIR/worktrees/smt/.agent-files/PLAN_full_smtlib.md` — the
  parallel HolSmt project this plan depends on (owner decision D3).

Local copies of every paper and manual cited in this plan (PDF +
agent-readable text, with an index mapping each file to the plan
sections citing it) are in `.agent-files/papers/`; see its
`README.md`.  The Isabelle `*.ML` sources the plan refers to
(the complete `src/HOL/Tools/Sledgehammer/` directory plus the
referenced `Tools/ATP` modules, pinned at mirror commit
`f7e02b7e1f31`, 2026-07-12 — the exact HEAD the §3.2 audit read)
are archived in `.agent-files/sources/`; see its `README.md`.
The full research reports that §3 condenses (both source audits
and the verified literature synthesis) are in
`.agent-files/research/`.

---

## 1. Goal and definition of done

Bring HolyHammer to parity with Isabelle/HOL's Sledgehammer in
functionality, automation quality, and user experience (owner
decision D9: parity is *both* of the following, verified on the
standing evaluation harness of §7 Phase 0):

1. **Feature-parity checklist** (Appendix A): every user-visible
   Sledgehammer capability has a HOL4 counterpart implemented, or an
   owner-approved exclusion recorded in Appendix A — never a silent
   omission.
2. **Measured performance gate**: on whole-standard-library harness
   runs (chainy regime, 30 s wall clock, full portfolio), the
   proved-and-reconstructed rate meets a numeric target set
   empirically by the calibration protocol of §7 Phase 8 — not
   guessed today.  The 2019 baseline to beat decisively: 30.4 %
   proved / 28.4 % reconstructed (12 069 stdlib theorems, E only,
   5 s, human dependencies; Gauthier's evaluation table, 27/05/19).

Additionally: `bin/build -t --seq=tools/sequences/upto-parallel`
stays green throughout; every phase lands selftests per §8.1; style
rules (no tabs, no trailing whitespace, < 80 columns) per
`CLAUDE.md`.

---

## 2. Owner decisions (record, 2026-07-14)

- **D1 — Provers: installer script + declarative registry +
  discovery.**  A declarative prover registry in SML (name, tested
  versions, invocation, output parser) replaces the
  `provers/*.sh` shell scripts.  Discovery order: explicit config >
  environment/PATH > `$HOLDIR`-local install dir.  A
  `tools/download-provers` script fetches pinned, checksummed,
  per-platform binaries.  Core portfolio: E (incl. HO mode),
  Vampire, Zipperposition, cvc5, Z3; veriT/SPASS/iProver optional
  later.  No binaries bundled in the repo.
- **D2 — Encodings: full portfolio.**  The live proving path gains
  TF0/TF1/TH0/TH1 alongside FOF (the exporters exist and are
  promoted from dataset-only to proving quality), with format +
  type encoding + lambda handling selected per slice, plus a
  monomorphization pass.  Native higher-order formats for
  Zipperposition/E-HO.
- **D3 — SMT: HolSmt is an upstream, parallel project.**  HolSmt
  evolves under `PLAN_full_smtlib.md` in the `smt` worktree.  This
  plan makes **no uncoordinated edits to HolSmt**; it defines a
  coordination contract (§6) and wires the upgraded HolSmt in when
  its interfaces exist (Phase 6).
- **D4 — Premise selection: MePo port + learners + ensemble.**
  Port MePo to HOL4; add sparse naive Bayes beside the existing
  kNN (both TF-IDF-weighted); add a MeSh rank-merger; rotate
  mesh/mepo/learner across slices.
- **D5 — Learning persistence: build-time base + per-user delta.**
  (a) Feature/dependency tables for the distributed theories,
  exported at build time from kernel `Dep` data; (b) a versioned
  per-user state file learning the user's own theories and hammer
  successes incrementally on background threads.
- **D6 — Scheduling: tuned slice schedule.**  Per-prover ordered
  slice tables (format × type-enc × #facts × filter × options), a
  global interleaved schedule sized to cores × timeout, parallel
  execution with early stop at `max_proofs`, per-slice timeouts,
  and a problem-hash result cache.  Tables tuned empirically on
  the harness.
- **D7 — Reconstruction: preplay ladder now; structured proofs as
  a follow-up plan.**  This plan delivers the preplay ladder,
  prover-based fact minimization, and native tactics as slice
  provers.  TSTP → structured-proof generation is specified
  separately in `PLAN_structured_proofs_followup.md` and is not a
  parity gate for this plan (recorded exclusion, Appendix A).
- **D8 — UX: REPL-first + editor modes.**  Async REPL invocation
  with streaming per-slice progress and ranked, preplay-verified
  `Try this:` suggestions; integration into
  `tools/editor-modes/emacs` (hol-mode) and
  `tools/editor-modes/vim` for invoke-on-current-goal and
  insert-at-point.  No IDE/LSP layer in scope.
- **D9 — Parity criterion: checklist + measured target.**  As in
  §1; the evaluation harness is built first (Phase 0) because
  slice tuning, ensemble weights, and the target all depend on it.

---

## 3. Verified baseline (evidence)

All cited papers, the Sledgehammer manual, and the baseline
results page are archived in `.agent-files/papers/` as PDF/HTML
plus converted text.

### 3.1 HolyHammer today (audited on this branch, HEAD `af5d4a63f`)

- Pipeline: `holyhammer tm` / `hh` tactic → `create_thmdata ()` →
  kNN premise selection (`thmknn_wdep`) → FOF export
  (`fof_export_pb`) → parallel prover launch → premise-name
  parse-back → `METIS_TAC` reconstruction + greedy minimization
  (`holyHammer.sml:132-207`, `hhReconstruct.sml:64-79`).
- Provers: exactly `Eprover | Z3 | Vampire`
  (`holyHammer.sml:30`), invoked via fixed shell scripts in
  `src/holyhammer/provers/`; binaries user-installed; README pins
  E 2.0, Z3 **4.0**, Vampire 4.2.2 (`README:12-27`).  Z3 is driven
  through its (legacy) TPTP frontend, not SMT-LIB.
- One launch per prover with a fixed premise count
  (E 128 / Z3 32 / Vampire 96, `holyHammer.sml:36-41`); first
  success interrupts the rest (`parallel_call`,
  `holyHammer.sml:84-101`); global timeout default 10 s.
- Live format: FOF only, types encoded via `s(<type>,·)` wrappers
  and `p(·)` predicate guards (`hhExportFof.sml:68-200`).  The
  TF0/TF1/TH0/TH1/sexpr exporters (`hhExportTf0/Tf1/Th0/Th1.sml`)
  are dataset-only, not reachable from the live path.
- Translation: lambda-lifting to fresh `F<i>` symbols kept as
  local hypotheses, `app`-encoding with arity equations,
  β-reduction pre-pass (`hhTranslate.sml:26-284`); combinator
  axioms disabled (`hhExportLib.sml:224-250`).
- Premise selection: single kNN over TF-IDF-weighted syntactic
  features with a 6th-power kernel (`mlFeature.sml:89-169`,
  `mlNearestNeighbor.sml:25-75`); dependency expansion via
  `thmknn_wdep`.  No MePo, no Bayes, no ensemble.  All state
  in-memory per session (`mlThmData.sml:140-166`); nothing
  persists.
- Kernel `Dep` tracking records per-theorem dependencies
  (`src/prekernel/Dep.sml`), consumed by `intactdep_of_thm`
  (`mlThmData.sml:90-96`) — build-time training data that today is
  only exploited per-session.
- Reconstruction: single `METIS_TAC` call; greedy premise-list
  minimization (`psMinimize.minimize_stac`); 1 s reconstruction /
  1 s minimization timeouts (`hhReconstruct.sml:22-23`); hard
  failure if Metis cannot replay — no fallback method.
- UX: blocking REPL call; `hh_fork` exists but returns nothing
  structured; no config discovery; `selftest.sml` only checks
  linking.  Embryonic evaluation code `hh_pb_eval_*`
  (`holyHammer.sml:214-238`).
- TacticToe can consume hammer lemmas (`tacticToe.sml:84-99`,
  off by default).

### 3.2 Sledgehammer reference (Isabelle mirror, HEAD 2026-07-12,
`src/HOL/Tools/Sledgehammer/` + manual)

- 22 modules; provers: E, SPASS, Vampire, Zipperposition, agsyHOL,
  Alt-Ergo, iProver, LEO-II, Leo-III, Satallax locally; remote
  ATPs via SystemOnTPTP; SMT: cvc5, veriT, Z3 (+CVC4, vampire_smt)
  via unsat-core `smt_filter`; Isabelle tactics (try0 methods) as
  first-class provers.  Distribution ships the binaries.
- Scheduling: slices (`slice_size × abduce × falsify × num_facts ×
  fact_filter` + prover-specific format/type-enc/lam-trans/options);
  default `slices = 24 × max_threads`, timeout 30 s; per-prover
  tuned slice tables (E 20, Vampire 19, Zipperposition 14, …,
  fact counts 16–2048); a 37-entry global rotation; parallel
  `Par_List` launch, early stop at `max_proofs` (4); SHA-1 result
  cache (`cache_dir`).
- Encodings: CNF/FOF/TF0/TF1/TX/TH0/TH1/DFG; the full type-encoding
  grammar (native/guards/tags × poly/mono × completeness levels)
  with soundness classification; lambda handling `lifting/combs/
  keep_lams/…`; monomorphization (`max_mono_iters = 3`,
  `max_new_mono_instances = 100`, per-prover overrides).
- Premise selection: MePo (iterative symbol relevance, thresholds
  0.45→0.85, stature bonuses local 0.55 / assum 1.05 / chained
  1.5); MaSh in pure SML (sparse NB + kNN, TF-IDF, default
  `nb_knn`), persisted to `$ISABELLE_HOME_USER/mash_state`,
  learning from Isar proofs and prover successes on background
  threads; MeSh 0.5/0.5 rank-merge; filter rotated across slices.
- Reconstruction: preplay of method bunches (metis option
  variants, simp/auto/blast/fastforce/meson/order/arith, `smt`
  with replay) within `preplay_timeout` = 1 s; fastest verified
  method printed with its time as clickable `Try this:`; automatic
  fact-set minimization (linear/binary) feeding MaSh; Isar proof
  generation with compression/preplay; instantiation inference
  (`sledgehammer_instantiations.ML`); abduction (E); goal
  falsification.
- UX: one-click ("the single most important design goal", IWIL
  2010), jEdit panel, async, click-to-insert, Auto Sledgehammer,
  zero configuration; `sledgehammer_params`; Mirabelle
  benchmarking harness drives the tuning.

### 3.3 Quantified evidence for the design choices

- Ensemble selection: MePo alone re-proves 48.5 % vs 66.1 % with
  MaSh+MeSh on 4 896 goals from six large formalizations; MeSh
  beats MePo by 14.7 % goals on Judgment Day (919 vs 801); 76.7 %
  overall with all provers and filters (Blanchette–Greenaway–
  Kaliszyk–Kühlwein–Urban, *A Learning-Based Fact Selector for
  Isabelle/HOL*, JAR 2016; https://www.cs.vu.nl/~jbe248/mash2.pdf).
- Portfolio effect: three provers × 5 s ≈ best single prover ×
  120 s (Paulson–Blanchette, IWIL 2010,
  https://www.cl.cam.ac.uk/~lp15/papers/Automation/iwil2010-sledgehammer.pdf).
- Reconstruction loop: one-shot Metis loses ~10 % of ATP proofs;
  minimization cuts fact counts by ~⅓ and recovers 20 % of failed
  reconstructions (IWIL 2010).
- HOL-hammer baselines: HOL Light HH 39 % → 47 % of 14 185
  Flyspeck theorems (Kaliszyk–Urban, arXiv:1309.4962); HOL4
  30.4 % / 28.4 % (2019, §1).

---

## 4. Target architecture

New/changed modules, all under `src/holyhammer/` unless noted.
Naming: keep the `hh` prefix and the `holyhammer`/`hh` entry
points (plan decision).

| Module | Role |
|---|---|
| `hhProver.sml` | Declarative prover registry: per-prover record (name, tested version range + probe, executable discovery, command line builder, SZS/output parser, used-axiom/core extractor, supported formats, slice table) |
| `hhConfig.sml` | Configuration & discovery: config file, env vars, defaults; `hh_params`-style options record; state-dir resolution |
| `hhSlice.sml` | Slice datatype, per-prover slice tables, global schedule construction |
| `hhSchedule.sml` | Parallel slice executor: thread pool, per-slice timeouts, early stop, process kill, result cache |
| `hhTranslate.sml` | (extended) shared translation core: lambda handling variants, monomorphization pass, type-encoding selection |
| `hhExport{Fof,Tf0,Tf1,Th0,Th1}.sml` | (promoted) proving-quality exporters, uniform axiom-naming for parse-back |
| `hhMePo.sml` | MePo relevance filter ported to HOL4 |
| `hhLearn.sml` | Learner state: NB + kNN over `mlFeature` features, MeSh merge, persistence (base tables + user delta), background learning |
| `hhReconstruct.sml` | (rewritten) preplay ladder, method bunches, prover-based fact minimization, suggestion ranking/printing |
| `hhSmt.sml` | (Phase 6) thin adapter to the HolSmt contract interfaces (§6) |
| `hhEval.sml` | Mirabelle-analog harness (grown from `hh_pb_eval_*`) |
| `holyHammer.sml` | Top-level orchestration and user API only |
| `tools/download-provers` | Pinned, checksummed binary fetcher (plan decision: POSIX sh + curl, per-platform tables) |

Existing assets reused, not rebuilt: `mlFeature`/`mlNearestNeighbor`
/`mlThmData` (`src/AI/machine_learning/`), `psMinimize`,
`smlTimeout`, kernel `Dep`, `hhExportLib` bushy/chainy dependency
machinery, TacticToe integration surface.

Subsystem designs are specified inside their phases (§7), so that
each phase is self-contained and directly implementable.

---

## 5. Minor plan decisions (so nothing is decided silently later)

- **Defaults** (aligned with Sledgehammer's measured defaults):
  overall timeout 30 s (was 10), `preplay_timeout` 1 s,
  `max_proofs` 4, minimization on, learning on.
- **State directory**: `$HOME/.hol4/hammer/` (state file
  `state`, cache under `cache/`, downloaded provers under
  `provers/` when the user lacks write access to `$HOLDIR`);
  override via `HOL4_HAMMER_DIR`.  Versioned header +
  too-new-version guard, mirroring `mash_state` practice.
- **Config file**: `$HOME/.hol4/hammer/config` +
  `$HOLDIR/etc/hammer-config` (first hit wins), simple
  `key = value`; every key also an env var `HOL4_HAMMER_<KEY>`.
- **Z3-TPTP retired**: the legacy Z3 TPTP frontend path is dropped
  when Phase 6 lands SMT-LIB slices; until then it remains as-is
  (not modernized) so early phases don't depend on a deprecated
  frontend.
- **Prover pins**: exact versions are chosen at Phase 0
  implementation time by the registry's version-probe criteria
  (current stable release that passes the harness smoke suite);
  cvc5/Z3 pins follow the smt worktree's version matrices
  (`tools/cvc5-version-matrix.md`, `tools/z3-version-matrix.md`)
  to avoid divergent pins in one repo.
- **Tactic-prover list** (try0 analog, Phase 5):
  `METIS_TAC`, `PROVE_TAC` (meson), `SIMP_TAC (srw_ss())` /
  `fs` / `rw` / `gvs`, `decide_tac`, `intLib.ARITH_TAC` /
  `COOPER_TAC`, `tautLib.TAUT_TAC`, `blastLib.BBLAST_TAC`,
  `EVAL_TAC`, and (Phase 6) HolSmt tactics — scheduled as slices
  with 0–64 facts.
- **Fact identity for learning**: qualified theorem name when
  saved; otherwise name + hash of the printed term (nickname
  scheme, tolerant of theory edits) — same principle as
  `nickname_of_thm`.
- **Learning triggers**: (a) theory-load time from `Dep` data,
  (b) every successful hammer run learns the *minimized* premise
  set, (c) explicit `hh_learn ()` / `hh_unlearn ()` commands.
- **Remote provers**: a SystemOnTPTP client via a `curl`
  subprocess, Phase 8, size S; capped politely (as Isabelle caps
  remote runs).
- **Auto-hammer**: an opt-in hook (`hh_auto := true`) that fires
  `hh_fork` on `proofManagerLib` goal changes; off by default.
- **Oracle policy**: reconstruction-verified suggestions only are
  advertised as proofs; raw "ATP found a proof with facts …"
  reports are clearly marked unverified.  No oracle tags are ever
  introduced by the hammer itself (HolSmt replay keeps its own
  guarantees per its plan).

---

## 6. Coordination contract with the HolSmt project (D3)

This plan requests the following interfaces from the smt worktree
(`PLAN_full_smtlib.md`); they are scheduled there, not implemented
here.  Phase 6 of this plan is gated on C1–C3.

- **C1 — `smt_filter`-style entry point**: given named assertions
  (premises), a goal, a logic hint, a solver id, and a timeout,
  return `Unsat of core_names | Sat | Unknown` **without** proof
  replay.  This is the hammer's SMT probe.
- **C2 — Unsat cores**: `:produce-unsat-cores`, `:named`
  assertions, `(get-unsat-core)` parsing on the *live solver
  call* path (the HolSmt plan §4.5 currently covers benchmark-side
  parsing; the solver-side production is the new item).
- **C3 — Solver discovery convention**: shared executable
  resolution (env var names, version probes) so the hammer's
  registry and HolSmt agree on which cvc5/Z3 is used.
- **C4 — Replay-as-method**: `Z3_TAC`-class tactics (and cvc5/CPC
  replay when available) callable with a hammer-selected premise
  list, for the Phase 5 preplay ladder.
- **C5 — HO regime**: once HolSmt Phase 3 lands, the hammer routes
  higher-order goals to the native-HO SMT encoding.

Until C1–C3 exist, SMT solvers simply do not appear in the live
schedule (they are not load-bearing for Phases 0–5).

---

## 7. Phases

Ordering is by dependency: the harness first (everything is tuned
against it), then the orchestration core, then the quality levers,
then UX, then tuning/signoff.  Sizes are relative effort.

### Phase 0 — Foundations: harness, registry, honest baseline (M)

- **`hhEval` harness** (Mirabelle analog), grown from
  `hh_pb_eval_*`: re-prove every stored theorem of a theory list
  (whole stdlib runs) from (a) human dependencies (`Dep`, bushy /
  chainy via `hhExportLib`) and (b) selected premises; matrix over
  provers/slices/filters/timeouts; machine-readable per-goal log
  (proved?, which slice, reconstruction method + time, premise
  counts); aggregate report generator.  Must run headless for CI
  and long runs (`buildheap`-friendly, resumable).
- **`hhProver` registry + `hhConfig` discovery** (D1): port the
  three existing provers off the shell scripts; add version
  probing (`--version`), SZS-status parsing, per-prover used-axiom
  extraction (E `--proof-object`/`file(...)`; Vampire
  `--output_axiom_names on`; the Z3-TPTP `core(...)` parser kept
  as-is until Phase 6).
- **`tools/download-provers`**: pinned versions + SHA-256 +
  platform table (x86_64/arm64 Linux, macOS); installs into
  `$HOLDIR`-local dir or `$HOME/.hol4/hammer/provers`; `hh` prints
  an actionable hint naming the script when no prover is found.
- Modernize E and Vampire invocations to current stable releases
  (registry-probed; new SZS/proof-output formats verified by
  harness smoke runs).  Add Zipperposition to the registry (FOF
  mode only for now; its HO strength arrives with Phase 2).
- **Baseline runs** recorded on the harness: current pipeline
  as-is, then with modernized E/Vampire — the honest "before"
  numbers for §1's gate.

Exit: registry-driven provers, zero shell scripts; download script
works on a clean machine; baseline report checked into
`.agent-files/reports/`.

### Phase 1 — Scheduler core (M)

- `hhSlice`: slice record
  `{prover, format, type_enc, lam_trans, nfacts, filter, extra_opts,
  slice_size}`; per-prover ordered tables (initially hand-written,
  small; tuned in Phase 8); global schedule interleaving provers
  (Sledgehammer-style rotation) sized to
  `slices = k × cores` within the 30 s budget; per-slice budget
  `slice_size × timeout / ceil(slices/cores)`.
- `hhSchedule`: generalizes `parallel_call` — worker pool of
  Poly/ML threads each driving an external *process*; kill by
  process (group), not just thread interrupt (the current code
  kills SML threads and relies on the `timeout` wrapper;
  processes must die with their slice); early stop at
  `max_proofs` verified suggestions; streaming per-slice progress
  callbacks (consumed by UX in Phase 7).
- Result cache: SHA-256 of (problem text, command line) →
  recorded outcome, in `$HOME/.hol4/hammer/cache/` (bounded, LRU
  by file mtime; off by default in interactive use, on in the
  harness where it saves whole re-runs).
- Options record replacing scattered refs (`timeout`,
  `max_proofs`, `provers`, `max_facts`, `filter`, …), printable
  and settable in one place (`hh_set`/`hh_params` analog).

Exit: a corrected FOF-only schedule runs exactly eight frozen slices
on eight cores, including command- and premise-equivalent E/128,
Vampire/96, and Zipperposition/128 baseline anchors at the full wall
timeout.  On the harness it must be at least a freshly reproduced
same-commit B union on both proved and reconstructed counts and is
also reported against the fixed Phase 0 B thresholds.  Executables
are pinned by absolute path/version/hash, B and S use isolated fresh
caches, and any S-vs-B loss is a scheduler regression rather than an
acceptable gate result.  Cache hit = no process spawn.

### Phase 2 — Translation portfolio (L)

- Promote `hhExportTf0`/`hhExportTh0` (and then `Tf1`/`Th1`) to
  proving quality on the live path: soundness review of each
  encoding (helper axioms, bool handling, `ext`), uniform axiom
  naming so used-axiom parse-back works across formats, and
  per-format preamble control.
- **Monomorphization pass** in `hhTranslate`: instantiate
  polymorphic premises against type instances occurring in the
  goal/premise pool, bounded (defaults mirroring Isabelle:
  ≤ 3 iterations, ≤ 100 new instances, per-prover overrides) —
  feeding the `mono_native` TF0/TH0 encodings.
- **Type-encoding layer**: the existing FOF `s(·)`/`p(·)` scheme
  is kept (it is a poly-guards encoding) and joined by
  `mono_native` (TF0/TH0), `poly_native` (TF1/TH1), and a
  lightweight guards variant for FOF; encoding is a slice
  parameter.  Soundness is the default; any unsound-but-fast
  variant added later must carry the "dangerous fact" filter
  (as Sledgehammer does) — not in initial scope.
- **Lambda handling variants** as slice parameters: current
  lifting (hypothesis-local, keeps the k-14 soundness fix),
  combinators (re-enable the disabled combinator axioms behind
  the parser-safe route noted in `b7fca5c48`), and `keep_lams`
  for TH0/TH1 backends.
- Wire E-HO and Zipperposition HO slices (TH0); Vampire/E TF0;
  TF1/TH1 where the prover's parser is verified by smoke tests.

Exit: format/encoding selectable per slice; harness shows the HO
goal subset (goals `hhTranslate` currently mangles through
`app`-encoding) improving; no soundness regressions (every
reconstructed proof re-checked by the kernel is the invariant —
plus targeted unsound-encoding tests asserting *failure*).

### Phase 3 — Premise-selection ensemble (M)

- `hhMePo`: MePo ported to HOL4 — iterative relevance over
  constants with type instantiations; frequency-based rarity
  bonus; stature bonuses computed from HOL4-native sources
  (goal assumptions ≈ chained/assum; current-theory locality;
  simp-rule status from `BasicProvers`/`srw_ss` membership;
  definition/induction status from `DefnBase`/`TypeBase`);
  decaying threshold pair (start 0.45 → final 0.85, re-tuned in
  Phase 8); set-constant and extensionality heuristics adapted to
  HOL4's `pred_set`/`bool`.
- Sparse naive Bayes in `hhLearn` over the existing `mlFeature`
  features (port of the SML MaSh NB: TF-IDF-weighted, tuned
  constants as starting points, re-tuned in Phase 8); existing
  kNN kept and driven through the same interface.
- MeSh rank-merge (normalized-rank average, 0.5/0.5 start);
  chained-facts and proximity channels as in `find_mash_suggestions`.
- Filter is a live slice parameter.  The empty default uses the
  frozen 24-slice table: 16 Phase 2 kNN anchors followed by eight
  `mesh`/`mepo`/`mash` ensemble slices.  `max_facts` comes from
  the slice table (up to 1024 for E/Vampire-class provers).

Exit: the full-corpus F30 gate has MeSh at least as high as every
single filter on proved and reconstructed counts for Vampire/96
and E/128.  The owner accepts, without tuning, the investigated
Vampire seen-shape failure (`2,726 < 2,834`); it remains visible.
On the lowest 3,000 SHA-256 goal IDs in the sealed 3,119-goal
endurance frame, paired S30-v5 versus S30-v3 proved and
reconstructed deltas are +4.167% (95% CI +3.428% to +4.905%) and
+16.433% (95% CI +15.094% to +17.772%).  Both intervals are wholly
above zero, so there is no statistically credible sampled
regression.  Fixed 128-goal K has 3,072/3,072 cached results and
zero measured post-reset prover spawns on both prime and replay.
Full-corpus S30-v5 totals were not measured and cannot be claimed.

### Phase 4 — Persistent learning (M)

Owner decision, 2026-10-21 supersedes the platform requirements below:
remove the existing learning machinery and redesign lightweight learning.
Every selector must meet matched `develop` kNN performance. The proposed
current-context reference rule in tasks/POPULATION_AMENDMENT.md applies after
independent review when cross-revision bindings are unavailable in the
candidate context.
[PLAN_31_revised.md](PLAN_31_revised.md) defines the autonomous local replacement
sequence; old TASK_32 and out-of-scope effectiveness runs stay paused.
The older architecture remains here as historical context.

Active exit: every supported method meets the TASK_04-adopted relative kNN
contract with empty/nonempty learning state, correct verified incremental
learning and TASK_02's adopted explicit saving, single-writer access, volatile
reset until save, retained inactive incompatible evidence and minimal measured
persistence. TASK04 previously froze the <=1.10x median/p95 contract; its
evidence must be requalified for current source without changing the contract.
No human sign-off is required. Local TASK_03–27
proceed on accepted predecessors. Local Task 31 closure is not Phase 4 closure:
the held-out comparison, restart equality/statistics/loss investigation and
TASK_34 product/
documentation audit and final user workflow remain necessary. Preserve the
recorded old TASK_32 epoch identity and extant evidence; its runtime, checkpoint
and journal are unlocated. Their recovery is not a local Task31 prerequisite,
but same-epoch resume requires original state. New-learner experiments require
a new epoch and separate authorization, not substitution into the old run.

**Historical Phase 4 architecture and exit below (through the Phase 5
heading):** generated bases, mmap-cheap attachment, append journal, background
threads and automatic stale-store reconstruction are not replacement duties.
No <=10-second/80-run or artifact requirement remains active by reference to
D5, the module table or Appendix A. Cross-session learning and measured
learning effectiveness remain goals; behavioral changes are explicit in the
active Phase 4 plan and TASK_02 decisions/supersession map.

Historical owner redesign, 2026-10-19 required directly usable, build-generated selector
artifacts and cheap attachment to loaded theories. Canonical evidence remains
the durable audit/rebuild representation. Normal startup/query work must avoid
whole-library reconstruction; user recovery uses an indexed snapshot plus
committed tail. Report cold attachment/readiness and warm per-goal selection
separately. See [Phase 4 plan](PLAN_phase_4.md), §§7.4–7.5 and 12.2; this is a
requirement, not a claim of implemented or measured behavior.

- **Build-time base tables** (D5a): a post-build tool
  (`hammer-learn-base`, invoked as an optional `bin/build` target
  and by the harness) walks all built theories, extracts
  (nickname, features, `Dep` dependencies) per theorem, and
  writes per-theory base files under
  `$HOLDIR/src/holyhammer/basedata/` (regenerated, never
  committed).  Session load = mmap-cheap reads of ancestor
  theories' base files instead of recomputing features
  ("Loading N theorems" drops from minutes-scale recompute to
  seconds).
- **Per-user delta state** (D5b): versioned file
  `$HOME/.hol4/hammer/state`; append-mostly journal of learned
  facts (nickname, features, deps, provenance: human-proof |
  hammer-success), compacted on threshold; loaded over the base
  tables (delta wins).  Synchronized access via a global lock +
  timed access so the REPL never blocks on learning; background
  learner thread batching writes (30 s-style commit chunks).
- **Invalidation**: base tables carry the theory's `Dep`-stamp;
  a stale base file (theory rebuilt) is ignored for that theory
  and features recomputed live (correctness never depends on
  freshness — stale learning data only degrades ranking).
- Learn-on-success wired from Phase 5's minimized premise sets;
  `hh_learn`/`hh_unlearn`/`hh_relearn` commands.

Exit: cold-start stdlib session usable in seconds; user-theory
facts learned across sessions; harness measures the
learned-vs-static delta on a held-out theory suite.

### Phase 5 — Reconstruction: preplay ladder (M)

- `hhReconstruct` rewrite around **method bunches** preplayed
  against the goal with the ATP-used facts, each within
  `preplay_timeout` (1 s): bunch 1 = misc
  (tactic-prover list of §5 with the facts supplied); bunch 2 =
  `METIS_TAC` variants (settings permutations that metisTools
  exposes); bunch 3 (Phase 6+) = HolSmt replay methods (C4).
  Fastest `Played` method wins; all verified alternatives up to
  `max_proofs` reported with measured times.
- **Prover-based fact minimization** (replacing tactic-only
  greedy `psMinimize` as the primary mechanism, keeping it as the
  final polish): linear scan, binary when > 20 facts, re-running
  the *same prover slice* with shrinking premise sets and adaptive
  timeouts (observed time + slack); minimized sets feed the
  learner (Phase 4) — the documented ⅓-facts / +20 %-recovery
  effect.
- **Tactics as provers**: the §5 tactic-prover list scheduled as
  slices with 0–64 selected facts (subsuming a "try0" that HOL4
  never had) at the head of the schedule, as current
  Sledgehammer does.
- Failure path: when no method replays, print the unverified
  premise list + prover + problem/proof file locations (overlord-
  style debug dirs behind a flag), never a silent loss.

Exit: harness reconstruction rate on ATP-successful goals
recovers the known Metis-only loss (target: > 90 % of
ATP-successes reconstructed, the regime Sledgehammer's numbers
imply); suggestions print as ranked verified one-liners with
times.

### Phase 6 — SMT backends via HolSmt (M; gated on §6 C1–C3)

- `hhSmt` adapter: hammer premises → C1 probe (named assertions,
  logic hint from goal features) → unsat core → premise list;
  slices for cvc5 and Z3 (and veriT if HolSmt supports it by
  then) with `mono_native`-style SMT translation done by HolSmt.
- Retire the Z3-TPTP path and its `provers/z3.sh` remnants; Z3
  and cvc5 pins follow the smt worktree matrices (§5).
- Preplay ladder gains HolSmt replay methods (C4) — a suggestion
  can now be `holsmt`-backed when Metis-class methods fail.
- HO goals route to the HO regime when available (C5).

Exit: SMT slices live and contributing unique solutions on the
harness (Sledgehammer evidence: SMT solvers are top contributors
in its schedule); no HolSmt edits made from this worktree.

### Phase 7 — UX and zero-config (M)

- **Async REPL**: `hh` returns after scheduling and streams
  progress lines (`vampire (slice 3): proof found …`); ranked
  final block of `Try this: <tactic>  (12 ms)` suggestions;
  `holyhammer` term-level API unchanged for scripts; a blocking
  `hh_sync` kept for `Holmake`-time use.  `proofManagerLib`
  integration: suggestions apply to the current goal; opt-in
  `hh_auto` hook (§5).
- **Zero-config first run**: no prover found → one actionable
  message naming `tools/download-provers`; learning state and
  base tables auto-created; `hh_info ()` prints registry status
  (found provers, versions, state file, cache) — the
  `supported_provers` analog.
- **Editor modes**: hol-mode (`tools/editor-modes/emacs`) command
  to hammer the current goal and insert the chosen suggestion at
  point (reusing its existing REPL channel); equivalent vim-mode
  mapping.  Both consume a machine-parsable suggestion block
  (stable `<<HH ...>>` markers) so editors don't scrape prose.
- Documentation: a hammer chapter in `Manual/Description`,
  rewritten `src/holyhammer/README`, release-notes entry.

Exit: fresh-machine demo — install provers with one command, `hh`
a stdlib-style goal, click/keystroke-insert the suggestion in
emacs and vim.

### Phase 8 — Tuning, calibration, recent features, signoff (L)

- **Slice-table tuning**: harness grid runs over formats ×
  encodings × fact counts × filters per prover; greedy-set-cover
  construction of per-prover tables and the global rotation
  (the method behind Sledgehammer's tuned tables); MeSh weights
  and MePo thresholds re-tuned the same way.
- **Calibration protocol** (D9): (a) internal anchor — measure
  the ATP-provability ceiling of the harness corpus (union of
  all slices, generous timeouts) and set the reconstruction
  factor from Phase 5 data; (b) cross-system anchor — export the
  shared corpus via the existing TH1/TF1 exporters and run the
  same prover versions Sledgehammer drives on it, giving an
  apples-to-apples ATP ceiling.  The owner sets the numeric gate
  from these two anchors (an owner sign-off on *data*, not an
  open design point).
- **Recent Sledgehammer features** for the checklist:
  `falsify` (schedule designated slices on the negated goal,
  report "goal falsified by these facts", S);
  `abduce` (E-only candidate-assumption extraction from
  saturation output, preplayed, M);
  instantiation inference (Metis-driven `[of …]`-style premise
  instantiation when preplay times out — in HOL4 terms, inferred
  `SPECL` instances attached to suggested premises, M);
  remote SystemOnTPTP client (S, §5).
- Final whole-stdlib evaluation; Appendix A checklist review with
  the owner; record pass/fail against the calibrated gate.

Exit: §1 definition of done, both gates.

---

## 8. Cross-cutting tracks

### 8.1 Testing & CI

- Per-phase `selftest.sml` growth beyond link-checking: pure
  parts (registry parsing, slice construction, MePo/NB/MeSh
  ranking on fixture data, state-file round-trip, TPTP output
  goldens, used-axiom parsers on recorded prover outputs) run
  without binaries; a recorded-output corpus
  (`src/holyhammer/test-data/`) makes parser tests hermetic.
- A CI workflow (mirroring `holsmt-contract.yml` practice)
  installs pinned provers via `tools/download-provers` and runs
  an end-to-end smoke suite (a dozen goals through the full
  pipeline) plus a small harness sample; nightly/weekly job for
  larger harness slices.
- `bin/build -t --seq=tools/sequences/upto-parallel` green per
  phase; `tools/h4pedant` clean.

### 8.2 Documentation & release notes

Per phase: `src/holyhammer/README`, `Manual/Description` chapter
(Phase 7), `release-notes/next-release.md`, and
`.agent-files/reports/PHASE<N>_EXIT.md` closure evidence with
harness numbers (the workflow the smt worktree established).

### 8.3 TacticToe

The `tacticToe.hh_use` integration is kept working at every phase
(its `main_hh_lemmas` hook moves to the new orchestration API in
Phase 1); TacticToe benefits from ensemble selection and the
faster schedule for free.  No TacticToe feature work in scope.

---

## 9. Risks

1. **Poly/ML process management** (Phase 1): killing external
   prover processes reliably (not just SML threads) across
   platforms.  Mitigation: process-group kill via `Unix.execute`
   wrappers, prover-side `--cpu-limit`-class flags retained as
   the second line, watchdog as the third (all three exist in
   embryo today).
2. **Encoding soundness** (Phase 2): promoting dataset exporters
   to proving quality can smuggle in unsound axioms; the k-14
   lambda-lifting capture bug is the precedent.  Mitigation:
   kernel re-checking of every suggestion is the invariant;
   encoding-level review + adversarial tests asserting that
   known-unsound problems do *not* yield reconstructed theorems.
3. **MePo transplant quality** (Phase 3): stature sources differ
   between Isabelle and HOL4; a naive port may underperform.
   Mitigation: harness-driven tuning is a phase deliverable, not
   an afterthought; the ensemble means MePo only has to add
   coverage, not win alone.
4. **HolSmt timing** (Phase 6): C1–C3 may land later than this
   plan reaches Phase 6.  Mitigation: Phase 6 is gated and
   independent — Phases 7–8 do not depend on it (schedule simply
   lacks SMT slices until it lands); the contract is filed with
   the smt project early (at Phase 0 close).
5. **Tuning compute** (Phase 8): grid runs over the stdlib are
   expensive.  Mitigation: result cache (Phase 1) makes re-runs
   incremental; nightly CI amortizes; corpus sampling for inner
   loops with full runs only at phase exits.
6. **Prover output drift**: modern E/Vampire/Zipperposition
   change output formats between versions.  Mitigation: registry
   version probes + recorded-output parser tests per pinned
   version; bumps are deliberate registry edits.

---

## 10. Milestone summary

| Phase | Content                                   | Size |
|-------|-------------------------------------------|------|
| 0     | Harness, prover registry, download, baseline | M |
| 1     | Slice scheduler, parallel exec, cache, params | M |
| 2     | TF0/TF1/TH0/TH1 live, mono pass, HO backends | L |
| 3     | MePo + NB + kNN + MeSh, filter rotation   | M    |
| 4     | Build-time base + per-user learning state | M    |
| 5     | Preplay ladder, prover minimization, tactic provers | M |
| 6     | SMT via HolSmt contract (gated)           | M    |
| 7     | Async UX, zero-config, emacs/vim, docs    | M    |
| 8     | Tuning, calibration, falsify/abduce/inst, signoff | L |

Follow-up (separate plan): TSTP → structured proofs
(`PLAN_structured_proofs_followup.md`).

---

## Appendix A — Feature-parity checklist

Derived from the verified Sledgehammer inventory (§3.2).  Status
values: `planned(Phase)` | `excluded(owner, reason)`.

| Sledgehammer capability | HOL4 counterpart | Status |
|---|---|---|
| Multi-prover local portfolio (E, Vampire, Zipperposition, SMT…) | registry + slices | planned(0,1,2,6) |
| Binaries available without manual setup | `tools/download-provers` | planned(0) — D1: script, not bundling |
| Remote provers (SystemOnTPTP) | curl-based client | planned(8) |
| Time slicing with tuned per-prover tables | `hhSlice`/`hhSchedule` | planned(1,8) |
| Parallel launch, early stop, `max_proofs` | `hhSchedule` | planned(1) |
| Result cache (`cache_dir`) | hash cache | planned(1) |
| FOF/TF0/TF1/TH0/TH1 + type-encoding selection | promoted exporters | planned(2) |
| Monomorphization | `hhTranslate` pass | planned(2) |
| Lambda handling variants | slice parameter | planned(2) |
| DFG/SPASS, CNF-UEQ/Waldmeister formats | — | excluded(owner via D1 core-set; revisit if SPASS added) |
| MePo | `hhMePo` | planned(3) |
| MaSh-class learner (NB + kNN, TF-IDF) | `hhLearn` | planned(3) |
| MeSh ensemble + filter rotation | `hhLearn`/`hhSlice` | planned(3) |
| Persistent learning, background threads | base + delta state | planned(4) |
| Learn from human proofs | `Dep`-based (build-time + load-time) | planned(4) |
| Learn from prover successes (minimized) | learn-on-success | planned(4,5) |
| One-line proof preplay, method bunches, timed `Try this:` | `hhReconstruct` | planned(5) |
| Fact minimization (linear/binary, prover-based) | `hhReconstruct` | planned(5) |
| Tactics as provers (try0 subsumption) | tactic-prover slices | planned(5) |
| SMT integration with unsat cores | HolSmt contract | planned(6, gated) |
| `smt`-replay as reconstruction method | HolSmt C4 | planned(6) |
| Isar proof generation (compression, per-step preplay) | structured scripts | excluded(owner D7 → separate follow-up plan) |
| Instantiation inference | `SPECL`-instance suggestion | planned(8) |
| Abduction (E) | saturation-output candidates | planned(8) |
| Falsification | negated-goal slices | planned(8) |
| Async invocation, streaming progress | async `hh` | planned(7) |
| Panel / click-to-insert | emacs/vim insert-at-point | planned(7) — D8: editor modes, no IDE layer |
| Auto Sledgehammer | opt-in `hh_auto` hook | planned(7) |
| `sledgehammer_params` / `supported_provers` | options record, `hh_info` | planned(1,7) |
| Zero-config first run | discovery + hints | planned(0,7) |
| Mirabelle-class benchmarking | `hhEval` | planned(0) |
| Problem/proof export for debugging (`overlord`, dest dirs) | debug dirs flag | planned(5) |
