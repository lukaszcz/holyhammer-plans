The exact185012B owning training-view function is unchanged. Only its one
primary call becomes an existing run_extended_part training-views call.
The existing helper increments the shared extended counter after successful
return; the new terminal case requires exactly1. Every other primary call
and the original five-case routine guard remain unchanged.

The new training-views-selftest.log rule is always available explicitly and
always selects that group, clearing the unrelated config-test sub-harness.
Only ordinary HOLSELFTESTLEVEL builds add the mandatory all/dependency edge;
known explicit extended parts do not acquire it. The graph is acyclic:
selftest.log→training-views-selftest.log→selftest.exe. Poly/ML uses the same
4GiB cap/GC1/coreheap in a fresh process; portable fallback uses its existing
selftest.exe mechanism. Both own a fresh scratch directory, handle signals,
clean that directory, retain failure output under .failed and return failure.
No optional-test switch, heap increase, new worker framework or product/API
change is introduced. AGENTS and README describe the authoritative log gate.

Reuse the completed isolated whole function0(717.575s,1187984KiB), matching
all185012sourcebytes and62bodyOKlabels with ENTRY/EXIT/COMPLETE1. Do not
rerun that expensive unchanged body just to exercise the existing dispatcher.
The new graph/dispatch and remaining default main still need actual checks;
root owns those after independentreview/Amerge and P4source freeze release.
Original debugE and full-suite memory failures stay retained. No full-core
or TASK18 acceptance is claimed by this source-only preparation.
