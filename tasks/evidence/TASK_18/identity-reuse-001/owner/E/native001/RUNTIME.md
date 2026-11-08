The exact existing fixture recipe invokes the declared runtime bin/Holmake
and bin/hol with no --holstate override. Holmake and hol therefore use the
runtime default bin/hol.state. The bin/hol.state0 hash is extra provenance,
not a claim that the fixture consumed it. Overlay .uo/.ui metadata and both
launcher binaries are recorded with resolved paths. All six recorded runtime
artifacts match their pre-run hashes after exit. The stage Holmakefile and
.hol/objs/*.uo retain the actual generated dependency paths. No runtime tree
was copied or intentionally written.

The subprocess explicitly overrides inherited HOLDIR with the declared runtime
path; HOLSTATE/HOLHEAP/HOLBARE are unset. The exact command and working directory
are in START.json. Native execution is bounded by timeout180s/kill-after5s and
the original hol recipe uses one GC thread and a 4096MiB maximum heap.
