# Kernel-base public startup candidate: review required

No M run is authorized before independent review. Start the retained patched
`hol.state0` heap, not the authority or consumer saved heaps. This heap already
contains bool and coreboolSupport, with their instrumented reader receipts.
Inside the measured process, `cold-main` imports the fixed first 44 names in
the established builder order, then loads the real public consumer and its
observer, authority, codec and dependencies. It runs the original fixed 279
import loop, verifies the 286-event ordered seal and expected root, restores
the fixed M snapshot under all-binding authority, publishes and performs the
public select/check/resolve and exact ranking check. The pre-exec producer to
external result interval charges every replay and module load; earlier bwrap
setup is the only excluded work. This deliberate fixed-order replay performs
real parsing and SHA-256; it is an experimental reconstruction of base startup,
not evidence that the normal HOL startup currently performs this replay.

The mandatory post-result source/goal and public-owner oracle, before/after
input checks, strict marker and clock checks, process-group grace/cleanup,
resources and error handling are unchanged from epoch011. Any failure makes
the trial invalid; keep failures and do not retry unchanged. The same 4096 MiB
limit, single GC thread, fixed environment, and 600 s timeout apply. Compare
against TASK15 separately and clearly describe the different boundaries; one
sample cannot establish p95.

The two already-loaded bool/coreboolSupport events' authority-specific reader
hashing and ledger work occurred in building `hol.state0` and are unmeasured.
Their theory names are also present in the ordinary base heap, but that fact
does not charge the added witness work. Therefore even a successful run does
not establish full cold reader or portable startup, or TASK16 acceptance. The
reader, global observer and all-binding authority are trusted fixture
prototypes, not production interfaces; trusted installation, receipt, stable
replay, serialized callers and no raw bypass remain necessary assumptions.
