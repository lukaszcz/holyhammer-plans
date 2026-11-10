# Intrinsic DB binding identities — source handoff

Implementation commit `ca09e9eaeb`, exact selective531e seam `16d35c79b2`.
Five owned files: DB.sig, DB.sml, TheoryReader.sml, postkernel/selftest.sml
and its Holmakefile. Independent source review and root's one integrated
core/library build remain required. No native compile/test/heap was run here.
Static changed-file h4pedant and diff whitespace pass; all added SML/signature
lines are≤80columns. SOURCE.json and repair.patch pin the retained exact code.

The DB context slot gains one intrinsic exact framed-key→ordinaryunitref map.
Every named/local/import replacement mints a new ID; case-sensitive keys and
named/local domains stay separate. functional_bindl covers raw bindl/import
and named theory hooks. Local store, exact delete and stale purge update the
same map within their existing DB-slot transaction. Purge retains survivor
IDs; Context.restore restores the old persistent map. Missing ID lookup
fails closed. Existing data_value tuples and public event constructors stay.

The new compatible journal snapshot returns revision and
`((local_event * binding_id option) * delta) list`. Put IDs are captured from
the committed DB update; existing theorem anchors remain weak and independent.
Holding an ID cannot retain a weak payload. Existing65536event/16MiBstring
limits, revision/delta rules and failure/interrupt revocation remain; the new
fixed ID field is bounded by the event cap. The old snapshot strips IDs.

bindl_import_with_ids atomically returns the producer's installed IDs; the
old unit-returning API wraps it. TheoryReader records those IDs and checks
exact names/IDs/metadata against the live DB. Its returned raw thmdict and
portable event_text/digest stay unchanged: IDs are never portable authority
or delta wire data. Every true Context.t pointer guard in TheoryReader now
uses snapshot_key equality. Namespace/value/list/default-reader pointer
fences stay separate, including extends_checkpoint's event-list suffix test.

The existing postkernel selftest gains16 public-behavior assertions: import
receipts/case aliases, unchanged and same-value replacements, local/named
promotion, snapshot-relative '-' lookup, metadata/delete/reinsert/restore,
real ExportTheory purge in one cleaned temporary directory, old/new journal
API agreement, controlled sharing, weak loss despite held IDs, and existing
post-commit Fail/Interrupt seams. ASSUME(booleanvar) avoids boolTheory;
the postkernel executable retains --poly_not_hol and explicitly links DB.uo.
These tests are UNRUN, not claimed PASS. Root must run them with the merged
consumer/core changes at the required core build milestone, then public
learning-heap/REPL/restart and fresh prefix evidence. No016cause is claimed.

No A/core runtime/protectedFFI/other worktree or old timing artifact changed.
This sparse worktree remains until independent review and integration.
