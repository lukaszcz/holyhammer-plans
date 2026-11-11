# TASK03 recovered semantic evidence — preparatory

**Resource correction:** the 012 invocation passed `--maxheap=1024` to the
generated `selftest.exe` shell wrapper, which does not forward its arguments.
The semantic results remain recorded, but this run does not establish a 1 GiB
HOL heap cap and must not be reused as bounded-capacity evidence. The same
limit applies to fixture-execution-002; see [the source audit](HEAP_BOUND_FINDING.md).

This records the new independent runtime, not recovery of the historical
runtime described in the old handoff. TASK01 and TASK02 are accepted; TASK03
is unblocked and in progress, but not accepted. No timed benchmark or
full-profile observation was
made; no performance conclusion follows.

The isolated worktree `.agent-files/task03-recovery-007-worktree` is based on
local `origin/develop` commit `4412c61b667836afeb6402f6be20b03a771a4692`,
tree `faff690078e22de4b9ee67106332f8016851ab81`. Seven reference files are
bound in [preparation receipt](recovery-007-preparation-002/COMPLETED.json).
They are uncommitted preparatory harness source; this does not establish
that the missing historical fixed inputs have been recovered.

- The bounded configuration and clean `bin/build -t
  --seq=tools/sequences/upto-parallel` ran in 007. The integration process
  exited zero, reported `Hol built successfully` and cleaned its process group
  ([exit](recovery-build-007/integration.EXIT.json),
  [log](recovery-build-007/integration.log)). The 007 recipe itself failed
  its subsequent overly restrictive generated-output audit. That failure and
  all earlier failures remain retained; the later continuation requalified
  its recorded source, tools and outputs rather than rerunning the build.
- Reference `Holmake` compilation in continuation 004 exited zero with a clean
  owned process ([exit](recovery-007-continuation-004/compile.EXIT.json),
  [passed](recovery-007-continuation-004/compile.PASSED.json)). Its output
  inventory is bound by continuation 012 before reusing the compile.
- Continuation 012 checked retained authorities, generated inputs and link
  targets, constructed the reviewed declared runtime graph, and ran
  `selftest.exe --gcthreads=1 --maxheap=1024` without `HHREF_*` variables.
  The owned process exited zero and cleaned its group; all 12 independent
  semantic markers passed and no `HHREF ` measurement events appeared
  ([selftest](recovery-007-continuation-012/selftest.log),
  [exit](recovery-007-continuation-012/selftest.EXIT.json),
  [completion](recovery-007-continuation-012/COMPLETED.json)). Checks include
  scoring, input-sensitive ties, duplicate/alias behavior, dependencies and
  natural/matched parity. This run displayed 5,302 natural theorems, which
  is not asserted identical to the older fixture runtime's 5,301.
- The 012 walker and its negative tests passed for the source-bound finite
  explicit-argument table and theory triplets
  ([test receipt](recovery-007-continuation-negative-012/EXIT.json),
  [classification](GRAPH_SURVEY_CLASSIFICATION.md)). This is a conservative
  declared graph, not proof of all dynamic opens or general loader fallback.

The [pre-selftest graph](recovery-007-continuation-012/runtime-before.json)
is retained. The continuation recomputed the graph after selftest and compared
it in memory with the before graph; completion implies equality under that
implementation, but no separate post-selftest graph file was written. The
generated input inventory after selftest is retained separately. Current
generated modes were baselined for the continuation; historical generated
modes were not recorded. Unseen cgroup ancestors remain unknown. Earlier
historical logs and fixed-input identity copies are not evidence that their
lost runtime and original fixed files still exist.

Independent review is required before relying on this preparatory evidence.
Predecessor acceptance, fixed-input reconciliation, actual labelled fixture
workflow and the remaining TASK03 criteria must be satisfied separately.
