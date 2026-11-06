# Trace producer 007 — independent review required

This epoch preserves 006 and measures the initial bool/coreboolSupport reader
operations, context fences and conservatively whole Context/Reader source
initialization during the actual state0 object-load phase. It clears clock and
owner/lifecycle state before heap save and retains immutable trace summaries.
The restored-heap smoke proves the runtime can activate and report a second
trace. The fixed-theory preflight covers the real PublicMain module, the exact
44-name replay and fixed 286-name closure without the M state. A namespace
callback test and prekernel selftest pass. See SOURCE_AUDIT.md for exact
coverage, sources and material gaps. The first heap attempt predates the
explicit initializer IDs; the second build is the retained candidate.

The heap trace is from the separate process that built this exact saved heap.
An eventual sum of heap trace and a new M trace is a cross-process accounting
construction, not same-process latency or a p95. QUse hook initialization in
the parent launcher image remains unmeasured, and aggregate Context/QUse counts
do not prove all events or arbitrary execution. No complete cold-start bound
or TASK16 acceptance follows. Epoch006's successful partial M run and older
failures remain retained and are not reused as a 007 measurement.

Before a new M trial, independent review must examine source boundaries, heap
lifecycle/FFI reset, tests, receipt, input mapping and the remaining gaps.
If approved, run one fresh fixed trial, retaining oracle, cleanup and all input
checks; never retry a failed unchanged trial. No 007 M trial has been run.
