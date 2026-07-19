# HolyHammer request to HolSmt: coordination contract C1-C5

Status: filed request, 2026-07-19.

Requesting project: `holyhammer` worktree, on behalf of
`.agent-files/PLAN_sledgehammer_parity.md` section 6.

Receiving project: `smt` worktree (`.agent-files/PLAN_full_smtlib.md`).

Authoritative filed copy:
`worktrees/smt/.agent-files/reports/HOLSMT_COORDINATION_REQUEST_C1_C5.md`.
The copy in the holyhammer worktree has identical content so that the
Phase 0 exit report can cite a durable local artifact.

This is a coordination request, not a request for holyhammer to edit HolSmt.
The HolSmt project owns the interface design, implementation, scheduling, and
support commitments.  Exact SML type names may differ from the acceptance
shapes below as long as the stated behavior is available through a stable,
documented interface.

## C1 - `smt_filter`-style probe entry point

### Need

Provide a callable, solver-neutral entry point which accepts named assertions
(hammer-selected premises), a goal, an optional logic hint, a solver id, and a
timeout, and returns exactly the semantic alternatives
`Unsat of core_names | Sat | Unknown`.  This path must invoke the selected SMT
solver but must not perform proof replay or manufacture a theorem.

### Why holyhammer needs it

The parity plan section 6 defines this entry point as the hammer's cheap SMT
probe.  Phase 6 uses it to test a comparatively large selected premise set and
turn an unsatisfiable result into a smaller premise set before attempting
checked reconstruction.  Keeping probing separate from replay also lets the
hammer schedule SMT slices under its own timeout without paying replay cost
for candidates it will not present.

### Existing assumptions

Holyhammer currently assumes only the result contract above and does not put
SMT solvers in its live schedule until C1-C3 are available.  Existing
`SolverSpec.result` is theorem/model-oriented and is not treated as satisfying
C1: the requested `Unsat` payload is the stable names of selected assertions,
not a reconstructed theorem.  Assertion names must round-trip without being
silently replaced by generated or pretty-printed HOL terms.

### Proposed acceptance shape

- A public signature reachable by holyhammer accepts all five inputs without
  global mutable reconfiguration for the solver, logic, or per-call timeout.
- Hermetic tests exercise `Unsat`, `Sat`, and `Unknown` (including timeout),
  show that proof replay is not entered, and show that an `Unsat` result
  contains only names supplied by the caller.
- The interface documents solver ids, logic-hint fallback behavior, duplicate
  or invalid assertion-name handling, and the distinction between a solver
  answer and a checked HOL theorem.

### Requested timeline / phase

Requested before holyhammer Phase 6 begins.  C1 is one of that phase's three
hard gates, so the preferred HolSmt scheduling is the earliest coordination
increment that can land C1-C3 together.

## C2 - Unsat-core production on the live solver path

### Need

On the live path used by C1, emit `:produce-unsat-cores`, attach `:named`
attributes to the caller's assertions, issue `(get-unsat-core)` after an
`unsat` answer, parse the returned symbols, and return them as C1's
`core_names`.

### Why holyhammer needs it

Parity-plan section 6 and Phase 6 use the core as the SMT solver's selected
premise set.  Benchmark-side parsing alone cannot support this: the core must
come from the same live call, with the same translated assertions, solver,
logic, and timeout as the `unsat` result.

### Existing assumptions

Holyhammer assumes that every returned core name maps unambiguously to one
input premise, that the list is a subset of the names passed to C1, and that
an absent, malformed, or unsupported core is reported as `Unknown` or a
documented structured failure rather than as `Unsat []`.  HolSmt already has
SMT-LIB parsing coverage for `:named` and `(get-unsat-core)`; the conformance
driver's theorem-hypothesis-derived `unsat_core` field is not assumed to be a
live solver-produced core and therefore does not by itself satisfy C2.

### Proposed acceptance shape

- Z3 and cvc5 integration tests inspect the emitted live script and verify
  core parsing on a problem with redundant named assertions.
- Tests prove returned names are caller names, are a subset of the submitted
  names, and identify an actually unsatisfiable subset when resubmitted.
- Empty, duplicate, quoted, and solver-rejected names, unsupported core
  production, malformed output, and timeout have documented deterministic
  outcomes; none is silently presented as a valid empty core.

### Requested timeline / phase

Requested with C1 and before holyhammer Phase 6.  C2 is part of the C1 probe,
not a later optimization of the checked replay path.

## C3 - Shared solver discovery and version convention

### Need

Guarantee a common executable-discovery and version-probe convention for SMT
solvers used by both projects.  At minimum, preserve
`HOL4_Z3_EXECUTABLE` for Z3 and `HOL4_CVC_EXECUTABLE` for cvc5, following the
general `HOL4_<PROVER>_EXECUTABLE` naming rule, and expose or document enough
resolution/version information for both projects to select the same binary.

### Why holyhammer needs it

Parity-plan section 6 requires the hammer registry and HolSmt to agree on the
actual solver used.  Otherwise a probe can be attributed to a different
binary or version than checked replay, invalidating support-matrix decisions,
diagnostics, and evaluation metadata.

### Existing assumptions

The convention is already baked into holyhammer:
`src/holyhammer/hhConfig.sml` constructs
`HOL4_<NORMALIZED_PROVER>_EXECUTABLE`, and
`src/holyhammer/hhProver.sml` explicitly assigns
`HOL4_Z3_EXECUTABLE` to Z3.  HolSmt currently reads
`HOL4_Z3_EXECUTABLE`, `HOL4_CVC_EXECUTABLE`,
`HOL4_YICES_EXECUTABLE`, and `HOL4_CSDP_EXECUTABLE`.  For cvc5,
holyhammer will use HolSmt's established `CVC` spelling rather than invent
`HOL4_CVC5_EXECUTABLE`.

### Proposed acceptance shape

- The names above are part of HolSmt's documented public support contract and
  are covered by hermetic resolution tests.
- A public helper or precisely documented algorithm reports the resolved
  executable path and normalized version for each supported solver; C1 and C4
  use that same resolution.
- Tests cover explicit environment configuration, an invalid configured path,
  PATH fallback if supported, and version-probe failure.  Diagnostics name the
  controlling environment variable and the binary that was actually probed.

### Requested timeline / phase

Requested with C1-C2 and before holyhammer Phase 6.  The environment-variable
naming guarantee can be recorded immediately; any shared resolver API may
land in the same HolSmt coordination increment as C1.

## C4 - Checked replay callable with selected premises

### Need

Guarantee checked Z3 and cvc5 replay methods callable with an explicit
hammer-selected theorem list, suitable for timed preplay.  Successful calls
must return an ordinary checked HOL theorem with HolSmt's existing oracle-tag
guarantees; unavailable, unsupported, timeout, `sat`, and `unknown` outcomes
must remain distinguishable failures.

### Why holyhammer needs it

Parity-plan section 6 makes HolSmt replay a reconstruction method.  The Phase
5 preplay ladder receives the premises used by a successful external slice
and tries multiple checked methods; from Phase 6 onward it needs to invoke
HolSmt on exactly that selected set and compare its measured replay time with
Metis-class alternatives.

### Existing assumptions

HolSmt already exports `HolSmtLib.z3_tac : thm list -> tactic` and
`HolSmtLib.cvc_tac : thm list -> tactic`, built by assuming the supplied
theorems before `Z3_TAC` or `CVC_TAC`.  Holyhammer proposes to consume these
interfaces rather than add a parallel replay stack.  It assumes the checked
methods never fall back to `Z3_ORACLE_TAC`/`CVC_ORACLE_TAC` and that their
public list-taking form remains supported (or is replaced by an equivalent
documented API).

### Proposed acceptance shape

- Public list-taking checked tactics exist for supported Z3 and cvc5 replay,
  with tests showing a goal that succeeds with the required selected premise
  and fails when it is omitted.
- Successful outputs pass `Library.check_oracle_tags`; no checked method has
  an oracle fallback.
- Per-call timeout control and structured outcome/diagnostic behavior are
  documented sufficiently for the preplay ladder to classify and time a
  method attempt without parsing human-oriented text.

### Requested timeline / phase

The existing list-taking APIs may satisfy most of C4 now; please confirm and
stabilize the contract before holyhammer Phase 6 integrates HolSmt.  Phase 5
can build the generic preplay ladder without C4, because HolSmt methods join
the ladder in Phase 6.

## C5 - Native higher-order regime routing

### Need

Expose a stable way for C1 and C4 callers to use HolSmt's native higher-order
translation regime for goals whose higher-order features cannot use the
first-order route.  Solver-specific printing/lowering remains HolSmt-owned;
holyhammer should pass a goal and optional logic hint, not reproduce HolSmt's
HO feature detection or encoding.

### Why holyhammer needs it

Parity-plan section 6 and Phase 6 require higher-order hammer goals to route
to HolSmt's native-HO encoding when it becomes available.  Delegating regime
selection prevents holyhammer and HolSmt from developing incompatible feature
classifiers or SMT encodings and is necessary for genuine HO SMT slices.

### Existing assumptions

Holyhammer assumes the strict FO/HO regime split and failure-driven HO trigger
specified by HolSmt's `PLAN_full_smtlib.md` decisions D10 and P3.4.  It does
not assume that HolSmt Phase 3 has already landed, does not depend on internal
`SmtLib` translation records, and will not implement a duplicate HO encoder.
An explicit logic hint may request or refine a regime, but ordinary callers
must receive HolSmt's canonical automatic selection.

### Proposed acceptance shape

- C1 and the C4 checked methods share the same public automatic regime
  selection, with an optional documented caller override or logic hint.
- Regression tests pin that existing FO-translatable goals keep the FO path,
  representative lambda/partial-application goals take the HO path, and
  unsupported solver/logic combinations return a structured diagnostic.
- The public support contract identifies which Z3 and cvc5 versions and which
  HO logic hints are supported; checked replay retains the same no-oracle
  guarantee in the HO regime.

### Requested timeline / phase

Requested after HolSmt Phase 3 establishes the native-HO regime and before
holyhammer Phase 6 enables HO SMT slices.  C5 does not gate holyhammer Phases
0-5 and need not delay C1-C3.

## Requested acknowledgement

Please record, in HolSmt's own plan or decisions record, which acceptance
shapes are accepted or superseded and the intended HolSmt phase for each.
Negotiating those answers is deliberately outside this filing task; until an
acknowledged contract lands, holyhammer keeps SMT solvers out of its live
schedule as required by the parity plan.
