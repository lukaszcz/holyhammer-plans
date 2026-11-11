Source scope CLEAR for d64f90b20c689d0886dda98b36bb05b12bbc2763 →
717e48f591b2ea7b13b1e59efbcab7fc3f582483. This is preparation, not a
Task18 acceptance or permission to start Task19.

The prior529b assessment's172 paths reproduce exactly (104A/68M). Only the
28-path529b→717e delta was inspected here. It adds17 codec fixtures/oracles and
modifies11 paths. Three modified paths were outside the prior change set:
HolyHammer CLAUDE.md/README and TheorySHA256.sml. The final source scope is
192 paths:121A/71M,152 HolyHammer and40 qualified core/AI/loader paths.
There are no deletions, renames or type/mode changes. Final modes are181
100644 and11 100755. SCOPE.json binds exact old/new Git blobs and modes;
PATHS.nul is the exact192-path installation/staging scope.

New production hunks are bounded Task18 work: immutable-world capture
invariants, closure-free layout visits, exact owned restore debit calls,
bulk dependency indexes, integer feature normalization, native SHA with the
limb fallback, packed validated term cells, and owned scalar replay fusion.
Tests/oracles and ordinary mandatory fresh-process training views cover those
changes. The unsuccessful metadata memo has no net remaining production
change. No Task19 retirement, platform deletion, selector removal, prover/
evaluation cleanup or experiment resumption is included. Public signatures
are unchanged within this narrow delta. Existing component source/actual
reviews remain authoritative; this scope review does not requalify them.

Root and HolyHammer AGENTS.md retain identical120000 blobs targeting local
CLAUDE.md. Only HolyHammer's local Testing documentation changes. The whole
training-view function remains unchanged; mandatory selftest.log depends on
its fresh-process log, with the same4GiB/GC1 and explicit extended selections.
Core SHA changes preserve the digest API and16MiB bound. There are no new
source-mode/symlink concerns or unrelated paths in the inspected delta.

Actual read-only MAIN preflight passed: HEAD is exactd64, tracked worktree and
index are clean, every modified raw blob matches its base, all121 addition
paths are absent, and no target parent is a symlink. Other untracked files
were neither enumerated nor changed. Recheck these conditions at landing.

Exact-blob installation recipe (INERT; root executes only after acceptance):

1. Load SCOPE.json, assert MAIN HEAD/base and clean tracked/index state,
   recheck addition absence, modified base blobs and safe parent directories.
   Keep A/consumed source frozen; install from final Git objects, not A's
   generated build tree. Pre-read all192 new blobs before the first write.
2. For each entry, create its needed parent directories, write the new Git
   blob to a uniquely named temporary regular file in that parent, set the
   stored100644/100755 mode, then atomically replace only that scoped path.
   This avoids checkout filters and preserves exact bytes. No changed entry
   is a symlink; unchanged AGENTS links must stay untouched. Never remove
   unrelated files or copy whole source directories/build outputs.
3. Read back those192 files against the declared new Git blobs/modes and
   verify both unchanged AGENTS targets/types. Stage only PATHS.nul using:

       git -c gc.auto=0 add --pathspec-from-file=PATHS.nul --pathspec-file-nul

   Compare staged old/new blobs/modes to SCOPE.json before the MAIN commit.
   Keep task progress/handoff evidence updates scoped to their nested repo.

No installation, staging of source, MAIN commit, native run, new worktree,
heap copy or repeated runtime/source qualification occurred in this review.

Stop-time reviewed update: final candidate is now 45250d08c6c06a40e3e3cfe998e046ce3721a40c. Only the seven-path 717e→45250 control-length delta was composed: four new codec fixtures/oracle plus D, run.sh and logical-controls-inject.py. No mode/type/deletion change. Final installation scope is 196 paths (125A/71M; 156 HolyHammer/40 qualified other; 185 regular/11 executable). Prior 717e assessment remains in Git history. This update does not repeat its source review. Unfinished subtree work is excluded. Task18 acceptance remains OPEN; this is a partial source landing recipe. The earlier clean/absent-additions preflight is historical: root MAIN installation was already in progress during this metadata update. No source files were changed by this agent.
