# Engineering-final-002 actual-result review

Independent audit MATCH. Engineering outcome: valid FAIL, with483/512
latency checks passing and66/66 reference-validity checks passing. All57
processes and their independent semantic validators completed normally.
No task completion or engineering acceptance is claimed.

The29 failed decisions are:

| Arm | Failed checks |
| --- | ---: |
| MeSh/E | 3 |
| MeSh/G | 8 |
| NB/M | 9 |
| MeSh/M | 9 |

Twenty-four failures concern charged post-theory-load cold boundaries;
five concern warm p95. All parent-cold decisions pass. Warm failures are
MeSh/E on transfer/right_unique_EQ, HolSmt/real_div_smt_rdiv and
divides/ALL_DIVIDES_0, plus NB/M and MeSh/M on transfer/right_unique_EQ.
Their exact ratios, samples, thresholds and decision identities are retained
in INDEPENDENT-AUDIT.json. These are valid candidate failures against a
stable contemporaneous reference, not permission to retry unchanged code.
A bounded fix must address the affected cold and warm paths before a new
frozen comparison; optimizing only M restore would leave MeSh/E failures.

The original controller really exited2 after all57 rows, when plain JSON
serialization encountered three Decimal duration fields in each normalized
clock object. Its stdout/error, frozen tools, manifest, rows, done markers
and validators remain unchanged; original analysis.json and complete.json
remain absent. This reporting defect is preserved, not relabelled EXIT0.

Reviewed recovery source bd2d7e82610f94bbdc8d70eb81accabdea36a228495b3df0e346c38f0347839f
imports the frozen controller and performs only read-only verify_frozen and
collect. Its single execution exited0 and launched zero native or validator
children. Exactly171 designated clock fields became exact decimal strings;
all other Decimal values are rejected. Numeric clock equality was checked
against the original child logs. Recovery used its real finish timestamp,
within the original serial deadline and clock epoch, without backdating or
extending the budget. Its separate seal pins the original EXIT2 and evidence.

The retained independent audit imports no benchmark tools. It matched
all57 raw/start/done/resource/validator records and semantic output hashes,
checked serial execution and resource limits, and compared every cold/warm
ranking with the fixed oracles. It checked public load/skip outcomes, exact
learned snapshots, capture counts and all9120 individual warm calls. It
reconstructed both cold boundaries from original line receipt clocks and
the guarded child clock ledger, including preload0.040817s and public
restore. All2148 nonprotocol log lines remain retained; no row was filtered.

It independently recomputed every512 latency and66 stability decision using
Decimal50 and nearest-rank p95, including failed decisions. Counts, samples,
ratios, ceilings and verdicts match the recovered report. Existing final
binding review and recovery's final frozen-input readback are reused; no
new native run, qualification, checker test or runtime inventory was added.

Final pins:

- Original prepared manifest:
  ad3fec1e9fde96f4f812e26e7c5e0f68ebcafcf81ae7c73ef75e8ba1996769fa
- Recovery result/analysis.json:
  8a07a563c783f53659c7f1d01c0b40dd49e26409357b3ceee30bbfd4bacb641a
- Recovery result/seal.json:
  609e34f48c647e6c3fa36de75e370f789e870401ae0f5b762eeff02f0defdf08
- Retained audit_actual.py:
  13e890d156f26efc28f92c731dab49adb125e186e043d0b516a617cb7774f7e2
- INDEPENDENT-AUDIT.json:
  c65dd1c680648ba1b229f206d0e6959e7000eaa8c50f37514d3ee3dfcfe86b03

No unresolved evidence or arithmetic finding remains. The29 performance
failures remain unresolved and must be preserved as this epoch's outcome.
