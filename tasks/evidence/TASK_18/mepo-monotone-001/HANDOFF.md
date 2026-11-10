Repair `399a2b4154e7cf1c8eb0ab9a9cc4577d39b9baca` (base `0b771fb337`) changes only hhMePo.sml and the existing focused fixture/injector. Apply repair.patch to the lifecycle source; do not merge the borrowed baseline history.

Existing two-process MePo workflow passed58 assertions (54 existing+4 new), actual EXIT0. The real chain made271 changing epochs and exactly matched the legacy ranking. First two static-error attempts remain preserved; neither executed assertions. No latency/profile claim.

Scoring statuses are monotone because add_pconst_to_table only prepends ptype_eq-new entries. Forward state1 is absorbing; reverse state2 remains unless forward matching appears. Dirty marks now cover actual changes. Every shadow index is also one of the same fact's indices, so dirty detection covers every relevance input. Lazily advance the score epoch before the first new dirty mark, including the existing joint wrap reset; preserve epoch when nothing changes. Production bucket-length comparison is valid only on the additive rank_with path; generic comparison and legacy kernel are byteunchanged.

Runtime, source and commands: frozen-003.json. Actual log: run-003.log. Owned paths and retained source/fixtures: PATHMAP.json. No public signature change, cross-request state or new dependency. Independent review required before integration.
