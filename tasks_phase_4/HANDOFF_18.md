# TASK_18 — seventh-rereview fixes and all gates complete

No commit was made and `PROGRESS.md` was not edited.

## Seventh independent rereview completion round

The FIFO cancellation regression now synchronizes on an acknowledged real
production read attempt rather than descriptor counts, thread state, or a
scheduler delay.

- Store opens the state descriptor with `O_NONBLOCK`, classifies it with
  `fstat`, and clears nonblocking mode before the existing regular-file
  seek/read/replay path. Thus regular journal durability behavior is unchanged:
  replay and append still use the same descriptor while both locks are held,
  and cancellation still stops at the first irreversible write.
- Poly/ML's Basis `readVec` waits for readiness without first issuing `read`.
  The nonregular path therefore uses libc `read` through `Foreign`, with bounded
  retries. Only a real `EAGAIN` or `EWOULDBLOCK` returns the retry result.
- The narrow `open_writer_with_read_retry_observer` test seam runs only after
  that syscall result and before the next cancellable retry boundary. The
  regression holds the worker at this barrier, requests cancellation, and then
  releases it. `strace` independently recorded
  `read(..., 65536) = -1 EAGAIN` on that path.
- The landed assertions require the exact empty
  `NotDurable {error = Cancelled}` request, zero writes and syncs before reuse,
  exactly one mutex/file-lock acquisition and release, descriptor closure via a
  nonblocking FIFO writer open returning `ENXIO`, and successful reuse of the
  same writer after replacing the FIFO with a regular journal. Reuse also
  checks clean replay, epoch/sequence zero, a regular descriptor, and a second
  balanced lock cycle. There is no `Thread.isActive` guard or timing-based read
  claim.

Long complete-suite runs also exposed two independent Session retry defects;
both were fixed rather than weakening their tests:

- a partially cancelled prepared batch is reused only when every original
  prepared item remains active, so removed work cannot resurrect the full old
  batch indefinitely;
- work promoted from an open capture is retargeted to the compatible sealed
  destination before validation/materialization, preventing later base loading
  from attempting to load the obsolete open source.

Checked production extraction is substantially more expensive than the old
unchecked paths. Existing bounded test waits were sized for the complete work,
and expensive parent-only Assemble/Data/Base/Task18 groups are no longer rerun
inside configuration-isolation child harnesses. The parent still executes all
of them once. The full provisional-promotion and partial-cancellation
regressions pass with the production fixes.

### Final validation

The complete HolyHammer selftest was rebuilt and run from fresh state/scratch
with the generated HOL runner (not by piping SML):

```text
cd src/holyhammer
../../bin/Holmake selftest.exe
rm -rf /tmp/task18-seventh-full-{state,scratch}
mkdir -p /tmp/task18-seventh-full-{state,scratch}
timeout 18000s env \
  HOL4_HAMMER_DIR=/tmp/task18-seventh-full-state \
  HOL4_SCRATCH=/tmp/task18-seventh-full-scratch \
  ../../bin/hol --maxheap 64000 --gcthreads=1 run \
  --holstate=../../bin/hol.state selftest
# exit 0; 1982 OK assertions; 0 FAILED
# real 14549.91s, user 14247.29s, sys 336.06s
```

This includes both final Store assertions, every Task18 Session assertion,
provisional promotion, incomplete-input retention, and dependency freshness.
The full log SHA-256 is
`53b732faaad151c5963a0c4e3929b3c9ce5eed840a96dc8c92b70973f978450a`.
Expected negative configuration-isolation compiler diagnostics are present in
the log; the owning assertions pass and the harness exits zero.

The required broad gate then completed successfully:

```text
bin/build -t --seq=tools/sequences/upto-parallel
# exit 0; src/holyhammer/selftest.log (237m) OK
# Hol built successfully.
# real 14551.44s, user 14254.68s, sys 349.09s
```

Its log SHA-256 is
`71c3b1f6f1a646dd5f2b71bbbf406a0dac1407a713c5af9690f21e31ed16bf05`.
The first broad invocation stopped after four seconds because `h4pedant` found
one overlength line in `hhLearnSessionProbe.sml`; that line was split, and the
complete result above is the clean rerun.

Final source checks all pass:

```text
tools/h4pedant/h4pedant \
  src/portableML/json src/AI/machine_learning src/holyhammer

git diff --check
rg -n $'\t| +$' <all changed SML/signature files>
# no output from any check
```

Final key source hashes:

```text
e3e7b7c3325e39ba3401e70aa7e83d408d06491aaefa998f092101ce54491ad8  src/holyhammer/hhLearnStore.sig
18695e3b79a0aa9abee904d4cffdb51e60fd535c2f906a6acf262720921bb202  src/holyhammer/hhLearnStore.sml
3dac1fce9a4b8123ebcdfb08b028cf34f3952ed48dddeff6acb0a835307a8d13  src/holyhammer/hhLearnSession.sml
cf95ce5b48c2c43edce348d02efc9d9f5fb14fcf6947ddbfadc8dfcea4159c0c  src/holyhammer/hhLearnSessionProbe.sml
a1ec5bd8b4775ca872ed413103e3100a92b4686f57ecfe7fba24cd6cb25a1058  src/holyhammer/selftest.sml
```

Generated focused harnesses, state/scratch trees, FIFO fixtures, and strace
artifacts were removed. The two final validation logs remain in `/tmp` for
parent inspection; no repository test log remains. No acceptance item is
knowingly deferred.

## Sixth independent rereview completion round

Both validated findings were fixed on the production paths.

- Data now has chunked checked string comparison/equality and checked recursive
  canonical frame/type/term/goal validation. Checked journal decoding no longer
  falls through `descriptor_node`, `scope_of_nodes`, `historical_fact`,
  `validate_structural_goal`, or `validate_statement_scope`; graph traversal,
  owner extraction, sorting, reversal, concatenation, hashing, identity checks,
  field checks, and final canonical comparisons retain the callback.
- Checked fact/source construction uses checked subject equality/consistency;
  witness comparators and duplicate checks are checked. Checked compatibility,
  scope and variant predicates are used by evidence merge. Active/inactive
  counts are carried by the filtering traversal instead of four unchecked
  suffix `length` calls. Session constructs named journal operations while its
  live ticket callback is still attached; Base and Store use checked scope,
  variant, observation-projection and exact-string operations.
- Store now identifies regular descriptors with `fstat`, seeks only regular
  files, and reads nonseekable descriptors directly. The FIFO regression waits
  for exactly one open state descriptor while the outcome is absent, proving
  the production `readVec` is blocked before sending the interrupt. It requires
  exact `NotDurable {error = Cancelled}`, zero pre-interrupt write/sync calls,
  closed state descriptor, lock cleanup, and successful writer reuse. No
  `Thread.isActive` guard was added. Locked same-descriptor replay/commit and
  the final pre-write irreversible boundary remain unchanged.

Landed authoritative regressions include:

- `hhLearnData checks nested multi-megabyte fact subjects`, using Astra's 5,000
  assumption / greater-than-1MB structural subject and an exact callback seam;
- `hhLearnStore checks nested journal decode and evidence merge`, replaying two
  large fact operations through checked decoding and retained merge;
- `hhLearnSession cancels before nested named subject validation` on the real
  named-human worker path;
- the strengthened real FIFO assertion described above.

Validation:

```text
cd src/holyhammer && ../../bin/Holmake selftest.exe
# exit 0

/tmp/task18-sixth-data-gap (production objects, generated HOL runner)
# exit 0; both large-subject and journal decode/merge assertions OK

/tmp/task18-sixth-named-worker (production objects, generated HOL runner)
# exit 0; named worker cancellation assertion OK

/tmp/task18-sixth-thread-diagnostic (updated reduced production Store harness)
# exit 0; replay, maintenance, abrupt-child, FIFO interrupt, cleanup and
# reuse assertions all OK

tools/h4pedant/h4pedant src/holyhammer
git diff --check
# both exit 0
```

A complete HolyHammer harness was attempted during this round with a
24GB/one-GC-thread runner. The final post-run edits only replaced remaining
unchecked callback-path comparisons/counts with checked forms:

```text
timeout 2400s env HOL4_HAMMER_DIR=/tmp/task18-sixth-full-state \
  HOL4_SCRATCH=/tmp/task18-sixth-full-scratch \
  ../../bin/hol --maxheap 24000 --gcthreads=1 run \
  --holstate=../../bin/hol.state selftest
```

It passed all reached tests, including the complete Store replay, maintenance,
abrupt-child and interrupt groups, then timed out after 40 minutes while still
in the pre-Task18 Base portion. Log: `/tmp/task18-sixth-full-sol.log`. This is
not claimed as a complete harness pass. Consequently the instruction to run
`bin/build -t --seq=tools/sequences/upto-parallel` only after that harness pass
was respected and the broad gate was not started. Repository temporary test
logs were removed; scratch/state folders made by focused tests were cleaned.
The focused Data, named-worker,
reduced-Store, and timed-out full-run log SHA-256 values are respectively
`de877fc813cc7aea38563a2b826ec2bffe76e11a4d2c973ada53e204e524c5f4`,
`d049bdfcf8d91153757c646e10c0880002408bfa2cec6a07d8c314bd23cadfe7`,
`4fbceb455aca960c697bcf9c91e5c9f81910a237e03d45ba16e0df13d8a6b5b7`, and
`8df2a53da529d51aafb50960b3eb9ec8a42db026ff2acb1f817ba9ee8a544af5`.

The parent still owns
independent acceptance and any final unchanged-source full gate.

## Fifth independent rereview completion round

All three validated findings from Astra's fifth rereview were addressed:

- Session creates one live-ticket checkpoint per prepared captured-human item
  and propagates it through both contribution builders and every nested
  identity, feature, dependency, witness, document, proof, observation,
  compatibility, and projection operation. The landed 20,000-assumption test
  cancels strictly inside this path and proves no model or commit follows.
- Callback-aware JSON, Term/mlFeature, Data, Base, Cache, Assemble, Learn,
  inventory, and Store paths no longer hide input-sized reverse, map, sort,
  compare, concatenate, encode, or hash intervals. Entry, bounded-unit, and
  final-return checks are present. Retained-snapshot construction and decoding
  were converted to the checked Data codec rather than merely scanning a
  callback-blind result.
- Store polls after lock acquisition throughout reversible preparation and once
  immediately before the first write. It returns the exact cancelled pending
  request before that boundary and deliberately performs no callback after it.
  Existing and new Store/Session regressions exercise both sides.

Validation performed in this round:

```text
cd src/portableML/json
../../../bin/Holmake --poly_not_hol selftest.exe && ./selftest.exe
# exit 0; 22 assertions, including final-callback-pending parser/printer tests

cd src/AI/machine_learning
../../../bin/Holmake selftest.exe && ./selftest.exe
# exit 0

cd /tmp/task18-fifth-focused
bin/hol --maxheap 24000 --gcthreads=1 run --holstate=bin/hol.state selftest
# bounded/final-return callback group: all 10 assertions OK
# live Session human-projection cancellation: OK
# Session postcommit receipt preservation: OK

cd src/0 && ../../bin/Holmake --poly_not_hol Term.uo
cd src/experimental-kernel &&
  ../../bin/Holmake --holstate=../../bin/hol.state0 Term.uo
# both exit 0

tools/h4pedant/h4pedant \
  src/portableML/json src/AI/machine_learning src/holyhammer
git diff --check
# both exit 0
```

The ordinary full HolyHammer run reached and passed both new Store boundary
assertions on repeated attempts, then the existing real abrupt-child test left
Poly/ML's loader with `Thread "Thread does not exist"`. A diagnostic run with
that Store group omitted advanced through 651 assertions for 30 minutes before
its external timeout. The required
`bin/build -t --seq=tools/sequences/upto-parallel` gate was also attempted; it
reached `src/holyhammer`, passed both Store tests, and failed at the same
post-crash Poly/ML condition after 786 seconds. Its generated test log was
inspected and removed. These are reported as non-passing attempts, not hidden
or claimed as green.

## Fourth independent rereview completion round

Astra's remaining P1 boundedness finding was fixed through the complete
runtime paths rather than only at outer callback counters:

- portable JSON parsing, JSON-tree construction and printing now have
  checkpoint-aware APIs; legacy APIs remain no-op wrappers;
- Data parsing, nested codecs, canonicalization, hashes, constructors,
  validation, aliases, witnesses and premises carry the checkpoint;
- Cache conversion, directory creation, chunked temporary output and
  validation are cancellable through the last reversible point immediately
  before rename; no callback is invoked after the irreversible publication
  boundary;
- Base extraction uses checkpointed feature/dependency work, and runtime
  theory inventory capture is callback-aware;
- Store journal framing, payload parsing, evidence application and committed
  reads are checkpointed, with callback exceptions preserved exactly;
- Assemble, Session and Learn now use these nested checkpoint-aware paths;
  `mlFeature` term/binder/feature extraction checks at a fixed work quantum.

Authoritative regressions added or strengthened:

- portable JSON: cancellation pending before malformed multi-MiB input,
  cancellation during a valid parse, and cancellation during output build;
- HolyHammer: pending malformed Data decode, large-goal feature extraction,
  checked journal replay, nested Data/Cache work, and cancellation exactly
  after conversion but before any cache publication;
- the shared-load isolation regression now commits its seed first, then holds
  the actual good/bad shared batch. This removes a scheduler race while still
  proving request-specific failure isolation and exact journal sequence 2.

Focused validation (all exit 0):

```text
src/portableML/json/selftest.exe
# all JSON assertions OK, including all three new cancellation assertions

src/portableML/selftest.exe
# exit 0

src/AI/machine_learning/selftest.exe
# exit 0

/tmp/task18-astra-fourth generated focused selftest via bin/hol
# all nine new bounded-cancellation assertions OK
# hhLearnSession shared-load isolation OK in the same fresh process

cd src/holyhammer && ../../bin/Holmake selftest.exe
# exit 0

git diff --check
# exit 0

tools/h4pedant/h4pedant \
  src/portableML/json src/AI/machine_learning src/holyhammer
# exit 0
```

The focused run used fresh state/scratch directories and `--maxheap 24000`.
No broad/full build was run in this round. Temporary fixtures/logs are under
`/tmp`; repository build outputs were removed after validation.

## Third independent rereview fix round

All four validated findings from the third rereview were fixed:

1. Shared materialization now validates each newly prepared request against
   the accepted prefix under its own exception boundary. A malformed theory or
   request-specific load failure fails only that ticket; valid neighbors remain
   owned and commit exactly once. If every new request fails while an older
   prepared batch exists, the worker restores that batch without needlessly
   rematerializing it through the same failing store boundary.
2. Callback-aware work now reaches Data evidence construction/merge/codecs,
   Base manifest/artifact reads and validation, Cache source conversion,
   nested assembled encode/decode and file publication, Assemble source/key/
   cache/model composition, and learner list/vector/array/dictionary passes.
   Stable sorting, deduplication, concatenation, copying and file reads use
   checkpointed traversal rather than corpus-sized blind helpers.
3. Base, Cache and Assemble use private tagged callback exceptions around
   fallback handlers and rethrow the original public exception. Callback
   cancellation cannot become a malformed/rejected artifact, trigger
   extraction/rebuild, or become `CacheFailure` during publication.
4. Both prepared-worker branches honor `materialize_retry_at`. New arrivals do
   not bypass an outstanding 30-second materialization backoff; an explicit
   flush may deliberately force progress after the fault is repaired.

Authoritative landed regressions added in `src/holyhammer/selftest.sml`:

- `hhLearnSession isolates request-specific shared load failures`
- `hhLearnData construction cancellation is bounded in-view`
- `hhLearnData merge cancellation is bounded in validation`
- `hhLearnData codec cancellation is bounded in nested rows`
- `hhLearnCache source conversion cancellation is bounded in-view`
- `hhLearnCache decode cancellation is bounded in nested rows`
- `hhLearnBase preserves public callback exception provenance`
- `hhLearnSession prepared work respects materialization retry time`

The shared-load assertion queues two valid tickets and one malformed ticket
while seed materialization is held, then proves exact durable observations and
statuses. The backoff assertion uses a real directory at the journal path,
checks one stable diagnostic for three seconds inside a 30-second window, then
repairs the path and uses explicit flush. The callback assertions measure a
complete corpus pass, raise strictly inside it, require the exact exception and
callback count, and verify valid Base/cache artifacts still hit afterward.

### Third-round validation

Fresh focused loaders were generated under `/tmp` from the landed Task18 test
section and production modules. They were built with `bin/Holmake selftest.exe`
and run through `bin/hol ... run --holstate=bin/hol.state selftest` (never piped
as SML). Passing groups, all exit 0:

- all eight new assertions above;
- callback restore, Base callback provenance, and shared-load isolation;
- malformed coalesced preparation, failed-selection retention, batch bound,
  arrival backoff, and the new 30-second materialization deadline assertion;
- in-work multi-unit Base cancellation.

The repository checks also passed:

```text
cd src/holyhammer && ../../bin/Holmake selftest.exe
# exit 0

tools/h4pedant/h4pedant src/holyhammer
# exit 0

git diff --check
# exit 0

rg -n $'\t| +$' <changed SML/signature files>
# no matches
```

`bin/build -t --seq=tools/sequences/upto-parallel` was run twice. The first run
found and led to fixing a latent read-only store-handle regression (canonical
root construction had created the state directory). On the second run all
ordinary HolyHammer assertions reached by the parent and its hermetic child
passed, including that fixed assertion, but two concurrently spawned Base
fixture processes exhausted Poly/ML store after roughly sixteen minutes; the
suite therefore ended nonzero at `src/holyhammer/selftest.log`. This resource
failure is reported rather than claimed as a pass; the generated log was
inspected and removed afterward. The focused production regressions above all
passed in fresh 24/32-GB processes.

Latest implementation/test hashes:

```text
8bff33e29434b0e9ed2302cbd95d4004e3a36733fef5840cc0c26fe0acede192  src/holyhammer/hhLearn.sml
da71385d2b5457781e47b8ef4aba12424d745213dc534c3d254231019a91963d  src/holyhammer/hhLearnAssemble.sml
ce4d54e8ddff0075dc5c06b52c20b22301c3fadab6e487ac84970a145f72b6ea  src/holyhammer/hhLearnBase.sml
44a0e987ba9bf036d294fccdfdc6107b0268a2007f0f91fb3ead4c3bc5f8b86e  src/holyhammer/hhLearnCache.sml
ce21bca0736e8af64ffb89b75360d3551202a409a6963ea8a9a5cc39320618bb  src/holyhammer/hhLearnData.sml
c41e342d2b3c098da08f282386817d614f8e7c65954d55cee21c2fc12ce3b132  src/holyhammer/hhLearnSession.sml
f1054a33c59a1a1457e0fa67143a07f2dce4963ee70583d6304e9a23ba790ef3  src/holyhammer/selftest.sml
```

## Previous fix round

All four findings in `Second independent rereview after Sol's latest fixes`
were treated as valid and fixed:

- Provisional promotion is per exact binding. Whole-theory `Recomputed`
  diagnostics now carry usable unchanged relationships, including the ordinary
  early-theorem/later-unrelated-theorem/export case.
- Preparation failures are isolated per queued request. Valid coalesced work
  continues and commits exact evidence; malformed work fails only its ticket;
  retryable work alone is retained.
- Store and writer use one canonical `{root, store_id}` ownership contract.
  Startup rejects root, configured identity, and adopted existing-journal
  identity disagreement before launching a worker.
- Bounded callbacks cover the remaining Base/Data/Assemble/cache/learner
  passes. Existing APIs are no-op wrappers. Callback failures during assembled
  cache decode/restore propagate as cancellation and cannot be relabelled as a
  cache rejection or trigger fallback rebuild.

New/strengthened authoritative assertions are:

- `hhLearnSession retains provisional named work until promotion` now adds an
  unrelated theorem before export.
- `hhLearnSession isolates malformed coalesced preparation` compares exact
  durable seed/good observations and excludes the malformed observation.
- `hhLearnSession rejects incoherent store ownership at startup` covers
  canonical root, configured ID and adopted ID mismatches.
- `hhLearnSession propagates cancellation inside cache restore` measures the
  cache-hit prefix, learner restore, and diagnostics suffix separately, stops
  strictly inside the multi-unit restore, proves no later callback runs, and
  confirms the next access remains `AssembledHit`.

## Latest validation

A generated `/tmp/task18-sol-focused/selftest.sml` imports production modules
from this worktree and extracts the landed Task18 definitions. It is built by
Holmake and executed through `bin/hol`, never piped as SML.

Passing isolated commands (all exit 0):

```text
cd /tmp/task18-sol-focused
<repo>/bin/Holmake selftest.exe

timeout 300s env HOL4_HAMMER_DIR=.../state-cb3 HOL4_SCRATCH=.../scratch-cb3 \
  <repo>/bin/hol --maxheap 24000 --gcthreads=1 run \
  --holstate=<repo>/bin/hol.state selftest
# hhLearnSession propagates cancellation inside cache restore: OK

timeout 300s env HOL4_HAMMER_DIR=.../state-mixed4 HOL4_SCRATCH=.../scratch-mixed4 \
  <same bin/hol invocation>
# hhLearnSession isolates malformed coalesced preparation: OK

timeout 240s env HOL4_HAMMER_DIR=.../state-handle HOL4_SCRATCH=.../scratch-handle \
  <same bin/hol invocation>
# hhLearnSession rejects incoherent store ownership at startup: OK

timeout 300s env HOL4_HAMMER_DIR=.../state-prov HOL4_SCRATCH=.../scratch-prov \
  <same invocation with --maxheap 16000>
# both provisional/incomplete assertions: OK

timeout 300s env HOL4_HAMMER_DIR=.../state-basecancel \
  HOL4_SCRATCH=.../scratch-basecancel <same bin/hol invocation>
# hhLearnSession cancels inside a multi-unit base-loading loop: OK
```

The first combined 16-GB focused attempt printed nine pre-existing Task18
assertions `OK`, then Poly/ML reported `Run out of store`; it is recorded at
`/tmp/task18-sol-focused/build-run3.log` and is not claimed as a pass. The
new regressions were therefore rerun in fresh 24-GB processes as listed above.

Final checks:

```text
cd src/holyhammer && ../../bin/Holmake selftest.exe   # exit 0
tools/h4pedant/h4pedant src/holyhammer               # exit 0
git diff --check                                      # exit 0
rg -n $'\t| +$' <all changed SML/signature files>    # no matches
```

No broad/full suite was run. Temporary work is confined to
`/tmp/task18-sol-focused`; no repository artifact was created.

## Latest source hashes

```text
710fe975f39902fddfbd1635862f1b1bbff4b66f7bde6ce2e60699ecdb47294f  src/holyhammer/Holmakefile
8c4269d7bdb5ed1116f224a79b50994d26d62f200afdecb5ed6852a454bca8e2  src/holyhammer/hhLearn.sig
9b604ca786f641b5cd5faf698d81ea912ec86ed1dd03da784e64198f8ab9a1d2  src/holyhammer/hhLearn.sml
0ae73d7ec0e1c58cee0b957a39571caa23ee4ae6289b26a6f48f3af52786e529  src/holyhammer/hhLearnAssemble.sig
677cc2ad5e52bd2dbe8dbb1c960a8dff7de3e68d1d2b4f58119595b9d6d5ba9c  src/holyhammer/hhLearnAssemble.sml
a3af506062819355d6f81bf9522257f5f57149f1c3fd3f5d16a6027bf7463649  src/holyhammer/hhLearnBase.sig
39bc62a6d4a1640770be83130b7d4458c041d22792707ba750eea14039fd7056  src/holyhammer/hhLearnBase.sml
5eb619d7d6757881122b2cf6a30314bed439c68457bfd27fcb3110250908fc6b  src/holyhammer/hhLearnCache.sig
85ad11677ab21dd77a4234c6a3de47f9bc1b00ec496d2bba678eaaa8736189e4  src/holyhammer/hhLearnCache.sml
e2fa222641889c0a309a75998b3a3e67afc328e87b06f15cf03afcea315038f8  src/holyhammer/hhLearnData.sig
54782450140496cd1b2318c97396dd0d1ad5b4143c216b4b645c77f8e706fe80  src/holyhammer/hhLearnData.sml
5c047fde53e61919bc6d7a29528c407f8b16cdadfc6fb891fc140ac51ad17f4d  src/holyhammer/hhLearnSession.sig
5cd3318696bdb0c5a0a7b32c29892e24ec9c31c3ef353e8ad775fde6ec9cbbab  src/holyhammer/hhLearnSession.sml
90bb4cb14da8408f9b192b902cfad26bb3e711d2b70376b11bb7c7de8d766a9e  src/holyhammer/hhLearnSessionProbe.sml
4a5cd7eda67423102ff7f6d7057eac71f807662b0c382d067db45c55c3c970f3  src/holyhammer/hhLearnStore.sig
6742cc4f3f60b2a5a86821d6b47d276f3e7dc0468843242f60ce44b7235cafdf  src/holyhammer/hhLearnStore.sml
54e43b55a271147ac7d7cc3f310cc6914961b37ee2eb5ae786e7f0e24fd59e6b  src/holyhammer/selftest.sml
```

## Original review fixes retained

- Retained generations are fenced by worker-run ownership and exact selection
  identity; restored foreign models and models from restarted workers cannot
  suppress a compatible same-owner generation.
- `enqueue` owns immutable `CapturedHuman`/`Refresh` requests. Worker-side
  projection derives one canonical contribution and its journal operation from
  each complete human input; callers no longer supply independent evidence and
  operations.
- Retryable pre-model I/O retains the exact request and retry deadline.
- Prompt memory materialization is separate from the oldest commit deadline.
- Concurrent flush callers share the drain completion they joined.
- The impossible private empty-batch exception remains removed.
- Exact distinct pending/durable observations cover reduced prepared-retry
  cancellation before append.

## Astra rereview fixes completed

1. **Provisional/incomplete input:** provisional named bindings and incomplete
   anonymous captures are retained explicitly in deferred work. They are not
   projected into final evidence, cannot receive an empty `WorkCommitted`
   result, and keep flush pending. A later compatible sealed source promotes a
   provisional named binding through the existing Task17 promotion relation;
   cancellation can remove unresolved deferred work. Named dependency lookup
   now also requires `Theory.uptodate_thm_in`, matching Base freshness.
2. **Post-append receipt:** the exact durable epoch, sequence, and store digest
   and every affected `WorkCommitted` ticket are recorded immediately after a
   successful append, before post-commit reread/rematerialization. Cancellation
   or failure during that later pass cannot falsify the durable receipt.
3. **Bounded cancellation:** callback-aware compatibility entry points were
   threaded through Base row/dependency/capture/loading loops, Assemble
   document/index/model paths, and learner train/restore loops. Existing public
   entry points remain no-op-checkpoint wrappers. Session maps those callbacks
   to live-ticket checks. The regression blocks inside a multi-theory Base load,
   cancels there, and observes that later work does not continue.
4. **Failed selection ownership:** latest inventory/selection is recomputed from
   usable queued, deferred, in-flight, prepared, and staged work. Failed or
   cancelled newest requests no longer poison a compatible older retained
   generation.
5. **Batch/backoff bounds:** prepared plus newly selected work never exceeds
   `max_batch`; excess queue entries remain queued. Adding new work preserves a
   prepared transaction's independent retry deadline instead of resetting it to
   the commit deadline.
6. **Exact durable digest:** `DurableGeneration.digest` now uses the digest from
   `hhLearnStore.Durable`, not Assemble's source/cache identity.
7. **Limits validation:** the public `worker_limits` constructor rejects
   nonpositive `max_batch`/`commit_attempts` and negative commit interval or
   retry backoff.

## Authoritative regressions

The landed `src/holyhammer/selftest.sml` Task18 group includes all original
review coverage and these rereview assertions:

- `hhLearnSession cancels inside a multi-unit base-loading loop`
- `hhLearnSession validates worker limits at construction`
- `hhLearnSession preserves a receipt during postcommit cancellation`
- `hhLearnSession failed newest selection retains older ownership`
- `hhLearnSession bounds total prepared and new batch work`
- `hhLearnSession arrivals preserve independent retry backoff`
- `hhLearnSession retains provisional named work until promotion`
- `hhLearnSession retains incomplete anonymous input outside durable D`
- `hhLearnSession dependency resolution applies theorem freshness`

The post-commit assertion also compares the published durable digest with
`hhLearnStore.replay_file`'s committed digest.

## Final focused execution

The temporary `/tmp/task18-focused` loader mechanically selected the landed
Task18 section from `src/holyhammer/selftest.sml`; module dependencies came from
the current source tree. It was built by Holmake and executed through the HOL
selftest loader, never by piping SML into `bin/hol`.

```text
cd /tmp/task18-focused
<repo>/bin/Holmake selftest.exe
# 2026-09-09 08:56:40 UTC, exit 0

rm -rf state-final3 scratch-final3
cd /tmp/task18-focused
timeout 900s env \
  HOL4_HAMMER_DIR=/tmp/task18-focused/state-final3 \
  HOL4_SCRATCH=/tmp/task18-focused/scratch-final3 \
  <repo>/bin/hol --maxheap 16000 --gcthreads=1 run \
  --holstate=<repo>/bin/hol.state selftest > run-final3.log 2>&1
# 2026-09-09 08:59:20–09:07:40 UTC, exit 0
```

All 27 Task18 assertions printed `OK` exactly once, including all nine rereview
assertions above. The successful run log SHA-256 was
`ea1a85a866760f51ac48562441813f50796ae5ace1ad3d6fd024c983dba9c410`.
The 16 GB bound was used because the immediately preceding run through the
generated default-heap `selftest.exe` exhausted Poly/ML store after its first
ten successful assertions (`run-final2.log`, exit 1); that failed attempt is
reported, not accepted as evidence.

Final loader/style checks against the same source:

```text
cd src/holyhammer && ../../bin/Holmake selftest.exe
# exit 0

tools/h4pedant/h4pedant src/holyhammer
# exit 0

git diff --check
# exit 0

rg -n $'\t| +$' <all changed non-selftest SML/signature files>
# no matches
```

No broad/full suite was run.

## Final source hashes

```text
710fe975f39902fddfbd1635862f1b1bbff4b66f7bde6ce2e60699ecdb47294f  src/holyhammer/Holmakefile
e345c5e728531be96a03529e8f66dd19b23c43a27af7ee1d747c21d39356e4b2  src/holyhammer/hhLearn.sig
e984d6bd4ae029143b443715d9368865c6dc41a914448d9941c4128e6dbf1b05  src/holyhammer/hhLearn.sml
6e7a1c6385be2dce2164ad9f47368cd594cbbc8c475a1e0360050ebed53845de  src/holyhammer/hhLearnAssemble.sig
0b3bd1014c45513f1ef3cdcdb83834ab9e7e420cbd7c1bf81c414a67ac0e6f13  src/holyhammer/hhLearnAssemble.sml
a3af506062819355d6f81bf9522257f5f57149f1c3fd3f5d16a6027bf7463649  src/holyhammer/hhLearnBase.sig
19b3d2127c80e9a4f421e5febe3a789e5d89aa8655d6696ced1326aab4d1cd7d  src/holyhammer/hhLearnBase.sml
c19d85c2b09bd9a2922818b7080435a779405028265509f4087721cd6abba4ae  src/holyhammer/hhLearnSession.sig
930ecf1327fa413a3d4548531133128254e57457502c01dc2474170013577ebd  src/holyhammer/hhLearnSession.sml
90bb4cb14da8408f9b192b902cfad26bb3e711d2b70376b11bb7c7de8d766a9e  src/holyhammer/hhLearnSessionProbe.sml
50603051e91b471330dad2af7761a32afacffaa96b690b8cd3966a3f3884da5e  src/holyhammer/selftest.sml
```

No implementation item is knowingly deferred. Independent source review and
the parent-owned unchanged-source broad/full gate remain the blockers to task
acceptance.
