# TASK17 integration iteration 002

Using the same configured runtime and commands as integration-001, the
reviewed ordinary-context fix was copied into the integration worktree and
runtime. The tested `hhLearnDelta.sig` SHA-256 was
`a5e551f90b04382e7a6bfb2067bd92026401784dcb838d32f83cc798b909353d`;
`hhLearnDelta.sml` was
`4cb45e1d40397b4212103b59a1b441d59d19b8719926f0077739870206c54d72`.
Inputs were frozen while each harness consumed them.

The declared `src/holyhammer/nb-test` selftest, run with `hol.state.min` and
`HOLDIR=/tmp/task17-authority-fix-kernel`, passed the prior
`extend_context` failure point but failed later at `legacy public selects equal-sequent alias`. The failure is reproducible in the declared working
directory and remains open. See `task17-nb-fixed-001.log`.

The affected `delta-integration-test/run.sh` and `run-restart.sh` fixtures
both passed against this source. The first uses the test-only authority and
covers grouped persistence, exact NB counts and rankings, and publication
failures. The latter uses the real authority and `mlThmData` across five
fresh processes. Their outputs are retained in the corresponding
`task17-integration-*-fixed-001.log` files. No broad build was rerun.
