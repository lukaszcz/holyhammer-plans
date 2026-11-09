# TASK20 adaptation design — pending predecessor acceptance

Read-only design against lifecycle `c8bad7f912`; no implementation or evidence
acceptance. TASK18 and TASK19 remain prerequisites.

Preserve evaluation sampling, corpus coverage, resolved prover execution,
results/anchor reporting, exact projection order and chronology. Both paired
conditions must query before releasing a proof. Candidate availability advances
in both; only incremental learning receives the released proof observation.

Replace old canonical/store/cache handles in `hhEvalView` with invocation-local
captured bindings, ordered candidate rows, verified proof metadata and a sealed
cutoff/released prefix. An evaluation-local selector adapter should reuse the
existing selection kernels and initialize only requested methods, without
publishing into global public learning state or building another platform.

Do not blindly use `hhNBData.make`: it derives ordinary proof contributions
from supplied candidates. Static chronology must gain candidate/document
availability without learning each newly released proof. Compile explicit
baseline rows and permitted ancestor observations with `hhNB` and attach only
allowed incremental delta rows. Preserve aliases and document/proof deduplication.

The fixed verified human-proof stream permits replaying the completed prefix
into an invocation-local delta on restart. Seal exact inputs, profile, schema,
order, resume ordinal, paired results, selected premises and state fingerprint.
Reuse atomic checkpoint/prepared-journal/completion publication and recovery.
Charge reconstruction as recovery; do not create learning journals, snapshot
banks or caches. A new schema must reject historical checkpoints for resume,
while preserving useful historical reporting. Never reinterpret old generations.

Disjoint slices: projection/selector; chronology/checkpoint/restart; evaluation
results/commands/build/docs. Agree interfaces before parallel implementation.
Test target/future withholding, paired query-before-release, static versus
incremental learning, aliases/duplicates, every method, resolved prover/results,
fresh restart and pending publication, interruption/corruption/input mismatch,
absolute restart positions and fresh tooling closure. Reuse unchanged kernel,
numeric, prover and public persistence evidence.
