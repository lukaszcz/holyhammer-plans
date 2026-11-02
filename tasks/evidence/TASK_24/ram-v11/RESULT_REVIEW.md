# Independent TASK24 V11 final acceptance review

Decision: **accept the V11 cold comparison result for TASK24**, subject to
completing the remaining durable documentation, evidence commit and approved
RAM cleanup. The final cohort is PASS, with all required cold inequalities
and reference controls passing. This does not claim TASK25 completion or full
final certification. I reviewed the prospective V11 readiness earlier but did
not operate the final collector, produce the cold report, or run the final
auditor or archive/replay producer.

## TASK24 acceptance mapping

1. **Observations and retained attempts.** The V11 final cohort has 360/360
   semantically valid physical processes: 336 candidate and 24 independent
   references. Each of 20 logical method/state arms reports 24 valid fresh
   observations, and its 36 cold decisions pass. The final root contains 360
   `.done`, 360 compressed `.started` and 360 row JSON files; the full retained
   row inventory has 2,520 files. V8's valid cold failure is historical and is
   not credited. V9's failed qualification and V10's interrupted INVALID final
   are separately retained; V10 has one started case and 359 unstarted. The
   user directed the single V11 successor on the intermittent-outlier
   assumption. No observation is removed or replaced from the V11 cohort.
2. **Sharing and populations.** The independent audit records 14 physical and
   20 logical candidate arms. I checked the cold report maps kNN and MePo R/G/M
   to their physical E rows and preserves separate NB, MaSh and MeSh state
   arms. I rely on TASK23 `PREFLIGHT.md`'s public-path guard, capture counters,
   and ordinary ranking/state tests for why kNN and MePo skip learned restore;
   this review does not re-prove that source-level sharing. Learned selectors
   do not receive this sharing. TASK23 also establishes that natural and
   matched reference views have identical corpus/order/features/dependencies;
   they use the same 24 independently run reference processes, never candidate
   processes. These are preserved historical proof dependencies, not extra
   samples.
3. **Cold metrics and reference validity.** `cold-report.json` records 720/720
   cold decisions and 76/76 reference controls passing, no first-goal failures,
   no failed V11 attempts and 360 valid rows. The largest cold ratio in the
   audit is MeSh/M first-goal parent p95 for `gcd/IS_GCD_MINUS_R`,
   1.0284690463 <= 1.10. I independently recomputed the Decimal-50 displayed
   ratios and pass inequalities for all 1,040 candidate decisions and all 76
   reference controls; there were no mismatches. The audit reports 40 pooled
   and 320 first-goal decisions at each cold boundary and 320 warm decisions.
   This arithmetic check does not independently reconstruct every raw clock.
4. **Raw metrics, exact outputs and charged work.** The independent final
   auditor reconstructed all 360 raw clocks, streamed 44,663,020,657 original
   bytes over 30,805 paths, and reports agreement on all 1,040 candidate and
   76 reference decisions, hashes and terminal bindings. Original row logs,
   ranking/snapshot data, validator and resource receipts are preserved in the
   full archive. V11's source revision and reference pins match the TASK23
   baseline; the prospective review and final audit bind the frozen inputs,
   clocks, gates and consumed runtime. Relevant learned restores remain charged
   within the measured cold path; ordinary kNN/MePo skip restore by the
   TASK23 guards above. I rely on the retained semantic oracle, source guards,
   and final auditor for raw reconstruction and exact-output checks rather
   than independently re-running them. Optional component RSS or physical
   per-child I/O must not be inferred from process-level metrics.
5. **Run validity and failure policy.** The V11 execution, supervisor and
   monitor exits are all 0; no final-scope or supervisor error marker was
   present. The monitor's first record precedes creation of the 24-hour epoch,
   it contains 870 records with maximum observed gap 30.558364 seconds, and its
   final record reports 360 complete rows and exit 0. The completion receipt
   is PASS and the sealed finish time is 26,017.907 seconds after epoch start,
   within the original 86,400-second deadline. The audit confirms the admission
   seal, all three reference guards and terminal workflow agreement. This
   monitor and receipt review does not assert host exclusivity or explain all
   host interference. Native ordinary files and outputs were tmpfs-backed;
   proc/sys/dev remained live and outside bootstrap cache state is unknown.

## Independent closure checks and scope limits

The preserved full report is PASS, including 320/320 warm inequalities, but
warm observations are retained for TASK25 and are not a TASK25 acceptance
claim. All 56 delivery workflow seal entries matched their current bytes. The
restored `run.py run` report equals the independently audited full report, and
the replay trace contains only `/usr/bin/bwrap` and `/usr/bin/python3` execs.
The retention receipt records four full archive comparisons, restart exit 0,
no new native or validator, monitor exit 0 and no wrapper error. Its archive is
7,827,599,357 bytes, SHA256
5f29981fa795bd2bddde25003bbcb07186fc34fad625022fe6e5ec5ca6084c00;
I checked its current size and receipt but did not re-stream the full archive.
The full qualification packet was previously retained and replayed separately.
The final archive contains the epoch, workflow evidence snapshot and monitor
journal. Original RAM roots are still retained at this review and should be
released only after the already verified retention conditions are rechecked.

Evidence identities checked at review (SHA256):

- cold-report.json: 864da99cb03b772513159632363dc228a412763a90c1a17919a0e5657956fccc
- final-audit.json: fcec359c061964bee03649086de5eefbbd3b32c573a14f60032fcb8bc8150d32
- retained-final-receipt.json: c9a2ddf84686a42a0d1cf88d97a65b518193a16ff3468fa1ebdb48d3763320e5
- retained-final-replay.log: 7aea4cab9438ea94a5dbe2be7c3dd7d6f5192222914a4d36fbd8dbd6216f0781
- workflow-seal.json: ef154222b3a70020d4f1a991c6885882472081f79f19441e4d4253908098ffe8

The result review was produced after the full-cohort archive snapshot. Retain
this review durably alongside the archive and bind it in the final handoff and
acceptance mapping. Update OUTCOME, progress and task index, finish the
applicable evidence commit, and document any final RAM release. No new
benchmark or independent full archive pass is required solely for this review.
