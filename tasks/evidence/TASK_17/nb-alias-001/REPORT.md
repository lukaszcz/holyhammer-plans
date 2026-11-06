# NB saved-alias test under the integrated namespace

The full live pool includes `namespace_tagTheory.TRUTH` ahead of the saved
`Task12PublicNBTheory.truth_alias`. Both the legacy and current MaSh rankings
choose the namespace binding for their conclusion-equivalence merge. The saved
alias remains in the full pool and in the legacy learner candidates. Prior
TASK12 evidence lacked that competing namespace binding, so its full-pool
assertion that this particular alias must win was not environment-independent.

The unchanged full-pool strict legacy/current parity check still passes. A
fixed two-candidate pool, containing the saved alias and a different
conclusion, now tests exact alias selection and equality of legacy/current
MaSh rankings. A second check applies the learned NB model to that same pool
and also checks that the public learned selection retains the exact alias in
its full binding pool. The existing public score and ranking change checks
remain in place.

`initial.log` records the first private overlay run, which passed the first
new alias check but found a second full-pool exact-winner assumption after
learning. `final.log` is the rerun after correcting both assumptions; it reaches
the final revision-history check with no failure/error output. These were the
only runs after the respective test edits.

Both runs used the declared runtime `src/holyhammer/nb-test` path in a private
writable bwrap overlay, with the remaining integration runtime mounted read-only
and its `bin/hol.state.min` heap. `identities.sha256` records the final fixture,
codec and runtime identities. The normal integration target still needs its
own rerun after review.
