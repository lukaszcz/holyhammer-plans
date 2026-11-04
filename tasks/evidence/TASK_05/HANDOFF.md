# TASK05 evidence manifest

TASK05 landed in main commit `061f00517`. This is a scoped evidence inventory.
Paths below are
relative to this directory. The candidate source is integration worktree
`task05-integration-002`, commit `20bf57b1ff6e3cdc86fd464709e147bc67c65d9c`,
tree `17894c4690b675be460f25191da0d734fc183720`. The later documentation-only
handoff edit is not part of that commit. The independently reviewed fault-run
authority `targeted-fault-run-authority-002.json` has SHA256
`31267075bd821e9d0c827563a334fbaa8eba0921e00e85243fc2cfb0bae91eda`;
it records source index, complete generated/runtime inventory, selected tools,
environment, staged objects and predecessor receipts. Its source index SHA256
is `359cab1b4ddc7935faafc593005daf72d2a709f9e316f557f587da273dcb9745`.
Selected bootstrap SHA256s: `bin/hol` `12773bb444d383c58f6bb187da58d54c1a65eb7e02f513fb5bb03d611caf1777`,
`bin/hol.state` `a554c13e624a19f929c7b5a5330cdbf982d8e0a364afa1932e823d596e92e46f`,
`bin/hol.state0` `2f3a14d6b2dc3d455bbd387cd6516ea6d9c03090750b04b08cc1816e0a2908c9`,
and `bin/Holmake` `f3510d1fecdeeddd35dc57b5dcb4ff605060d0254dc1ee3d8242da3989f29bd5`.
The authority contains exact identities and native dependencies of the selected
E and Z3 frontends; these are specific to this runtime, not portable defaults.

- `z3style-run-001/integration/`: incremental `bin/build -t
  --seq=tools/sequences/upto-parallel` leader returned 0 and routine
  HolyHammer selftest succeeded. `z3style-authority-001.json` binds source
  commit `3b5e9f676e8a7be99b7949742cd4ece7497cd873`, tree
  `0944212671fb6efda750550bf1fd4a3359f0f323`, environment and tools.
  The strict owner nevertheless recorded failure: eight adopted children
  were reaped with SIGKILL and three with zero status; it recorded a group
  surviving its leader, then a clean group. Their individual origins were not
  established. Do not call this an owner pass or assume their attribution.
- `targeted-run-004/unset/`: special unset-HOLDIR child assertions passed,
  with exit 0 and clean owner. Its source commit `c4f7d3988` precedes later
  unrelated debug fixture edits; the narrow selftest rebuild and predecessor
  receipts in `targeted-run-003` bind the executed artifact.
- `targeted-run-005/concurrent-run/`: eight-process debug allocation and
  write-failure live checks passed, exit 0 and clean owner. Its source commit
  `365d74615` differs from the final candidate in the fault-controller files;
  temporary outputs were checked live and deleted, not retained as raw files.
- `targeted-run-006/fault-run/`: before, reserved, writing, written, writefail
  and closefail named assertions passed; exit 0, clean owner, no observed
  surviving descendants or timeout. Per-mode logs and prepare/build predecessor
  receipts are retained. `targeted-runner-tests-018/` records 14 passing
  runner tests and identical pre/post runner, test, launcher, freeze and Python
  hashes. `fault-home-tests-001/` records focused controller/source tests.

Failed attempts remain evidence, not passing results: the first integration stopped on style (`current-build-run-001`); the fresh
integration then found scheduler type inference (`current-build-run-002`); subsequent
runs exposed missing HOLDIR (`continuation-run-001`), a test liveness issue
under a subreaper (`holdir-run-001`), an executable path handling bug
(`zombie-run-001`), and unsuitable E and Z3 installations (`path-run-001` and
`e-run-001` respectively). Corrected source and explicit tested frontend
selection were reviewed before continuation. `z3-run-001` stopped at style;
`z3style-run-001` includes the style fix. Earlier `targeted-run-005/fault-run`
failed its before barrier; `fault-worker-diagnostic-001` established the
controller lacked HOME. Reviewed `329e6dedf` supplied per-mode HOME/state and
scratch and exposed worker failures; its integrated commit is `20bf57b1f`.
`fault-diagnostic-preservation-001` retains the diagnostic stage identities,
small source inputs and reconstruction recipe before its task-owned removal.

Evidence may be reused only for unchanged relevant sources, dependencies,
runtime and test scope, as shown by the authorities and phase receipts. The
runs are incremental and span the named source commits; they are not a fresh
single-commit clean build. The selftest-only and fixture changes after the
broad run require the separate targeted evidence above. E/Z3 availability,
other installed-prover skips, strict-owner failure and the remaining TASK06
integration obligations limit conclusions. Preserve the failed receipts and
consult the full authorities before replay or cleanup.

The broad HolyHammer `selftest.log` was copied to
`z3style-run-001/holyhammer-selftest.log` before runtime cleanup; its SHA256 is
`1fc05893426f99deb9a81709631636045d5154badab665de2b51478ae9284cba`.
TASK04 `src/AI/machine_learning/task04_baseline/Reference.sml` was reflowed
only for style in `d1b6728b7`. Its previous SHA256
`c73c6db1b93ebeeaac8fc85b59a77151eba3ae6004404d1bde6b38b60b91b166`
became `7a4e0a6f51f0c3640f7a38b0db940c3f5b13880c4f75a4bf7ad765df2f313cc9`;
TASK04 receipts bind the previous bytes, not the reflowed source. See
`style-pin-tests-001/IDENTITY.md`. No TASK04 qualification was rerun.

## Final candidate and narrow requalification

The current candidate is `dcd9219fb78fb02882c2d50a537c7e041f7b75e7`, tree
`a381c468c82482ac1f3dbd0eaae1d0325f7fe356`. Documentation checkpoints
`8afdd003f` and `1082eaa05` are reviewed. Its source change after the earlier
receipts adds Solaris `___errno` as the third fallback and updates test fixture
pins. Linux still resolves the original first accessor.

`solaris-errno-tests-001/` binds and tests the actual lookup function with
simulated symbol tables for all three accessors and missing symbols, plus 13
fixture-controller tests. It does not establish native Solaris execution.
`solaris-style-001/` retains a successful bounded h4pedant check of
`src/holyhammer` with source/tool before-and-after hashes.
`targeted-run-007/concurrent-build` and `concurrent-run` bind descriptors
loading the current uninstrumented source and passed allocation/write-failure
checks under a clean owner. `targeted-run-007/fault-prepare`, `fault-build`,
and `fault-run` bind a fresh staged derivative of the current source; all six
fault modes passed with clean owner. `targeted-fault-run-authority-003.json`
SHA256 `fcf9e9ced2fa04a114d2610b872326d7e7b52739df9fb9e8a3e86873a87b3647`
records their final source, runtime and predecessor identities.

The prior full build and unset-HOLDIR check remain tied to their earlier
source and runtime identities, not the final commit. Their reuse is scoped to
unchanged behavior and dependencies: the later source change only appends a
fallback after Linux's existing first accessor; documentation and test fixture
changes are separate. The new Linux checks exercise the revised source; no
new full build or unset-HOLDIR run is claimed. The strict-owner caveat above
remains unchanged.
