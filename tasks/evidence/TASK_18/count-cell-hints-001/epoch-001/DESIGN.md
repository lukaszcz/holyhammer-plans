# Positional authoritative-cell hints

Scope: only unpublished checked active-bulk numeric count publication. The
canonical `(total,counter-ref)` row remains authority. A wrapper contains the
core VALUE, never a second mutable counter ref. Every core replacement reads
the current canonical wrapper again; pressure can strip that wrapper during
rehash without detaching subsequent writes. Rehash moves existing cell refs.
Uniform promotion constructs fresh semantic refs before hints can be admitted.
Closed/Uniform kinds cannot be hit through a wrapper.

At position i, an exact integer key match names the already-authoritative cell.
Each incoming feature first executes its old step50 callback. A short probe
then checks the current core kind and increments that cell; a miss executes the
original balanced-map/bucket operation and remembers only its successful cell.
No hint array or wrapper crosses a callback or counter-growth helper. Hits do
not allocate slot values. Miss publication allocates SOME first, invalidates the
old slot, writes the key, and publishes SOME under the existing interrupt mask.
The fixture adds a fault precisely at the intermediate invalid state.

Each optional cache charges `1024 + 48*C`, C<=512: two array payloads16C,
retained SOME cells16C, plus16C for assignment/replacement frontier. Fixed1024
covers array headers, both possible wrapper records, allocation capture/result,
current old/new SOME frontier and short helper frames. No new semantic map/cell
is charged as optional metadata. The old builder's semantic authority and its
bucket/rehash accounting are unchanged. A wrapper is stripped in a callee that
unwinds before its entire fee is refunded; only core authority survives.

The new pool is one two-field record and two refs (<=64B), its capture result
and short controller closures/frontier (<=192B), hence256B. This is within the
existing4096 fixed active-bulk workspace:13 old scalar refs208B; old empty/final
State records and their immediate wrappers<=512B; the two persistent finish
closures<=128B; fixed outer capture/Thread_Attributes/error/result wrappers and
all remaining fixed scalar/controller frontier<=2048B. This leaves1200B before
the pool,944B after it. Row/insert/lookup callbacks and transient map/list
frontiers are covered separately by the unchanged384*rows and
1024*(height+1), not silently added to this fixed tally. New per-batch reclaim
closures borrow the existing controllers and fit the pool's192B frontier;
there is no row registry or pinned per-counter pool header after stripping.

Before any old bucket-growth denial, all optional hints are reclaimed and the
SAME old room comparison is retried. First pressure disables cache admission
monotonically for this publication. The shared live-byte scalar skips scanning
if no hints remain; thus there is at most one extra staged-row traversal, not
one scan per growth. The scan visits P canonical rows in the already-live
balanced map, P<=checked bindings and P<=8192*128; each hinted row has already
paid an ordered50-unit feature update before a hint can exist. Other canonical
rows, including empty-feature rows, were checked and registered under the
existing bounded row/binding input work.
This is input-linear ownership cleanup with constant work per existing map
node (like the existing close pass), no feature-product loop and no new
semantic work-limit debit/failure. It neither rebuilds nor evicts authority.
Normal finish strips hints before immutable publication; exception cleanup
also strips them, retaining the original body exception/Interrupt precedence.
Outer close is idempotent, and no cache/pool escapes the restore.

Validation: full existing433 main assertions plus five focused actual-helper
checks (heterogeneous signed-key overlap/shift and independent old-map parity;
alias/rehash stable refs and Fixed denial; Uniform promotion/Closed callback;
all ordered debit Resource/IRQ cuts and retry; synchronous and scheduled IRQ
at real intermediate slot publication), plus unchanged four strict child
save/restart assertions. No timing or performance acceptance claim.
