# TASK09 — current direct-selection M2 handoff

The current evidence passes the TASK09 engineering screen. This is an M2
screen, not final performance certification or all-method acceptance. The
[earlier handoff](TASK_09_historical_5de0f1d9d.md) describes a different
source and runtime.

The landed source is commit `242b57f72e1f9562fc3994369a0f65d6013689c3`; its
tree is identical to tested candidate commit
`1b374c4fc0b3b956aa095bf61923e94adbde3483` on branch `task09-direct-gate`.
Its clean worktree was removed after landing; it can be recreated from that
commit if an older evidence command needs its recorded path.
The runtime uses retained integration layers over
`.agent-files/task05-integration-002`; the in-view `hol.state.min`
SHA-256 is `c840f64bb88981f229abd52fc9bc647798db2ca9304ff25ed5d89d7af6dde524`.
The screen's commands, plans, source/descriptor pins and raw outputs are in
[m2-it-six-process-002](../evidence/TASK_09/m2-it-six-process-002/). Its
`PINS.json` and `INPUTS.json` record the pinned input identities; earlier
samples with other source/runtime identities are not reused as current timing
samples.

The current-source candidate's 279-provider, eight-goal, eight-count profile
completed cleanly. Its 64-cell matrix, goal identities, natural and direct
audits, public and direct rankings, and both metrics streams equal the retained
qualified artifacts. The [semantic comparison](../evidence/TASK_09/it-cache-semantic-001/COMPARISON.json)
has SHA-256 `ffc2761382a07ecbb2a2661784fa489e05fe87ab26e83bc40cd375f80f6bf711`.
This is direct-entry evidence; the prior Python loader-map verifier was not
rerun. The earlier qualified reference and natural/matched semantic artifacts
are retained separately; explicit TSV timings are diagnostic, not the natural
public-reference denominator.

The interleaved M2 screen has three fresh natural-reference and three candidate
processes, each with 20 warm calls per goal. The independently reviewed
[M2 report](../evidence/TASK_09/m2-it-six-process-002/REPORT.json) has SHA-256
`675864f5c3416c6ec2e18da07c4533aa08329f2a7cebad61d062108962ae868e` and
passes the <=1.10 median and empirical p95 screen at both cold boundaries and
all eight warm goals. Candidate/reference warm medians span 0.934–0.962 and
p95 ratios 0.676–0.971; parent first-result and charged-first median ratios
are 0.790 and 0.690. Raw per-goal components and batch costs are in the report.
Natural per-goal process-median spread is 1.49–4.18%. These small correlated
samples, one first-goal order and lack of final reference-block controls do
not establish final p95 or all-state/all-method acceptance.

Direct-process wait4 peak RSS spans 2,483,748–3,025,788 KiB for natural and
1,844,736–3,737,016 KiB for candidate. Block-operation counts are retained in
the report. Natural versus candidate median batch time is 0.714546 versus
0.655477 s, median peak RSS is 2,508,212 versus 3,306,832 KiB, and median
output block operations are 178,256 versus 178,280; median input blocks are zero
in both arms. Sampled `/proc` byte counters are not final totals; natural-001 and
candidate-003 each recorded a PermissionError, so their byte coverage is
partial. Other four processes have sampled coverage. These observations do not
identify per-component memory or total I/O.

The prescribed incremental `bin/build -t --seq=tools/sequences/upto-parallel`
and affected AI/HolyHammer selftests, including non-skipped real E smoke,
completed in [it-cache-integration-001](../evidence/TASK_09/it-cache-integration-001/).
The outer invocation nevertheless exited 1 because its cleanup trap used a
shifted argument for unmount. The owner exited 1, its reaped descendant exited
0, and the recorded group was clean. The inner build/test success is supported
by the log and control flow. This is retained as
passing inner build/test evidence under a failed wrapper, not a clean owned
integration receipt. The current public E fixture is in
[it-cache-public-e-002](../evidence/TASK_09/it-cache-public-e-002/): it checked
a kernel theorem for `T` using real E3.2 and reconstructed with `METIS_TAC []`.
No selected premise was necessary.

Prior failures remain evidence: older full screens failed warm ratio gates;
the first refined-cache screen stopped before HOL because it pinned the prior
`smlExecute.uo` descriptor. It produced no performance sample. The corrected
screen uses the rebuilt descriptor and entirely fresh slot paths. A prior
installed E 3.0 smoke failed with an assertion; the qualified E3.2 binary was
used for current prover checks. Do not delete, relabel or average failed runs
into successful observations.

The current semantic comparison, screen, integration-wrapper limitation and
public prover fixture received independent review. Final TASK04 certification
still requires its larger balanced state/method matrix and reference-noise
controls.
