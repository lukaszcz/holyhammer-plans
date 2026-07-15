# Plan: Phase 0 — harness, prover registry, download script, baseline

Status: owner decisions recorded 2026-07-15; ready to implement.
Owner: Łukasz.  Branch: `holyhammer`.  Parent plan:
`.agent-files/PLAN_sledgehammer_parity.md` (§7 Phase 0); this plan
makes that phase directly implementable.  All paths relative to the
repo root; sources live in `src/holyhammer/`.

Evidence base (all claims below are verified against these):

- `.agent-files/research/holyhammer-source-audit.md` — current code.
- `.agent-files/research/sledgehammer-source-audit.md` +
  `.agent-files/sources/sledgehammer_atp_systems.ML` — the registry
  and harness reference design.
- `.agent-files/research/prover-versions-and-binaries.md` —
  2026-07-15 verified prover versions, binary channels, checksums,
  invocation drift (every flag empirically run on this machine).
- `.agent-files/research/verit-spass-iprover-install.md` — optional
  provers (veriT/SPASS/iProver) availability, written this session.

---

## 1. Owner decisions (record, 2026-07-15)

- **P0-1 — Harness architecture: per-theory workers.**  A driver
  spawns one `buildheap` process per theory (the
  `smlExecScripts`/`tttEval.run_evalscript_thyl` pattern), N in
  parallel via `smlParallel.parapp_queue`.  Per-goal journal gives
  resume; no savestate infrastructure.
- **P0-2 — Journal format: JSON Lines.**  One JSON object per
  (goal × condition), appended per theory.  A JSON *printer* is
  added to `src/portableML/json` (the library currently only
  parses).
- **P0-3 — Prover identity: string-keyed registry, clean break.**
  `datatype prover = Eprover | Z3 | Vampire` is deleted from
  `holyHammer.sig`; provers are registry names (`"e"`,
  `"vampire"`, `"zipperposition"`, `"z3"`).  Release-notes entry
  documents the break.  Rationale: a declarative registry moves all
  behavior into config records, so nothing may case-split on
  identity; a closed datatype cannot express generated (remote)
  provers and forces a parallel string mapping for config files.
- **P0-4 — Corpus: all `src/` theories.**  The standing evaluation
  corpus is every theory a full build produces under `src/`
  (no `examples/`), enumerated programmatically per run and
  recorded (theory list, per-theory theorem counts, `Dep`-stamps)
  in the run header.
- **P0-5 — CI: hermetic selftests + a dedicated smoke job.**
  Registry/parser selftests on recorded prover outputs run in the
  normal build (no binaries needed); a separate workflow installs
  pinned provers via `tools/download-provers` and runs an
  end-to-end smoke suite.
- **P0-6 — Binaries: upstream-first.**  Vampire 5.0.1 from its
  GitHub release (upstream's declared supported CLI); E 3.2.5-ho
  and Zipperposition 2.1 from the Isabelle component server (no
  upstream binaries exist for either).  All artifacts pinned by
  SHA-256.  Owner directive executed this session: all binaries
  are already fetched, checksum-verified, installed to
  `~/.local/bin` (symlinks into the canonical store
  `~/.hol4/hammer/provers/<name>-<version>/`) and smoke-tested on
  this machine (arm64 Linux).  veriT/SPASS/iProver additionally
  installed/investigated per the owner's follow-up (see
  `verit-spass-iprover-install.md`); they are *optional* registry
  candidates per D1 and not part of the Phase 0 portfolio.

---

## 2. Verified ground facts this plan builds on

Prover pins (owner criterion: current announced stable release
passing the smoke suite; all verified by execution 2026-07-15):

| prover | pin | source artifact | sha256 |
|---|---|---|---|
| E | 3.2.5-ho ("Puttabong Moondrop") | `isabelle.in.tum.de/components/e-3.2.tar.gz` | `adc35617f10c74ab8d3d13aacac57a68b9ce2c61b6da9ced5e2e370469b77305` |
| Vampire | 5.0.1 | `github.com/vprover/vampire/releases/download/v5.0.1/vampire-<OS>-<ARCH>.zip` | per-platform, recorded in research report (Linux-ARM64 `2fc419d3…`, Linux-X64 `6ff2f42e…`, macOS-X64 `e252f1bf…`, macOS-ARM64 `8c92e649…`) |
| Zipperposition | 2.1 (component rev 2) | `isabelle.in.tum.de/components/zipperposition-2.1-2.tar.gz` | `98adec94cf87507b6762eca7d9618fcee7d94496c09368c146001c59174874b8` |

Notes: E has no upstream binaries anywhere (GitHub releases page
empty; newer tags E-3.3.x/3.5.1 are unannounced CASC-2026
snapshots, not releases).  The Isabelle components carry all four
target platforms (`{x86_64,arm64}-{linux,darwin}`) plus cygwin.
Zipperposition bundles `libgmp.so.10` per platform dir; needs an
`LD_LIBRARY_PATH` wrapper only when the system lacks libgmp
(this machine has it).  Licenses: E GPL-2 (fetch-on-demand, we
never redistribute), Vampire BSD-3, Zipperposition BSD-2.

Working modern invocations (run on this machine; these become the
registry command builders):

- E: `eprover --auto-schedule --tstp-in --tstp-out -s
  --cpu-limit=<t> --proof-object=1 <file>` → `# SZS status
  Theorem`, proof block `# SZS output start CNFRefutation` with
  `file('<path>', <name>)` provenance.  Caveat: `--auto-schedule`
  prints `#` scheduler chatter even under `-s`; parsers must skip
  `#`-comment lines.
- Vampire: `vampire --mode portfolio --schedule casc
  --input_syntax tptp --proof tptp --output_axiom_names on -t <t>
  --input_file <file>` → `% SZS status Theorem for <name>`, TSTP
  proof with `file(...)` provenance.  Drift: `--schedule
  snake_slh` (Sledgehammer's) exists only in Vampire's special
  4.8-HO build; mainline 4.9+ supports `casc`/`casc_sat`.
- Zipperposition: `zipperposition --input tptp --output tptp
  --timeout <t> <file>` → `% SZS status Theorem for '<file>'`,
  refutation preserves input axiom names; timeout surfaces as
  `SZS status ResourceOut`.

Existing assets reused (audited): `fof_export_pb` axiom naming
(`escape("thm." ^ name)`, conjecture named `conjecture`),
`intactdep_of_thm` (bushy deps), `hhExportLib.chainy_dep` /
`sorted_ancestry`, `thmknn_wdep` selection, `hh_reconstruct`
(metis + `psMinimize`), `smlParallel.parapp_queue`,
`smlExecScripts.exec_script` (buildheap runner),
`Unix.execute` precedent (`ProofTraceParser.sml:6`),
`src/portableML/json` (parser/decoder, **no printer**),
`$HOLDIR/sigobj/SRCFILES` (theory→source-path provenance for
corpus enumeration).

---

## 3. Module designs

### 3.1 `JSONPrinter` in `src/portableML/json` (new)

Port SML/NJ's JSON printer module (same upstream library this
directory is ported from; keep its copyright header style):
`JSONPrinter.print : TextIO.outstream * JSON.value -> unit` and
`printFmt` (pretty variant), plus `valueToString`.  Correct string
escaping (`\" \\ \b \f \n \r \t`, `\uXXXX` for other control
chars; UTF-8 passthrough), `INT` via `IntInf.toString`, `FLOAT`
in a JSON-valid form (no `~`; error on NaN/Inf — the harness
never emits them).  Selftest: encode→`JSONParser.parse` round-trip
on nested fixtures, plus golden strings.  This is the principled
home (reusable; `Holmake --json` currently hand-rolls its JSON).

### 3.2 `hhConfig` (new: `hhConfig.sml/.sig`)

Configuration & discovery, implementing parity-plan §5 exactly:

- State dir: `$HOL4_HAMMER_DIR` else `$HOME/.hol4/hammer/`;
  `state_dir : unit -> string` creates it on demand.
- Config files: `$HOME/.hol4/hammer/config`, then
  `$HOLDIR/etc/hammer-config`; syntax `key = value`, `#`
  comments; per-key first-hit-wins (user file overrides system
  file).
- Every key also readable from env `HOL4_HAMMER_<KEY>` (key
  uppercased, `.`→`_`).  Precedence per D1: config file > env >
  built-in default.
- API: `get : string -> string option`, `get_int`, `get_bool`,
  `get_path`; `dump : unit -> (string * string) list` (provenance
  of each effective value, for `hh_info` in Phase 7).
- Executable discovery for a prover `p` with candidate names
  `ns` (order per D1): (1) config key `prover.<p>.executable`;
  (2) env `HOL4_<P>_EXECUTABLE` (`HOL4_EPROVER_EXECUTABLE`,
  `HOL4_VAMPIRE_EXECUTABLE`, `HOL4_ZIPPERPOSITION_EXECUTABLE`,
  `HOL4_Z3_EXECUTABLE` — the Z3/CVC names are exactly HolSmt's,
  which *is* coordination contract C3); (3) each of `ns` on
  `$PATH`; (4) install dirs
  `$HOLDIR/src/holyhammer/provers/<p>-*/<platform>/` then
  `$HOME/.hol4/hammer/provers/<p>-*/<platform>/` (newest version
  first; `<platform>` = `uname`-derived, matching the component
  layout).  Selftests: precedence and parsing with temp
  HOME/HOLDIR fixtures; no network, no binaries.

### 3.3 `hhProver` (new: `hhProver.sml/.sig`) — registry + runner

Modelled on `sledgehammer_atp_systems.ML`'s `atp_config`, adapted
to HOL4 and D1:

```
datatype szs =
    SzsTheorem | SzsCounterSat | SzsSatisfiable | SzsGaveUp
  | SzsTimeout | SzsResourceOut | SzsInappropriate
  | SzsUnknown of string        (* status line seen, unmapped   *)
  | RunFailure of string        (* no status: crash, bad exec … *)

type run_request =
  {timeout : int, problem : string, extra : string list,
   debug_dir : string option}

type run_result =
  {szs : szs, used_axioms : string list option,
   time : real, version : string option, output_file : string}

type prover_config =
  {name : string,               (* registry key, e.g. "e"      *)
   exec_names : string list,    (* PATH candidates, priority-  *)
                                (* ordered, e.g. ["eprover-ho",*)
                                (* "eprover"]                  *)
   env_var : string,            (* HOL4_<P>_EXECUTABLE         *)
   version_args : string list,  (* ["--version"]               *)
   parse_version : string -> string option,
   tested_versions : string list, (* prefix match; warn else   *)
   formats : string list,       (* Phase 0: ["fof"]            *)
   mk_command : string -> run_request -> string * string list,
                                (* exec path → argv            *)
   parse_output : string list -> szs * string list option,
                                (* stdout lines → status +     *)
                                (* used axioms                 *)
   default_nfacts : int,
   slices : unit -> slice list, (* single legacy-equivalent    *)
                                (* entry now; hhSlice consumes *)
                                (* and extends in Phase 1      *)
   legacy : bool}               (* z3-tptp: excluded from      *)
                                (* defaults, kept callable     *)
```

- Registry: `val all : unit -> prover_config list`,
  `lookup : string -> prover_config option`,
  `register : prover_config -> unit` (error on duplicate name),
  `default_provers : unit -> string list` (found, non-legacy).
  Built-in entries: `e`, `vampire`, `zipperposition` (modern
  invocations of §2), `z3` (legacy TPTP entry reproducing
  `provers/z3.sh` flags, `legacy = true`), plus
  `e-legacy`/`vampire-legacy` entries reproducing the old shell
  scripts' flags for baseline Run A (§5; deleted in Phase 1).
- Discovery/probing: `find_exec : prover_config -> string option`
  (via `hhConfig`); `probe : prover_config -> {path : string,
  version : string option, tested : bool} option` runs
  `version_args`, warns once per session on untested versions
  (still usable; the harness records the exact string).  When no
  prover is found, the caller's error names
  `tools/download-provers` (parity Phase 0 requirement).
- Runner: `run : prover_config -> run_request -> run_result`.
  Implementation: `Unix.execute (path, argv)` (in-tree precedent;
  holyhammer is poly-only so the `Unix` structure is available),
  stdout read incrementally; a watchdog (via `Timer` polling, in
  the style of `smlTimeout`) kills the process with
  `Unix.kill … sigKILL` at `timeout + 2s` slack; prover-native
  limits (`--cpu-limit`, `-t`, `--timeout`) remain the first
  line.  Full stdout is saved to `debug_dir` when set (the
  overlord-style debug hook Phase 5 formalizes).  No shell, no
  `timeout(1)` dependency, no grep/sed: all parsing in SML.
  Process-*group* kill is deliberately Phase 1 (`hhSchedule`);
  the runner's interface must not assume single-process saves.
- Output parsers (per §2's verified formats): shared helpers
  `szs_of_line` (maps the SZS word set of
  `sledgehammer_atp_systems.ML:known_szs_failures`) and
  `axioms_from_tstp` (collect `file('…', <name>)` names from
  proof lines; unescape, strip the `thm.` prefix — the exact
  inverse of `fof_export_pb` naming, replacing
  `hhReconstruct.read_lemmas`' file-based protocol).  Per-prover
  quirks: E `#`-chatter skipping; Vampire `% SZS status X for
  <n>`; Zipperposition quoted filename + `ResourceOut`≈timeout.
- Selftests: hermetic parser tests over
  `src/holyhammer/test-data/` — raw stdout recordings captured
  from the pinned binaries (success, timeout, gave-up,
  counter-satisfiable, chatter; one file per case per prover),
  version-string parsing, command-builder golden argv lists.

### 3.4 `holyHammer` rewiring (edit `holyHammer.sml/.sig`)

- `launch_atp`/`exists_atp`/`npremises_of`/`name_of` and the
  `datatype prover` are replaced by registry calls; premise
  counts come from `default_nfacts`.
- `all_atps : string list ref` (validated against the registry on
  use; unknown name → error listing known provers).
- `parallel_call` race semantics kept as-is for the interactive
  path (its generalization is Phase 1's `hhSchedule`); the racing
  thread bodies now call `hhProver.run` and reconstruct from
  `used_axioms` — `hhReconstruct.get_lemmas`' status/out file
  reading is deleted with the scripts.
- `hh`, `holyhammer`, `hh_fork`, `main_hh_lemmas` keep their
  signatures — the TacticToe hook (`tacticToe.import_hh` →
  `main_hh_lemmas`) must keep working unchanged (§8.3 of the
  parity plan).
- `provers/*.sh` deleted; `provers/README`+`.gitignore` updated
  (version-dir layout).  `src/holyhammer/README` rewritten:
  install = `tools/download-provers` or any binary on PATH;
  tested pins listed.
- Timeout default stays 10 s in Phase 0 (the 30 s default lands
  with the Phase 1 options record, per parity §5 — changing it
  here would confound baseline B vs the Phase 1 exit
  measurement).

### 3.5 `hhEval` (new: `hhEval.sml/.sig`) — the harness

The Mirabelle analog, replacing `hh_pb_eval_*` (which is deleted).

**Concepts.**

```
datatype regime = Bushy | Chainy
  (* Bushy: premises = intactdep_of_thm (skip broken deps,     *)
  (*   recorded as such).  Chainy: pool = theorems proved      *)
  (*   before the goal (hhExportLib.chainy_dep order), premise *)
  (*   selection over the pool.                                *)
datatype selector = Deps | Knn of int
type condition =
  {cond_id : string, regime : regime, selector : selector,
   prover : string,             (* registry name               *)
   timeout : int, reconstruct : bool}
```

A run = experiment name × theory list × condition list.  The unit
of work is (theorem × condition); conditions are run cell-by-cell
(sequentially inside a worker) — portfolio/union numbers are
computed by the report from per-prover cells, which subsumes the
interactive first-success race and is strictly more informative.

**Corpus** (P0-4): `stdlib_theories : unit -> string list` — parse
`$HOLDIR/sigobj/SRCFILES`, keep entries matching
`…/src/**/<thy>Theory`, return theory names.  Workers `load`
`<thy>Theory` by name.  Coverage check (part of T4): compare
against a filesystem scan for `*Theory.dat` under `src/` —
`SRCFILES` only lists sigobj-installed theories, so any
`NO_SIGOBJ` directory would silently drop out; a discrepancy is
either added explicitly or recorded as an exclusion in the run
header, never silent.  The run header records the resolved list,
per-theory theorem counts, and each theory's `Dep`-stamp.
`--sample n` (one-in-n goals, deterministic by goal hash) for
cheap iteration; full runs at phase exits.

**Driver / workers** (P0-1): `run_eval : {expname : string,
ncore : int, thyl : string list, conditions : condition list}
-> unit`.  The driver writes one generated script per theory
(`write_evalscript` pattern: `load "<thy>Theory"; load "hhEval";`
+ reflected settings + `hhEval.eval_thy <expdir> <thy>`), then
`parapp_queue ncore` over `smlExecScripts.exec_script`-style
buildheap invocations (worker stdout to `<expdir>/out/`).  Worker
memory/heap flags via `buildheap_options`.  Prover parallelism
inside a cell is 1 (one external process at a time per worker) —
total load = `ncore` provers, predictable.

**Journal** (P0-2): `<expdir>/journal/<thy>.jsonl`, one object per
cell, written via `JSONPrinter` and flushed per line.  Schema
(field: type — all times in seconds):

```
run: string            expname
thy: string            theory
thm: string            theorem name
goal_id: string        "<thy>.<thm>"
cond: string           condition id
regime: "bushy"|"chainy"
selector: "deps"|"knn<k>"
prover: string         registry name
prover_version: string|null
nfacts: int            premises exported
timeout: int
szs: string            "Theorem", "Timeout", …, "BrokenDeps"
t_prover: real
axioms_used: [string]|null
recon_ok: bool|null    null when reconstruct=false or no proof
recon_method: string|null   "metis" in Phase 0
t_recon: real|null
stac: string|null      minimized tactic string
error: string|null
```

Run header `<expdir>/run.json`: expname, date, host, HOL commit,
prover paths+versions (+sha256 of each binary), corpus list with
theorem counts and `Dep`-stamps, condition list, sample factor.

**Resume**: on start, each worker reads its theory's existing
journal and skips completed `(goal_id, cond)` pairs; the driver
skips theories whose journals are complete.  Re-running a
finished experiment is a no-op — resumability is exactly
journal-completeness (headless + `buildheap`-friendly + resumable
as required by the parity plan).

**Reconstruction cells**: `reconstruct = true` replays
`mk_metis_call` on `axioms_used` under the current 1 s
limits via the existing `hh_reconstruct` (unchanged in Phase 0),
recording method/time/minimized string.

**Reports**: `report : string -> unit` reads all journals of an
experiment and writes `<expdir>/report.md` + `summary.json`:
per condition — goals, attempted (intact deps), proved, proved-%,
reconstructed, reconstructed-%, time quantiles; per-prover unique
solves; portfolio-union rows; per-theory breakdown table.
Baseline reports are copied to `.agent-files/reports/` (§6).

**Selftests**: journal encode/parse round-trip; resume logic on
fixture journals; corpus parser on a fixture SRCFILES; condition
serialization.  No provers needed.

### 3.6 `tools/download-provers` (new; POSIX sh)

- Pin table embedded in the script (one line per
  prover×platform): name, version, url, sha256, archive type,
  member path of the binary dir.  Exactly the §2 table; E and
  Zipperposition rows share one platform-independent component
  tarball (per-platform dirs inside), Vampire has four
  platform rows.
- Platform detect via `uname -s`/`-m` →
  `{x86_64,arm64}-{linux,darwin}`; unsupported → clear error.
- Fetch with `curl -fL` to a temp dir, verify with `sha256sum`
  (fallback `shasum -a 256` on macOS) **before** any extraction;
  extract; install to `<dest>/<name>-<version>/…` preserving the
  archive's platform layout (that's what `hhConfig` discovery
  reads).  Zipperposition: if `libgmp.so.10` is not resolvable on
  the system, emit a two-line wrapper script that prepends the
  bundled dir to `LD_LIBRARY_PATH`.
- macOS: downloaded unsigned binaries carry the
  `com.apple.quarantine` attribute and Gatekeeper may refuse to
  run them.  After checksum verification the script runs
  `xattr -d com.apple.quarantine` on installed binaries (ignore
  errors when `xattr` is absent), and the failure message when a
  prover won't execute on Darwin names Gatekeeper and the manual
  approval path.  Untested until macOS hardware is available —
  same recorded caveat as exit criterion 2.
- Dest: `--dest DIR` > `$HOL4_HAMMER_DIR/provers` >
  `$HOLDIR/src/holyhammer/provers` if writable else
  `$HOME/.hol4/hammer/provers`.  Options: `--list`, `--only
  <prover>`, `--force`; idempotent (existing verified install →
  skip).  No network access in any selftest; the script is
  exercised by the CI smoke job and by hand.
- `shellcheck`-clean; < 80 columns; sh (not bash).

---

## 4. What Phase 0 explicitly does *not* change

No slice scheduler (Phase 1), no options record / 30 s default
(Phase 1), no new formats or translation changes (Phase 2), no
premise-selection changes (Phase 3), no persistence (Phase 4), no
reconstruction-ladder changes (Phase 5), no HolSmt edits ever
(D3) — but the registry record already carries the `slices` hook
so Phase 1 consumes rather than reshapes it.  Z3's legacy TPTP
entry is kept semantically as-is (§5 parity: not modernized,
retired in Phase 6).

---

## 5. Baseline protocol (the honest "before" numbers)

All baselines run on the harness, all through `hhProver.run` (the
shell scripts are deleted before any baseline is recorded — the
`*-legacy` registry entries reproduce their exact flags, so the
old invocations remain measurable without shell plumbing).

Deviation recorded up front: the historic binary pins (E 2.0,
Z3 4.0, Vampire 4.2.2) are unobtainable for arm64 Linux (research
report §2/§3: old Isabelle components are x86-only; no upstream
channels).  Run A therefore executes the *legacy invocations and
pipeline parameters* on the pinned modern binaries; the report
states this.  Legacy-flag validity on modern binaries is
verified for E and Vampire (§2 drift analysis; the one alias
change — `--tptp3-in` — is mapped to its documented equivalent
`--tstp-in`).  Z3-TPTP: included only if a `-tptp`-capable z3 is
found on this machine; otherwise recorded as an exclusion.

| run | conditions | purpose |
|---|---|---|
| C (2019 anchor) | bushy, Deps, `e-legacy`, 5 s, reconstruct | direct comparison to Gauthier 27/05/19: 30.4 % proved / 28.4 % reconstructed on 12 069 theorems |
| A (as-is) | chainy, Knn per legacy counts (e 128 / vampire 96 / z3 32), legacy entries, 10 s, reconstruct | the shipped pipeline's honest number |
| B (modernized) | chainy, Knn 128/96/128, modern `e`/`vampire`/`zipperposition`, 10 s and 30 s, reconstruct | isolates the Phase 0 modernization delta; the 30 s row seeds the §1 gate trajectory |

Full corpus (no sampling) for the recorded runs.  Outputs:
`.agent-files/reports/PHASE0_BASELINE.md` (tables + interpretation
+ deviations) and `PHASE0_EXIT.md` (exit-criteria evidence),
following the smt worktree's report workflow.

Compute budget (assumption: this machine, 32 cores / 247 GB, 32
workers; corpus ~12 k goals per the 2019 denominator; worst case
= every cell runs to its timeout):

| run | worst-case CPU | worst-case wall (32 workers) |
|---|---|---|
| C | 12 k × 5 s ≈ 17 h | ~0.5 h |
| A | 12 k × 3 × 10 s ≈ 100 h | ~3 h |
| B | 12 k × 3 × (10+30) s ≈ 400 h | ~13 h |

i.e. the whole campaign is bounded by roughly a day of wall
clock; the realistic cost is well under half of that because
proved goals return early (2019 data: successes cluster ≪ 5 s),
at the price of theory-load overhead per worker.  Journal resume
makes interruption cheap; `--sample` is for iteration only,
never for the recorded runs.

---

## 6. Testing, CI, style

- **Selftests** (`src/holyhammer/selftest.sml`, via `testutils`):
  grows from link-check-only to the hermetic suites named in
  §3.1–3.6.  Recorded-output corpus in
  `src/holyhammer/test-data/` (kept small: ~5 cases × 3 provers,
  plain text).  Everything runs without prover binaries; tests
  that need a binary probe first and self-skip with a notice.
- **CI** (P0-5): new workflow `hammer-smoke.yml` — **manual
  dispatch + weekly cron only** in Phase 0 (no PR gating yet).
  Mechanics, spelled out because the `hol-dev` CI image is built
  per push to `develop` and therefore *lags the tested branch*:
  the job pins an image tag in the workflow file (a recorded
  `ci-<sha>-stdknl` tag, bumped deliberately), checks out the
  branch under test inside that container, rebuilds
  `src/holyhammer` (and its `src/AI` deps if touched) with
  `Holmake` against the image's built HOL, runs
  `tools/download-provers --dest /tmp/provers` (cache keyed on
  the pin-table hash), then the dozen-goal end-to-end smoke
  driver (`hhEval` on a fixed goal list through
  export→prove→reconstruct) plus `selftest.exe`.  PR path-gating
  is added later, once the rebuild-in-container step has proven
  its cost is acceptable; until then PR coverage comes from the
  hermetic selftests in the normal build.
- **Build**: `bin/build -t --seq=tools/sequences/upto-parallel`
  green after every task below; `tools/h4pedant` clean; no tabs,
  no trailing whitespace, < 80 columns.

---

## 7. Work breakdown (order = dependency order)

| id | task | size | depends |
|---|---|---|---|
| T1 | `JSONPrinter` port + selftests | S | — |
| T2 | `hhConfig` + selftests | S | — |
| T3 | `hhProver` registry, runner, parsers; capture `test-data/` recordings from installed pins; selftests | M | T2 |
| T4 | `hhEval` core: corpus (+ sigobj-coverage check), driver/workers, journal, resume, report; selftests | M | T1, T3 |
| T5 | Baseline runs C and A; draft report | M (compute) | T4 |
| T6 | `holyHammer` rewiring onto registry; delete `provers/*.sh`; README; release-notes entry | M | T3, T5 |
| T7 | `tools/download-provers` + gitignore updates | S | — |
| T8 | Baseline run B; `PHASE0_BASELINE.md` + `PHASE0_EXIT.md` | M (compute) | T5, T6 |
| T9 | Smoke suite + `hammer-smoke.yml` CI (cron+manual; pinned container tag; in-container `Holmake` rebuild) | M | T6, T7 |
| T10 | File the HolSmt coordination request (C1–C5 of parity §6) with the smt project | S | — |
| T11 | Hygiene: drop stale `tools-poly/rebuild-excludes.txt` hh lines; fix `hhTptp.sml:32` double-`raise`; gitignore `src/holyhammer/eval/` | S | — |

Note the deliberate order T5 before T6: baselines C/A are recorded
while the legacy code path still exists end-to-end, using the
`*-legacy` registry entries; T6 then removes the scripts and the
datatype.  `e-legacy`/`vampire-legacy` registry entries are kept
until Phase 1 replaces one-shot launches with slices.

## 8. Exit criteria (must all hold; = parity plan Phase 0 exit)

1. Registry-driven provers; **zero shell scripts** under
   `src/holyhammer/provers/`.
2. `tools/download-provers` verified on a clean machine (the CI
   smoke job is the standing witness) for x86_64 Linux; arm64
   Linux verified locally; macOS rows pinned with recorded
   checksums (verified when hardware is available — recorded as
   such in the exit report, not silently).
3. Baseline reports checked into `.agent-files/reports/`
   (runs C, A, B with run headers, deviations, and
   interpretation).
4. `bin/build -t --seq=tools/sequences/upto-parallel` green;
   selftests cover every parser/config path hermetically;
   h4pedant clean.
5. `hh` on a machine with no provers prints the actionable
   `tools/download-provers` hint.
6. HolSmt contract request (C1–C5) filed with the smt project.

## 9. Risks

1. **Whole-stdlib compute cost** (runs C/A/B): bounded by ~a day
   of wall clock worst-case on the 32-core machine (§5 budget
   table); mitigation — `--sample` for iteration, full runs only
   for the record; journal resume makes interrupted runs cheap;
   run B's 30 s row is the only long one.
2. **Prover output drift vs recordings**: parsers are tested
   against recordings of the *pinned* binaries; version probe
   warns on unpinned versions; bumping a pin = re-record
   test-data (deliberate registry edit, parity §9 risk 6).
3. **`Unix.execute` portability** (macOS/other Unixes): the
   structure is SML-Basis standard and in-tree precedent exists;
   Windows is out of scope for holyhammer (poly+Unix only today).
   Watchdog-kill is per-process in Phase 0; runaway *children*
   of portfolio-mode Vampire are bounded by its own `-t` limit
   until Phase 1's process-group kill.
4. **Historic-pin unobtainability** already handled as a recorded
   deviation in §5 — the "as-is" number measures the shipped
   *pipeline*, not 2019 hardware/binaries.
5. **Corpus enumeration via SRCFILES**: if a build variant leaves
   SRCFILES stale, the run header's per-theory `Dep`-stamps catch
   it (worker errors on unloadable theory are journaled, never
   silent); `NO_SIGOBJ` blind spots are excluded by T4's
   coverage check against a `*Theory.dat` filesystem scan
   (§3.5).
6. **CI image lag**: the smoke job tests branch sources rebuilt
   inside a *pinned* `hol-dev` image, so kernel-level drift
   between the image and `develop` can mask or fake breakage;
   the tag is bumped deliberately and recorded in the workflow
   file, and PR gating stays off until the rebuild step's cost
   and reliability are proven (§6).

## 10. Minor plan decisions (recorded, not owner-level)

- Prover env vars follow HolSmt's naming (C3):
  `HOL4_<PROVER>_EXECUTABLE`.
- Harness experiments live in `src/holyhammer/eval/<expname>/`
  (gitignored), overridable via config key `eval.dir`.
- E pin uses the announced stable 3.2.5, not the unannounced
  CASC-2026 tags; the HO-enabled build is taken (superset of the
  FO binary; Sledgehammer's own exec preference is
  `eprover-ho` first).
- Vampire modern default schedule: `casc` (upstream-supported);
  the Isabelle-special `vampire-4.8-2` component is *not* pinned
  now — it may be added in Phase 8 for the cross-system anchor.
- Interactive-path behavior (race, 10 s, metis-only recon) is
  unchanged in Phase 0 except for invocation modernization —
  user-visible improvements are later phases' deliverables.
- The registry keeps `probe` results cached per session;
  `hh_info`-style full status printing is Phase 7 (`hhProver`
  exposes the data from day one).
- veriT/SPASS/iProver: not in the Phase 0 portfolio (D1 core
  set); findings recorded in `verit-spass-iprover-install.md`
  for the later optional registry entries.  Installed on this
  machine: SPASS 3.8ds (component `spass-3.8ds-4`, sha256
  `ca49b278…`) and veriT 2021.06.2-rmx (component
  `verit-2021.06.2-rmx-3`, sha256 `fcf4466d…`).  iProver has
  **no official arm64-Linux binary anywhere** (no Isabelle
  component, no GitLab release assets, no opam package; its CI
  Linux artifact is x86-64-only) — an iProver registry entry
  would require a source build (OCaml) or x86-only support;
  decision deferred to whenever iProver is proposed.
