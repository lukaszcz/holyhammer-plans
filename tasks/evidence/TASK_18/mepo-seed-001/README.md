# MePo seed reuse

A MeSh request can reuse the exact database inventory and statures captured by
its MaSh view when context and ordered namespace bindings still match. The
MePo context itself is still built on request. MePo-only requests do not
construct a MaSh view or learned state. The retained seed also keeps the
captured database list alive for the lifetime of the MaSh view; no measured
performance or memory improvement is claimed.

The focused selection selftest passed with the source and test staged in a
private directory and `/tmp/task18-lifecycle-runtime` as HOLDIR. It exercises
seed use and exact MePo ranking after context restoration and namespace
rebinding, plus existing public MaSh/MeSh leg parity, alias mutation and
resolver/freshness tests. Raw output and build output are retained here.
Commands from the staged directory:

    HOLDIR=/tmp/task18-lifecycle-runtime /tmp/task18-lifecycle-runtime/bin/Holmake selftest.uo
    HOLDIR=/tmp/task18-lifecycle-runtime HOL4_SCRATCH=<stage>/scratch HOL4_HAMMER_DIR=<stage>/hammer /tmp/task18-lifecycle-runtime/bin/hol --gcthreads=1 run selftest

SHA-256:

- `holyHammer.sml`: `234b4ac1bf7bd14a88f76a3a242b300de18a2ab4bfaadaf6a2566aeabbb55424`
- `selection-test/selftest.sml`: `ff081c46bd5c605d07f34c6879b4835929b7884ccb17b923c3623c4048148623`
- `hhNB.sig`: `cf3de6ed7bb688dcde95ebb39b8d6ec83b78b4c3da9dbce30db7e2a8369fab54`
- `hhNB.sml`: `47836a7328995c8446b56c1b1d2b8ffab5391e3641d0fef7a1d82364d24a008b`
- `hhNBData.sig`: `cd732b4476e0805495f4da936cf646c6c7ea8b376e7618834e71902794de79e5`
- `hhNBData.sml`: `7a8a0413c2e69f82b1db81daa9f17824adcebf721a1a3f2fb56c28ff869a1669`
- `hhMesh.sig`: `59293ef3d5fc55a52c968f6f440cbd428d821f999c6e9e351cd015d066cc5a8e`
- `hhMesh.sml`: `c6f421f121268f3b97849393e2770e4780f7d40c344493b5960a8f2a8ca05bb7`
- `hhSelectionSelftest.sml`: `7a1a8a93e6d26723a7f5af6ed728654a73babfccc45a10de9f22f9ac9cb6e1d5`
- `hhMeshSelftest.sml`: `823e6519f0639c207bc25cf16177406b868d7c722889a087bacb8517972f1415`
- Runtime `bin/hol.state`: `adf0c52311f76c29540d29ef8a350041d10a3ca954e58c594c98d35810dcbf8d`
