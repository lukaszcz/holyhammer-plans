# TASK05 targeted closure plan (for review; not run)

The earlier `z3style-run-001` build process and routine HolyHammer selftest
both exited 0, but its owner recorded `surviving_group_after_leader=true` and
reaped 11 adopted descendants (8 SIGKILL, 3 exit 0). Its wrapper therefore
recorded FAILED. The routine log is useful scoped evidence; it is not a
strict-owner passing build. Deliberate subprocess-kill tests exist in the
suite, but these reaps are not individually attributable from the receipt.
The routine suite excludes extended phase4, where the new unset-HOLDIR child
is invoked. These gaps do not justify repeating the broad routine suite.

Freeze exact source commit/tree and tracked blobs, runtime generated inventory,
selftest executable, `bin/hol`, heaps, `hhMonotonic.so`, Holmake, compiler,
Python, process owner and their native dependencies before the following work.
Record actual executable paths/argv/environment, a fresh exclusive output
root, pre/post hashes, capacity and exit/cleanup receipts. Use the reviewed
TASK25 process owner (including descendant cleanup) under independently
reviewed source-bound controls. Fix finite time bounds before execution;
resource controls are the earlier reviewed TASK05 envelope (50/20 GiB disk,
16/8 GiB MemAvailable, 8/4 GiB visible finite cgroup headroom; sample every
second; 512 MiB sampled log threshold). A strict owner failure is preserved,
not relabeled. Generated staged files must be confined to task-owned paths;
no full runtime copy or modification of existing frozen evidence.

1. Unset-HOLDIR: exercise the exact existing `selftest.exe` child branch
   (`HHCONFIG_TEST_ROOT`, `HHCONFIG_ENV_DEFAULT_TEST`, and
   `HHCONFIG_TEST_UNSET_OS_HOLDIR=1`) with OS `HOLDIR` absent. Prepare the
   same hermetic home/config/inventory layout created by `make_fixture` and
   `run_parent`, including their manifest and environment defaults. Pin the
   setup and helper sources first and review their equivalence. Record its
   explicit
   `child has no HOLDIR environment variable` and `evaluation coverage uses
   the compiled HOL root` assertions, actual child exit and owner cleanup.
   Do not set the extended-suite flag or rerun the whole selftest. Proposed
   process timeout 180 s; exact fixture setup and runner require review first.
2. Concurrent output: use tracked `src/holyhammer/debug-output-test`, build
   its `selftest.exe` with the checked-in Holmakefile, then execute its
   `concurrent.py` from that directory. It runs 8 synchronized HOL writers,
   checks unique complete outputs and existing-file preservation, and injects
   a real zero-size-limit write failure. Pin source and generated wrapper/heap
   before executing. Its `TemporaryDirectory` deletes the nine checked files;
   retained evidence is the live assertions, success markers, logs and exit,
   not raw output files. Any byte-retention change requires separate review.
   The script has per-barrier/per-child 60 s bounds; the outer owner timeout
   should be 600 s. Its `finally` kills and waits for direct children; the
   outer owner separately observes and cleans remaining group/descendants.
   Record both scopes without inferring escaped-descendant cleanup from the
   inner controller alone.
3. Interrupt/debug failures: generate a new direct child stage under the
   runtime's `src/holyhammer` using source-bound
   `tools/task05-debug-fault/prepare.py`, pin its manifest and source inputs,
   and compile its derivative `selftest.exe` using the committed Holmakefile.
   Review staged bytes and runtime/dependency identities before running the
   six modes via the source-bound `run.py` controller in a fresh output root.
   Its process groups have 90 s per case; outer owner timeout 900 s, monitor
   resources and preserve all mode logs. This tests an instrumented derivative
   and cannot claim uninstrumented interruption at a chosen instruction.

All stages require an independently reviewed, source-bound execution wrapper;
this plan does not itself authorize a launch. Inspect exact command options,
config precedence, source/runtime closure and generated-input differences when
preparing that wrapper. No benchmark timing or performance claim is implied.
