# Independent semantic qualification preparation

**SUPERSEDED STATUS:** authorized serial native qualification was attempted.
The independent oracle and six public arms pass, but R/nb public restoration
activates zero observations because the portable descriptor depends on
namespace enumeration order. Qualification is **BLOCKED**, not complete.
See `semantics-qualification-report.md` for every retained attempt, the
native descriptor proof, partial fixtures and safe read-only restart commands.
The original preparation notes/snippet below remain historical; do not run
the obsolete snippet (it lacks the required object manifests).

**PREPARATION ONLY. NOT launch-ready. No native HOL process, compilation,
build, prover or timing trial was run by this task.** Native execution belongs
to the runtime/qualification agent. Neither existing audit was changed.

## New owned sources

- `semantics.py`: independent bounded raw checkpoint decoder, arithmetic and
  exact semantic export comparisons; preparation/readback and fail-closed
  native-result checker. It contains **no native launch operation**.
- `qualification.sml`: independent native oracle/selftest source. It rebuilds
  the ordinary admitted corpus, reproduces the original eligibility algorithm,
  constructs all 8,192 actual checked `LIST_CONJ` proofs, then independently
  computes all four methods for E/R/G/M and the eight fixed goals.
- `qualification-candidate.sml`: sixteen singleton, fresh-process public-file-
  restore checks. Ordinary arms must return `LearningSkipped` and remain at
  zero NB captures; learned arms require `LearningLoaded`, the exact active
  count and no inactive reasons. Every ranking uses `select_current`.
- `test_semantics.py`: fourteen Python/static tests.

No product sources, predecessor sources/checkers, runtime files, candidate or
reference templates, or other agents' files were edited. New generated semantic
preparations are under `.agent-files/artifacts/task31/reference-refresh/`.

Final static preparation: **`semantics-preparation-003/`**.
Manifest SHA256:
`2d0af18c70b73f978dc1317e59dd8ab20a22416f8d37d117ee856a292d429257`.
It retains the consumed preparation/test sources, native drivers and narrowed
oracle definitions; every generated file and all nine fixed input files are
hashed and read back. Native output is intentionally absent. `launch_ready`
and `native_qualified` remain false.

| Source | SHA256 |
| --- | --- |
| `semantics.py` | `cd8b02436ae2f64a602d5de6db9524d5564823bdae02a10677d842743bb3bb2b` |
| `qualification.sml` | `dc2661f7202a0498c88fa654b806dcc2b7bdd911c180a5e8d0acd5ac6e803842` |
| `qualification-candidate.sml` | `77fed8ea931fd1af935dcf3e84b6afa3252a3bb96461298f315075e2aec88dec` |
| `test_semantics.py` | `d4ef27c985ac463d843a9eb2550168c2a83ef13a4503d037229e7ac77d67d42a` |

## Independence and coverage

Read `candidate-audit.md`, `reference-audit.md`, the retained full semantic
JSONL, the original observation/candidate TSVs and **actual E/R/G/M delta
bytes**. Also inspected the retained TASK04/TASK22 eligibility recipe,
TASK13/15 gate oracle, candidate NB batch/formula selftest, MePo comparison
selftest, and narrow codec/state identity definitions.

The prepared oracle is **not** the old gate driver: that driver obtained its
NB scores from `hhNB.scores`, used product in-memory initialization, and did
not independently qualify public file restore. Those paths are excluded here.

- Feature extraction is the pinned natural `mlFeature.sml`, under a distinct
  `QualFeature` structure, not `hhNBFeature` or candidate extraction outputs.
- kNN uses the retained natural score-only heap algorithm, pinned feature
  weights and ordinary one-hop dependency expansion. Native corpus export
  checks every raw/admitted row, string/integer feature, goal, dependency and
  full neighbor/expanded order against the fixed full JSONL.
- MePo/MeSh use retained slow algorithm definitions from the verified consumed
  archive, not product ranks. Product-dependent capture/cache helpers and
  unused fetch constructors are removed with unique, checked source cuts.
  Only the narrow ordinary simp stature reader is reproduced. The source
  provenance and original/prepared hashes are in the manifest.
- NB independently enumerates complete resolved ordinary proofs, excludes
  definition sources, deduplicates proof keys before pure-target filtering,
  applies self prior 1000 and learned increments, and counts distinct document
  membership for DF. Its direct logarithmic formula and full score-only sort
  never call product compile/count/score/rank functions. MeSh consumes these
  independent completed legs, with its own alias, dependency and induction
  metadata. All 128 final ranking comparisons are exact, including ties.
- The original eligibility algorithm, not the TSV support list, chooses the
  8,192 anonymous checked conjunctions. Every accepted proof must be fresh,
  meet original limits, and equal its original support/feature TSV row.
  Independent neutral goal DAG text ties actual checked native goals and
  supports to every raw checkpoint prefix. Raw wire fields, not candidate
  summaries, determine expected learned document/proof identities, counts,
  DF, incidences and payload bytes.
- Candidate diagnostics must match the exact independent learned projection,
  including per-document integer features. A successful final check exports
  independent ranking fixtures and the **exact framing expected by the
  timing template's learned snapshot**, with consumed output identities.

The existing independent Python hash/order/TFIDF audit was reproduced rather
than treated as the missing native extraction proof. Only rounded printed
TFIDF reals use relative/absolute `2e-10` tolerance. Features, counts, document
identities, proof membership, dependencies and rankings have no tolerance.

Static raw-wire projections (NOT native state qualification):

| State | Documents/proofs/active | Incidences | Payload bytes | DF keys | Premise rows |
| --- | ---: | ---: | ---: | ---: | ---: |
| E | 0 | 0 | 0 | 0 | 0 |
| R | 1,024 | 1,282,660 | 10,478,630 | 4,604 | 1,051 |
| G | 4,096 | 4,554,954 | 42,861,621 | 17,695 | 4,218 |
| M | 8,192 | 9,568,327 | 89,196,254 | 33,427 | 8,525 |

These projections are only promoted after native checked-proof reconstruction,
corpus parity, sixteen public restores and independent all-method parity.
Native SML syntax/type compatibility, numerical tie parity, actual raw/native
hypothesis ordering, state activation and payload parity remain **unverified**.
No candidate result may fill an oracle discrepancy. Any such failure requires
a new source preparation and retained failure, not a tolerance or rank patch.

## Executed Python-only checks

```
python3 -B -m unittest discover \
  -s .agent-files/tasks/evidence/TASK_18/reference-refresh \
  -p test_semantics.py -v
python3 -B .agent-files/tasks/evidence/TASK_18/reference-refresh/semantics.py \
  prepare --out .agent-files/artifacts/task31/reference-refresh/\
semantics-preparation-003
python3 -B .agent-files/tasks/evidence/TASK_18/reference-refresh/semantics.py \
  verify --out .agent-files/artifacts/task31/reference-refresh/\
semantics-preparation-003
```

All fourteen tests pass. Logs: `semantics-tests-v2.log`,
`semantics-prepare-v3.log`, `semantics-readback-v3.log`. Static style check:
all four source/test files have no tabs/trailing whitespace and <=80 columns.
Tests cover malformed CRC/length/magic/trailing bytes, canonical varints,
node-versus-goal hint references, local DAG numbering/sharing, byte framing,
DF versus proof incidence, exact export feature/dependency order, immutable
first JSON, missing native completion, product-free narrowed oracles, actual
public restore source boundaries, and independent timing snapshot framing.

Preparation 001 failed during Python readback because the first independent
wire reader confused hint arena references with goal references. Its failure
receipt remains intact. The corrected interpretation has a dedicated test.
Preparation 002 passed static readback but predates final native receipt checks,
framing export, per-document feature checks and source retention; it is not the
final driver identity. Both old directories remain; no native attempts exist.

003 retains 758,704,639 bytes (about 724 MiB), principally exact expanded state
fixtures. Large identity text is retained intentionally rather than substituted
with hashes. Last disk check showed about 60 GiB free; this is not a future
resource/headroom guarantee. Retention is local, not an off-host backup.

## Native handoff command contract — NOT EXECUTED

First finish and readback-verify the runtime agent's ordinary/pinned-reference
and neutral-clock qualification. Re-audit headroom and freeze a serial budget;
17 processes each capped at 600 seconds is a **ceiling of 10,200 seconds**, not
a measured forecast or authorization. No matrix or concurrent native test is
allowed. Keep the prepared sources/inputs and runtime frozen while consumed.

The existing `runtime.py.run` wrapper provides started/exit/log/time receipts,
restricted bubblewrap aliases, fixed 4 GiB heaps, and no overwrite/retry. The
following is the native agent's intended command, after its own preflight.
Use the actual qualified runtime epoch in place of `engineering-001` if changed.
It deliberately fails if native output directories already exist.

```python
# Execute from the checkout only after runtime qualification and authorization.
import importlib.util
from pathlib import Path
base = Path('.agent-files/artifacts/task31/reference-refresh').resolve()
tools = Path('.agent-files/tasks/evidence/TASK_18/reference-refresh').resolve()
spec = importlib.util.spec_from_file_location('refresh_runtime',
                                            tools / 'runtime.py')
rt = importlib.util.module_from_spec(spec)
spec.loader.exec_module(rt)
epoch = base / 'engineering-001'
rt.verify(epoch)                       # read-only; must already be qualified
prepared = base / 'semantics-preparation-003'
inputs = base / 'reference-audit-003/inputs'
work = epoch / 'work/semantics'
work.mkdir(exist_ok=False)
oracle = work / 'oracle'
candidate = work / 'candidate'
oracle.mkdir()
candidate.mkdir()
paths = work / 'paths.txt'
with paths.open('x') as stream:
    stream.write(str(epoch / 'work/ordinary/fixed-theories') + '\n')
common = {'HHSEM_INPUTS': str(inputs), 'HHREF_PATHS': str(paths)}
hol = epoch / 'work/candidate/bin/hol'
def command(heap, script):
    return [hol, 'run', '--holstate=' + str(heap), '--minheap=4096',
            '--maxheap=4096', '--gcthreads=1', script]
rt.run(epoch, 'semantics-oracle',
       command(epoch / 'work/candidate/bin/hol.state', 'selftest'),
       prepared, dict(common, HHSEM_OUTPUT=str(oracle),
                      HHSEM_GRAPH=str(epoch / 'work/reference-graph')))
for state in ('E', 'R', 'G', 'M'):
    for method in ('knn', 'mepo', 'nb', 'mesh'):
        rt.run(epoch, 'semantics-' + state + '-' + method,
               command(epoch / 'runtime/candidate-clock.state',
                       'candidate-selftest'),
               prepared, dict(common, HHSEM_OUTPUT=str(candidate),
                              HHREF_STATE=state, HHREF_METHOD=method))
```

Before executing that snippet, independently recheck the flat theory directory's
279-name/object mapping against the retained attachment manifest. This script
uses its already prepared relocated directory, not a rewritten historical path
file or predecessor runtime. The oracle prepends the pinned reference graph
**before loading modules**; the candidate must NOT prepend that graph.

After all 17 native executions finish successfully, run the read-only semantic
checker (path variables here denote the directories in the snippet):

```
python3 -B .agent-files/tasks/evidence/TASK_18/reference-refresh/semantics.py \
  check --out "$prepared" --oracle "$oracle" --candidate "$candidate" \
  --runtime "$epoch" --fixture "$work/qualified-fixture.json"
```

This verifies runtime-qualified/exit/log receipts, exact command/heap/cwd/input/
output controls, full corpus exports, checked prefix/raw checkpoint identity,
all 128 independent method/state/goal rankings and exact learned projections.
It exclusively creates the final fixture only after success; `launch_ready`
remains false even then because clocks/controller/resources/stability and the
rest of engineering preflight are outside semantic qualification. On restart,
read back preparation/receipts; do not rerun `prepare`, delete a failed row,
replace outputs, or retry a started native label.
