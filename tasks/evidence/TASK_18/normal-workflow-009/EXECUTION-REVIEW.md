Independent execution verdict: **FAIL — current combined normal workflow is
incomplete.** The retained closure reports the failure accurately. No normal
PASS adapter or final candidate/readiness acceptance may be derived from it.

Reviewed combined source `340abfba5c06f6adbbf6825c42d5a64193f2c3d0` and the
frozen normal009 runner/plan. The four declared phases are affected object
rebuild, fresh documented learning heap, documented REPL and public restart.
The two workflow wrappers differ from reviewed normal008 only in retained
stage paths. The runner checks source/reuse/protected-input pins, prior-phase
done markers and the same grant; fresh output checks reject old heap/workflow
reuse. Actual phase order matches the approved frozen plan.

Primitive exits, result/log bindings, successful done markers and monotonic
serial ordering were independently checked:

| Phase | Actual outcome |
| --- | --- |
| affected-objects | EXIT0; six requested targets, twelve ui/uo outputs |
| learning-heap | EXIT0; one newly built learning.state |
| documented-repl | EXIT1; independently counted 27 of 28 successful checks |
| public-restart | Unstarted; no started receipt |

The failing check is `observed import revokes old authority`. The retained
output reaches `HH18_OK:pre-import-authority`, then reports
`Fail "HolyHammer: captured theorem inventory is stale"` and `HH18_FAIL:control`.
It never reaches the required import-revokes-and-recaptures-authority marker.
The fixture loads gcdTheory between the initial witness and after_import;
after_import calls hh_learning_refresh, then obtains the NB library and fresh
authority. Source inspection narrows the exact Fail literal to DirectKnn's
capture/freshness guards, reachable through NBData.capture_fresh. Several
guards share that message, so the log does not identify the exact failed
condition or establish which change caused it.

Actionable open finding: diagnose and repair the observed-import refresh path
while preserving exact captured-inventory/currentness and authority revocation
checks. Retain this failed attempt; validate the repair with source-matched
evidence before resuming the remaining workflow and candidate preparation.
Root delegated the bounded investigation to import_freshness. No speculative
guard weakening, unchanged retry or reviewer native execution was performed.

The proposed reuse map is explicit: normal008's unaffected five tools, four
core HOL heaps, lower integration and real E proof evidence; reviewed D
402+4 child+51 setup checks; reviewed selector 1319+10 checks; exact combined
merge/preservation receipts. MERGE-CHECK binds thirteen disjoint changed files,
with only one empty EOF line trimmed from D's selftest and protected FFI
unchanged. That evidence supports its recorded components, but cannot replace
the failed current documented workflow. The initial zero-native dictionary
ordering rejection is separately retained; its correction preserved command
semantics and explicit approved order. It is not a successful native phase.

The owner stopped at the first failed phase, retained raw output/primitive
exit and released the lane. Public restart and both candidate build/export
phases remain unstarted. The prospective source006 delta has been inspected:
reviewed accounting002 serialization, readiness-v3 with core28 plus eight
MeSh/MePo file bindings, exclusive role paths and serializer provenance. Its
schedule/fixture/oracle generation is unchanged from reviewed005. Actual
source/runtime/readiness/rendered-config binding review remains pending;
there is no final003 timing authorization or task/performance PASS here.

| Artifact | SHA256 |
| --- | --- |
| normal009/SOURCE.json | `e7491ee7b680f17a570ffdf3aae039848291e3bc2cd1e7d1f2f63b5a3bf93280` |
| normal009/RESULT.json | `4980774cd558e8a4a2d3f6df1507846044b661c164a7cd5110b0c6723efd6213` |
| normal009/NORMAL-CLOSURE.json | `3e5c9a425d87a6b4d645873c21a3c3bb1d3c28db17c65a90da19898513513d78` |
| normal009/documented-repl.exit.json | `904c393cf1060bd99ba01182ba58cb44ab0b8703a82fc3a624c4192422c79d34` |
| normal009/public-repl.log | `35f164fc101f509477373fdf038e1fcf89cf287805bda4ddbd393b2aeccb0e07` |
| normal009/PREFLIGHT-FAILURE-001.json | `9cb3a0d92ae27f59933606769077d188a889bbd9c86c4bcadb979b1a4f54e216` |
| integrated-latency-002/MERGE-CHECK.json | `1e2c696934f82b10a6348169e2d4de36926503a5ae7c29d286daad7527370928` |

Normal009 artifacts are retained under
`.agent-files/task18-lifecycle/.agent-files/task18-normal-workflow-009/`.
Reviewed 2026-11-09 by independent reviewer normal008_review.
