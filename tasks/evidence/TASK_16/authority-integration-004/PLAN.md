# Corrected restricted imported-binding witness fixture

Preserve integration epochs 001-003, including the old NamespaceWitness source
and its known interruption defects. This epoch consumes independently reviewed
namespace-lineage-003 source and reviewed metered codec epoch016. It uses the
same pinned bool.dat root, reserved `@hh16.private.v1/foo` subject, explicit
private schema, imported boolTheory.TRUTH premise and patched Context fence.
Persisted fixture compatibility is the stable pinned namespace lineage digest,
never the process-local fence value. The exact source, patched runtime state0,
Context files and fixture input are hashed before and after the run.

One isolated overlay runs a fresh save process, then a distinct fresh load
process. Both must pass the prior exact active/inactive/global-scope and
mutation-then-restore checks. In the load process inject Interrupt and ordinary
failure after the private bind entry changes, requiring rollback of version and
continued permit freshness; inject both kinds into permit resolution during
fixture load, requiring correct propagation/fail-closed behavior and a later
successful load. All fault hooks are test-only. Do not discard or retry failed
processes. No R/M timing here.

This is a deliberately restricted fixture under trusted installation/initial
heap, pinned imported file, private serialized executor and trusted saved-file
assumptions. Reading bool.dat after heap initialization does not authenticate
what the heap consumed. It does not certify ordinary public global names, full
import closure, arbitrary local events, or a public portable restart. SHA-256
collision resistance is an explicit assumption. No production save, power-loss
or startup-budget claim follows from this test.
