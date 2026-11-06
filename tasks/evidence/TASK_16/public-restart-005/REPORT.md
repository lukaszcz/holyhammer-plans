# Public observed-REPL restart fixture

This is a restricted integration experiment, not production restart authority.
A two-process PTY test using the actual patched HOL REPL and the full boss
prelude passed. In the first process, `new_theory` and QUse ran under the
observed compiler, then an ordinary global theorem binding was captured by
`holyHammer.hh_learning_capture` and accepted by `hh_observe_saved`. The codec
saved one active observation. In a fresh process, the same inputs were
replayed, the witness matched, `prototype_load_rebind` reconstructed the
observation, and `holyHammer.nb_set_delta` installed it; public
`hh_learning_state` then reported one active observation. After rebinding the
global name to `TRUTH`, the actual load function rejected the receipt with
`Fail "witness mismatch"` before decoding or installing. The test also sends
two top-level declarations in one input and executes a QUse file with two
declarations. This is one small observation, not a maximum-state or startup
performance measurement.

`stage/` and `repl.py` are the frozen fixture inputs; `pre-run.sha256` records
their hashes and the saved heap hash before the two runs. `save.log`,
`load.log`, and the summary logs show the results. The 104-byte sidecar and
4.3 KiB saved snapshot are retained as fixture outputs, not credentials. The
sidecar contains the witnessed theorem lineage and old session compatibility
string; it and the learned snapshot are assumed trusted as a pair. The code
does not authenticate the sidecar, bind it cryptographically to the snapshot,
or authenticate every observation, document, premise, or live binding in an
arbitrary snapshot. Therefore this adapter must never authorize a production
restore.

The fixed replay assumes a trusted installation, SHA-256 collision resistance,
the reader's trusted bootstrap seal, deterministic replay with controlled
external inputs, and serialized callers. The 44 expected import names are from
a prior diagnostic preflight, not an independently authenticated manifest. The
observer's result lineage includes the normalized statement/hypotheses and
visible tag/dependency data, but does not by itself establish complete local
kernel revision identity. `GlobalObserver.unrestricted_eligible` remains
false. Direct writes to `PolyML.globalNameSpace`, raw compiler executions,
unobserved loader paths, and hook replacement can bypass the observer. An
unreported change followed by restoration cannot be detected: supported use
requires the trusted caller to route all such effects through the observed
interpreter and invalidate authority upon known violations. Freshness checks
are process-local and caller-serialized, not concurrent fencing. The two
commands in one input exercise that case, not all possible lookahead patterns.

The base source tree is the task16-witness current source at aggregate hash
`5ebc99acbef2344f7a6bf2c67f3ae5b65b3e2b7bfd4beeda391e92df040b7be6`
both before and after. The disposable runtime began as a copy of the earlier
observer runtime; current `src`, `tools`, and `tools-poly` were overlaid,
excluding generated build products, then all source mtimes were touched. The
reader and fence patches are from `bootstrap-reader-002` and
`authority-prototype-001`; REPL/QUse and observer are from
`global-observer-003`; codec 062 is from `current-prototype-062/stage`.
Inherited generated files were retained, so this is not a clean-room build.
The changed kernel objects and full boss heap rebuilt; the public preflight
loaded current HolyHammer without the earlier `DB.fetch_in` ABI error.
`public-restart-001/build.sh` initially ran smart-configure and
`bin/build -t --seq=tools/sequences/upto-parallel`; it failed at h4pedant on
long lines in the experimental codec and inherited prototype tests before the
kernel build. That failure is retained in `build.log`. After removing the two
inherited private test directories, `build-continue.sh` ran the same sequence
without `-t` and passed (`build-continue.log`). No claim of a passing global
style or full selftest run is made. Source proposed for main must pass style.

The exact focused commands after staging were:

```
HOLDIR=$RUNTIME ./preflight.sh > preflight.log 2>&1
HOLDIR=$RUNTIME ./heap.sh > heap.log 2>&1
./repl.py save save.log > save-summary.log 2>&1
./repl.py load load.log > load-summary.log 2>&1
```

Here `$RUNTIME` is the configured TASK05 path baked into the private runtime;
the scripts use bwrap to bind the isolated runtime and `/tmp` there. Preflight
and heap output paths are intentionally fixed private paths and must be
recreated before replay. The `public-restart-002` and `003` PTY experiments
were interrupted because their driver waited for a second prompt after two
commands on one line; `004` saved/restored but its extra state-identity assertion
failed. Epoch 005 replaces that assertion with the direct, specific rejecting
load test. Earlier logs are preserved.

## Evidence receipts

`pre-run.sha256` was recorded before the epoch 005 save/load runs. It covers
fixture sources, the runner, and the then-existing temporary heap; it is not a
signature or an authentication of the saved snapshot or test results. That
temporary heap has since been removed, so its recorded hash cannot now be
independently rechecked. `fixture-outputs.sha256` was recorded after the runs;
the retained copies of the snapshot and sidecar match those output digests.
`SHA256SUMS` is a retrospective inventory created after the runs and covers
the retained epoch 005 evidence and the supporting epoch 001 build artifacts.
It does not establish that the files were sealed before execution.
