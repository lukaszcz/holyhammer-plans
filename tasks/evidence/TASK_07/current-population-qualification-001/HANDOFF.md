# TASK07 current-profile qualification evidence

This is a scoped evidence map, not completion of TASK07 or a performance
qualification. The adopted prospective policy is
`../../../POPULATION_AMENDMENT.md`, SHA256
`f438584df9c0f9d26faccdf94db08326726ed550162f8167dcb71f47a2174bd0`.
The predeclared 279-theory/eight-goal profile is
`../profile-current-plan-001/PROFILE.json`, SHA256
`57eabb82e782be7929502e828fb3fc265aa974792ee97d01058a7e89461580ba`.
The fixed goal/count inputs are in `../profile-current-inputs-001/`. The
profile was frozen before these results; no theory or goal was changed in
response to them. The six predeclared source-selected replacements and their
non-equivalence caveat are documented in `../profile-current-plan-001/SELECTION.md`.

Both arms used a versioned TASK04 qualifier derived only by replacing its
historical numerical count predicate with positive raw/candidate/distinct-name same-sequent group
counts and zero stale. The exact adopted policy and original stage hashes are
recorded in `../qualification-source-current-{develop,candidate}-001/SOURCE.json`.
All other checks, including independently counted distinct-name groups,
279 providers, eight goals, score-tie witnesses, goal features/dependencies,
ordered rows, machine-real weights and rankings, remain in the qualifier.
Tie witnesses use a source-equivalent heap replay; they do not instrument the
original comparator directly.
The shared bootstrap records the initial min-heap module list, loads
Qualification and testutils, and then observes `numLib` before the ordered
provider list. Each source callback trace includes
`$(HOLDIR)/src/num/numLib.sml` (528 develop and 530 candidate callbacks).
This changes the entry context relative to the earlier v1 observation.

| Arm | Raw bindings | Admitted | Distinct-name same-sequent groups | Stale |
| --- | ---: | ---: | ---: | ---: |
| Pinned develop | 30,128 | 28,307 | 1,598 | 0 |
| Candidate runtime | 29,184 | 27,672 | 1,368 | 0 |

The candidate qualification runs use the TASK05 lower plus the fixed theory
overlay; they do not execute the final d68 direct-selector source. Both
controller natural and matched processes passed in each arm, comparing
ordered natural rows against that arm's separately frozen matched TSV,
including weights, rankings and dependency-expanded outputs. They do not
establish cross-arm equality or direct-selector parity. Natural audits and
matched results are under `../population-work-current-{develop,candidate}-001/qualification/`;
all phase owner and frozen command receipts are under
`../population-{freeze,natural,matched}-current-{develop,candidate}-001/` and
corresponding `*-proposal-*` directories. Develop/candidate matched-result
SHA256s are `113421ac5d71746bea67b53c2a902fe75f161b17be6add090b86df3adfca64ee`
and `debdd783f37929de1333c6836de88b5839236718fd29229f0f51551df8e7adab`.
Natural audit SHA256s are
`ac83ded9074bb8b17341ec22cf32fd72b65dba267c74bf75adacda7b1f434864`
and `d83d36cec68b6cfbc3df14d862cef44e53f307049d1e353a85ff94ef311012c3`.

The descriptive source-bound `report.json` (SHA256
`c65316faaba926ab15a3b4508b1039ac8bbdc496741e1cb33f1de3ab35a2e780`)
classifies the 279 explicit scripts into 43 lexical `src` directories; 74
are under directories named `test`, `tests` or `theory_tests`. Both arms have
nonempty features for every admitted candidate and all eight recorded goals.
By producer `goal_group`, 940 develop and 687 candidate distinct-name groups
span more than one such lexical category. These are lexical classifications,
not proof of independent aliases or substantive domain representativeness;
automatically loaded or unattributed theories are reported separately. The
qualifier also independently recomputes group counts from theorem sequents.

The retained `natural-difference.json` is the separate ordered audit
comparison; context and ranking sequences differ, with first raw and admitted
row differences at indexes 110 and 21. `difference-detail.json` (SHA256
`5a392b09471f899d80bad1205a905389f5dd5c8507b177df020de51a94c96403`)
provides a descriptive name-multiset comparison. There are 1,037 develop-only
and 93 candidate-only raw occurrences (net 944); the largest develop-only
contributions are cardinalityCore (276), loadDatatypeA (109), bnfInitial
(86), with_basic_sizes (77), itreeTau (52), and itree (51). Candidate-only
includes ind_type (37), fmaptree (12), and coreboolSupport (11). Of admitted
names, 27,562 are shared, 745 occur only in develop and 110 only in candidate;
2,509 shared names have different exported feature-or-dependency sequences.
All eight goal string-feature exports match, seven natural neighbor lists
differ, and four expanded lists differ. The group name-set comparison has
1,313 shared, 285 develop-only, and 55 candidate-only sets. These are producer
group name sets, not a proof that cross-runtime theorem sequents are equal.
The actual ancestry sets differ by four develop-only theories (bnfFixBNF,
bnfInitial, bnfMutual, cardinalityCore) and two candidate-only theories
(coreboolSupport, ind_type); order also differs. These observations identify
contributors to the difference, not a complete causal attribution. The frozen
`PROFILE.json` records identical input-script hashes across arms for
`loadDatatypeA`, `with_basic_sizes`, `itree` and `itreeTau`; the reviewed
`provider-draft-{develop,candidate}-001/provider-draft/providers.json` files
record differing generated Theory.sml hashes for all four. The two datatype
descriptor hashes differ; the itree descriptor hashes match. In the retained
`generated-binding-attribution.json` (SHA256
`fcbf3b0e246b62510785a0403924722a918aa3b6b89a9b219f81daae7c519d4d`),
loadDatatypeA's raw 109/3 name-multiset differences match the textual
`TDB.find` regex differences between its generated sources. This is not a full
source parser or proof of completeness, causality or theorem equality. These
are runtime/generated-source identity differences, not a complete cause.
The subsequently adopted revision requires full current-context matching and
separate audited reference compatibility; it does not require pretending these
different natural populations are identical.

The final-view authorities are
`../qualification-authority-current-{develop,candidate}-001/authority/AUTHORITY.json`
(SHA256 `5d0a642b5959b30e6659bf26f0c0f57ccffe7a87647d6b71cf4dada4e2768dcb`
and `9fc8a537df8c516f9f6f70eaf4f7ef955106b2cd26382a10c5d6e3545cbc0e1c`).
Both `../stage-compare-current-{develop,candidate}-001/` receipts establish
static lower/final-view closure equality and check the frozen overlay inventory
before and after; the stages and their clean owners are in
`../private-stage-current-{develop,candidate}-001/`. The per-arm theory build,
min-heap and provider evidence is in the corresponding
`../profile-build-*-ledger-003/`, `../loader-probe-*-001/`,
`../profile-graph-*-001/`, and `../provider-draft-*-001/` directories. Loader
source callbacks do not observe all descriptor, nested-use, data or native
library reads; static inventories are not a complete dynamic trace.

The pre-policy candidate natural attempt failed while loading fooTheory with
a boolSimps quotation type error (`../population-natural-candidate-001/` and
`../population-work-candidate-001/qualification/natural.log`). The candidate
preload diagnostic got past that error, then failed the prior historical floor
with 29,184 / 27,672 / 1,368 and zero stale
(`../population-diagnostic-preload-candidate-001/`). Those failed receipts
remain failures and are not reclassified. The later policy removes the old
population-derived numerical minima prospectively; it does not establish that
the observed workload is representative or meets any performance gate.

The [independent representativeness review](../current-representativeness-review-001/REVIEW.md)
accepts this dataset for the declared serialized kNN workload, with 74
test-path scripts and six non-equivalent replacements disclosed. It does not
establish a universal distribution, historical parity or performance pass.
Pending: verify reference compatibility under the adopted revision and
complete separately required method and performance gates.

### Current-context reference comparison (2026-11-04)

The adopted prospective revision is recorded in
[POPULATION_AMENDMENT.md](../../../POPULATION_AMENDMENT.md) and its
[application](../current-context-policy-application-001/APPLICATION.json)
and [status correction](../current-context-policy-application-001/STATUS-FIX.json). The candidate
comparison in [owner receipt](../composite-direct-owner-candidate-003/COMPLETED.json)
completed with exit zero and a clean final process group. It retained all
27,672 current admitted candidates after the selector's duplicate policy,
eight goals and 64 specified goal/count matrix rows. Raw-binding alias
observations are reported separately above; they are not all admitted rows. The current-context `Reference.dump` and
`DirectReference.dump` audit files both hash to
`3aa15732a211f4a0882c4012209de2d930aa9caab662ac90ffa3d8650223a92c`;
the SML assertions for full audit, actual slice counts and direct rankings
passed. [MATRIX-CHECKS.json](../direct-comparison-candidate-004/MATRIX-CHECKS.json)
hashes to `30f3a7a2ef05247a1d3bd5a294b75d36892c4de87701d57516e7335bdc7bb1a6`.
The eight structural goal records in the earlier develop and current candidate
runs are byte-identical (SHA256
`d3e7be3416b42ccfcd15ebcdd8080693386802b4d37361ad6e687e94b6d12cda`).

The source-identical `Reference.sml` uses the candidate runtime's feature
extractor and dependencies; its develop and candidate `mlFeature.sml` sources
differ. Cross-runtime feature and reference compatibility is still a gate.
The earlier full frozen-develop replay failed on absent `list$list_bnd` and is
retained in [failed owner output](../composite-direct-owner-candidate-002/output.log).
It is not reclassified as a successful cross-version match. HOL reported
`ThmSetData.onload.grammar` hook failures on `lim` and `sigma_algebra` when
right- and left-associative infixes shared precedence 250, as well as other
compiler warnings; see the [full output](../composite-direct-owner-candidate-003/output.log).
These are untimed semantic checks and make no performance claim.

The separate fixed-witness feature comparison used eight goals and 256
availability-selected theorem names, distributed across 32 theories. Both
owned runs exited cleanly. Of the 264 ordered records, 262 had identical
structural assumptions and conclusions across the two runtimes; all 262 also
had identical ordered raw string features and hashed feature vectors. Two
named theorem bindings had different structures:
`fmaptreeTheory.FTNode_11` and `recordEnumSimpsATheory.Normal_case_cong`.
Their differing features are not evidence of extractor disagreement on equal
inputs. The [strict comparator report](../extractor-witness-compare-001/REPORT.json)
records both and exited nonzero; the complete raw witness outputs and owner
receipts are retained under `../extractor-witness-result-{develop,candidate}-001/`
and `../extractor-witness-owner-{develop,candidate}-001/`. This is evidence
for those 262 identical inputs only, not universal extractor or full reference
compatibility. DB/context, frequency, dependency, ordering and setup checks
remain outstanding.

The separately audited [reference compatibility assessment](../reference-compatibility-assessment-001.md)
records the 27 differing dependency sequences and 23 differing expanded
rankings on 256 shared fixed feature rows. Both 27-name tag/DB trace arms
completed with clean owners. Their ordered raw dependency ID sequences differ
for all 27 names; numeric IDs are runtime-local, and 25 of the corresponding
sequents are structurally identical. Each local mapping was checked against
actual `validdep_of_thmid` and reconstructed from the recorded ordered DB
inventory. The source-derived synthetic identical-input dependency model
passed in both arms with identical output. It does not establish live
cross-runtime DB or dependency equality. Reference compatibility remains
open pending assessment of the actual DB/Context/setup behavior and the other
separately required gates.
