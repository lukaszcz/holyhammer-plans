# Compatible identity representation reuse (source only)

Scope: Codec.decode target_saved and new_documents, plus new fixture tests
appended before the final structure end. All earlier fixture text is exact.
The BASE is targeted revision f46c352c28, recorded in ../BASE.json; source.patch
is relative to those exact files, not the origin/develop worktree index.

After parsing saved-premise into old/name/statement, old=now proves that the
original identity string has exactly the bytes of the reconstructed candidate.
The source compatibility check, target binding lookup, forced captured identity
and complete exact candidate comparison remain unchanged.

Full original document validation proves source compatibility/schema, exact
subject, canonical feature frame/hashes and goal canonicality. Projection still
requires authorization/schema agreement and the complete target premise set.
The original document's schema and feature frame are reused unchanged in both
paths. Active anonymous validation (or checked saved rebinding) still runs in
new_documents. When compatibility=now, an anonymous subject has identical goal
bytes; a saved subject additionally requires exact canonical identity equality.
Only then are the original subject frame and document key retained. Every
changed component follows the existing framing path. Record collision checks,
source/target neutral and live validation, quotas and context fences remain.

The removed reconstruction calls use the outer, unmetered sequence function,
not Codec.bounded_sequence. No existing budget calls are removed or bypassed.
Representation selection uses native exact string equality without introducing
new codec comparison charges/error precedence. Existing exact metered binding
comparison remains in place.

This saves the two full anonymous-subject/document string reconstructions on
compatible inputs. No latency claim is made without later root-owned evidence.
No cache, public ABI, goal/type logic, cross-descriptor validation or run.sh
change is included.

Seven appended check sites cover direct-target semantic differential checks
for same/changed descriptors, ordinary-status parity for unavailable/changed
saved subjects, schema and authority rejection, and exact malformed saved and
anonymous subject error parity across same/changed target descriptors. The
unchanged earlier fixture continues to supply quota, interruption, collision,
neutral/live validation and context-fence coverage.

SOURCE-RECEIPT.json records all eight BASE file identities and ownership/static
checks. frozen/ contains the review source; source.sha256 records its identity.
No native command, build, profile, inventory or runtime copy was performed.
Independent review is required before root-authorized native validation.
