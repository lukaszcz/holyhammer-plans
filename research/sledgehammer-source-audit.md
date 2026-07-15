# Sledgehammer (Isabelle/HOL) — Verified Feature Inventory

Produced 2026-07-14 by a source audit of the Isabelle repository
mirror.  This is the evidence base for §3.2 of
`.agent-files/PLAN_sledgehammer_parity.md`.  The exact sources
read are archived at the pinned commit in
`.agent-files/sources/` (mirror commit `f7e02b7e1f31`).

**Sources read (primary):** GitHub mirror
`isabelle-prover/mirror-isabelle`, branch `master`, HEAD commit
dated **2026-07-12** (Sledgehammer directory last touched
2026-07-01), i.e. the development line *after* the Isabelle2025
release (June 2025).  The mirror carries no
`Isabelle2024`/`Isabelle2025` tags reachable via the API, so the
audit read master and notes where features are newer than
Isabelle2024.  Read in full: all 22 files in
`src/HOL/Tools/Sledgehammer/`, plus `src/HOL/Sledgehammer.thy`,
`src/HOL/Tools/ATP/*`, `src/HOL/Tools/SMT/smt_systems.ML`,
`src/HOL/Tools/etc/options`, `src/HOL/Try0_HOL.thy`,
`src/HOL/Tools/Mirabelle/mirabelle_sledgehammer.ML`, and the user
manual source `src/Doc/Sledgehammer/document/root.tex` (the
source of `sledgehammer.pdf`; archived in
`.agent-files/papers/`).  "Manual §N" refers to root.tex
sections, matching the released PDF.

## 1. Architecture: module inventory

Wiring order is defined in `src/HOL/Sledgehammer.thy` (imports
`Try0_HOL`, `Presburger`, `SMT`; declares keywords
`sledgehammer` :: diag, `sledgehammer_params` :: thy_decl).
Modules under `src/HOL/Tools/Sledgehammer/`:

| Module | Role |
|---|---|
| `async_manager_legacy.ML` | Thread manager for background MaSh learner threads ("Proof General legacy") |
| `sledgehammer_util.ML` | Misc utilities |
| `sledgehammer_fact.ML` | Fact extraction from theory/context, blacklisting, statures, induction-rule instantiation, duplicate removal |
| `sledgehammer_proof_methods.ML` | `proof_method` datatype (metis/smt/simp/auto/...), preplay outcomes, one-line proof text rendering |
| `sledgehammer_instantiations.ML` | Inference of variable instantiations via Metis (`fact[of x y]` suggestions; author Lukas Bartl, new in Isabelle2025) |
| `sledgehammer_isar_annotate.ML` | Minimal-complete type annotations for printed Isar terms |
| `sledgehammer_isar_proof.ML` | Isar proof data structure + printing |
| `sledgehammer_isar_preplay.ML` | Preplaying (testing) of Isar proof steps |
| `sledgehammer_isar_compress.ML` | Isar proof compression by merging steps |
| `sledgehammer_isar_minimize.ML` | Per-step dependency minimization, dead-step removal |
| `sledgehammer_isar.ML` | Isar proof reconstruction from ATP proofs (refutation-graph redirection, skolem handling, whole pipeline) |
| `sledgehammer_atp_systems.ML` | ATP configurations, slices, remote (SystemOnTPTP) provers.  Moved from `Tools/ATP/atp_systems.ML` into Sledgehammer/ (present there in Isabelle2024+) |
| `sledgehammer_prover.ML` | Generic prover abstraction: `params`, `prover_problem`, `prover_slice`, `prover_result`, slice timeout computation, method bunches |
| `sledgehammer_prover_atp.ML` | Running ATPs: problem generation, monomorphization, process invocation, output parsing, abduction candidates |
| `sledgehammer_prover_smt.ML` | Running SMT solvers via `SMT_Solver.smt_filter` (unsat-core-based) |
| `sledgehammer_prover_tactic.ML` | Isabelle *proof methods as provers* (metis/auto/simp/fastforce/... via Try0) — newer than Isabelle2024 |
| `sledgehammer_prover_minimize.ML` | Prover registry (`get_prover`, `get_slices`) + linear/binary fact-set minimization |
| `sledgehammer_mepo.ML` | MePo relevance filter |
| `sledgehammer_mash.ML` | MaSh machine learner (NB + kNN in Standard ML), MeSh combination, learning infrastructure |
| `sledgehammer.ML` | Orchestration: schedules, parallel launch, preplay, output |
| `sledgehammer_commands.ML` | Outer syntax, option parsing, defaults, Auto Sledgehammer + jEdit panel (Query_Operation) registration |
| `sledgehammer_tactics.ML` | `sledgehammer_with_metis_tac`, `sledgehammer_as_oracle_tac` (Sledgehammer as a tactic) |

Supporting: `Tools/ATP/atp_problem.ML` (TPTP/DFG abstract syntax
+ printing), `atp_problem_generate.ML` (translation HOL→ATP,
type encodings, lambda handling; 128 KB), `atp_proof.ML`
(TSTP/proof parsing, failure taxonomy),
`atp_proof_reconstruct.ML` (proof termification,
`used_facts_in_atp_proof`, `introduce_spass_skolems`,
`regroup_zipperposition_skolems`, abduction candidate
extraction), `atp_proof_redirect.ML` (refutation→direct proof),
`system_on_tptp.ML`/`.scala` (remote ATP HTTP client).
`Tools/SMT/` contains the full SMT stack (translation, solvers,
and proof replay: `z3_replay*.ML`, `verit_replay*.ML` +
`lethe_proof.ML` for the Alethe format, `cvc5_replay*.ML`).

## 2. Provers supported out of the box

**Local ATPs** (`sledgehammer_atp_systems.ML`, `local_atps`):
agsyHOL, Alt-Ergo (via Why3, TF1), **E** (`eprover-ho`/`eprover`),
iProver (using Vampire as clausifier), LEO-II, Leo-III, Satallax,
**SPASS** (DFG input, Isabelle-specific flags), **Vampire**
(portfolio `--mode portfolio --schedule snake_slh`, except
Windows), **Zipperposition** (full HO, 14 distinct heavily-tuned
slice configurations, several of which chain to E via `--try-e`).

**Remote ATPs** (prefix `remote_`, run through SystemOnTPTP via
an Isabelle/Scala HTTP function; `system_on_tptp.ML`,
`remote_atp`/`remotify_atp`): remote_agsyhol, remote_alt_ergo,
remote_e, remote_iprover, remote_leo2, remote_leo3,
remote_waldmeister (CNF UEQ), remote_zipperposition.  Capped at
1000 s ("give Geoff Sutcliffe's servers a break").
`sledgehammer refresh_tptp` re-queries the system list.  Dummy
provers (`dummy_fof/tfx/thf`) exist for problem-generation
experiments.

**SMT solvers** (`Tools/SMT/smt_systems.ML`): CVC4, **cvc5**
(sledgehammer-default), cvc5_proof (Alethe proofs for the `smt`
method), vampire_smt_dt/nodt (Vampire as SMT backend with
structural induction), **veriT** (sledgehammer-default), **Z3**
(sledgehammer-default).  SMT solvers are always local.

**Tactic provers** (`sledgehammer_prover_tactic.ML`): any Try0
method — `algebra argo auto blast fastforce force linarith meson
metis order presburger satx simp fast` — can be scheduled as a
"prover" with fact slices of sizes 0–64.

**Defaults:** system option `sledgehammer_provers =
"cvc5 verit z3 e spass vampire zipperposition"`
(`Tools/etc/options`); `default_provers_param_value`
(sledgehammer_commands.ML) uses installed defaults among
`default_smt_solvers @ local_atps` **plus all Try0 methods**.
The official Isabelle distribution ships binaries for CVC4, cvc5,
E, SPASS, Vampire, veriT, Z3, Zipperposition (manual §2
Installation).

**Parallelism & slicing:** the core scheduling unit is the
*slice* (`base_slice = slice_size × abduce × falsify × num_facts
× fact_filter`, plus prover-specific extra: `ATP_Slice (format,
type_enc, lam_trans, uncurried_aliases, extra_options)` or
`SMT_Slice options`).  Default `slices = 24 ×
Multithreading.max_threads` (sledgehammer_commands.ML); overall
`timeout = 30 s` (system option `sledgehammer_timeout`).  Each
slice's wall-clock budget is
`slice_size * timeout / ceil(slices/max_threads)`
(`slice_timeout`, sledgehammer_prover.ML).
`default_slice_schedule` (sledgehammer.ML) is an empirically
tuned interleaving: first the whole Try0 schedule (from
`Try0_HOL.thy`: `satx metis / order presburger linarith algebra
argo / simp auto blast fast fastforce force meson`), then `metis
fastforce metis simp auto fastforce metis simp` ("Hammering
without ATPs" evaluation), then a 37-entry ATP/SMT rotation
dominated by cvc5, zipperposition, vampire, with verit, spass, e,
iprover, z3 ("Seventeen evaluation").  Each prover consumes its
own `good_slices` list in order (e.g. E has 20 slices varying
format ∈ {TF0, TX0−, TH0, TH0−} × facts ∈ {16…2048} × lam_trans;
Vampire 19; cvc5/Z3/veriT 6–7 with different command-line option
sets).  When `fact_filter` is unset, each prover's slice list is
*triplicated* with the fact filter rotated mesh→mash→mepo
(`prover_slices_of_schedule`).  Slices run in parallel via
`Par_List.map`, aborting when `max_proofs` (default 4) proofs are
found or the timeout elapses; a hard timeout of 5×timeout guards
each launch.  Result cache: `cache_dir` option memoizes prover
calls by SHA-1 of problem+command (sledgehammer.ML `memoize`).

## 3. Problem encodings

Formats (`ATP_Problem.atp_format`, printed by `atp_problem.ML`;
logic names in `tptp_logic_of_atp_format`,
sledgehammer_prover_atp.ML): CNF, CNF_UEQ, FOF, TFF mono/poly
without FOOL (**TF0/TF1**), TFF with FOOL ite/let (**TX0/TX1**),
THF mono/poly with/without choice and ite/let (**TH0/TH1**), and
SPASS's native **DFG**.

Type encodings (`atp_problem_generate.ML`, `type_enc` datatype =
`Native | Guards | Tags` × polymorphism `{tc_, poly_, ml_poly_,
raw_mono_, mono_}` × level `{All_Types, Undercover(@),
Nonmono(?, ??), Const_Types(args), No_Types(erased)}`): full
grammar parsed by `type_enc_of_string`.  Manual §7.2 documents
the user-facing set with soundness labels: `erased` (unsound),
`poly_guards`/`poly_tags` (sound), `poly_args` (unsound, metis
default), `raw_mono_*`, `mono_guards/tags/args`, `mono_native`,
`mono_native_fool`, `mono_native_higher(_fool)`,
`poly_native(_fool/_higher/_higher_fool)`, plus lightweight `?`,
`??`, `@` variants that soundly erase monotonic types (complete
for metis only under `strict`).  `is_type_enc_sound` marks
`Const_Types`/`No_Types` levels unsound; with unsound encodings,
"dangerous" facts (exhaustion-style equalities over finite types)
are filtered out (`is_dangerous_prop`,
sledgehammer_prover_atp.ML).  Monomorphization: non-polymorphic
encodings run `Monomorph.monomorph` with defaults
`max_mono_iters = 3`, `max_new_mono_instances = 100` (per-prover
overrides; E uses 128, Vampire 256).  SMT always uses
`mono_native`; SMT lambda handling is always lifting (manual
§7.2).

Lambda handling (`lam_trans`, names in atp_problem_generate.ML
lines 209–216, manual §7.2): `lifting` (λ-lifting into
supercombinators), `opaque_lifting`, `combs` (SKIBC Curry
combinators), `opaque_combs`, `combs_and_lifting`,
`combs_or_lifting`, `keep_lams` (native λ for HO provers),
`smart`.  `uncurried_aliases` optionally introduces fresh symbols
for curried applications (used by SPASS slices).  Helper facts
(e.g. combinator definitions, `ext`) are injected per encoding
(`helper_table`).

## 4. Premise selection

Pipeline (`run_sledgehammer` → `nearly_all_facts_of_context` →
`relevant_facts`): `sledgehammer_fact.ML` collects *all* global +
local facts (lazy names; preference order singleton > dotted >
collections), rejecting hidden/concealed names, package
definitions, a `multi_base_blacklist`, `no_atp`-declared facts,
likely tautologies, technical constants
(Nitpick/Quickcheck/ATP internals…), terms of apply-depth > 18,
and facts with top-sort type variables.  Statures = (scope:
Global/Local/Assum/Chained) × (status: General/Induction/Intro/
Inductive/Elim/Simp/Non_Rec_Def/Rec_Def) computed from the
claset/simpset/Spec_Rules (`clasimpset_rule_table_of`).
Induction rules are excluded by default, or instantiated with the
goal (`induction_rules = exclude|instantiate|include`,
`instantiate_inducts`).  The requested fact count is the max over
all scheduled slices ×51/50 slack (sledgehammer.ML
`get_factss`).

**MePo** (`sledgehammer_mepo.ML`; Meng–Paulson): iterative
relevance filter over "pconsts" (constants paired with type
instantiations and order).  Fact weight = rel/(rel+irrel) where
relevant-constant weight ≈ `1 + 2/ln(freq+1)` (rarity bonus),
irrelevant constants get frequency- and order-dependent
penalties, statures get bonuses (intro/elim/simp 0.15, local
0.55, assum 1.05, chained 1.5); threshold starts at 0.45 and
decays geometrically toward 0.85 (`fact_thresholds` default
"0.45 0.85"); each iteration adds accepted facts' constants to
the relevant set and re-scores; special handling for λ
(pseudo-const `Sledgehammer.abs`), theory-name
pseudo-constants, set constants (`Collect`/`member` axiomatized
at position 45), and an `ext` heuristic
(`could_benefit_from_ext`).

**MaSh** (`sledgehammer_mash.ML`): **entirely in Standard ML —
the external Python MaSh is gone** (confirmed: no Python
invocation remains; the only external hooks are the
*experimental* `MaSh_NB_Ext`/`MaSh_kNN_Ext` algorithms calling
hardwired `~/misc/predict/nbayes` binaries, clearly research
leftovers).  System option `MaSh` (default **"sml"** = `nb_knn`):
algorithms `nb` (sparse naive Bayes with TF-IDF feature
weighting; tuned constants τ=0.2, pos_weight=5.0, def_val=−18,
prior 30·ln tfreq), `knn` (k-NN over feature-overlap^6 with
dependency propagation factor 2.7), or their 0.5/0.5 mesh
(`nb_knn`), `none` disables.  Features (`features_of`):
theory-name feature, term/type/class patterns to depth 2/1 with
breadth cap 5, `local` flag, fixed-variable features.
Dependencies: from Isar proof bodies (`thms_in_proof`, capped at
20; degenerate typedef/class/fundef dependency sets discarded) or
from prover-found proofs (`learn_prover`).  State: a DAG
(`access_G`: fact → (proof kind, features, deps)) with visibility
parents; persisted line-based to
**`$ISABELLE_HOME_USER/mash_state`** (format version "MaSh
version 20190121"; the manual §7.3's claim of directory
`$ISABELLE_HOME_USER/mash` is slightly stale).  All access via a
`Synchronized` variable with 0.1 s timed access (never blocks the
UI); learning happens on background threads
(`launch_thread`/Async_Manager_Legacy, 20× timeout slack, 30 s
commit chunks).  On each invocation with `learn=true`, new facts
are learned inline if ≤ 100, else in a background thread; every
successful prover result triggers `mash_learn_proof` (adds an
anonymous node).  Commands: `unlearn`, `learn_isar`,
`learn_prover`, `relearn_isar`, `relearn_prover`
(sledgehammer_commands.ML `hammer_away`; prover learning uses 2 s
prover timeout per goal).

**MeSh**: `mesh_facts` rank-merges normalized score lists; the
query mixes raw MaSh suggestions (weight 0.1), chained facts
(0.9), and the 100 proximate (most recent) facts (0.4)
(`find_mash_suggestions`); the final `relevant_facts` meshes MePo
(0.5) and MaSh (0.5), returning up to three labeled fact lists
("mesh", "mepo", "mash") consumed per-slice via each slice's
`fact_filter`.  `fact_filter = smart` (default): mesh if MaSh is
enabled and trained, else mepo.  Facts per slice: from the
per-prover slice tables — anywhere between 0 and 2048
(E, Vampire), typically 32–1024; tactic provers 0–64; overridable
via `max_facts`.

## 5. Proof reconstruction

- **One-line proofs & preplay** (`sledgehammer.ML`
  `play_one_line_proofs` + `preplay_prover_result`; methods in
  `sledgehammer_proof_methods.ML`): after a prover succeeds,
  Sledgehammer preplays *bunches* of proof methods against the
  goal with the used facts, within `preplay_timeout` (default
  1 s): first bunch = misc methods (simp, auto, blast, linarith,
  meson, metis, fastforce, force, presburger, argo, order), then
  metis variants (full_types / lifting / really-full-type-enc /
  no_types, plus metis+`ext`), then `smt` with all veriT
  strategies (if `smt_proofs`, default true)
  (`bunches_of_proof_methods`, sledgehammer_prover.ML).  The
  fastest `Played` method wins; the message is rendered as a
  clickable `Try this: by (metis …)` line with the measured time.
  ATP result analysis records whether typed helpers or
  λ-definitions were used, to pick metis options
  (`sledgehammer_prover_atp.ML`).
- **try0 subsumption**: `try0 = true` (default) both adds the
  alternative methods to preplay and (newer than Isabelle2024)
  puts the Try0 tactic schedule at the head of the slice
  schedule, so Sledgehammer as a whole subsumes `try0`.
- **Instantiation inference** (`instantiate = smart`,
  Isabelle2025): if preplay fails/times out, Metis is asked to
  *infer variable instantiations*, producing e.g.
  `foo[of x "f ` A"]` fact references that make reconstruction
  faster (`sledgehammer_instantiations.ML`).
- **SMT replay**: suggested `smt` calls replay via the SMT proof
  reconstruction stack — Z3 proof replay (`z3_replay*.ML`),
  veriT/Alethe (`lethe_proof.ML`, `verit_replay*.ML`), cvc5
  Alethe (`cvc5_replay*.ML`, via the `cvc5_proof` solver config).
- **Isar proof generation** (`sledgehammer_isar.ML` +
  `atp_proof_redirect.ML`): ATP TSTP proof → termified steps
  (`atp_proof_reconstruct.ML`) with prover-specific skolemization
  repair (`introduce_spass_skolems`,
  `regroup_zipperposition_skolems`; skolemization/definition
  rules of E, LEO-II, Satallax, SPASS, Vampire, veriT, Z3,
  Zipperposition recognized as "symbol introduction" and rendered
  as `obtain`) → refutation graph → redirected direct proof →
  Isar text with `fix/assume/obtain/show`, per-step method
  candidates (systematic/simp-based/arith/skolem = `moura`
  bunches), per-step **preplay** (lazy, cached), **compression**
  by step merging (`compress`: default factor 10 when
  `isar_proofs` on, ∞ otherwise), **per-step fact minimization**
  and fastest-method selection, canonical relabeling, and type
  annotations (`sledgehammer_isar_annotate.ML`).
  `isar_proofs = smart` (default) emits an Isar proof only when
  no one-line proof preplays successfully.
- **Fact-set minimization** (`sledgehammer_prover_minimize.ML`):
  automatic when `minimize = true` (default); linear algorithm,
  or binary when > 20 facts
  (`sledgehammer_minimize_binary_min_facts`); re-runs the same
  prover slice with shrinking fact sets, adapting the timeout to
  observed runtime + 200 ms slack; minimized sets are fed back to
  MaSh learning.
- **Abduction & falsification** (post-Isabelle2024 features):
  `abduce` (E only: extracts candidate missing assumptions from
  saturation output, ranks and preplays them —
  `atp_abduce_candidates_of_output`, `top_abduce_candidates`);
  `falsify` (runs designated slices with the negated/flipped goal
  to derive `False`, reporting "The goal is falsified by these
  facts: …") (`sledgehammer.ML` `flip_problem`,
  `analyze_prover_result_for_inconsistency`).

## 6. UX

- **Invocation:** `sledgehammer [subcommand] [options]
  (facts_override) [subgoal-num]` with subcommands
  run/supported_provers/refresh_tptp/unlearn/learn_isar/
  learn_prover/relearn_isar/relearn_prover; `sledgehammer_params`
  sets/prints defaults (manual §5.1, sledgehammer_commands.ML).
  Fact override: `(my_facts)` = only these, `(add: …)`,
  `(del: …)`.
- **jEdit panel:** registered as a `Query_Operation` named
  "sledgehammer" (sledgehammer_commands.ML) backing
  `src/Tools/jEdit/src/sledgehammer_dockable.scala` — the panel
  has provers / isar_proofs / try0 controls, streaming output.
- **Auto Sledgehammer:** registered via
  `Try.tool_setup {weight = 40, auto_option =
  auto_sledgehammer}`; system option `auto_sledgehammer` (default
  **false**; `auto_time_limit` = 2.0 s).  In Auto_Try mode:
  single prover (first of `provers`), 1 slice, mepo filter,
  strict encoding, no minimize/abduce/falsify, terse output.
- **Asynchrony/output:** slices run under `Par_List` inside the
  PIDE command transaction; per-prover progress lines ("vampire
  found a proof..."), duplicate-proof suppression
  (`massage_message`), each success printed as
  `PROVER: Try this: <clickable sendback> (12 ms)`; clicking
  inserts the text (Active.sendback markup).  `max_proofs = 4`
  soft-caps displayed proofs.  Outcome codes
  some/unknown/timeout/resources_out/none; `expect` option for
  regression tests.
- **Defaults** (sledgehammer_commands.ML `default_default_params`
  + manual §7): timeout 30 s, preplay_timeout 1 s, slices
  24×cores, minimize on, learn on, try0 on, smt_proofs on,
  isar_proofs smart, compress smart, instantiate smart, abduce
  0/smart, falsify smart-false, max_facts smart, fact_filter
  smart, type_enc smart, lam_trans smart, strict false,
  max_proofs 4, cache_dir "".  Debug facilities: `verbose`,
  `debug`, `overlord` (fixed file locations), `spy` (logs to
  `$ISABELLE_HOME_USER/spy_sledgehammer`), config options
  `sledgehammer_atp_problem_dest_dir` / `_proof_dest_dir`
  (export TPTP problems/proofs).
- **Sledgehammer as tactic:**
  `Sledgehammer_Tactics.sledgehammer_with_metis_tac` /
  `sledgehammer_as_oracle_tac` (sledgehammer_tactics.ML).

## 7. Infrastructure

- **MaSh persistence:** single versioned text file
  `$ISABELLE_HOME_USER/mash_state` (graph nodes: kind, name,
  parents, features, deps; incremental append of dirty facts;
  full rewrite otherwise; concurrent-session safety via mtime
  checks; `FILE_VERSION_TOO_NEW` guard).  Keeps up with theory
  changes structurally: fact identity is a *nickname* (qualified
  name, or name + printed-term hash for local/unnamed facts,
  `nickname_of_thm`), visibility is the theory-graph "parents"
  chain (`attach_parents_to_facts`, `crude_thm_ord`), so
  re-processed theories re-learn only unknown facts;
  unknown-but-proximate facts still get suggested via the MeSh
  proximity channel.
- **Prover-side persistence:** `sledgehammer_persistent_data_dir`
  system option exports `SLH_PERSISTENT_DATA_DIR` to ATP
  processes, keyed by prover-session and TPTP logic (used e.g. by
  E's strategy learning) (sledgehammer_prover_atp.ML).
- **Mirabelle** (`src/HOL/Tools/Mirabelle/`, manual §8):
  `isabelle mirabelle -A "sledgehammer[provers = e, timeout = 30,
  keep_probs = true, exhaustive_preplay = …]" SESSION` runs
  actions on every subgoal of a session (options: stride,
  max_calls, randomize, theory ranges, parallel groups —
  `etc/options` mirabelle_* entries); the sledgehammer action
  logs success rates, lemma counts, Isabelle vs ATP time,
  triviality checks, and can dump TPTP files — the modern
  replacement for "Judgement Day" style evaluations (the tuning
  comments in `sledgehammer_atp_systems.ML` cite runs like
  "solved 998/1500 (66.53 %) using MePo").
- **Spy mode + `expect`** provide developer-facing
  telemetry/regression harness; `dummy_*` provers and the
  `Exporter`/`Translator` modes in `atp_problem_generate.ML`
  support corpus generation.

## Notable deltas vs. older accounts

1. MaSh is pure SML inside the prover process (since ~2014,
   Python removed entirely; current algorithms NB, kNN, NB+kNN
   default).
2. Time slicing is now the *central* scheduling abstraction
   (per-prover empirically tuned slice tables, ~24×cores slices,
   parallel `Par_List`), not one-prover-one-timeout.
3. Isabelle tactics (try0 methods) are first-class "provers" in
   the default schedule (post-2024).
4. FOOL/TX formats, native HO (TH0/TH1) with ite/let/choice, and
   Zipperposition-with-embedded-E portfolios are heavily used in
   default slices.
5. New user-visible features: `falsify` (inconsistency
   detection), `abduce` (missing-assumption guessing, E),
   `instantiate` (of-instantiation inference), `cache_dir`
   (memoized prover calls), `max_proofs`.
6. Default prover set: cvc5, veriT, Z3, E, SPASS, Vampire,
   Zipperposition (CVC4 configured but no longer in defaults).
