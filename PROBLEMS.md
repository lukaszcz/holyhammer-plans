# HolyHammer: problems found while writing the example suite

Date: 2026-11-14.  Branch `holyhammer` (worktree
`worktrees/holyhammer`), on top of `3499116e88`.

Source of the observations: writing `src/holyhammer/examples/`
(commit `1228f367bc`) took about 285 hammer calls on realistic goals,
with E, Vampire and Zipperposition installed and default options.  That
was about 5300 prover slice runs.  The logs are in the session
scratchpad, not in the repo.

Status key: **FIXED** (committed on `holyhammer`), **OPEN**.

---

## Fixed

### F1. Every hammer call left its problem directory behind  (FIXED, d3e9957c8b)

`hhSchedule.new_problem_dir` reserved `<state_dir>/<pid-hex>.<serial>`,
or `<state_dir>/problems/...` for `hhSchedule.run`, and nothing ever
deleted it.  The callers were `holyHammer.run_schedule` (used by
`holyhammer`, `hh`, `hh_pb`, `main_hh`, `main_hh_lemmas`, and therefore
TacticToe), `hhSchedule.run`, and the format and soundness smokes in
`hhEval`.

- Each call left about 25 slice directories, each holding an `atp_in`.
- `~/.hol4/hammer` had accumulated 324 call directories plus 506 more in
  `problems/`, about 14 MB, dated July to November.  All 32 owning PIDs
  were dead.  These have been deleted; `cache/` and `provers/` were kept.

The fix adds `hhSchedule.with_problem_dir parent options f`:

- It reserves the directory with an atomic `mkDir`, runs `f`, and then
  removes the directory.
- The removal also happens when `f` raises, including `Interrupt`.
- Only the directory the call reserved is removed, never the shared
  parent.  Concurrent calls in one process, or in several HOL processes
  sharing a state directory, therefore cannot touch each other's files.
- With `debug_dir` set, the problems are kept in `debug_dir/problems`,
  next to the raw prover output, instead of the state directory.
- The deletion is done by the new `hhConfig.remove_tree`, which does
  not follow symbolic links.

Verification:

- New selftest `test_with_problem_dir` covers:
  - success
  - an exception
  - `debug_dir`
  - a symbolic link inside the root
  - four concurrent threads
- `test_schedule_max_proofs` and `test_schedule_isolation` relied on
  the leak (they read problem files after the run).  They now read the
  files while the prover runs, and also assert that the files are gone
  afterwards.
- Six HOL processes ran in parallel against one `HOL4_HAMMER_DIR`, each
  making 5 calls:
  - successful calls
  - a false goal
  - `hh_pb`
  - a call interrupted with `Thread.interrupt` mid-schedule

  The state directory was empty afterwards.  A seventh process with
  `debug_dir` kept its problems under `debug_dir/problems`.
- `selftest.exe` passes (1124 OK).  `smoke.exe` passes 16/16.

**Residual:** a process killed with SIGKILL, or one dying in the
middle of a call, still leaves its directory.  A possible follow-up:
when reserving, sweep sibling directories whose PID prefix names a dead
process.  The PID is encoded in hex in the directory name.

### F2. `smoke.exe` did not compile  (FIXED, 47c0b0e9e1)

Commit `9b3974b077` made `journal_entry.szs` a `cell_status`, but
`smoke.sml` still concatenated it as a string.  The result was a static
error, so the end-to-end smoke had not run since then.  The smoke
driver also left its experiment directory (about 2 MB) in `$TMPDIR` on
every run.  It now removes the directory on success and prints its
path on failure.

---

## Resolution, 2026-11-15

- **P1**: lambda lifting runs before monomorphization, so one lifted
  `lam.<n>` reached the mono printer at several types under one symbol.
  Mono symbols for `lam.<n>` now carry the instance type.  Also, EQ_EXT
  was never grounded at `app`'s function types, so lifted lambdas could
  not be proved equal; it now is.  E's failures had the same cause;
  stderr was already captured.
- **P2**: theorems with hypotheses are dropped from the premise pool
  (hhLearn) and from every exported problem (hhSchedule), for both the
  generated and the legacy FOF path.
- **P3**: Vampire on THF with `keep_lams` superposes into lambda bodies
  and refutes consistent axioms; its TH0 slice now uses `lifting`.  A
  type variable occurring only in a lambda body was also dropped from
  the lifted symbol's type, merging instances (ContradictoryAxioms);
  fixed in hhLamTrans.  `*_pth*`/`cv*` premises were not the cause and
  are not filtered (no principled criterion).
- **P4**: not a hammer bug.  The printed suggestion is the one that was
  timed; the slow builds proved a different goal (complex `Ancestors`)
  or resolved a name to a different theorem.  The measured replay time
  is now printed with the verified proof.
- **P5**: three causes, all fixed: premises were never monomorphized at
  the goal's own type variables; `help.bool_cases` became a tautology
  where bool is read through `pp`; legacy FOF stated lifted definitions
  in axioms universally (vacuous).  `count_occ` goals now succeed with
  the definition alone.  `case`: Metis cannot replay through
  `list_case_def` with lifted lambda arguments; reconstruction limit,
  open.
- **P6**: each minimisation attempt took the full `minimize_timeout`;
  now bounded by 2 x last replay + 0.2 s, an unreplayable list fails at
  once, a failed list is not replayed again, and the scheduler's
  deadline keeps the best verified list.
- **Capability gaps**: `SUM (MAP (\x. 1) l)` needs a lemma that is not
  in the library; `FLAT (MAP ...)` fails because hhMonomorph never
  instantiates `MAP_MAP_o` (its only covering constant `o` has no
  ground occurrence).  Heuristic, not changed.
- **Minor**: progress lines fixed (a4e7bb9fe7).  Doc and `realLib`
  items left as they are.
- **Still open**: user-set `lam_trans=keep_lams` with Vampire; legacy
  `fof_thmdef` and hhExportTf0/Tf1/Th1 still state lifted axioms
  universally; used-axiom lists omit `help`/`lam` axioms; F1 residual
  (SIGKILLed calls).

## Open: correctness and robustness

### P1. Ill-typed TFF problems: Vampire rejects them, and E exits without output  (FIXED, 326527a3db, 709a1b1226)

About 3% of all slice runs ended with
`failure: prover exited unsuccessfully`: Vampire 111 times, E 61 times,
out of about 5300.  The saved Vampire outputs show:

```
User error: Failed to create function application for lam_2E0 of type $i > $i
The sort ty_2Emin_2Efun_28min_2Efun_28num_2Enum_2Cnum_2Enum_29_2C...
of the intended term argument X0 (at index 0) is not an instance of sort $i
```

- A lambda-lifted function (`lam_*`) is declared over `$i`, but it is
  applied to a term of a monomorphic native sort.
- So the typed encoding (the `tx0` / `mono_native` slices with
  `lifting` or `combs_and_lifting`) can emit TPTP that does not
  type-check.
- The 22 E failures I could inspect left an empty output file.  Either
  stderr is not captured or E dies before printing.  The E failures are
  probably the same problem, but this is not confirmed.

Effect: those slices are wasted.  This is not unsound, since nothing
is proved.  Suggested next steps:

- Add a hermetic test that runs a TPTP type checker over generated
  problems: Vampire `--mode output`, or `tptp4X` if available.
- Capture prover stderr in the `debug_dir` output.

### P2. Theorems with hypotheses become unconditional premises  (FIXED, 96704dc0ec)

`hhProblemGen.export_pb_in` exports `Thm.concl theorem` for each
premise (`hhProblemGen.sml:1320`).  The hypotheses are dropped.
Reproducer from the session:

```
val th2 = TAC_PROOF (([``x < y``, ``y < z``], ``x < z + 1``), hh);
holyhammer ``!n. n + 1 = n``;
```

- `th2` is a top-level ML binding, so later calls see it as a premise.
- Exported, it reads `!x z. x < z + 1`, which is false.
- E and Vampire answered `ContradictoryAxioms`, and Vampire proved the
  false goal from `[NUMERAL_DEF, ALT_ZERO, ADD_CLAUSES, LT1_EQ0, ONE,
  th2]`.
- The kernel rejected it at reconstruction, so soundness holds.  But
  the call is wasted, and the "proof found" message is misleading.

Fix options:

- Skip premises that have hypotheses.
- Or export `DISCH_ALL theorem`.  Reconstruction then needs the
  discharged form too.

Only the generated-encoding path was checked.  The legacy FOF path
should be checked as well.

### P3. Suspicious ATP proofs built from irrelevant facts  (FIXED, d1cbe1e9a6, 4001bcf0f8)

Two reconstruction failures had used-axiom lists unrelated to the goal:

- Queue, `qpop (Queue [] l) = NONE <=> qlist (Queue [] l) = []`
  (after `Cases_on`).  Vampire's "proof" used:
  - `NOT_EXISTS_THM`, `LEFT_EXISTS_AND_THM`
  - `numeral_distrib`, `BIT1`, `BIT2`, `ADD_CLAUSES`, `EQ_LESS_EQ`,
    `SUB_ELIM_THM`
  - `cvTheory.SUC_EQ`
  - `WhileTheory.OLEAST_EQ_NONE`, `OLEAST_EQNS`
  - `normalFormsContextTheory.NEG_EQ`
  - `ADD_0`, `LESS_EQ`, `GREATER_EQ`

  The list contains no list, option or queue fact at all.
- `cos x * cos x = (cos (2 * x) + 1) / 2`: E's list mixed relevant
  facts with `cvTheory.add_to_cv`, `cv_add_def`, `c2n_def`, and several
  `realaxTheory.*_pth*` conversion-internal theorems.

The kernel rejected both.  But a proof of a queue goal from arithmetic
facts alone means one of two things: the translated problem was
inconsistent, or the translated goal was trivial.  Either way, an
encoding is losing information.  This is probably connected with the
`case` expression in `qpop_def`; see P5.  Worth reproducing with
`debug_dir` and checking the `atp_in` for that slice.

A separate observation: conversion-internal theorems (`*_pth*` in
`realaxTheory`, the `cv*` translation theorems) are candidates for
premise selection.  They should probably be filtered out, much as
Sledgehammer blacklists internal facts.

### P4. Verified proofs can be very slow, or fail to terminate, when replayed  (NOT A BUG; replay time now printed, 6df734c124, 1dc3f1b619)

The cardinal invariant holds: every proof is kernel-checked.  But the
replay cost the user sees can be far larger than the hammer suggests.

- `gauss_sum` base case.  The hammer printed
  `metis_tac [sum_to_compute, MULT_SYM, MULT]` as verified.  In the
  theory build it took about 170 s, against a `preplay_timeout` of
  1.0 s.  A later hammer call gave a list that replays in under 1 s.
  Not investigated.  A possible cause: the interactive session's
  `sum_to_compute` was not the same theorem the build fetched.
- `pred_set` SURJ goal.  All three provers repeatedly found
  `[IMAGE_SURJ, SURJ_DEF, IN_DEF]`, and Metis reconstruction failed.
  Running `metis_tac [IMAGE_SURJ, IN_IMAGE]` by hand did not finish
  within 20 s.
- The old `examples/hh_demoScript.sml`:
  `METIS_TAC [REAL_DOUBLE, REAL_HALF_DOUBLE, REAL_MUL_ASSOC, real_div]`
  for `a = b * 2 ==> b = a / 2` never terminated in the build.  The
  file has been removed.

Suggestion: report the measured replay time with the suggestion.  It
would also help to know why a suggestion verified within the preplay
budget can replay so slowly in a build.

### P5. `if x = y then ...` and `case` expressions defeat the hammer  (if: FIXED, 8cecae00d0, 9c33649607, 3f53b90711; case: OPEN)

- **`if x = y` definitions.** Take
  `count_occ x (y::ys) = (if x = y then 1 else 0) + count_occ x ys`.
  The hammer then fails even on `count_occ x (x::l) = count_occ x l + 1`
  and on both induction cases of `count_occ_append`.  In the translated
  problem the test `x = y` inside the conditional becomes a guarded
  boolean term (in FOF, `F0`-style abstraction).  The provers do not
  connect it with real equality.  Workaround, documented in
  `examples/hh07`: state the two branches as separate lemmas.
- **`case` expressions.** After the definitions were unfolded, the
  provers found proofs using `list_case_def` and `list_case_eq`.  Metis
  could not replay them; this was the `qpop_none` subgoals.  Splitting
  the cases with `CASE_TAC` or `AllCaseEqs ()` first works around it
  (`examples/hh09`).

Suggestion: export conditionals over a boolean test as two guarded
equations, the way Sledgehammer handles `if`.  The case-constant
equations need the same treatment.

### P6. Minimisation and replay dominate call time  (FIXED, 8ef56da9da, c5e7fa9151)

`exp (2 * pi * i) = 1` (complex, in `examples/hh10`): Vampire proved it
in 0.4 s from 37 facts.  The call took 34 s, mostly replaying and
minimising the list down to 23 facts.  Easy goals generally take 2–10 s
end to end, even when the prover answers in 0.2 s.  A failed call
always uses the whole budget (about 33–35 s with defaults).

Suggestions:

- Cap total minimisation time.
- Return the unminimised verified proof as soon as it is available,
  and minimise after that.

---

## Open: capability gaps (no proof found; examples kept out of the suite)

| Goal | Notes |
|---|---|
| `LENGTH (FLAT (MAP (\x. [x; x]) l)) = 2 * LENGTH l` | lambda in `MAP` |
| `(!x y. f x = f y ==> x = y) /\ MAP f l1 = MAP f l2 ==> l1 = l2` | `INJ_MAP_EQ` exists in the library |
| `SUM (MAP (\x. 1) l) = LENGTH l` | lambda in `MAP` |
| `PERM l1 l2 ==> isort l1 = isort l2` | the same `metis_tac` with a helper lemma works (`examples/hh08`) |
| `SORTED $<= l' /\ PERM l l' ==> isort l = l'` | |
| `0 < count_occ x l <=> MEM x l`, step case | P5 |
| whole-statement goals that need induction | expected; documented |

The goals with a constant lambda in `MAP` fail even though they are
one rewrite away from library facts.  Lambda lifting is the likely
culprit.

---

## Minor

- `hhSchedule.default_progress` prints `"  verified proof:  \n"`, with
  trailing spaces (`hhSchedule.sml:53`).
- "proof found by" prints
  `metisTools.METIS_TAC [a , b]` (`mlThmData.mk_metis_call`, with a
  space before each comma).  "verified proof" prints `metis_tac [a, b]`.
  Users copy the second; the first adds noise.
- Theorems bound at the ML top level are visible to later calls.  Facts
  stored in the current theory print as `fetch "thy" "name"`.  Some of
  them, such as `sum_to_compute` and `queue_nchotomy`, are not bound as
  ML values, so the `fetch` form cannot be simplified.  This is fine,
  but surprising; together with P2 it is a trap.
- `developers/discussion/prove-without-current-theory.md:369` still
  lists `src/holyhammer/examples/proof.sml`, which has been removed.
  The document is historical and was left unchanged.
- `realLib` is not in `sigobj` in a partial build.  The examples carry
  a `Holmakefile` with `INCLUDES = $(HOLDIR)/src/real`, which is
  harmless in a full build.
