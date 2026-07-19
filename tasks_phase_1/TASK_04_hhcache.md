# TASK_04 — `hhCache`: SHA-1 keyed result cache with LRU bound

## Context

This task is part of Phase 1 of the HolyHammer–Sledgehammer parity
project (parent plan `.agent-files/PLAN_sledgehammer_parity.md`;
phase plan `.agent-files/PLAN_phase_1.md` — read it first).  The
project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on the standing
whole-stdlib harness.  Phase 1 builds the scheduler core; its gate
is a full-corpus 30 s schedule run beating the Phase 0 portfolio
union (9,507 / 8,050 of 24,721).  The cache makes the multi-day
gate runs resumable and re-runs incremental.

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

New module `src/holyhammer/hhCache.sml/.sig`.  Implements plan
§3.4 exactly (owner decision P1-5: reuse the in-tree
`src/portableML/SHA1`, a recorded deviation from the parity plan's
SHA-256 text — do not "fix" this back).

## Steps

1. Read plan §3.4 and skim `src/portableML/SHA1`, the JSON library
   (`JSONPrinter` from Phase 0), and `hhProver`'s `run_result`.
2. Key: `SHA1.sha1` of the concatenation of prover name, probed
   version string (`""` if unknown), the argv list with the
   problem-path element replaced by SHA1 of the problem file
   *content*, and the problem content hash again as a separate
   field.  Consequences the tests must pin: moving the problem
   file never misses; changing timeout/options/content always
   misses; a prover binary bump (new version string) misses.
3. Layout: `<cache_dir>/<key>` (flat), one JSON object per file
   via `JSONPrinter`: `{szs, used_axioms, time, version}` —
   returned as a `run_result` with `output_file = ""`.
4. API: `lookup : hh_options -> key_parts -> run_result option`,
   `store : hh_options -> key_parts -> run_result -> unit`,
   `prune : hh_options -> unit` (called once per schedule
   invocation when enabled: if entry count > `cache_max_entries`,
   delete oldest by mtime down to 90 %), plus `key_of` exposed
   for tests.  `lookup` touches the file (mtime = LRU clock).
   Corrupt/unparsable entries are deleted and treated as misses —
   never fatal.
5. Timeout results *are* cached (argv includes the timeout, so a
   longer rerun misses correctly).  Enabled by `cache = true`
   (default off interactively, on in the harness — enforced by
   callers, not here).
6. Selftests (hermetic, temp cache dir): key stability and
   normalization (same content at a different path hits;
   different timeout misses; different version misses),
   round-trip store/lookup, corrupt-entry recovery, LRU prune
   order, bound enforcement to 90 %.

## Acceptance criteria

- All selftests above pass with no prover binaries; no key
  collision behaviors beyond §3.4's intent.
- `prune` deletes oldest-by-mtime down to 90 % of
  `cache_max_entries`; `lookup` refreshes mtime.
- `bin/build -t --seq=tools/sequences/upto-parallel` green;
  `tools/h4pedant` clean.

## Dependencies

TASK_01 (`hh_options`: `cache`, `cache_dir`, `cache_max_entries`).
