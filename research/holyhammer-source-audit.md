# HolyHammer in HOL4 — Factual Inventory

Produced 2026-07-14 by an exhaustive source audit of this branch
(`holyhammer`, HEAD `af5d4a63f`).  This is the evidence base for
§3.1 of `.agent-files/PLAN_sledgehammer_parity.md`.

## 0. Scope note

The live "hammer" pipeline is a **pure Standard ML**
reimplementation.  The old OCaml/C++ engine referenced in
`release-notes/kananaskis-11.release.md:110-119` (needed
ocaml >3.12.1 + g++ C++11, lived in `src/holyhammer/hh/`) is
**gone** — no `hh/` subdirectory exists (confirmed), though stale
ignore lines survive at `tools-poly/rebuild-excludes.txt:18-23`.
The current README describes the SML version.

## 1. Architecture & pipeline

Modules under `src/holyhammer/`:

| File | Role |
|---|---|
| `holyHammer.sml` / `.sig` | Top-level driver: settings, ATP invocation, parallelism, premise selection glue, user entry points |
| `hhTranslate.sml` / `.sig` | HOL→FOL translation (lambda-lifting, apply-encoding, arity equations) |
| `hhTptp.sml` / `.sig` | Standalone TPTP/FOF writer for "essentially first-order" formulas |
| `hhExportLib.sml` / `.sig` | Shared export helpers: naming, type-arg tags, dependency gathering, bushy/chainy dep computation |
| `hhExportFof.sml` / `.sig` | FOF exporter **and the live holyhammer problem writer** (`fof_export_pb`) |
| `hhExportTf0/Tf1/Th0/Th1.sml` | TFF0, TFF1, THF0, THF1 exporters (dataset export only, not wired to the live prover call) |
| `hhExportSexpr.sml` / `.sig` | S-expression theory export (dataset generation) |
| `hhReconstruct.sml` / `.sig` | Parse ATP output, reconstruct + minimize a Metis tactic |
| `selftest.sml` | Trivial link/parse selftest |
| `provers/*.sh` | Shell wrappers invoking each ATP binary |
| `examples/` | `hh_demoScript.sml`, `proof.sml` |

**Live pipeline** (`holyHammer.sml`):

1. Entry `holyhammer tm` / `hh` tactic / `hh_fork goal` →
   `hh_goal` (`holyHammer.sml:197-207`).
2. `hh_goal` checks all terms are boolean (`has_boolty_goal`,
   `:194-199`), builds theorem data via `create_thmdata ()`
   (`:201`), then `main_hh bindir thmdata goal` (`:202`).
3. `main_hh` (`:177-188`): filters ATPs whose binary exists,
   computes `n = max npremises`, then premise selection
   `thmknn_wdep thmdata n (fea_of_goal true goal)` (`:186`).
4. `hh_pb` (`:153-175`): builds conjecture `list_mk_imp goal`,
   exports one problem per ATP (`export_to_atp`, `:132-140` →
   `fof_export_pb`), launches ATPs in parallel (`parallel_call`),
   on success calls `hh_reconstruct lemmas goal` and returns the
   reconstructed tactic.
5. Reconstruction via `hhReconstruct.hh_reconstruct`
   (`hhReconstruct.sml:64-79`).

Export detail: `export_to_atp` (`:132`) truncates premises to
`npremises_of atp`, resolves names→thms via `thml_of_namel`,
writes `<dir>/<atp>_files/atp_in` through `fof_export_pb`
(`hhExportFof.sml:357-358`).

## 2. External ATPs / formats

**Supported provers** — `datatype prover = Eprover | Z3 | Vampire`
(`holyHammer.sml:30`, mirrored in `.sig:5`).  Default active list
`all_atps = ref [Eprover,Z3,Vampire]` (`:44`).

**Invocation** — binaries expected in `src/holyhammer/provers/`
(`bindir`, `:56`).  Each is called through a shell wrapper:
`launch_atp` runs `sh <name>.sh <timeout> <fofdir>` in `bindir`
(`:109-113`).  Scripts:

- `provers/eprover.sh` — `./eprover -s --cpu-limit=$1
  --auto-schedule --tptp3-in -R --print-statistics -p
  --tstp-format`, wrapped in `timeout $1`; greps `SZS status` and
  `file(...)` axiom names.
- `provers/z3.sh` — `./z3 -tptp DISPLAY_UNSAT_CORE=true
  ELIM_QUANTIFIERS=true PULL_NESTED_QUANTIFIERS=true -T:$1`.
  **Z3 is driven in TPTP mode, not SMT-LIB**; unsat core parsed
  from `core(...)`.
- `provers/vampire.sh` — `./vampire --time_limit $1 --proof tptp
  --output_axiom_names on`.

Binaries themselves are git-ignored (`provers/.gitignore` lists
`eprover`, `vampire`, `z3`, plus `*_files/`).

**Parallelism / timeouts** — `parallel_call` (`:84-101`) forks one
POSIX thread per ATP (`Thread.fork` with `InterruptAsynch` +
broadcast interrupt, `:81-82`), busy-polls every 0.01 s, and kills
all threads (`interruptkill`, defined `smlTimeout.sml:21`) as soon
as one sets `lemmas_glob` or the wall-clock exceeds `t`.  Global
timeout `timeout_glob = ref 10` seconds (`:22`), settable via
`set_timeout` (`:23`); ATP-side timeout is `t1 = !timeout_glob`,
watchdog `t2 = t1 + 2.0` (`:158-161`).  So **multiple provers run
concurrently, first success wins**.

**Formats emitted:**

- **Live path: FOF only** (`fof_export_pb`).  Z3 is used in
  TPTP-FOF mode, so **no SMT-LIB is ever emitted** by the live
  pipeline.
- **Dataset export (not wired to live proving): FOF, TF0, TF1,
  TH0, TH1, and S-expression.**  Entry points
  `*_export_bushy` / `*_export_chainy` documented in
  `README_EXPORT`.  Confirmed by the k13 release note
  (`release-notes/kananaskis-13.release.md:222`): "exports HOL4
  formulas to TFF0, TFF1, THF0, THF1."  TH1 uses native
  `>`/`@`/`$o` HOL types (`hhExportTh1.sml:35-47`); TF0 uses
  mono/poly `u/d/du` sorts (`hhExportTf0.sml:29`).

Premise counts per ATP: Eprover 128, Z3 32, Vampire 96; or 100000
when premise selection is off (`npremises_of`,
`holyHammer.sml:36-41`).

## 3. Premise selection

**Algorithm: k-nearest-neighbors with TF-IDF weighting only.**
Naive Bayes / MePo are **not present** in the live SML code (the
k11 note mentioning "KNN or Mepo" describes the removed OCaml
engine).  Lives in `src/AI/machine_learning/`:

- **Features** — `mlFeature.sml`: `sfea_of_term` collects subterms
  (`subfea_of`), constants, variables, types (`:89-92`); goals
  split into hypothesis (`.h`) vs conclusion (`.w`) features
  (`sfea_of_goal`, `:94-101`); hashed to ints via `hash_string`
  (`fea_of_term`/`fea_of_goal`, `:107-114`).  Term-size cutoff
  2000 falls back to constants-only (`:90`).  Caching in
  `goalsubfea_cache`/`goalcfea_cache` (`:116-132`).
- **Weighting** — TF-IDF with a **6th-power** distance kernel:
  `Math.pow (ln n − ln freq, 6.0)` (`weight_tfidf`,
  `mlFeature.sml:145`; also `learn_tfidf_symfreq_nofilter`,
  `:162-169`).
- **kNN** — `mlNearestNeighbor.sml`: `knn_dist` sums TF-IDF
  weights over shared features (`:25-32`), `thmknn` sorts
  (`:58-59`).
- **Dependency expansion** — `thmknn_wdep` (`:74-75`) augments
  each predicted premise with its own dependencies via
  `add_thmdep`/`validdep_of_thmid` (`:65-72`).

**Theorem database** — `mlThmData.sml`: `create_thmdata ()`
(`:149-166`) walks `ancestry` + current theory + PolyML namespace
theorems (`add_namespacethm`, `:133-136`), builds
`(symweight, (thmid,fea) list)`.  **Cached in-process** via
`create_thmdata_cache` keyed on theory list (`:140-157`); it
prints "Loading N theorems".  Namespace theorems tagged
`namespace_tag` (`:24`).

**Dependencies (Dep* structures)** — kernel-level tracking in
`src/prekernel/Dep.sml` (header: "Dependency tracking between
theorems for holyhammer", `Dep.sml:1-8`).  `depid = string*int`,
`DEP_SAVED/DEP_UNSAVED` (`:21-26`).  `mlThmData.intactdep_of_thm`
(`:90-96`) resolves a theorem's dep-ids to live theorem names and
reports whether **all** deps are still intact (used for
evaluation & bushy/chainy export).

**Persistence** — **No cross-session learning persistence in the
live hammer.**  Feature data and TF-IDF weights are rebuilt each
session and cached only in-memory.  Persistent data belongs to
TacticToe's `mlTacticData`, not to the hammer.  (Dataset exporters
do write `.dep`/`.ax` files, but those are offline artifacts.)

## 4. Proof reconstruction

`hhReconstruct.sml`:

- **Output parsing** — `get_lemmas (status,out)` (`:50-53`):
  success only when the status file reads exactly `"Theorem"`;
  `read_lemmas` filters lines beginning `thm.` and strips the
  escape prefix (`:34-48`).
- **Reconstruction is Metis-only.**  `hh_reconstruct` (`:64-79`)
  builds a `metisTools.METIS_TAC [...]` string via
  `mk_metis_call` (`mlThmData.sml:60-62`), which resolves each
  premise to `DB.fetch`/namespace form.
- **Minimization of the premise list** — yes:
  `psMinimize.minimize_stac t1 stac g []`
  (`hhReconstruct.sml:73`; impl
  `src/AI/proof_search/psMinimize.sml:199-204`, greedy drop of
  theorem-list arguments via `mini_stac_aux`, `:150-160`).
  Default `minimization_timeout = 1.0`,
  `reconstruction_timeout = 1.0` (`hhReconstruct.sml:22-23`).
- **Verification** — the minimized tactic is compiled with
  `tactic_of_sml` and re-run under `timeout_tactic`; if it fails
  within the timeout, raises `"reconstruction failed"`
  (`:76-78`).
- **When Metis fails** — `hh_reconstruct` raises; `hh_pb`
  propagates the `HOL_ERR`.  There is **no fallback prover** and
  no alternative to Metis.  If `reconstruct_flag` is off, it just
  prints the metis call and raises (`:65-67`).
- **HO features / lambda-lifting / type encoding** — handled
  entirely in `hhTranslate.sml`, not reconstruction:
  - Lambda-lifting without full defunctionalization:
    `LIFT_CONV`/`RPT_LIFT_CONV` introduce fresh `F<i>` symbols
    for predicate/λ subterms (`:129-167`); lifted equations
    become **local hypotheses** in `translate_nocache`
    (`:250-261`) — the soundness fix noted in
    `release-notes/kananaskis-14.release.md:182-187`
    (type-variable capture from globally-printed lifting defs).
  - `app`-encoding for over-applied / bound-variable heads:
    `APP_CONV_ONCE`, `APP_CONV_BV_REC`, `APP_CONV_MAX_REC`
    (`:173-236`) insert an explicit `app` combinator; arity
    equations `mk_arity_eq` relate different arities
    (`:276-284`).
  - Type encoding in FOF: every term wrapped `s(<type>, …)`,
    predicates wrapped `p(...)`, with type-argument tags and
    bool-extensionality/quantifier/logic axioms emitted as a
    preamble (`hhExportFof.sml:68-200`; `fof_thmdef_extra`,
    `:192-200`).  Flags `type_flag`, `p_flag`, `name_flag`
    (`hhExportFof.sml:15-17`).
  - β-reduction / λ-in-equalities pre-pass: `ELIM_LAMBDA_EQ`,
    `PREP_CONV` (`hhTranslate.sml:26-40`).  Translation results
    cached in `translate_cache_glob` (`:263-267`).

## 5. User experience

- **What the user types** — `holyhammer ``term``` returns a `thm`
  (`holyHammer.sml:207`); `hh` is a `tactic` (`:206`);
  `hh_fork goal` runs asynchronously in a thread (`:205`).
  README usage: `load "holyHammer"; open holyHammer;
  hh ([], ``1+1=2``);`.
- **Proof-manager integration** — none beyond being a `tactic`;
  `hh` can be used with `e`/`TAC_PROOF`.  Examples in
  `examples/proof.sml` and `examples/hh_demoScript.sml` show
  `TAC_PROOF(([],tm), hh)` and inline `holyhammer` calls.
- **Asynchronous operation** — `hh_fork` forks a POSIX thread
  (`:205`); internally ATPs already run in parallel threads
  (`parallel_call`, `:84`).
- **Feedback messages** — prints "Loading N theorems"
  (`mlThmData.sml:163`), per-ATP "no binary for …" (`:147`),
  "proof found by …" + the metis call + "minimized proof:"
  (`:120-122,170-173`); on failure raises "ATPs could not find a
  proof" / "no ATP binary: see src/holyhammer/README"
  (`:165,182`).  Commit `a2fe1bac8` "reveal lemmas produced by
  holyhammer to the user" and `lemmas_glob` (`.sig:12`) expose
  the used lemma list.
- **Timeouts** — `set_timeout n` (seconds), default 10
  (`:22-23`).
- **Caching** — translation cache, feature caches, thmdata cache
  (all in-memory, per session).
- **TacticToe relationship** — optional, off by default.
  `tacticToe.hh_use : bool ref` (default `false`,
  `tacticToe.sml:84`), `hh_time` default 30 (`:85`).  `import_hh`
  lazily `load`s holyHammer only if Metis is available and wires
  `main_hh_lemmas` (`:89-99`); TacticToe then substitutes
  hammer-found lemmas for the `metis` tactic argument during
  search (`:140-166`).  Evaluation harness:
  `tttEval.sml:241-269` (`hh_call`, `hh_flag`, `hh_glob`,
  `hh_timeout`).  Signatures: `tacticToe.sig:8-12`,
  `tttEval.sig:12-16`.
- **Evaluation mode** — `hh_pb_eval_thy`/`hh_pb_eval_thm`
  re-prove theorems from their intact dependencies with premise
  selection disabled, logging to `src/holyhammer/eval/<thy>`
  (`holyHammer.sml:63-72, 214-238`).

## 6. Build / setup requirements

- **Does not work out of the box.**  At least one prover binary
  must be installed; otherwise `main_hh` raises "no ATP binary:
  see src/holyhammer/README" (`:182`).
- **No env var** — there is **no `HOLYHAMMER_DIR`** and no
  `getEnv` anywhere in `src/holyhammer/*.sml` (grep confirmed
  empty).  Directories are hard-wired:
  `hhdir = HOLDIR/src/holyhammer`, `bindir = hhdir/provers`
  (`:55-56`); `hhExportLib.hh_dir` likewise
  (`hhExportLib.sml:20`).
- **README install steps** (`src/holyhammer/README:12-27`):
  download Eprover 2.0, Z3 **4.0 only**, Vampire 4.2.2;
  copy/link binaries into `src/holyhammer/provers/` renamed to
  `eprover`, `z3`, `vampire`; `chmod +x`.  `exists_atp` just
  checks for the file (`:142-143`).
- Build wiring: `tools/sequences/core-theories:10` builds
  `src/holyhammer` under `[poly]` only.  `Holmakefile` has **no
  `INCLUDES`** — it only builds `selftest.exe`.  Dependencies
  (from `.hol/make-deps`): `Abbrev, DB, HolKernel, aiLib,
  mlThmData, hhTranslate, hhExportLib`, etc.
- README contact: `email@thibaultgauthier.fr` (`README:31`).

## 7. Known-broken / bit-rotted / TODO / selftests

- **Selftest is trivial** (`selftest.sml`): just
  `local open … in end` — it only checks the modules **link and
  parse**; it does **not** run any prover, translation, or
  reconstruction.  There is no functional test of the hammer
  (naturally, since prover binaries aren't shipped).
- **TODO/WIP markers:**
  - `hhExportFof.sml:378` — `fof_export_goal` "This function is
    a work-in-progress."
  - `hhExportFof.sml:513` — "todo remove fof logroot and wot"
    (inside a large commented-out dataset-conversion block,
    `:443-574`).
  - `holyHammer.sml:223-224` — broken-dependency theorems are
    "(not tested)" in evaluation.
- **Dead/commented code:** combinator axioms disabled —
  `combin_axioml = []` with the real definitions commented out
  (`hhExportLib.sml:224-250`); `hh_eval` fully commented out
  (`holyHammer.sml:244-254`, and its `.sig:27`);
  `mk_combin_thm` block commented (`hhExportLib.sml:224-240`).
  Commit `b7fca5c48` "removing dependency of holyhammer on
  combin as it breaks the parser" explains the combinator
  disablement.
- **Stale references:** `tools-poly/rebuild-excludes.txt:18-23`
  still lists `src/holyhammer/hh/*.cmi|cmx|o` for the removed
  OCaml engine.
- **MePo / naive-Bayes predictors advertised in k11 release notes
  are absent** from the current code — only kNN survives.
- **Soundness bug** (now fixed) documented at
  `release-notes/kananaskis-14.release.md:182-187` —
  lambda-lifting definitions capturing type variables.
- Minor: `hhTptp.sml:32` contains a double `raise raise` typo
  (harmless — `raise ERR ...` still raises).

## 8. Recent git activity (`git log --oneline -- src/holyhammer`)

Most recent commits are **mechanical/style**, not feature work:

- `e0dfa1497` Replace `store_thm` with `Theorem` syntax (#1681)
- `db948a8ae` Use `Theory` syntax in src (#1585)
- `d3550b863` make all sml files parse
- `3fadbb901` style `=  ` → `= ` (#1448)
- `1afcdab72` Cleanup and reinstate more selftests

The last substantive holyhammer work is older: `a2fe1bac8`
"reveal lemmas produced by holyhammer to the user", `3952314ab`
"holyHammer integrated with TacticToe (first experiment)",
`5ad6d1bfd`/`3d90d00e9` TacticToe↔ATP export work, and the TF/TH
exporter series.  **No new prover integrations or SMT-LIB work in
recent history.**

## Parity-relevant gaps vs. Isabelle Sledgehammer (observations)

- Only 3 provers, all invoked as fixed shell scripts with
  hard-coded flags; no CVC/SPASS/Zipperposition, **no SMT-LIB**
  (Z3 used via TPTP), no prover portfolio config file.
- Single premise-selection method (kNN/TF-IDF); no
  MePo/MeSh/Bayes ensemble; no persisted learning across
  sessions.
- Reconstruction is Metis-only with greedy list minimization; no
  structured Isar/`smt`/`blast`/`meson` fallback ladder, no proof
  replay from the ATP proof object.
- No env-var/config discovery; hard-wired `provers/` directory;
  no out-of-the-box bundled binaries.
- Rich multi-format exporters (FOF/TF0/TF1/TH0/TH1/sexpr) exist
  but are **dataset-only** and not selectable at proving time —
  the live path is FOF-only.
