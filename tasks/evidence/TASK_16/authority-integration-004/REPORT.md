# Corrected restricted imported-binding integration

This epoch preserves integration-003 and its earlier namespace source and
known interruption defects. It consumes the reviewed namespace-lineage-003
source (SHA-256 `30ed2c53ce78603efc50f2e4fa7eaf574e067a0e0c8bd4f8ee1397d15554f552`)
and metered codec epoch016. Exact fixture/codec sources, the patched Context
sources, state0 and pinned boolTheory.dat were hashed before and after the
run; `source-check.log` records matches. Other layered runtime dependencies
are identified in `run.sh`, not claimed as a newly sealed full closure.

The private overlay placed the fenced Context runtime and state0 above the
retained TASK14/13/12/09/07/TASK05 dependencies. Two separately launched HOL
processes exited successfully. The first created and saved a real `D.human`
observation whose saved subject is the reserved internal identity
`@hh16.private.v1/foo` and whose premise is imported `boolTheory.TRUTH`.
The second recreated the pinned private alias lineage and reactivated the
observation. The persisted compatibility descriptor contains the stable
fixture lineage digest; the process-local Context mutation serial is used
only to revoke the live permit. An ordinary same-pointer global
`namespace_tagTheory.foo` saved record remained inactive.

The fixture also passed post-entry private-bind rollback tests for injected
`Interrupt` and ordinary failure, an injected witness Interrupt propagating
through fixture load, ordinary witness failure closing load with subsequent
successful reuse, private alias rebinding revocation, and DB.store_local plus
Context.restore revocation. Fault hooks deliberately raise test exceptions;
they are not production APIs or a proof of every asynchronous interleaving.
The raw two-process output is `run.log`; the tiny snapshot is retained for
review. Epochs 001/002 startup failures and 003's older source remain intact.

This remains a restricted trusted fixture, not general portable authority.
It assumes a trusted initial heap and installation, pinned bool.dat, SHA-256
collision resistance, a private serialized executor and trusted prior-save
bytes. Hashing the file after heap initialization does not prove the preloaded
heap consumed those bytes. It does not implement a complete import closure,
replay arbitrary local histories, authorize ordinary public global bindings,
authenticate hostile saved files, or establish production save/fence semantics.
No R/M or integrated public startup timing was run here. Independent review is
required; TASK16's complete authority and startup criterion remain open.
