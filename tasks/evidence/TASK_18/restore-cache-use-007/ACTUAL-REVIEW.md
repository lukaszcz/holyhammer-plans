PASS — actual diagnostic validity only; no performance acceptance.

Exacte367 source: all five frozen commands close0, no timeout/interrupt/OOM;
argv/cwd and declared env match. Metadata/verify have only SAFE PATH/HOME/LANG
extras. All22 declared source/control pins match. Original unchanged semantic
checker passes165events/160rankings/fullM. SEMANTICS binds source and the full
raw digest497226ed…; this audit reuses that original verifier hash, without
rehashing/reparsing273MB raw. M wall94.292294s/maxRSS4658612KiB. Publicfirst
reports all8192active, restore11.033063s/rank.684564s/post11.718940s/driver16.727503s.

The37 actual counters show directuncached9072232; currentwrapper hits861 and
misses74897. Newdirect+newhintmiss equals old003miss9147129, and hits/logical
updates9886402 are unchanged. Thus nohintroute is actually reached; these are
branch observations, not a causal timing attribution.738412 updates have no
counted hint/direct probe; aggregate does not distinguish the other paths.
Flat8546rows/1889054cells; Tree4/84. Arity710656hits/5873misses. Scope2522111
queries/11100hits/2448727collisions, logicaldescendants878404; all denial,
eviction and scope-capfallback counters0, so those branches are not exercised
by this M process. Focused regression evidence supplies their separate scope.

Seven inclusive wall/GC seconds: parse.566113/.194464; prepare3.867197/1.083056;
checkedrows1.799082/0; replay2.593654/.393452; outer8.915490/1.670972;
NBprojection.025323/0; public11.032707/1.832216. Versus003, prepare increases
1.704427s, rows decreases2.018704s and replay decreases.268240s; public decreases
.411682s. GC shifts between stages and processCPU includes joined workers;
these bundled single-process observations do not isolate source causes or
exclusive costs. Restoration remains insufficient for the formal gate.

Same bounded first4MiB analysis captures all160warm records (20/goal), retaining
prefixSHA and compact per-round values in WARM-SUMMARY. Transfer median/p95
33.6375/42.143ms and HolSmt38.9905/52.242ms are descriptive, not formal acceptance.
003 transferp95 was32.812ms and HolSmtp9554.476ms. No raw state reparse or new
runtime execution was used. Latest formal011 stays validFAIL470/512latency,
66/66reference.004interrupted profiler and005/006inactive failures remain
history. Dependency-driven MePo ordering restores observedactivepopulation
without a checkpoint/guard/product change; initialization note supports reuse.
