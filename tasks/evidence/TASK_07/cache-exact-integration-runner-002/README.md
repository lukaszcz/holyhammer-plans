# TASK07 exact-source integration runner (review draft)

Fresh private overlay of the retained TASK05 runtime, with the full actual
lower-to-candidate source delta and separately reviewed source authority. Runs
the real `bin/build -t --seq=tools/sequences/upto-parallel` from runtime root.
Captures its selftest log and checks candidate markers and static loader graph.
The earlier exact-source affected selftest remains separate evidence. Source
and runtime are checked before/after; static graphs do not prove dynamic opens.
The per-process 8 GiB cap is not an aggregate bound. No performance claim.
