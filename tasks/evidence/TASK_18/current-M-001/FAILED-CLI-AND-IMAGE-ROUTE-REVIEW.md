Additive correction to SOURCE-CONTROL-REVIEW.md; original review and failed001 bytes remain unchanged.

Actual001 is EXIT1 without timeout/interrupt/OOM: preload14 completes, then learning bootstrap rejects an unobserved command before candidate-entered/public-first/warm measurements. There is no restore/ranking/profile acceptance result. The observer source semantics review remains applicable, but its runtime conclusion that direct CLI unit loading was equivalent to trusted image preparation was incomplete.

Exact source explains the necessary correction. tools-poly/hol.ML create_heap loads declared units and invokes TheoryReader.record_heap_checkpoint inside MLHeapLifecycle.save only for the ordinary BUILDHEAP state route with HOL_LEARNING_HEAP_BUILD=1. TheoryReader checks that trusted build provenance. The --exe branch only loads/exports and cannot replace the first checkpoint. Runtime CLI unit loading after a zero restore is not that observed-learning checkpoint. No guard should be weakened.

Runtime-only image-control-002 source/control PASS, no remaining launch blocker. It reuses the same six observer patches and sixteen already built metadata descriptors. First build a fresh state from prefix003zero while explicitly loading helper→D→MePo→NB→Mash→H→role, with no WarmEntry/action. Then export Task18ScreenEntry.main from that state via the proven C007 second phase. Only afterward run one M executable and the byte-identical original validator adapter. No E/G run, activation probe, new prefix or broad qualification is necessary.

Reviewed SOURCE002 SHA256:47f7eb0a6e872a93f9af7bf5e90563fc2646229402588b0db24f9be4506bc860.
Reviewed commands002 SHA256:7fb7a06f8b9d2e114ee0f7335faa86d9f082314d809ad15aa3d2f85f2bf1a9f0.
Failed001 M.log SHA256:b1ec76e2078d1220cd50ebf50f98a466fccd6ed6692762cf37acd2cb4486e04a
Failed001 M-EXIT SHA256:54552dd48cbbe0df9d91ebad8ccebbd7c7a773b73d5a751f085b2133f3b0964c

This is a source/control correction only, not actual002 success or latency acceptance. Root grants/execution remain separate. Reviewer launched no native process or retry.
