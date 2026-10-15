# TASK_30 validated review fixes

R1 and R2 were validated from actual control flow and tiny reproductions.
Both are included in Main `5652a314a9aa7990eed191f17f77a75bf9ac7ba3`.

## R1 — complete seal integrity

Separate fixer leaf `272dbfe00ee23947e42a6aeaa06084faaa92d8e0`
(promoted in W as `a1ee04ec4`) introduced top schema v2, a SHA256 identity
over its complete canonical body, and an equality check between embedded
config and the hashed configuration file. Verification rejects edited or
missing identities before consuming metadata/file paths. Nine focused
maintained tests passed0/.553s, including real tiny argv transport and
config/profile/restart/source/outcome/file-map edits. No authentication
against an editor recomputing hashes is claimed.

## R2 — resume completed finalization stages

Separate fixer leaf `c660cd7da26f719727b81ca6b9b534837c7700f1`
(promoted in W as `986b4a701`) validates native bindings on entry, verifies
and reuses matching readiness/top seals, and records completion against the
successful setup. Public run requires that receipt. Invalid seals, changed
inputs, observations and outcomes reject. Missing completion permits only
the cheap setup stage; completed resume repeats no setup or cache prepare.
Twelve targeted tests passed0/6.907s, exercising actual fake-worker failures
after readiness publication, top publication and during native dry-run,
byte-identical reused readiness output and exactly one preparation launch.
Final line wrapping passed syntax/style checks without another test run.

## Retained real inputs

The different reviewer confirmed both fixes resolved and found no new
actionable issue. Root privately migrated only the anchored retained top
schema/source/driver binding and completion receipt. Native, corpus,
readiness seal/cache and successful setup stayed unchanged; no public
unchecked legacy importer was added. The first private migration guard
failed before writes because the readiness executable is bound by the
readiness seal, rather than directly by the top map. The corrected guard
uses that anchored binding; actual results are preserved, not relabeled.

Final real verification of the reviewed v2 seal passed0/1:40.99. Reports,
test log, old-top anchor, checked migration helper/result and final verifier
receipts are under W's `.phase4-preflight/evidence/review-fixes/`, as linked
from [HANDOFF_30.md](HANDOFF_30.md). Unused fixer worktrees can be removed
after promotion; retained runtime/corpus/pins and audit evidence remain
needed for Tasks31–34.
