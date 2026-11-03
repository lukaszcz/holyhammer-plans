# TASK03 harness recovery draft

This is preparatory source, not accepted TASK03 evidence. TASK01 and TASK02
remain blocked; do not launch new timing samples or a full fixed profile.

The independent worktree starts at `4412c61b667836afeb6402f6be20b03a771a4692`,
the local `origin/develop` observed during preparation. The six original
harness files were taken from historical `task03-reference-harness` commit
`423ba83deec24678d339011b858a2df9c8415307`. The revised driver pins the new
develop commit and records the actual runtime HEAD, requiring that HEAD to
descend from the pin. Its source audit also checks every listed reference
implementation and signature against both that commit and the historical
`cccaa27d7099cbadc886983020cbe745db7793f3` reference; a mismatch fails closed.
A Git diff of those listed paths showed no source changes between the two
commits. This does not establish that either runtime heap or its full dynamic
theory closure is identical.

Draft changes retain the original SML scoring adapter and fixtures. The Python
driver adds the pin and ancestry guard, binds the executing harness to the
declared runtime, rejects missing required roots and object edges, and checks
success receipts against their plan, start history, event sequence, resource
record and hashes of log, audit and resource outputs. Its tests cover real
isolated Git ancestry and source drift, missing dependencies, mismatched runtime
roots, and inconsistent prior receipts. A source/output hash stored with its
own receipt detects accidental drift but is not authentication against a
writer able to rewrite both; caller serialization and trusted evidence storage
remain assumptions. The declared object graph and `ldd` list do not prove a
complete dynamically opened-file closure.

The first nine focused Python tests passed under the source identity recorded
in `tasks/evidence/TASK_03/recovery-python-001/`; subsequent review fixes
changed driver/test source, so that receipt does not validate this revision.
No new sample, runtime freeze or HOL build has been performed. The old
runtime and raw plan paths remain absent, and prior receipts remain historical.
The retained fixed-theory/readiness projections are useful candidates, but
the original suite/inputs files are missing and reconstructed metadata is not
their byte-identical recovery. Decide and independently verify fixed inputs
before any future benchmark, using the accepted contract and without silently
substituting data.

Before acceptance, a source-bound clean build is mandatory: the executable
must be demonstrably built from the reviewed SML sources and exact pinned
dependencies, in an isolated clean runtime, with compiler, heap, generated
objects and loader closure identities recorded and independently verified.
Locating `selftest.exe` in the same directory as source is not provenance.
After predecessor acceptance and an allocated build lane, freeze the exact
source and test files; record compiler, dependencies, runtime and input
identities, resource preflight, working directory, command/exits and retained
failure logs. Run the harness's `selftest.sml` through its Holmake target and
the focused Python driver tests, then obtain independent review. A new runtime
requires its own predeclared, outcome-independent qualification; fixture tests
are not baseline or performance certification. Reuse applicable earlier
coverage only when its exact consumed identities still apply.
