# Semantic qualification — BLOCKED by portable-context identity

**Not qualified. No timed matrix. No product or checkpoint bytes changed.**
All work, failures, sources and outputs are retained under `.agent-files/`.
The parent-authorized native tests ran serially through `runtime.py.run` in
qualified runtime `engineering-001`; no other native process was running.
Native launches stopped immediately after isolating the product blocker.

## Blocking result (reported immediately)

The actual public `holyHammer.hh_learning_load [("nb",128)] R.delta` returns
`LearningLoaded {active=0,...}` instead of the required active=1,024.
Every inactive reason is:

> theory revision/closure or owning session changed

This is not a corrupt checkpoint, resource failure or count/ranking tolerance.
Independent raw decoding shows the historical descriptor is portable. A fresh
native post-load diagnostic reproduces the public certificate inputs without
altering the checkpoint or granting activation. Its live certificate is also
**Portable**. Both descriptors have exactly equal schema, current theory,
full ordered 284-theory closure, session=None and all 196 namespace binding
triples. **Only their namespace enumeration order differs.**

`work/candidate/src/holyhammer/hhDeltaContext.sml` serializes `#namespace`
without canonicalization in `descriptor_identity`; `compatible` compares that
serialized identity exactly. The actual namespace hash-table enumeration can
change when the driver/global namespace changes, even though every binding
still resolves to the same ordinary theorem and admitted corpus is unchanged.
Consequently these portable checkpoint observations all become inert.

This is a product-level portability/identity blocker, not permission to patch
activation, rewrite/re-save checkpoints, reorder product results or tune the
selector. No such workaround or optimization was made. A separate authorized
product decision/fix and affected qualification are required before completion.

Paths relative to `artifacts/task31/reference-refresh/`:

- Failed first public R/nb attempt:
  `engineering-001/qualification/semantics-R-nb-n007/`.
- Explicit new diagnostic preparations: `semantics-native-008/` and
  `semantics-native-009/`; corresponding fresh labels are
  `semantics-R-nb-n008` and `semantics-R-nb-n009`.
- Native exact result and certificate:
  `engineering-001/work/semantics-n009/candidate/R-nb-restore.json` and
  `R-nb-descriptor.json`.
- Independent difference summary:
  `tasks/evidence/TASK_18/reference-refresh/` (under `.agent-files/`),
  `semantics-descriptor-difference-009.json`.

## Valid, reusable evidence

`semantics-native-007/` is the immutable successful native oracle preparation.
Its manifest includes sources, copied ordinary theory attachment, relocated
object edges, `.hol/objs` layout, fixed input identities and native controls.
All 2,995 original ordinary attachment files were independently hash-checked;
all 279 theory names have their expected five attached files. The original
flat attachment/runtime/reference graph was never edited.

The independent oracle's actual native process uses the qualified ordinary
heap and pinned reference graph, not the candidate clock child or scorers.
It passes:

- 29,376 raw bindings, exactly 27,587 admitted candidates in original order;
- actual pinned feature extraction and full corpus/dependency/goal exports;
- original eligibility algorithm, all 8,192 actual checked anonymous
  `LIST_CONJ` proofs, complete TSV equality and exact raw checkpoint prefixes;
- independent kNN, MePo, NB and MeSh for all four states/eight goals:
  **128 independent rankings**. NB counts/logarithmic formula remain unchanged.

Six fresh-process public arms pass exact restore/ranking/state/isolation checks:
E/knn, E/mepo, E/nb, E/mesh, R/knn and R/mepo. This is **48 exact ranking
comparisons**. E/nb and E/mesh have the exact empty learned projection; all
ordinary arms stay at zero learned captures and return LearningSkipped.

The required 16 public arms are **not complete**. R/nb fails; R/mesh and all
G/M arms were not launched after discovery. There are seven valid processes
(one oracle plus six public arms), not a qualified 17-process result.

The read-only partial checker publishes:

`engineering-001/work/semantics-n007/`
`independent-oracle-partial-fixture.json`

It contains all independent rankings, exact intended learned-snapshot framing
and consumed identities, but explicitly sets `native_qualified=false`,
`launch_ready=false`, `partial_only=true`, `controller_admissible=false` and
`blocked=true`. R/G/M snapshots are independent intended projections, **not**
claims of successful public activation. It can support controller development,
but must not admit a timing row or substitute for the required qualified file.
**No `qualified-fixture.json` exists.** The full checker was exercised and
fails closed on the retained R/nb exit receipt before creating that file.

## Harness corrections and every retained error

No failed label, source preparation, output or receipt was overwritten.

| Attempt | Outcome / correction |
| --- | --- |
| Parent `semantics-oracle` | Cannot find selftest.ui; original receipt retained. |
| `semantics-native-stage-004.log` | Python preflight found the ordinary attachment had no `.hol/objs`; no native process. Private relocated theory/object view added; stage-004-v2 passed. |
| `semantics-oracle-n004` | SML QualStature undeclared: prior structure declarations were not committed before nested `use`. Explicit declaration semicolons in new preparation 005; no algorithm change. |
| `semantics-oracle-n005` | Exact population guard failed; no ranks. New preparation 006 adds diagnostics, no relaxed guard. |
| `semantics-oracle-n006` | Raw=29,180, admitted=27,587; missing exactly 196 boolTheory namespace aliases. `hol run` lacks the original interactive global open. New preparation 007 explicitly opens boolTheory; exact population guard then passes. |
| `semantics-oracle-n007` | Native success. First Python check failed on a rejected namespace alias's raw position, not an admitted row or rank. Narrow comparison correction below; v2 readback passes, unchanged native output reused. |
| `semantics-R-nb-n007` | Public restore guard fails; first attempt retained. New preparation 008 prints actual restore diagnostics. |
| `semantics-R-nb-n008` | Loaded with active=0 and 1,024 revision reasons. New preparation 009 adds a separate post-load descriptor diagnostic. |
| `semantics-R-nb-n009` | Same public failure; native descriptor establishes order-only difference and portable status. Product blocker reported; launches stopped. |
| `semantics-final-check-blocked.log` | Full qualification deliberately exercised; fails on unsuccessful native receipt, publishes no qualified file. |

Preparations 001/002 and their older Python-only failure/readback history
remain as described in `semantics-audit.md`. They were not overwritten or
used for native qualification.

The export-comparison correction is deliberately narrower than sorting raw
corpora: only namespace raw aliases that are up-to-date, duplicate an already
seen ordinary goal group, have unique names and are **never admitted** may be
compared by name rather than global hash-table enumeration position. All fields
of each alias remain exact. Ordinary raw traversal, admitted rows, feature and
dependency order, goal groups, neighbors, expansions and all rankings remain
strictly order-sensitive. No product result is sorted or repaired. Crucially,
this does **not** relax the public activation or state checks: they expose the
order-sensitive descriptor blocker rather than hiding it.

## Read-only restart commands

Run from the checkout. These launch no native process and never overwrite a
fixture; choose a new explicit output filename for another partial readback.

```
python3 -B .agent-files/tasks/evidence/TASK_18/reference-refresh/runtime.py \
  verify --epoch engineering-001
python3 -B .agent-files/tasks/evidence/TASK_18/reference-refresh/semantics.py \
  verify --out .agent-files/artifacts/task31/reference-refresh/semantics-native-007
python3 -B .agent-files/tasks/evidence/TASK_18/reference-refresh/semantics-partial.py \
  --out .agent-files/artifacts/task31/reference-refresh/semantics-native-007 \
  --diagnostic .agent-files/artifacts/task31/reference-refresh/semantics-native-009 \
  --fixture .agent-files/artifacts/task31/reference-refresh/engineering-001/\
work/semantics-n007/partial-readback-NEW.json
python3 -B -m unittest discover \
  -s .agent-files/tasks/evidence/TASK_18/reference-refresh \
  -p test_semantics.py -v
```

`semantics-native.py stage` is the corrected future staging entry, but do not
run it or any native arm automatically over these completed/failed labels.
It hash-verifies the attachment and preparation, creates a new private
HOLFileSys layout and freezes all controls. `run --arm` accepts just one
explicit arm, verifies the qualified runtime, then invokes `runtime.py.run`.
It contains no matrix scheduler, retries or timing experiment.

Final tests: sixteen Python/static tests pass, including rejected-alias order
bounds and failure to promote partial public coverage. The earlier 15-test
receipt and all prior logs are retained. Final runtime verification passes;
no broad build was needed because no product/runtime source changed. Final
local headroom was about 60 GiB. Retention remains local, not off-host backup.
The final source/report/log/output seal is `semantics-qualification-seal-010/`
under the artifact root. No native process remains running.
