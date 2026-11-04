# TASK06 integration build: overlay feasibility (review draft)

Do not launch the build until this plan and an exact execution wrapper are
reviewed and the serial lane is allocated. Candidate is `5e1ddb7c46e4dc330a23c144c69faeb1cb0cc510`;
retained lower runtime is `.agent-files/task05-integration-002` at `dcd9219fb`.
Neither checkout may change while consumed. AGENTS.md requires the affected
`bin/build -t --seq=tools/sequences/upto-parallel` integration milestone when
no applicable passing result exists. TASK05's build exited zero but failed its
strict owner policy, and TASK06 changed compiled scheduler/reconstruction code;
the prior result alone does not establish a passing TASK06 milestone. The
separately retained TASK06 full selftest remains scoped evidence, not a new
integration build.

## Small capability checks

The task-owned scratch paths are `/tmp/task06-overlay-cap-tDinBrDh` and
`/tmp/task06-overlay-target-igwfx3hD`. `exit.txt` records a successful rootless
`unshare --user --map-root-user --mount` overlay mount, with a write copied to
upper and lower bytes unchanged. `nested-exit.txt` records a failed initial
nested test where a parent bind obscured the test target; retain it.
`nested-002-exit.txt` records success with target outside writable scratch:
root read-only in bubblewrap, overlay mounted at the target, upper written,
and real target/lower unchanged. `bind-003-exit.txt` records success binding a
read-only source file over an overlay file: writes to bound source and its
original path were rejected, ordinary new output reached upper, and lower,
source and real target stayed unchanged. `/dev/null`, `/dev/urandom` and a
private proc mount were present. These are tiny synthetic checks, not a HOL
build, full host isolation proof or proof of arbitrary process cleanup.

## Proposed build layout and preflight

1. Start a fresh user/mount namespace, private mount propagation, private PID
   namespace and strict subreaper owner. Mount an overlay with the retained
   TASK05 runtime as lower and task-owned, initially empty upper/work dirs on
   the same filesystem. Bind its merged view over the runtime's *original
   absolute path* inside a bubblewrap sandbox; the executable and saved heap
   contain that path. Bind `/` read-only, expose only task-owned temp/log/state
   dirs writable, including a private writable `/tmp` for code that does not
   honor TMPDIR, and provide `/proc`, `/dev/null` and `/dev/urandom`. Close
   inherited descriptors, allowlist environment, and do not rely on this as
   network/device isolation.
2. Bind the seven exact candidate source files read-only over the merged path:
   `src/holyhammer/Holmakefile`, `hhReconstruct.sig`, `hhReconstruct.sml`,
   `hhSchedule.sig`, `hhSchedule.sml`, `hhScheduleCore.sml`, `selftest.sml`.
   Prepare a private overlay mountpoint for the new core file if necessary;
   bind the candidate documentation at its matching path if build tooling
   scans it. Source bytes must be actual 5e1ddb7c files, not transformed.
   Verify each bound path, mode, absolute resolution and SHA-256 in-sandbox.
3. Pin both commit/tree IDs, tracked candidate and lower source, actual seven
   file bytes and modes, `bin/build`, Holmake, hol executable, heaps,
   `hhMonotonic.so`, compiler, tools and relevant generated dependency/loader
   inputs. Audit the lower's dirty state and retained evidence paths; do not
   infer its exact state from HEAD. Retain before/after identities and compare
   unchanged lower runtime and candidate, with explicit exception for expected
   upper-only generated changes. Do not modify prior evidence, create fake
   logs, rewrite output mtimes, or touch source timestamps.
4. Fresh capacity audit: free disk and available memory, visible finite cgroup
   ancestors, CPU/rlimits and PID limits; apply the already reviewed TASK05
   initial/ongoing 50/20 GiB disk, 16/8 GiB MemAvailable and 8/4 GiB finite
   cgroup headroom envelope where applicable. Monitor during the run with
   sampled stop on breach and document sampling overshoot/hidden ancestors.
   Set an explicit bounded timeout and supervised process-group/descendant
   cleanup before launch. Capture command, cwd, sanitized env, source/tool
   identities, capacity, owner exit, stdout/stderr and failure if any.
5. From the mapped original runtime root, run the exact command
   `bin/build -t --seq=tools/sequences/upto-parallel`. Use fresh task-owned
   HOME, `HOL4_HAMMER_DIR`, `HOL4_SCRATCH` and TMPDIR. Verify actual build
   output and real selftest result, without manufacturing any log. Audit
   changed upper inputs/outputs, source and loader provenance, and inspect
   whether the actual final selftest was rebuilt and run. If timestamp or
   dependency behavior skips required coverage, preserve the result and fix
   the cause in a separately reviewed attempt; do not claim a pass.

The lower runtime has existing untracked TASK05 debug artifacts and caches;
identify and bind or exclude them in a source-bound inventory rather than
assuming a pristine checkout. The overlay may retain whiteouts and copy-up
metadata: preserve any evidence required for review, then clean up only the
owned upper/work/scratch after independent audit. This plan claims no timed
benchmark or TASK06 acceptance.
