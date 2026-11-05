# TASK10 — sparse in-memory learning delta, review handoff

The implementation is in `.agent-files/task10-current`, based on
`0de03bc4bb`; it has not been landed or marked complete. Product sources are
`src/holyhammer/hhLearnDelta.sig`, `hhLearnDelta.sml` and
`hhLearnDeltaSelftest.sml`. `hhReconstruct` now captures the context of a
checked replay. `README-delta.md` documents the API and its trust boundary.
The implementation was adapted from historical commit `13c5325096`, with
current public selector integration, saved-name and subject identity fixes,
and the human-theorem oracle guard. Historical measurements are not presented
as current results.

## Semantics and bounds

The pure state has sparse premise totals, premise/feature frequencies and
unique-document frequencies. Exact observation identity consists of the
document and the complete set of saved-premise identities; a saved premise
contains its exact caller-supplied revision/closure descriptor, name and
statement. Equal-sequent names stay distinct. Subjects are explicitly
`Saved name` or `Anonymous`: a saved subject must match a captured binding,
and no automatic promotion or merging with an anonymous goal occurs. Exact
duplicates merge provenance without incrementing counts. Only affected delta
paths are updated; kNN candidates and ordinary dependencies are not changed.

The caller supplies an exact descriptor, qualified names, name/theorem
bindings and complete dependency/feature metadata, and serializes publication
and HOL context mutation. These are trusted inputs: oracle labels and facts
are not provenance authentication. Human theorems introducing oracle tags
absent from trusted context facts are rejected except `DISK_THM`; checked
machine observations require an abstract minimized replay receipt in the same
context. Incompatible evidence is retained inactive and reactivated only when
the descriptor, schema and required bindings again match. Reset removes all
delta evidence and advances an epoch; the caller must not republish an older
immutable branch. There is no persistence, worker or background service.

Limits include inactive evidence: 8,192 observations/documents, 512 distinct
features, 128 premises (the original dependency cap of 20 is tighter), 4,096
incidences per observation, 16,777,216 total incidences and 128 MiB semantic
payload. Learned per-cell increment is at most 8,192. Limit rejection leaves
the exact prior state usable; no observations are silently pruned. Semantic
payload accounting is not RSS, and OS-level OOM recovery is not promised.

## Current evidence

The [retained evidence](../evidence/TASK_10/current-delta-001/) contains the
commands, failed attempts and logs. The narrow selftest
`build-009.log` has 32 passing delta checks, including the independent count
and byte oracles, duplicate/reorder/overlap cases, equal-sequent distinct
saved names, saved/anonymous separation, changed bindings/reactivation,
reset/stale epoch, feature-hash collision, checked replay, a novel-oracle
rejection and acceptance of an actual imported `DISK_THM`-marked theorem.
It also checks the public kNN result and ordinary dependencies remain unchanged.

The historical 8,192-row workload was incompatible with the current DB: it
referenced `listTheory.list_inh`, which could not be fetched. Its failed run
is retained as `representative-002.log`; no row was silently discarded. The
existing TASK04 eligibility/consecutive-support generator was adapted to the
current independently qualified 279-theory profile. It examined 27,672 source
rows and generated 8,192 checked anonymous conjunction observations before
measurement. The complete generator output `state-fixture.jsonl` has SHA-256
`5efd8f7c0b4243e0f5304beb71537a77e0e133d0a6c4e12ce4b94e39ba7f0cda`;
the deterministic input `observations.tsv` has SHA-256
`7c9a1facc33a145b5c072bb0f1089be994bf166039ea54dbacc292295b30da6b`.
No random seed or performance-dependent selection was used.

The current `representative-005.log` records E/R/G/M = 0/1,024/4,096/8,192
observations. At M there were 9,842,098 incidences, 77,762 premise updates,
883,430 document-frequency updates, zero library writes, 92,220,658 semantic
bytes and 25,620,726 additional reachable words over the empty state. Add
median/p95/max over the M prefix were 0.289/0.829/422.603 ms; capture
median/p95 were 1.137/3.095 ms. The process reported M VmRSS 706,068 KiB and
VmHWM 2,806,864 KiB. Full M deactivation/reactivation took 4.364/4.583 s;
reset took 0.003 ms. These are single engineering runs, not final tail claims.

`limits-003.log` accepts exactly 16,777,216 incidences, 8,192 observations and
128 MiB payload, and verifies just-over rejection preserves a usable prior
state. At the incidence boundary add median/p95/max were 1.243/4.484/917.431
ms and process VmHWM was 2,252,904 KiB. The log retains zero/full states,
transactional failures and recovery assertions.

The benchmark command/result receipts do not record pre- and post-run hashes
of the timed source bytes. The source was kept unchanged during those runs,
and the subsequent integration records hashes of the final code, but those
later hashes do not independently authenticate what the benchmark consumed.
The measurements and their fixed input hashes remain useful with this
provenance limitation; no source-bound benchmark receipt is claimed.

The [affected integration](../evidence/TASK_10/current-delta-001/integration/)
ran `bin/build -t --seq=tools/sequences/upto-parallel` in a private writable
overlay over retained TASK09 runtime layers. It exited 0; the full
HolyHammer selftest, TASK10 assertions and non-skipped E3.2 smoke passed.
The exact command, source hashes, predecessor receipt hashes and logs are
retained there. They identify the reused inputs and staged files, not a new
complete runtime inventory. A subsequent README-only wording correction
clarified saved-premise identities; it does not change tested code.

Independent final source/evidence review passed; landed as main commit
`989274ce38`. TASK12
must consume the explicit subject API and make any training projection or
promotion explicit; final all-method performance, persistence and producer
integration remain their respective successor tasks.
