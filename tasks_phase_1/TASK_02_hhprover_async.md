# TASK_02 — `hhProver` async Posix runner with group kill

## Context

This task is part of Phase 1 of the HolyHammer–Sledgehammer parity
project (parent plan `.agent-files/PLAN_sledgehammer_parity.md`;
phase plan `.agent-files/PLAN_phase_1.md` — read it first).  The
project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on the standing
whole-stdlib harness.  Phase 1 builds the scheduler core: sliced
schedules, an async process runner with group kill, a result
cache, a parallel executor with early stop, an options surface,
and harness schedule mode; its gate is a full-corpus 30 s schedule
run beating the Phase 0 portfolio union (9,507 / 8,050 of 24,721).

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

Rewrite the process layer of `src/holyhammer/hhProver.sml/.sig`
(owner decision P1-1): replace `Unix.execute` in `read_process`
(`hhProver.sml:463-546` at branch point) with direct
`Posix.IO.pipe` + `Posix.Process.fork`, child `setpgid(0,0)` +
`exece`, and process-group SIGKILL.  Implements plan §3.2 exactly.
Rationale: `Unix.execute` hides the pid, so Vampire
`--mode portfolio` children survive kills and squat on cores.

## Steps

1. Read plan §3.2 (and §9 risk 1) and the current
   `hhProver.sml/.sig`.  The public parsers, registry, probe, and
   `run_result` shape are untouched.
2. New `.sig` surface:

   ```
   type running =
     {kill : unit -> unit,        (* SIGKILL the process group  *)
      wait : unit -> run_result}  (* join reader, reap, parse   *)
   val run_async : prover_config -> run_request -> running
   val run : prover_config -> run_request -> run_result
       (* = wait o run_async, kept for probe/simple callers *)
   ```
3. Implementation: `Posix.IO.pipe` for stdout+stderr;
   `Posix.Process.fork`.  Child: `setpgid(0,0)`, `dup2` the pipe
   over stdout/stderr, close fds, `exece(path, argv, env)`; on
   exec failure `_exit`.  **Nothing between fork and exec may
   allocate or take locks** (the one safe fork pattern in a
   threaded Poly/ML process — review the window as
   allocation-free by construction).
4. Parent: close the write end; reader thread drains the pipe (as
   today); watchdog kills the *group*
   (`Posix.Process.kill (K_GROUP pid, sigkill)`) at
   `timeout + 2 s`; `kill` from callers does the same at any time
   (idempotent; ESRCH ignored).  Reap with
   `Posix.Process.waitpid`; a killed run parses as `SzsTimeout`
   exactly as Phase 0 did.
5. `version_args` probing goes through the same code path.
6. Add a spawn-counter test hook in `run_async` (a counter
   incremented per fork, readable/resettable via the `.sig`) —
   TASK_06 and the cache exit criterion ("cache hit = no process
   spawn") assert against it.
7. Selftests (hermetic, no prover binaries; fixture scripts under
   the directory's test-data, `sh` used *as a fixture only*):
   - spawn `/bin/sleep`, assert kill-before-exit;
   - forking fixture (parent spawns a `sleep` child, prints its
     pid, sleeps): after `kill`, poll
     `Posix.Process.kill (K_PROC pid, ...)` for ESRCH and assert
     the *grandchild* is gone;
   - exec-failure path returns `RunFailure`;
   - stdout captured intact for a fixture printing a recorded E
     output;
   - load test (plan §9 risk 1): hammer `run_async` from many
     threads concurrently and assert no wedge/crash.

## Acceptance criteria

- `run_async`/`run` compile; all selftests above pass without any
  prover binary installed.
- Group kill demonstrably reaps grandchildren (forking-fixture
  test green).
- Existing probe/one-shot callers still work via `run`.
- `bin/build -t --seq=tools/sequences/upto-parallel` green;
  `tools/h4pedant` clean.

## Dependencies

None (parallel with TASK_01 and TASK_08).
