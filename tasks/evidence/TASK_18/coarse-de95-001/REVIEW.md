# Independent coarse profile review

PASS for the diagnostic implementation and its closed execution. No unresolved findings. This is instrumentation evidence only: no product integration, latency acceptance, or TASK_18 completion claim. The actual 002 and 003 acceptance cohorts remain valid FAIL.

The reviewed baseline is `de95f9e463c559e8494e999fc0b1506cfbe14c0b`. The finite 40 source/interface/object bindings agree with the previously reviewed candidate-002 bindings. The retained patch adds timing wrappers and counters to the actual load, decode, publication, provider, numeric-worker, selection, and resolution paths. It preserves the guarded operations and their order, return values, and exception propagation; it does not introduce an alternative restore or ranking implementation. Private generated loader metadata routes the affected closure, helper, role, and bridge through the staged modules. The prefix-002 runtime and ordinary shared dependencies retain their prior bindings.

`hhRestoreCoarse.leg` captures the scope label when each call starts. Worker intervals are recorded under a lock and complete within the synchronous joined request; there is no cross-thread phase stack. The helper retains original body exceptions. CPU, GC, freshness, provider, and worker spans are inclusive, and the summaries correctly prohibit adding them or treating them as exclusive main-thread cost.

The exact closed order is build-state, export-image, E diagnostic, E verification, M diagnostic, M verification. All six primitive exits are zero, serial, within their time and RSS bounds. Both diagnostics use the same exported image, 4 GiB heap, one GC thread, method MeSh, rotation zero, n=128, and fourteen declared preload calls. The final completed verification reports exit zero and zero HOL children. Earlier zero-native preparation corrections remain recorded; they are not hidden diagnostic retries.

Independent standard-library arithmetic over the retained raw logs and receipt seals checked all six commands/results, all 40 prior module pins, both complete state projections, exact first/warm oracle rankings, eight goals in twenty rounds, 160 warm calls and 165 protocol events per process, completion counts, import stability, clock balances, resource bounds, and receiver/child accounting with preload. It recomputed the eight exclusive buckets, checked-publication subparts, observed/public difference, five-child interval union, first-call counts/totals, and every published per-goal component mean. They agree exactly. The small audit source and result are retained alongside this review; no native execution or production checker rerun was performed by the reviewer.

| M exclusive bucket | Seconds |
|---|---:|
| IO and CRC | 0.123223 |
| Syntax, layout, lengths | 2.468778 |
| Canonical keys | 1.744795 |
| Certification and row assembly | 2.393464 |
| Checked publication | 2.285542 |
| Outer projection | 0.000004 |
| Decoder residual | 0.002332 |
| Public owner/model residual | 1.875706 |
| **Sum / public restore** | **10.893844** |

M observed acquisition is 10.894247 s. Checked publication includes 2.103053 s active fold, 0.088377 s count freeze, 0.083192 s inert fold, 0.000396 s source keys, and 0.010524 s remaining bookkeeping; actual checked text count is 16,742. These subdivisions do not add new time to the table.

E public restore is 4.645419 s, observed acquisition 4.645805 s. Its numeric compiler (1.612447 s), serial preparation (0.690110 s), and attachment (0.017289 s) are inclusive child intervals. Subtracting the union of IO, decoder, serial preparation, numeric compiler, and attachment leaves 2.325331 s unexplained in E and 0.849712 s in M. These residuals are measured gaps, not evidence for a particular uninstrumented function. The M owner/model residual likewise must not be equated with compiler time. Warm NB/kNN/provider spans overlap and remain inclusive; per-goal means use exactly twenty calls each.

The inherited verifier output field `complete_M_projection` is true for both runs. Its implementation selects the declared E or M oracle and complete-state text before comparison. Thus the E result verifies the complete **E** projection; the label is legacy wording, not an M execution or an omitted E check. The summaries state this correctly.

Evidence was moved once outside the worktree; original frozen records remain unchanged. All 27 consumed temporary-stage source/descriptor entries resolve through the retained path map. The review has no dependency on the removed worktree or temporary stage, and generated state/image artifacts were moved rather than copied.

Pinned evidence (SHA-256):

- SOURCE: `12098931946b82ca82e88eea88889b235c3e47dcf32035aed7ec11f55427ebe3`
- RESULT: `731d93c5469180be1860158305defcb64ef29176cec56d3618eca8a7d07299b4`
- completed verify: `0d4cd1acb899cc19f09359835ec56b37785bafdf0ed1f9fac369d178889d5ec7`
- E summary: `2d5f395f40f6c9477acedc7536ae22dad33d975cdfb77832adb1f9ebfff63573`
- M summary: `9db75db83a6175bc8e068451c33beb1478c9ef6449aa03ab4e36c60b64a99532`
- PATHMAP: `e133dd0dec56c68530d46af9efc16e2cbd27ec6c404ca825162849dd9896c8e5`
- RETENTION: `07a3bfe86e8de82ac42a6224d09a526305b0f846657f96fd753dc7700a02e4d4`
- audit source: `4c841950e6e30e86adfbc7c5b85071a01bd9584feb820891a92003acf72b4a98`
- audit result: `bc68eeebca087626bd59b55720ccd3df43e5859d43cb548901489d8fcc0d65f5`
