# Independent review of the transaction-owned V2 world fence

Reviewed commit `14d3a224e143f3149c876c5501446f1defa46f0d`, parent
`5f8268365e54c923d08c4aefdcf1cfffff686a9c`, against frozen lifecycle
baseline `75ae7a30b9de7f8336c00af716e818ff4d772a13`.

Disposition: one valid fixture correctness finding requiring correction.
No product correctness or completeness issue was found in the bounded
five-file change. This review does not approve an unseen correction.

## Finding F1: pending extension bypasses the new fixture availability gates

Severity: P3, fixture correctness; no production vulnerability identified.

Location: `src/holyhammer/delta-codec-test/hhAuthority.sml:25-30`, especially
the alternative beginning at line 27.

The change adds `available` and `dirty` state and makes capture/current
reject unavailable or dirty observers. However,
`namespace_fence_extendable` falls through from a rejected current check
to its pending-command alternative without checking either new flag.
For an unchanged-generation fence, a pending command with a `NONE`
saved marker therefore returns true even after `fixture_dirty true` or
`fixture_available false`. A same-command saved marker has the same
problem. This is a concrete mismatch with the production observer:
`hhGlobalObserver.sml:240` requires `!active andalso not (!dirty)` in
its extension alternative as well as its current predicate.

This can make fixture-backed persistence/authority tests accept a fence
that production rejects. The nine new world tests do not expose it:
they exercise capture/current, and restore the flags before returning.

Minimal fix: add `!available andalso not (!dirty) andalso` to the
pending-command alternative before its generation/marker checks.
Add an existing-harness assertion that captures a clean fence, begins
a command, observes extension succeed, and then observes extension fail
separately with dirty and unavailable state. Restore both controls and
commit the command afterward. Exercise both the pre-command `NONE`
marker and the same-command marker if convenient in that one assertion.
Keep this assertion in the existing delta codec selftest workflow.

## Product assessment

- `V2World.t` is opaque and private to the already opaque implementation.
  Its only production issuance is in `decode_snapshot_v2`. `SharedWorld`
  carries the context itself; shared owner and certificate entries derive
  their context from that capability. There is no independently supplied
  context/capability pair or new D-context record identity requirement.
- Capture requires a present namespace fence and validates immediately.
  Every shared check rechecks the captured context/environment, snapshot
  key, mutation serial, namespace predicate, conditional authority-live
  requirement, and final environment/serial. `Context.restore` increments
  the serial even when restoring the same snapshot/key. The existing
  physical environment policy is preserved; a general Context identity
  refactor is outside this change.
- Existing before/after checks remain around definition validation,
  kernel symbol activation, certificate use, captured binding receipts,
  row validation, replay, and final publication. Existing certificate
  scopes and captured fact/theorem checks remain. Authority certification
  and its subsequent freshness check retain their ordering.
- The standalone wrapper preserves its independent capture and exact
  callback-before/own-guard/callback-after ordering. An absent outer
  namespace capture selects the existing standalone owner path, including
  a possible later independent capture. No-op and interrupting callbacks
  retain their existing behavior.
- No graph/resource charges, cache admission policy, refund/release
  routines, or interrupt masks changed. New metadata is constant sized
  per transaction. Existing IdentityOwner current closures can retain the
  capability after decoding; later checked use revalidates it. Pure
  immutable identity bytes remain pure. No capability serialization or
  global successful-check cache was introduced.

## Evidence audited

Read the applicable AGENTS instructions, TASK18 task and pertinent plan,
the entire five-file commit diff, relevant callers and issuer/lifetime
paths, production Context and observer contracts, and the actual retained
generated source, harness wrapper, main/child logs and receipts.

Readback verified HANDOFF's SOURCE-002, RESULT-002, change-002.patch and
PATHMAP hashes; every SOURCE-002 file hash; every retained PATHMAP file
hash; all five committed file bytes; and main/child log hashes. The parent
delta source exactly matches the frozen lifecycle baseline. The generated
V2World implementation exactly matches the committed implementation.

The consumed wrapper differs from committed run.sh only in the source
path/stage retention and explicit frozen HOLDIR/heap/no-prerequisite build
selection. COMMAND-002 records the working directory, HOLDIR, timeout,
argv and closed tool session. The main log contains 418 OK assertions.
Each child log contains two OK assertions and a retained exit status 0;
the restart log identifies the saved child it actually consumed.
RESULT-002 records main primitive exit 0. The nine added assertions cover
ownership, restore serial, dirty/write invalidation, pending/committed
commands, conditional authority liveness, absent capture, Interrupt, and
the 3:1 namespace-check reduction with unchanged generic callback counts.

SOURCE001 and its actual passing RESULT-001/log/generated artifacts remain
preserved. Its rejected D-context identity assumption is corrected in
SOURCE002 by context ownership through the source sum. Those earlier
passes are historical evidence, not substitutes for the corrected source.

`git diff --check` passed for the reviewed commit. No build, native test,
profile, benchmark, qualification, or new experiment was run during this
review. Existing functional passes remain valid for their exact frozen
source; the proposed F1 fix needs its own appropriate validation.

There is no latency claim. This functional/source review does not
supersede the prior engineering performance failure or establish full
TASK18 acceptance. Combined integration and the documented normal
workflow remain root responsibilities after corrections.
