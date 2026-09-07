# TASK_09 handoff

Completed captured learning-base extraction and concurrent, resumable
publication. Astra approved all acceptance criteria and all R1–R6/P7 fixes.
Main-repository commit: `460b66e9d`.

## Interfaces and behavior

- `hhLearnBase.capture_theory` extracts all `DB.thy_in` rows in source order
  from one supplied `Context.t`. Rows retain their raw dependency IDs, counts,
  completeness, classification, canonical features, documents, witnesses,
  proof source, and resolved and unresolved dependencies.
- A generation captures one runtime closure and constructs one immutable
  dependency index for the whole view. The first row for a dependency number
  owns all aliases; its unique `DB.lookup_in` result and captured freshness
  determine resolution, with no fallback to a later alias.
- `hhLearnBase.generate` returns `Generated`, `Resumed`, or per-theory
  `Failed` statuses and an honest aggregate `complete` flag. Resume requires
  both a validated complete artifact and an equal manifest entry.
- Artifacts record the owner, reconstructed revision descriptors and parents,
  extractor compatibility, all evidence rows, and an exact body digest plus
  completion trailer. Decoding validates canonical framing, digest, header
  revision, exact one-fact/document/proof row relationships, compatibility
  scope/mode/witness/extractor, and dependency scopes. Immutable filenames
  include the full content digest.
- Publication prepares and validates temporary files outside the lock, then
  uses `hhPosixFS.with_advisory_lock` on a stable manifest lock to re-read,
  merge, validate/install, and atomically replace the manifest. Temporary and
  manifest renames are followed by directory `fsync`; artifact replacement is
  allowed only after exact completed-byte equality under the lock.
- `hhPosixFS` is the small reusable POSIX adapter for directory creation,
  exact reads, validated same-directory temporary files, atomic publication,
  and advisory locking. PID-plus-counter temporary names are unique inside a
  process. A process-local mutex serializes thread writers, and the existing
  lock parent is physically canonicalized before opening; errors propagate.
- `Type.uptodate_type_in`, `Term.uptodate_term_in`, and
  `Theory.uptodate_thm_in` provide captured-context freshness in both kernels.
  The theorem API owns current and replayed axiom registries and checks axiom
  conclusions with the same captured context. Live wrappers snapshot once.
- `src/holyhammer/basedata/` is ignored so default generated artifacts cannot
  enter source control.

## Acceptance coverage

The sealed parent/child fixture supplies definitions, axioms, genuine shared
dependency IDs, ordered nonempty dependencies, and a binder-clash witness.
Selftests compare captured rows with live uncached feature and dependency
APIs, verify classes, ordinals, canonical aliases, exact raw/human ordering,
and stale-first no-fallback resolution. Recomputed-digest malformed rows,
corrupt and incomplete files, unreadable immutable artifacts, open-theory
isolation, and both negative resume cases are covered.

Fresh HOL processes use direct and symlink/`..` spellings while racing
creation of one absent output root and publishing the fixture plus another
theory. Standard-kernel writers preserve two feature
variants of one revision; experimental-kernel writers correctly deduplicate
their identical variant. Parent-side nonblocking waits have deadlines,
terminate and reap timed-out children, and assert completed artifact bytes are
unchanged after a repeated writer. Snapshot tests retain a context across
type, constant, binding, and axiom changes and exercise all three `_in` APIs.

## Final review-fix validation

- Helper-absent `../../bin/Holmake selftest.exe`: status 0 and recreated
  `base-process.exe`, `/tmp/task09-r1-target-build.log`.
- Standard focused harness before switching: status 0,
  `/tmp/task09-fixes-run14.log`.
- Before the experimental switch:
  `cd src/bool && ../../bin/Holmake clean`, status 0,
  `/tmp/task09-fixes-clean-before-exp.log`.
- `bin/build --expk -t --seq=tools/sequences/upto-parallel`: status 0,
  `/tmp/task09-fixes-build-exp.log`; preserved HolyHammer output is
  `/tmp/task09-fixes-selftest-exp.log`.
- Before restoring standard:
  `cd src/bool && ../../bin/Holmake clean`, status 0,
  `/tmp/task09-fixes-clean-before-std.log`.
- `bin/build --stdknl -t --seq=tools/sequences/upto-parallel`: status 0,
  `/tmp/task09-fixes-build-std.log`; preserved HolyHammer output is
  `/tmp/task09-fixes-selftest-std.log`.
- After the final raw-dependency closure validation, the focused standard
  harness passed (`/tmp/task09-fixes-final-focused-std.log`) and the required
  final `bin/build -t --seq=tools/sequences/upto-parallel` passed
  (`/tmp/task09-fixes-final-build-std.log`); its preserved HolyHammer output
  is `/tmp/task09-fixes-final-selftest-std.log`. The earlier experimental
  broad run predates only this format validator, not extraction, generation,
  locking, concurrency, or kernel-dependent feature behavior.
- The unchanged kernel freshness APIs retain their earlier standard and
  experimental snapshot status-0 evidence in `/tmp/task09-snapshot-std2.log`
  and `/tmp/task09-snapshot-exp.log`.
- Final `tools/h4pedant/h4pedant`: status 0,
  `/tmp/task09-fixes-final-pedant.log`.
- Final `git diff --check`: status 0,
  `/tmp/task09-fixes-final-diff-check.log`.

The checkout is restored to the standard kernel. No implementation,
validation, or review finding remains. See `REVIEW_09.md` for final approval.
