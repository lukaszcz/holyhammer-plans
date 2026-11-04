# TASK05 integrated-source build and selftest plan

This is a preflight plan for independent review, not a build result. The
integration worktree is `.agent-files/task05-runner-worktree` at
`57f57c14f82fd3b73de59bf2368088f41417cb32`, tree
`b2dfc5a8f7e9255e83c05db345699b3d1547388e`. Its synthetic snapshot parent
`8e4de1e3d` has exactly the tree of current main `c5b9c88ac` (both tree
`bc829148e111eb58d8b6ef89b6447fb6200d0034`) and is parented on
`origin/develop` `4412c61b667836afeb6402f6be20b03a771a4692`. Do not merge
the synthetic snapshot into main. The integration diff against current main
is 58 files and is confined to `src/holyhammer`, `tools/task05-debug-fault`,
and `developers/task31/TASK05-foundation.md`; `git diff --check` passes and
the worktree is clean, with no ignored files reported. Independently review
the exact diff and focused test evidence before this build.

At inspection the filesystem had 185,765,474,304 unprivileged available
bytes and `/proc/meminfo` reported approximately 55.4 GB MemAvailable. Visible
session/user cgroup `memory.max`/`memory.high` and `cpu.max` are `max`; the
cgroup root controls are not visible. `RLIMIT_AS` is unlimited and soft/hard
`RLIMIT_NOFILE` are 1,024/1,048,576. These are point observations, not a
reservation: recheck them and visible ancestors immediately before launch and
monitor throughout. Local tools are `/usr/local/bin/poly` 5.9.2 and `cc`
13.3.0. Freeze executable/loader/library identities, environment, source and
input identities, limits and exact commands before work. Do not copy or mutate
the separately preserved TASK03 provider runtime. Main's old `sigobj` contains
1,760 broken symlinks and is not a valid runtime for this test.

Proposed sequence, in the integration worktree, with serial owned process
groups and a fresh exclusive task-owned evidence root. No performance
comparison is authorized by this plan.

The historical TASK03 `provider-config-run-001/configure.EXIT.json` reports
22.25 s, exit 0 and a clean owned group. Its `provider-integration-run-002`
`integration.EXIT.json` reports 470.35 s, exit 0 and a clean group; the
supervisor nevertheless recorded `FAILED.json` for unexpected generated
paths. The separate `recovery-build-007/integration.EXIT.json` reports
429.35 s and exit 0, but its owner also rejected that run. These are rough
cost observations from other source/runtime identities, not passing evidence
or reliable upper bounds for the current integration.

Freeze the following conservative operational envelope before launch:
configure timeout 600 s, integration timeout 7,200 s, 50 GiB initial and
20 GiB ongoing unprivileged available disk, 16 GiB initial and 8 GiB ongoing
MemAvailable, and at least 8 GiB initial / 4 GiB ongoing headroom under each
visible finite cgroup `memory.max`. Treat `memory.high` as an observable
throttling threshold, not a hard capacity; record its actual value. Require
soft NOFILE >= 256 and NPROC >= 128, and unlimited or >= 8 GiB AS/data
limits. Sample resources at most five seconds apart and stop/kill the owned
process group on a breached floor or >512 MiB captured log; sampling can
overshoot. The target heap/selftest rule remains the exact committed rule,
not an invented heap cap. These are resource guards, not a guarantee about
unobserved host work, escaped descendants or uninterruptible kernel I/O.

The proposed owner is the retained TASK25 `process-control.py`, SHA256
`47dc8f5d7f0937ccb9a0aafc5c7c564e9b5522d9280ccc9b86409dd80916c8f9`,
which creates a process group, records start/exit/clock and descendant
observations, enforces a timeout and cleans that group. It is a library, not
an executable build controller. A task-specific wrapper must be implemented,
source-bound and independently reviewed first: it must reserve each stage and
log exclusively, use that exact owner, supply the frozen cwd/argv/environment,
sample and enforce the floors above, record owner PID/start/exit/interruption,
all resource samples and cleanup results, and preserve incomplete/failure
receipts without retry. Test the wrapper's source binding, fast exit, signal,
timeout, sampling failure and resource breach before launching the build.
The earlier TASK03 supervisor is source-pinned but hardcoded to another
worktree/authority and cannot simply be pointed at this integration. This
wrapper and its review are still a launch prerequisite.

1. Before launch, verify HEAD/tree and clean tracked/untracked/ignored source,
   full inputs and environment; hash the interpreter, compiler, linker, owner
   and dynamic dependencies, and record applicable rlimits/cgroups and fresh
   resources. In a new exclusive task-owned receipt directory record start,
   actual command, cwd and effective sanitized environment. Invoke
   `poly < tools/smart-configure.sml`, timeout 600 s. Record raw log and exit;
   pin resulting local bootstrap executable/heap and generated inventory.
2. Under a separately reserved stage run
   `bin/build -t --seq=tools/sequences/upto-parallel`, timeout 7,200 s, in the
   same worktree. The `core-theories` component of this sequence explicitly
   includes `[poly]src/holyhammer`; `-t` enables HOLSELFTESTLEVEL and the
   committed Holmakefile makes `selftest.log` part of `all` under that setting.
   Therefore inspect and retain this run's actual
   `src/holyhammer/selftest.log`, its executable/runtime identities and
   build exit. Verify it ran to completion, count/report checks and installed-
   prover skips, and confirm coverage of the changed runner, scheduler, cache,
   overflow and proof-safety cases. Reuse this result; do not rerun the full
   selftest unless the build omitted it, failed, or later changes invalidate
   it. If the expected log/coverage is absent, stop and prepare the missing
   narrow workflow before deciding whether a rerun is needed.
3. Separately validate the concurrent debug-output fixture and the six-mode
   instrumented debug-fault fixture after freezing product source, signature,
   `hhMonotonic.so`, compiler, heap and complete runtime closure. Follow the
   respective fixture READMEs, retaining stage manifests, hashes, process owner
   and failure receipts. These are missing narrow coverage, not a reason to
   repeat the full selftest. Their exact controller/resource plan requires
   separate independent review. An instrumented derivative does not prove an
   uninstrumented write was interrupted at a chosen point.
4. Rehash consumed source/dependency/runtime and fixture identities, compare
   generated changes with the independently reviewed build plan, and review
   all results before landing. Stop on failure, identity drift, incomplete
   ownership or resource breach; never overwrite or relabel evidence.

The time and space figures above are operational bounds, not a prediction that
the changed current build will fit. No build or selftest was run by this
preflight. The source-bound wrapper, its tests and independent review, and the
separate fixture plans remain prerequisites.
