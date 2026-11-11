# TASK05 runtime preservation audit

Read-only inventory after TASK05 landed. No runtime has been removed. Apparent
byte counts from `du -sb` are 248,253,685 for `task05-runner-worktree` and
1,154,036,895 for `task05-integration-002`; these are not guaranteed reclaimed
block counts. The runner is branch `task05-runner-current` at
`bef72de517d6f498d91e5380fcb3add1bcb94fc5`. Integration is anchored by
`task05-qualified-runtime` at `dcd9219fb78fb02882c2d50a537c7e041f7b75e7`;
its tracked tree matches main's landed `061f00517` exactly.

The JSON inventories record each Git-ignored and untracked regular file's mode,
size and SHA256 and each symlink's mode, size and literal target; links are not
followed. They contain 928 entries for runner and 9,130 for integration. They
are evidence of the observed state, not backups of all content. Inventory
SHA256s:

- `task05-runner-worktree.json`:
  `5cae6c74d6eebb25b6bd41b6286a73c76fcd93381d0338347e0dd394d8f7c5b9`
- `task05-integration-002.json`:
  `01e88d06b096b13b2b0bcbf87005398429642da89fa573eee25deee2b747b3a3`

Runner had clean ordinary Git status, 650 ignored files and 278 ignored links;
its partial configured runtime and logs derive from the first build attempt.
Integration had 22 untracked regular files, 7,317 ignored regular files and
1,791 ignored links. The untracked files are three generated fixture stages,
`hhMonotonic.so`, and three bytecode caches. The latter are reproducible and
carry no source evidence. Three stages contain transformed source, manifests,
Holmake descriptors and small wrappers. Stage 001 supports a failed run, 002
and 003 passing runs; the hashes and original paths are in phase authorities.
No other user untracked files appeared in this snapshot.

To retain material evidence without copying heaps or an entire runtime,
`preserved/` contains all ignored regular files ending `.log` and all regular
files under `.hol/logs` regardless of suffix from both worktrees, every
inventoried regular file under fixture stages 001–003,
and `src/holyhammer/hhMonotonic.so`. Fifteen runner and 562 integration files were
copied (1,598,809 apparent bytes total including directories). Each input was
checked against the inventory for type, mode, size and SHA256 before copying;
the copy hash was verified. The `*-preserved.json` files map their original
relative paths to hashes. Existing `z3style-run-001/holyhammer-selftest.log`,
all owner receipts, phase logs, authority inventories, and failure diagnostics
remain in the TASK05 evidence tree. Tracked source can be checked out at its
anchored commit; fixture source and raw stage artifacts are also retained here.

This preservation supports inspection of accepted and failed evidence. It does
not recreate the original running environment, exact heap/native binary bytes,
absolute executable paths, process state or every generated non-log output;
rebuilding a runtime is a new build, not byte-for-byte replay. Frozen runtime
hashes remain in the authorities and inventory, rather than copied executables.
The retained exact fixture paths inside manifests are historical paths, not a
claim that the relocated copy can be launched as-is. Any future test must
freeze and validate its own runtime and dependencies.

The runner runtime may be considered for removal after independent review,
confirming the inventory and preservation still match current files, branch
retention and no active consumer. Do not remove the integration runtime while
TASK06 is assessing its use. Its removal additionally requires TASK06 release,
independent review of this preservation, and an immediate status/inventory
recheck. Preserve both worktrees if any new or unexplained data appears.

## Current cleanup status

After the inventory and preservation described above, the runner worktree was
removed; its path is absent and its `task05-runner-current` branch still points
to the recorded commit. The only remaining registered or top-level
`.agent-files/task05*` worktree is `task05-integration-002`. Its detached commit
remains anchored by `task05-qualified-runtime`. TASK06 has released it for now
but may need it for affected tests, so leave it intact until explicitly
released for cleanup and after the preservation receives independent review.
All earlier byte counts and inventories describe the state before removal.
