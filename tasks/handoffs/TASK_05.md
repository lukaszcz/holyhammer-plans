# TASK05 handoff

TASK05 landed in main commit `061f00517`. The develop-based port is `7ca5e86b7` and
`05985555e` on `4412c61b6`. The current-main integration candidate at
`dcd9219fb78fb02882c2d50a537c7e041f7b75e7` (tree
`a381c468c82482ac1f3dbd0eaae1d0325f7fe356`) incorporates pre-existing main
learning, evaluation and selection code via snapshot `8e4de1e3d`; it is not
a selective port. The TASK05 incremental diff adds prover/translation support
and tests, not a new learning service. See `developers/task31/TASK05-foundation.md`
for mixed-history mapping. The landing preserves the existing main changes and adds no retired learning
service.

The detailed evidence manifest is `evidence/TASK_05/HANDOFF.md`. In particular,
the full incremental `upto-parallel -t` build and routine HolyHammer selftest
returned zero, but their strict supervisor recorded failure; the separately
owned targeted unset-HOLDIR, concurrent debug, and six fault-mode checks passed.
Do not characterize the broad run as a strict-owner pass or infer attribution
of adopted children. Source and runtime identities and limits on reuse are in
the manifest. The documentation updates were independently reviewed and checkpointed at
`8afdd003f` and `1082eaa05`.

TASK06 must independently verify configuration, scheduling and reconstruction
integration, especially bounded owner cancellation/deadline, command identity,
probe/cache reuse and the checked/minimized-proof path. It must provide TASK07
with prover options and scheduling/reconstruction support without mandatory
retired-service capture. No direct-selection or TASK06 acceptance is implied.

The broad HolyHammer selftest log is preserved in the evidence manifest. The
TASK04 `Reference.sml` style-only reflow changes its exact hash; earlier TASK04
receipts continue to identify the prior bytes.

The Solaris errno symbol fallback was added after the broad run. The Linux
current-source checks and simulated fallback tests passed; native Solaris
execution was not tested. See the evidence manifest for exact scope.
