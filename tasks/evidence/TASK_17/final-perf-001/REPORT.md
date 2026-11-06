# TASK17 final grouped-codec persistence samples

One R and one M sample completed with exit 0, exact rebound premise rows and
document frequencies, retained-wire equality, reset checks and matching
before/after input seals. R and M ran in separate HOL processes with one GC
thread and `--maxheap=4096`. Numbers are single wall-clock samples, not p95s
or hard bounds; filesystem cache state and external interference are unknown.

| State | Wire bytes | Save s | Load s | Reset s | Peak RSS KiB |
| --- | ---: | ---: | ---: | ---: | ---: |
| R, 1024 observations | 11,863,571 | 4.582538 | 3.613385 | 0.000001 | 1,661,348 |
| M, 8192 observations | 108,318,864 | 43.126702 | 30.760345 | 0.000001 | 4,377,384 |

Save includes encoding plus the real `hhDeltaIO` write, file fsync,
read-back codec validation, rename and directory fsync. Load includes bounded
read plus codec decode/rebind. M's encode was 10.332069 s, publication
32.794633 s, read 0.104166 s and decode 30.656179 s. It had 92,220,658
semantic bytes and 9,842,098 incidences. R's corresponding components were
0.699220 s, 3.883318 s, 0.009835 s and 3.603550 s. Process peak RSS includes
fixture setup and exact verification; it is not the Poly/ML heap size. Reset
only measures the immutable transition while the fixture retains old values.
M reaches the observation limit, not the independent payload or incidence
maxima; it is not a worst-case resource bound for all accepted states.

The real-issuer fixture produced one separate sample after its observed
bootstrap/replay: `persistence_context` took 0.000162 s for one fact and
`capture_authority` took 0.050719 s; process peak RSS was 236,268 KiB.
`issuer.log` includes namespace ABA, boundary handoff, witness freshness and
durable-save checks plus source checksum verification. The fixed heap has 44
imports. This sample excludes bootstrap/replay and does not cover the 279
input-theory population, full-library capture, selection or public startup.

The benchmark used `/tmp/task17-authority-fix-kernel` for the final kernel,
heap and HolyHammer modules, with exact prior TASK16 theory load-path
directories bind-mounted read-only. The integrated runtime alone lacked 139 of
the fixed 279 theory artifacts. The preflight `theory-load.log` shows all 279
load under the overlay; its grammar warnings also appear in TASK16 evidence.
The benchmark supplied a fixture-only authority and rebound 27,672 facts; it
did not measure real authority or prove public restart. The copied source,
input TSV/list, launcher and heap receipts match before/after. They do not seal
every loaded theory artifact or operating-system state.

`run.log` is the first setup failure: the missing `Reference.uo` could not be
built in the read-only runtime. A private writable Reference-directory overlay
fixed that dependency. `run-002.log` is the second setup failure: the fixture
used the SML infix identifier `before` as a variable. The typo was fixed before
`run-003.log`; neither failed setup produced a persistence timing. The final
R/M samples were not retried. Commands, source hashes, output snapshot hashes,
setup receipts and the instrumented issuer bridge are retained here. Snapshot
files remain in the printed `/tmp/task17-final-perf-001` run directory.

These samples do not establish the actual integrated 279-theory public startup
budget or independent maximum payload/incidence coverage. Those remain needed
for TASK17 acceptance.
