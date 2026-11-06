# Reader attribution assessment

No experiment or unchanged retry was run. The frozen kernel-base trial's
76.494302467 s pre-exec-to-result upper bound exceeds the 63.4942 s TASK15 M
median charged-postload ceiling by 13.000102467 s. It contains both ordinary
theory initialization and new authority work; the excess is not proof that the
actual comparable charged interval fails.

The patched TheoryReader.prepare reads binary bytes, checks a cap, converts them,
computes SHA-256, then calls HOLsexp.fromStream and RawTheoryReader.decode on
that string. It subsequently frames/checks ledger information and performs
the ordinary theory/link/signature/sharing/DB operations, with a patched
Context fence and final ledger update. The unpatched reader calls
RawTheoryReader.load_raw_thydata, which applies decode to HOLsexp.fromFile,
then performs the original theory, sharing and DB steps. Thus file I/O and
conversion differ, and mutations can contain fence costs.

The smallest direct future attribution would bracket only fromStream plus
decode after the SHA call, on the same exact 42 replay events, recording a
monotonic duration per event and failing closed on missing/duplicate/order
errors. No file read, conversion, SHA, ledger, observer, compatibility,
restore, selection or modified Context/DB operation may be subtracted.
The same-run elapsed segments are ordinary function execution, but their wall
times can contain GC caused by earlier new-work allocation and scheduling
delay. Process CPU and GC counters can illuminate those effects but cannot by
themselves prove how much wall time belongs exclusively to ordinary work.
Instrumentation and run variation add further uncertainty. Consequently neither
this prospective measurement nor any other retained measurement provides a
rigorous retrospective lower bound sufficient to subtract from the existing
trial. Such segments may be reported as scoped engineering attribution with
their assumptions; they do not certify a TASK04 subtraction automatically.

TASK04 CONTRACT.md section 2 separately gates parent process time, which
includes ordinary load and all setup, and charged post-theory-load time, which
excludes ordinary common kernel/theory loading while adding earlier learned
restore, method preprocessing and special attachment. Its retained actual
profile005 reference used hol.state.min, not the patched full boss heap.
All 44 names in the instrumented full boss ledger are present in the ordinary
TASK05 boss heap; the controlled hol.state0 experiment replays 42 of those
inside the observed process. Name presence alone proves neither byte identity
nor equal timing. Two bool/coreboolSupport provenance hashes remain precomputed.

The epoch011 prebuilt-heap single-sample upper bound 62.482749628 s is below
the median ceiling, but omits authority hashing/ledger work performed when its
44-event heap was built. The kernel-base trial includes 42 of those imports and
hashes, but its broader upper bound exceeds the ceiling; neither is a complete
portable authority/startup measurement. A single row also cannot establish the
TASK04 median and p95 contract. The legacy TASK16 component-screen report uses
different candidate/workload identities and must not be substituted as the
measurement of this current public authority. Current evidence does not meet
TASK16's normal-startup design acceptance.
