Independent source and native review: approved, with no unresolved finding
in the compatible identity-reuse scope.

The frozen product and fixture hashes are respectively
`5b559f5470a8afd8f1065555c62e8b0d10b3edba31d87647a90b48ac2935ae5d`
and
`3029bd327d79a486b8abbc25d40df11d24be88d17894dc428ac0a1a355bd6f70`.
The [source receipt](SOURCE-RECEIPT.json), [patch](source.patch), and five
declared artifact hashes match. All eight BASE identities agree with the
receipt. Only the two owned sources change; the complete earlier fixture
prefix remains exact, followed by seven new checks.

Canonical frame parsing makes the saved-identity reuse byte-exact when its
descriptor already matches. Captured binding lookup, forced identity, and
the full exact metered comparison still run. Document-key reuse follows full
source validation, authorization, schema agreement, complete premise
availability, and active anonymous validation or checked saved rebinding.
Changed components retain reconstruction or inactive-binding behavior.
Collision checks, quotas, error paths, and context fences remain intact.
The removed framing calls were unmetered; no existing budget call is skipped.

The [native result](../../E/native001/RESULT.json) is supported by the
[actual log](../../E/native001/run.log): 147 passing checks, comprising all
140 earlier checks and seven new identity-reuse checks, with no failure line.
The new cases cover direct-target semantic parity for matching and changed
descriptors, unavailable or changed saved subjects, schema and authority
rejection, and exact malformed-subject error parity.

The private [driver patch](../../E/native001/driver.patch) has exactly two
hunks: pin the reviewed fixture directory and retain/verify the stage before
cleanup. Its fixture recipe is otherwise exact. The declared `/tmp` command
overrides HOLDIR with managed A, uses a 180-second timeout and five-second
kill grace, and exits 0 in 13.50 seconds. The underlying recipe uses one GC
thread, maximum heap 4096, and the default full `hol.state`; state0 is extra
provenance. No broad build, performance run, or qualification is implied.

All 14 [evidence hashes](../../E/native001/evidence.sha256), eight recorded
source identities, six recorded runtime identities/resolved paths, and 25
[retained stage files](../../E/native001/stage-manifest.json) match. The stage
totals 322733 bytes; its actual test source is exact, both reviewed product
regions survive fixture transformation unchanged, and dependency metadata
points to that stage and declared runtime. The retention helper verifies
copied bytes before removing the original owned temporary stage.

This reviewer performed read-only evidence checks and wrote this report;
no native command or product edit was performed. This closes the focused
identity-reuse review, with no TASK18 numerical or performance acceptance claim.
