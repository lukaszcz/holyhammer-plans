# Fixed current M fixture creation

One untimed creation process succeeded. It used the reviewed source builder in
`../max-current-source-004/stage`, the fixed 8192-row workload and feature
checks, and the separately pinned current 286-event import order and bootstrap
root. It constructed observations from current imported kernel theorems and
computed the full-field entry and count/reference-frequency oracle from that
source state before writing or restoring a snapshot. It did not load or rebind
the historical M snapshot.

The retained outputs are:

- `current-M.snapshot`: 107,566,773 bytes, SHA-256
  `7ccda6360cae4123908b877e4dbbd8fa5265a5b150a9095a75596e6bc523c36f`.
- `current-M.receipt`: 9,086,477 bytes; its parsed binding inventory contains
  8,534 distinct qualified imported bindings from 120 theory names.
- `current-M.oracle`: 1,407 bytes, including the pinned bootstrap root, fixed
  workload digest, exact target theorem identity and independent source-state
  entry and count digests.

`create.log` records the successful builder output and
`fixture-outputs.sha256` records all three hashes. `inspect.py` and
`inspection.log` are a read-only structural check: the receipt's declared
snapshot digest matches the emitted snapshot, its bootstrap root matches the
pinned root, the inventory has unique ordered imported names, and the oracle's
root, workload, goal and digests match the emitted source data. This does not
perform an independent authority validation or restore. The builder enforces
8192 accepted, active documents internally; no target restore or comparison to
the oracle has yet occurred.

`create.sh` is the exact runner. It was invoked once, using fixed output paths,
the fixed input files and the preflight heap. The runner does not assert that
output paths are absent or exclusively created, and no pre-run absence receipt
was retained, so their prior absence is not established by the evidence. The fixed input, source and
heap checks were recorded before execution; post-run checks confirm those
retained files still match. `runtime-source-check.log` compares the source and
relevant authority/reader/Context sources in the retained runtime to their
reviewed stage files after the run; it is not a pre-run seal. The pre-run
`cmp` of source fixture files was also performed before launch. `SHA256SUMS`
is a retrospective inventory of this directory, not an authentication of its
inputs or outputs.

The source builder, oracle encoding, fixture assumptions and prior narrow tests
are documented in `../max-current-source-004/REPORT.md`. The pinned import
order came from a diagnostic preflight and is a trusted current-installation
fixture, not independent historical authority. Trusted builder and receipt
storage, authenticated installed loader/library, deterministic replay,
controlled inputs, serialized callers, immutable files and SHA-256 collision
resistance remain assumptions. Unknown raw namespace/loader mutations and
unproven local theory lineage remain unsupported. No full restore, public
publication, selection, selection check/resolution or startup timing has been
run. The timing driver and the generated fixture require independent review
before use.

The three output files in this evidence directory are the owned fixed fixture
and must be retained through the max experiment. The disposable runtime is
`/tmp/task16-max-source2-current`, with preflight heap in
`/tmp/task16-max-source2-tmp`; the parent agent owns their eventual cleanup
after the reviewed consumer uses them. The unrelated authority runtime remains
at `/tmp/task16-all-binding-current` and `/tmp/task16-all-binding-tmp`.
