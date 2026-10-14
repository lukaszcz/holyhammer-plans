# TASK_04 — Canonical identities and revision scopes

Plan package: W2. Plan sections: §§2, 5.1–5.2, 8.2–8.3, 12.1.
Depends on: [TASK_03](TASK_03_captured_features.md)
Unblocks: TASK_05

## Context

Phase 4 makes HolyHammer learning reusable across sessions: generated
per-theory base evidence plus a revision-compatible user journal feed
immutable models and disposable integer/model caches. The whole plan
adds incremental human-proof learning, asynchronous learn/reset/relearn
controls, a checked minimized-proof consumer for Phase 5, and isolated
chronological evaluation with measured whole-stdlib readiness.
Every distinct eligible proof counts once; canonical strings and exact
identities preserve evidence across cache changes. Live hammer-proof
production remains Phase 5 work, and selector constants stay unchanged.

All work in this task must advance those goals. The ultimate plan goals
are **not this task's acceptance criteria**; use the Acceptance section
below. Source: [Phase 4 plan](../PLAN_phase_4.md).

## Read first

Read the plan's §§1–4 and this task's sections above; then:

- TASK_03 extraction/fingerprint contract.
- `src/holyhammer/hhLearn.sml` structural encoding and public signature.
- `Dep`, `Theory.hash`, existing in-process SHA-1 support.

## Scope

- Introduce `hhLearnData.sig/.sml` with abstract theory-revision,
  fact, goal, feature-variant, and document identities.
- Factor the existing framed structural encoder out of `hhLearn`;
  preserve `structural_goal_sha1` and its schema compatibility wrapper.
- Encode qualified saved names within owner revisions and parent closure;
  dependency numbers remain metadata. Tag the ur-theory special case.
- Encode full local assumption sets/conclusions with normalized bound
  positions and assumption ordering, preserved free/type variable names,
  and relevant symbol/type revision scopes. Namespace/local identity
  must not collide with saved identities.
- Include exact binder-preserving input, extractor schema, witness, and
  resulting canonical features in applicable variant/document identity.
  Use versioned SHA-1 as an index with exact canonical equality, never
  as sole proof of identity. Do not approximately alias saved/local goals.

## Acceptance

1. Existing structural digest behavior is unchanged through its wrapper.
2. Adversarial tests distinguish revisions, hypotheses, types,
   same-base-name constants from different theories, and local/saved
   kinds; alpha-equivalent goals share structural identity while
   different feature inputs can retain distinct variants.
3. Digest-collision/index-match fixtures require exact equality and reject
   inconsistent canonical data. Types support TASK_05 without ad hoc IDs.

## Execution and handoff

- Use the Phase 0–3 interfaces at the plan's baseline
  `ff9c30e5196532918da5edd54745f6244dda3717`. Branch implementation
  work from `origin/develop`, incorporate required predecessors, and
  target `develop`. Do not change HolSmt or inference/serialization rules.
- Give new modules signatures and required build dependencies. Land
  meaningful tests with the implementation, through directory
  `selftest.sml` harnesses, not SML piped into `bin/hol`.
- Follow the change and milestone policy in plan §§12.0 and 12.3.
  Batch related edits, then run narrow harnesses for changed behavior
  with the correct heap band. Keep source/tests frozen during execution.
  Retain passing evidence for unchanged dependencies; repeat broad or
  expensive checks only when a change or failure invalidates it, or
  required coverage is missing. Check changed-file style/whitespace.
- Work within one 200k context: read the listed contracts and relevant
  source regions; keep bulky logs and resumable run state on disk.
  Implement only this scope. Record interfaces, commands, results, and
  outstanding blockers in a compact handoff; do not absorb later tasks.
- Update [PROGRESS.md](PROGRESS.md) when status changes. On landing,
  add exactly one completion-log line for this task with commit or
  evidence reference, then recompute dependency statuses and next task.

