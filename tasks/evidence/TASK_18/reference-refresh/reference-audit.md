# TASK18 fresh-reference source/input/runtime preparation audit

**PREPARATION ONLY; not launch-ready, not a timing pass.** No native HOL
process, timing trial or build was launched. Product sources and all predecessor
roots were read-only. The fresh-reference amendment was read first and governs
this work; the missing historical natural3 files are a loss record, not a launch
dependency. Historical TASK22 failure is not reversed.

## Deliverables and restart

- `reference.py`: NEW bounded retention, source-graph/fixture preparation and
  read-only verification; deliberately has no native runner.
- `reference.sml.in`: NEW natural reference driver, one first result followed
  by 20 complete eight-goal cyclic rounds, rotations 0/1/2. No preliminary batch,
  matched-TSV selection, product imports, learned setup or forced GC.
- `test_reference.py`: five small Python preparation tests.
- `reference-preparation-v3.json`: compact hash receipt for the final tools,
  tests and archive manifest. `reference-source-audit.json`: separate current
  checkout/source reuse comparison (its archived-input anchor is preparation 002;
  those input identities are unchanged in 003).

All paths below are relative to `.agent-files/` unless explicitly `/tmp`.
Final preparation root:

`artifacts/task31/reference-refresh/reference-audit-003/`

Manifest SHA256:
`811b64a6ff800c99a6d3c44f201081ed6446eeaefdd7eff2090fb04815ece3a7`

Generated reference source SHA256:
`9c09a430e9d3dbd73cdc0d72cee9fdc203c879284c3ecc6eb0ae238855ea7e01`

Commands, from the checkout (Python only):

```
python3 -B .agent-files/tasks/evidence/TASK_18/reference-refresh/reference.py \
  prepare --epoch reference-audit-003
python3 -B .agent-files/tasks/evidence/TASK_18/reference-refresh/reference.py \
  verify --epoch reference-audit-003
python3 -B -m unittest discover \
  -s .agent-files/tasks/evidence/TASK_18/reference-refresh \
  -p test_reference.py -v
```

Preparation requires a **new** epoch name and refuses overwrite. To restart the
completed preparation use `verify`, not `prepare`; verification consumes only
retained files, preserves the original manifest bytes and launches nothing.
The final test/readback logs are `reference-{tests,readback}-v3.log`; five tests
pass, including wrong archive hashes, unexpected/duplicate members and immutable
first JSON bytes. These are NOT the full benchmark driver's synthetic tests.

## Pinned natural source and actual compatible runtime choice

Reference pin: `cccaa27d7099cbadc886983020cbe745db7793f3`.
Natural public work is exactly `create_thmdata ()`, `fea_of_goal true`, then
`thmknn_wdep ... 128`, including ordinary dependency expansion. Every warm call
repeats that public work; native ancestry/feature caching is not disabled.

The original TASK03/04 runtime directories are absent/prunable; their original
executable/heap hashes in TASK04's frozen plans are NOT available runtimes.
Do not splice those old heaps into another executable. The available shared
ordinary stack is `/tmp/holyhammer-task18-repair/bin/hol` plus its own
`bin/hol.state` and parent `bin/hol.state0`, and the retained TASK18 ordinary
attachment. This is the normal ordinary parent, **not** the candidate-only
`clock.state` or `runtime/holyHammer.state` child. TASK18's retained public
E/R/G/M imports already used this executable/ordinary-parent/theory stack.
Fresh pinned-reference graph loading against it still needs narrow qualification;
this audit does not claim to have restored it in a new process.

| Available runtime file | SHA256 |
| --- | --- |
| `bin/hol` | `c1456e024baf299e1b0d9ce252a59ec6e2720ec89f9959bd9bfcb974b82967a1` |
| `bin/hol.state` | `1efb3df70958a02580c0c139dfba10c472b972252ad4520585e5ecf425f2604d` |
| `bin/hol.state0` | `afce05d1968d297bcdc0fd2c9f5aa0f7e2fb776d12de7a3902adef43c19329ca` |
| `src/num/termination/numheap` (dependency, NOT selected entry heap) | `6875f38a6a935114be7346359cde17ef22eeb75be61f6af1d941a662120d34e5` |

Exact runtime sizes and archive member locations are in `manifest.json.runtime`.
The reference must use the same pinned ordinary kernel/theory closure as the
candidate; a larger/learner-containing reference image is not an alternative.
Prospective native command shape, NOT launched or frozen as runnable here:

```
<shared-hol> --gcthreads=1 --minheap=4096 --maxheap=4096 run \
  --holstate=<shared-ordinary-hol.state> <retained-epoch>/reference
```

The final launcher must resolve saved-state parent paths, configured HOLDIR,
ordinary objects, module paths and ELF libraries before freezing this command.
The environment names required by the generated SML are explicit in the template.
Candidate uses its independently qualified code-only clock image, not the
reference heap; all differences and neutral instrumentation need final review.

### Transitive graph, not just two selector files

`reference.py` traversed retained text-object edges for `mlThmData` and
`mlNearestNeighbor`: **194 modules, 717 original files, 2,509 edges**. It records
original and resolved edges, explicitly maps predecessor checkout aliases, fails
on missing edges and stages a new flat graph. Every staged object edge points
into the new preparation root. There are no product `hh*` modules in this graph.
The similarly named `hhLearn*Theory` proof fixtures in the ordinary attachment
are ordinary theories, not service code.

317 tracked source/signature files are pinned from git; exact identities are
`manifest.json.pinned_sources`. Generated/configured files retain exact bytes
and are separately listed, not falsely labelled git-tracked pin bytes. Additional
static checks prove `Thm.sml` and `Thm-sig.sml` equal pinned `std-thm.ML` and
`std-thmsig.ML`; see `reference-source-audit.json`. Parser-generated sources,
Systeml configuration and saved-state provenance still need the final shared
closure audit. The ordinary attachment has **2,995 files**, all individually
checked against the retained public plan and retained in its consumed archive.

Key pinned implementation hashes:

| Source | SHA256 |
| --- | --- |
| `mlThmData.sml` | `dfaa91e286febf2ce786f1259dd635d6593dd59bc15b60db4c87ccb077a6ac12` |
| `mlNearestNeighbor.sml` | `c5686f634e4179e0f2c3da98576f5f9355341fde6e0fe71edea040e8bf895d46` |
| `mlFeature.sml` | `817b5da556a1870ff8b8b84297a337ed52f81e70d2bb5e1a5bfc2f7da53e0d25` |
| `aiLib.sml` | `e35084b20c3cc5c33aab0aecd4f47be09c91272891e19b6e6b1abc3f12773434` |

Do NOT load the retained candidate graph unchanged as reference: `mlFeature`
**and `smlRedirect`**, each implementation and signature, differ from the pin.
The former has exact-cache-miss extraction extensions. The latter adds the
heap-builder descriptor-release/first-use reacquisition seam. The NEW reference
graph substitutes all four pinned files. Pinned smlRedirect's eager descriptor
duplication belongs in fresh ordinary source loading, not a saved product image.
All four old/new hashes are in `manifest.json.source_substitutions`. Other
tracked consumed sources matched the pin. The graph is a source preparation,
not proof that stale retained object manifests compile unchanged: a narrow build
and selftest are still required. No such build was run here.

## Fixed inputs and raw checkpoint availability

The semantic corpus is available without recovering either missing raw plan:

| Retained fixture | SHA256 |
| --- | --- |
| 279 ordered theories | `0638d201d63c0918f282ab02a0928f79f97ccd5442e8140d96a27973ac5c6f0d` |
| eight ordered n128 goals | `c50180dd6b54efc52aa343a137ae945db0e68344551c84227dde6feb254fe4ec` |
| original 32 readiness dispatch rows | `b4320edf78c6a72d1328556b8e9522d5af537afe9444a9e2fbac50b743535dcd` |
| admitted candidate TSV | `5c36502a2f19f9ed74652a619c5d79e8ec9ca066d8905c22b44f1939154c7da9` |
| 8,192 observation support/feature rows | `d859f4de9152ef19cae5932e42bd8b65252be6d9e75595816bd16eeed7bf46f3` |
| retained full semantic JSONL | `7da77c6b4d4ab01f8ad88faa09008035a6a980dbd8fa2d91e59280cc44b6f480` |

Theory order matches TASK03's fixed dispatch independently; goal order matches
TASK04's unchanged contract. The original readiness bytes were independently
projected to the same eight goals and each original `mepo/knn/mash/mesh` quartet.
All limits are 128. Original `suite.json` and `inputs.json` bytes remain lost;
a recovered semantic suite with a different hash is not their recovery. Their
metadata is not silently substituted. The actual fixed theories/readiness bytes
and authoritative semantic projections are retained. The full original
`learning-workload.json` is unavailable in the bounded roots inspected; its
expected contract hash remains `a459c12a8c947270cd120c39137cf9d8cc04f78e2b2c4fe4715fbdc31b33e94b`.

The **actual raw TASK17 checkpoint bytes** exist, match TASK18's frozen public
plan, and are copied directly into `inputs/`, not inferred from saved summaries:

| State | Records | Bytes | SHA256 |
| --- | ---: | ---: | --- |
| E | 0 | 27 | `95090294e2c8c98f7928298dcc37b4d27716c50412ad2e30799b029f670359bb` |
| R | 1,024 | 670,790 | `bb610b6a5ee4a1ca4b61b814a7e3a73e6cc202f396346042f1e7b8c5319bc6cf` |
| G | 4,096 | 2,833,809 | `71b1e14befb13118196b5684ae460a16faba03e93c7d558417243bda843117a1` |
| M | 8,192 | 6,091,507 | `cd571b2d0119f251711c298b0c569bf13faaf4924309710646cd405bce26fc5c` |

Their public E/R/G/M receipts/logs and consumed source/runtime are retained.
One public MeSh process/state establishes neither a four-method engineering
matrix nor full-prefix independent proof qualification. Supports/features allow
checked LIST_CONJ reconstruction later; anonymous goals must actually be rebuilt
and eligibility, exact state/counts and rankings independently checked before
benchmarking. No proof reconstruction was run here.

## Independent semantic paths and honest limits

NEW Python readback independently checked the retained 92,293,911-byte export:
27,587 admitted rows / 29,376 raw bindings, goal-group admission/staleness and
reverse-prepend native order, every admitted feature's 263/modulus hash from
exported string features, exact candidate TSV bytes, document frequencies and
power-six TFIDF (rounded printed weights checked with declared tolerance), and
same-order one-level dependency expansion/truncation for all eight goals.
Maximum absolute printed-weight discrepancy is 0.0000034812837839126587;
relative/absolute tolerance is 2e-10. Features/order are exact, not tolerant.

This is independent arithmetic over retained exports, NOT independent extraction
of HOL terms or independent resolution of theorem dependency tags. It also does
NOT independently re-score the full population's heap tie order. These missing
coverage flags are explicitly false in `manifest.json.semantic_checks`.

Applicable retained semantic paths, inspected rather than blindly replayed:

- TASK03/04 `reference/selftest.sml`: literal weighted scores, duplicate names,
  zero limit, native score-only heap ties (`[z,a,a,b]` -> `[z,b,a]`, reversed ->
  `[b,z,a]`), checked proof dependencies, namespace aliases, natural admission,
  and explicit-natural parity. Twelve assertions, not a full-population oracle.
- TASK04 `state-fixture/selftest.sml` and STATE_CORRECTION explain the exact
  checked-proof recipe/eligibility. Their source is retained in this checkout;
  the missing workload JSON is not reconstructed by its summary.
- TASK18 `hhMePoComparisonSelftest.sml` uses literal symbol/frequency oracles;
  its exact fc999 source is retained in consumed archives. Other methods must
  keep their own oracles. Candidate NB/MeSh outputs are not natural-kNN outputs.
- TASK13's retained screen/feature-extension/generator were inspected and copied
  for provenance. They patch old driver checks, depend on missing historical
  reference roots, and generate shared/in-memory method initialization. They
  must NOT be run as the new public-file-restore screen or used to bypass loss.
- TASK18's public.py/public-feasibility/run scripts retain actual public load,
  clock additions, save/restart and exact-state seams; they are feasibility
  coverage, not the new 57-process driver.

The final reference exporter runs only after all timed calls. Unused matched,
fixture and phase-timer adapter functions are excluded from the new reference
source, so unrelated setup cannot inflate its cold denominator. The parent must
charge launch-to-flushed-entry plus disjoint setup and post-theory-load work;
all imports remain charged to parent cold. Candidate's eager bootstrap/import
hooks require their separately qualified clock accounting. No timing ratios
were inspected to choose this implementation.

## Candidate identity, retained evidence and remaining preflight

The retained `hhMePo.sml` and two changed selftests are byte-identical to
`fc999e037`; implementation SHA is
`2acf94356c02917cbe69fa088d4eeecc755ff3686d2194c7f0c0dcb6714eba76`.
The public plan records pre-patch base `234832303e4ea7b8d1bf6111312bf7501e0ea603`
plus allocation patch SHA
`f42623445b6c8964301acdd8740d20176852e7233bf74534da311347223844ab`;
that is not a claim the measured tree equalled its base commit. All consumed
identities, ordinary/clock heaps, logs and exact receipts are preserved.

Current checkout HEAD at audit is `5652a314a9aa7990eed191f17f77a75bf9ac7ba3`.
Of 206 retained non-object source/signature paths compared, 73 still match,
38 differ and 95 are absent in this checkout. Exact changed/missing lists are
in `reference-source-audit.json`. In particular current aiLib/mlFeature/
smlExecute/smlRedirect and public holyHammer paths differ. Therefore the old
broad build and 13,661-assertion result may support the archived fc999 runtime,
NOT an unqualified claim about rebuilding current checkout sources. The parent
must choose/freeze the actual consumed epoch and invalidate affected semantic,
lifecycle and build coverage by that graph, without manufacturing a source fix.

Still required before native trials: shared pinned ordinary closure/heap-parent
and ELF-library audit; relocation/configuration materialization; narrow pinned
reference compilation/selftests; fresh full-profile exact features/frequencies/
order/dependency parity; independent all-method rankings and checked E/R/G/M
state oracles; final neutral clock qualification; complete synthetic driver/
checker tests, immutable zero-launch restart, exact 57 physical slots and 512
latency decisions; reference stability rules; resource/disk/headroom checks and
hard serial budget. The prepared manifest explicitly sets `launch_ready=false`.
No new reference-validity or latency decision was made.

## Retention, errors and failure domain

003 retains **781 files / 194,442,898 bytes**, excluding its 2 MB manifest.
The two predecessor consumed archives were copied and every uncompressed member
read back against the original identity maps: 3,487 public and 476 workflow
members. Original paths map to relative retained archive/member/hash locations.
Archive hashes:

- public: `1fd21b01c661fef30feb8f32305bd5f9b0239e6ab3750bd7cba894a8ee098b1a`
- workflow: `3d14fbcba58f3265aa46793d450bbb31d559599405e4d5dfc2cbcac2664e93c8`

The 26 missing historical files were rechecked absent; their original hash/path
loss manifest is retained unchanged. No missing clock was fabricated. No
predecessor worktree or raw root was moved, cleaned or modified.

Preparation 001 stopped on dangling sigobj aliases; its partial copies and
`PREPARATION-FAILED.json` remain. 002 completed static preparation, then the
small synthetic duplicate-member test exposed a leading-slash check bug. The
verifier was corrected and all archived inputs reverified; the failed test log
and subsequent passing v2/v3 logs remain. Before 003, unused adapter setup was
removed. A new preparation was warranted by those verifier/source changes,
not candidate ratios. None of these are interrupted timing rows. Preparations
001/002 remain explicitly non-authoritative for the final source; no files were
overwritten to erase failures. Together the three preparations occupy about
563 MiB. No native timing or build accompanied any correction.

Retention is on the checkout's local filesystem, **not off-host backup**.
No off-host copy was made or claimed. Future benchmark receipts must be written
directly into their own retained epoch, not into predecessor `/tmp` roots.
