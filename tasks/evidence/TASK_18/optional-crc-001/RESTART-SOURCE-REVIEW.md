# Optional CRC saved-provider sidecar source review

APPROVED. No findings in the independently assigned restart-only scope.
No native process, heap save/load, build or source/runtime edit was run.

Reviewed source001 manifest SHA
15bd730ceefae0627cc7884ac38b7602dc60783613d727bf81d7a4c4bacf3081.
The exact two sidecar scripts, runner, restart driver/tail and provider-only
staged derivative pins were verified. Main377 fixture/provider wiring and
the two independently authored vector/classifier fragments are outside this
review; their separate reviews remain applicable.

Derivation was independently reproduced in memory from the frozen staged D
provider interval and the actual runner's parsed crc_restart_tail literal.
It exactly matches CRCProviderRestart.sml SHA6bc5bd70. The derivative contains
only the already-reviewed provider, private probes and small reload tail;
there is no full D/model/captured graph or late selftest state. The exact
restart-driver text appears in the actual runner, not merely in a plan.

The first normal bin/hol run loads the standalone provider and testutils,
prints PID/parents, verifies the canonical normal005 parent set, warms the
real provider and checks that selecting a missing path does not replace its
positive or negative cached answer. It then calls MLHeapLifecycle.save with
saveChild(output,length(showHierarchy())). This is the same incremental
save route used by tools-poly/hol.ML:303-309; the public lifecycle signature
requires unit->unit and source implementation wraps all save callbacks.
The output is owned by the existing external temporary stage, not A/runtime.

The second normal run selects --holstate for that exact child. The CLI uses
permuting option parsing and loads its selected state through
MLHeapLifecycle.load before RUN dispatch (hol.ML:198,404-415,460-465,754+).
MLHeapLifecycle.after_load recreates its process runtime before callbacks.
It checks the same three canonical parents plus only the owned child.
Meta's loadedMods is saved data and Meta.load skips an already-loaded module
(poly/poly-init2.ML:88,151-171), so the provider dependency is not silently
re-created by the restart sidecar. The saved selection/identity and missing
path controls therefore belong to the saved instance being tested.

The restart tail checks the real volatile token is zero, calls the real
provider with the saved missing path and requires NONE, restores ordinary
paths, forces a new resolution and compares the saved identity. When native
is available, it executes the freshly resolved backend on123456789 and
requires IEEE CRCcbf43926. A genuinely unavailable provider is accepted only
when the saved provider was also unavailable; it makes no native CRC claim.
The main companion fixtures separately verify portable checksum behavior.
No stale saved backend is invoked before the real session-clear branch.

Both child commands are synchronous512MiB/GC1 runs before the4GiB main run;
each exit is recorded before failure handling and the shell stops on error.
There is no background process or overlap. The whole harness declares240s.
The source manifest explicitly names normal005 hol.state0/numheap/hol.state,
existing Lock loader metadata and the canonical library as actual inputs
for final binding; no handwritten metadata or alternate prefix is used.
Actual hierarchy, produced Lock dependencies, child size, exits/PIDs and
native path/version/hash remain execution-audit obligations, not source-pass
claims. The saved image is incremental; no full runtime heap copy is made.
