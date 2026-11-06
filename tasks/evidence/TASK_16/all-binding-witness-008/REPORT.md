# Exact-entry and interruption regression

This frozen epoch extends the small, trusted-replay experiment documented in
`../all-binding-witness-007/REPORT.md`. It does not change its trust boundary
or establish maximum-state startup performance. The first process saved the
three-observation fixture. A fresh process independently reconstructed the
expected state and restored the snapshot. `prototype_fixture_entries` matched
exactly across every returned field, including document and observation keys,
compatibility, schema, subject, features, premises, provenance, usage bytes,
retained provenance, inactive reason and effective premises.

A regression-only hook then queued a real thread interrupt immediately after
the authority loader's codec reconstruction. The interrupt propagated to the
caller; the authority test hook and codec restore hooks returned to their
previous values; a caller-owned publication reference remained empty; and a
subsequent normal restore again matched every fixture entry. This verifies the
fixture caller's assignment is not reached after the injected interruption.
It does not test public `holyHammer.nb_set_delta` publication or provide an
atomic installer.

`stage/` contains the frozen source and test. The source adds only the
regression hook/API and corresponding assertions to epoch 007. The
`fixture-build.log`, `save.log`, and `load-interrupt.log` retain the commands'
outputs. `pre-build.sha256` was recorded before the isolated clone was built;
`pre-run-heap.sha256` was recorded after heap build and before save/load.
Their check logs verify the still-existing inputs and heap at evidence capture
time. `SHA256SUMS` is a retrospective inventory, not a pre-run seal. The
small snapshot and receipt are test outputs, not credentials. The disposable
heap cannot be independently rehashed after runtime cleanup.

The runtime was a reflink clone of the epoch 007 private runtime; only
`AllBindingAuthority.sml` and `selftest.sml` were replaced, followed by
`fixture-build.sh`. It used the already-built early reader and Context fence;
no kernel source changed. The commands, run serially, were:

```
HOLDIR=$RUNTIME ./fixture-build.sh
HH_ALL_MODE=save ./run.sh
HH_ALL_MODE=load HH_ALL_SCENARIO=interrupt ./run.sh
```

`$RUNTIME` is the configured TASK05 path, overlaid via bwrap with the private
clone. The scripts use `/tmp/task16-interrupt-current` and
`/tmp/task16-interrupt-tmp`; the original epoch 007 runtime was not changed.
The earlier global style/selftest limitations, trusted receipt, controlled
replay, no raw-bypass, caller serialization and signature-lineage assumptions
continue to apply.
