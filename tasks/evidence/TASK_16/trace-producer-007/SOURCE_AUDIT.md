# Focused startup trace audit

This is a source audit of the fixed trusted-loader experiment, not a proof for
arbitrary ML, direct namespace mutation or unobserved loads. Epoch 006 remains
the last M sample; its partial charge must not be combined with this new heap.

`hol.ML` activates the heap trace immediately before the state0 `hload` object
loop and stops it before sharing and save. The saved state carries only the
union, counts, 12 reader IDs and two initializer names; the foreign clock
closure, owner and stopped lifecycle are cleared. The build rejects a missing
or duplicate initializer or any departure from the fixed bool/coreboolSupport
reader inventory. `heap-reactivation-2.log` shows restoration, a second trace
activation, the retained initializer names and IDs. `real-module-preflight-2`
then uses that heap, the real PublicMain module and the fixed 279-theory list,
without M state, and reports all 1,704 expected post-heap reader IDs.

In `quse.sml`, file and stream open plus initial lookahead are inside windows;
each translator read, observer callback, boundary, error callback, source
parameter selection, EOF check, fileline callback and explicit stream close
is charged. If a selected namespace is present, the complete compiler call is
charged, including its namespace callbacks; nested trace windows are unioned.
The focused `callback-selftest.log` used a 250 ms enterVal callback and
recorded at least 200 ms in the union. Ordinary compiler work is therefore
conservatively included in this case. The fixed M entry sets no QUse observer
hook before its marker: the hooks are initialized as no-ops in the launcher;
the experimental GlobalObserver is started after the marker. Direct bypass of
these hooks remains outside the trusted-loader claim.

In `Context.sml`, the map operations, restore, update, gen_update, slot new,
get, write, modify, snapshot, serial/key readers and `same_except` are now
inside windows; nested slot operations are unioned. `Data.put` and `update`
call the traced map/get helpers, and `with_slot_value` uses traced writes.
The entire source executions for Context and TheoryReader during state0 object
loading are conservatively charged, covering their top-level state creation.
The heap's recorded initializer names confirm those windows fired. The
prekernel selftest passed for the changed Context. The two prebuilt imports'
reader check, read, digest, ledger event and append have exact named IDs;
reader wrapper/masking is charged as in 006. Post-marker work is charged by
elapsed time to the first external result.

Remaining limits: QUse's own no-op hook refs and trace setup were created in
the parent launcher image before the heap trace began; their initialization
has not been timed as authority-specific work. The fixed path does not install
those hooks before the marker, but this is not a measurement of their earlier
creation. Aggregate QUse/Context counts are not a complete independent event
inventory, and no timing proves an unexecuted source branch was covered. Raw
namespace operations, untrusted or concurrent bypass and other documented
authority/lineage limitations remain. The heap union is a measurement made
during the build that produced this exact heap, in a separate process from a
future run. Adding it to one future run is a disclosed accounting construction,
not one-process elapsed time or a statistical upper bound. Instrumentation
changes scheduling and allocation. No 007 M trial has been run.

## Post-trial correction

The preceding "No 007 M trial has been run" is the original pretrial statement,
retained verbatim for historical context. The later single instrumented sample
is documented in m-trial-001/REPORT.md. Its 58.209750496 s partial charge
combines a separate heap-build union with current-process intervals; it is not
a complete same-process bound. Parent QUse hook initialization and complete
QUse/Context event inventory remain unmeasured as stated above. The original
pretrial source is preserved byte-for-byte as SOURCE_AUDIT-pretrial.md; the
timing-inputs.sha256 entry for SOURCE_AUDIT.md is a historical pretrial receipt,
not a checksum of this amended file.
