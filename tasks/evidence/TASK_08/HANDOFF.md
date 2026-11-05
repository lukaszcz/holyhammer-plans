# TASK08 handoff

TASK08 is accepted and landed on main as `8617a50f02`. Candidate
`2ba1cc9e685c7b467df62d8f7d7a3e69565b0850`
is based on a bookkeeping merge whose tree exactly matched main `96c5db29c6`;
the other merge parent was `origin/develop` at branch creation. The final integration receipt has been independently reviewed.

`hhDirectKnn` reuses its single ancestor accumulator only for the identical
immutable `Context.snapshot` object, current theory and ordered ancestor
bindings, and otherwise rebuilds it. Current-theory and Poly/ML namespace
bindings are read on each capture; dependency theory inventories are captured
and checked too. A capture verifies context, ancestry, DB bindings, namespace
and dependency bindings around ranking and selected-name resolution. Selected
names must resolve to their captured, current theorem values. Callers must
serialize context and namespace mutation; endpoint checks do not detect an
ABA change restored to the identical value between observations.

`DB.bindl` updates the Context-owned DB without a theory-hash change;
`Context.restore` restores DB, theory graph and kernel signatures but not the
Poly/ML namespace or global ML references. A real loaded theory named `namespace_tag`, or database bindings under that
exact theory name, are rejected at capture because they collide with synthetic
namespace theorem names.

Explicit `hh_pb`, `main_hh`, and `main_hh_lemmas` capture the theorem objects
named by their inputs, use the resolved export/replay scheduler and recheck
those identities after scheduling. Duplicate input names retain their order;
missing, stale or rebound names fail safely. Explicit theorem-data values
contain features and names rather than original theorem identities, so callers
must ensure their features are current before invocation; a rebind preceding
the call cannot be inferred from that representation.
An ATP citation outside the premises exported for its slice is rejected. This
is an intentional tightening of the older explicit-name replay behavior.
The explicit path retains a call-local name-to-theorem map and checks its
input bindings around scheduling; the cost scales with the supplied names.
The focused callback test uses only two repeated facts and does not measure
that cost for a large explicit theorem-data input.

The [full affected selftest at 1c](freshness-run-004/COMPLETED.json) passed
with source and before/after loader checks, including Context restore,
stale-to-valid reuse, DB replacement without hash change, namespace aliases,
redefinition, real new-theory loading, selected-premise rejection before
prover launch, a public kernel proof of the replaced theorem and reserved-name
collision tests. The [focused 85c explicit-API test](explicit-run-003/COMPLETED.json)
passed missing-name and real callback rebinding checks for all three explicit
APIs, with duplicate names, same-conclusion distinct theorem values and a
clean owner. The subsequent [focused db533 fixture](explicit-run-004/COMPLETED.json)
also passed the corrected lemma-hook suggestion and early-stop checks using
an actually exported premise. These extracted fixtures are not the final full
selftest or integration. Run001 failed on a duplicate fixture prover name;
run002 passed TASK08 assertions but a later test failed after the fixture
sealed the former current theory. The fixture was moved to the end. Run003
then timed out at 1,200 seconds with an unclean owner; scoped host checks found
no identifiable survivor but cannot exclude namespace-hidden descendants.
The first final-source integration attempt failed because its old synthetic
lemma-hook fixture cited a premise that it had not exported; its owner returned
nonzero and reported a surviving group after the leader, although group cleanup
was subsequently reported. The corrected db533 attempt passed that fixture but
failed four existing readiness-driver subtests: their parent observed a PID
file after creation but before the child wrote its contents. The retained
[failure log](freshness-integration-run-003/selftest-failure.log) documents the
empty reads. A test-only fix publishes both PID files atomically; its focused checks and
full 48-test Python fixture passed. The subsequent final-source integration passed and was independently reviewed. These failures and the earlier interrupted
integration lacking an owner receipt remain preserved and are not relabelled as
clean.

The 1c test log records one untimed diagnostic sample on 4,494–4,498
candidates: unchanged reuse capture about 0.011 seconds, changed-context
capture roughly 3.8–4.0 seconds, and three ranks plus resolution about
0.02 seconds. These are individual in-test measurements, not a benchmark or
TASK09 acceptance. TASK09 must evaluate the actual cost and performance budget.
The [final-source prescribed integration](freshness-integration-run-004/COMPLETED.json)
completed in 1,133.53 seconds with a clean owner, passing the AI/ML and full
ordinary HolyHammer selftests, including all 48 readiness-driver tests and
the final TASK08 cases. Its pinned source and loader identities are retained
with the receipt. Independent review verified the authority, hashes, markers, dynamic-theory
graph and clean owner. The graph is static evidence; Vampire, Zipperposition,
hhEval and extended integration tests were skipped as recorded in the logs.
