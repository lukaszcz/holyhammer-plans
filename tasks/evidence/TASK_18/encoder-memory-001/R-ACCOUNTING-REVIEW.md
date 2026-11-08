# Independent R parser accounting review

Status: APPROVED as a bounded read-only diagnostic, not semantic validation,
qualification, measured heap evidence or a prediction of actual G/M memory.

Verified RESULT.json
`db75775e12612327da35da5b02b89f429da483fdafd32888fc8d1e4fc66dd08a`,
script `9bb49aca0e2180e647f938b19f09a96de73594500e5fa7917001919640447ea1`,
output `3bd29cb36be4f64bb5b1ec3eaf9a27fc133d12b0f460516fa63b691b00b08e99`,
actual R `106c49030571797f1887d44ad5dc6aca15b59093a754a0c01e12948891a49bf8`
and codec 96f23852 source pins.

Read the finite script against V2Syntax.parse. Its eight-table walk mirrors
the actual 56*n+32 vector precharge, 48*n release, per-record reservations,
atom n+64 reservation, immediate signed-text release and checksum reservation.
Table/reference semantics are deliberately not revalidated; the pinned R
owner had already passed the actual public decoder. The script does not
construct semantic tables, run HOL or alter producer001.

The recorded R retained charge 4669462 and peak 4718686 are consistent with
the parser's charge order. The separately reported 958272 materializer figure
is only the fixed arrays: 32*(types+terms)+32, plus twice
32*(goals+bindings+documents)+32. It excludes later goal planning, uniqueness
indexes, certificate/row caches and active restoration. All G/M linear
extrapolations are explicitly labeled scenarios, not actual counts or bounds.

Interpretation caveat: RESULT's peak_temporary_above_retained=49224 is peak
minus final retained charge. It is not the maximum temporary increment
relative to each phase's eventual retained charge. For example, the terms
phase peaks at 3287710 and ends at 2301694, a 986016-byte difference. The reported
global peak itself remains correct; planning must retain these phase lifetimes
rather than treating 49224 as a bound on all transient allocation.

No diagnostic script, native run, qualification or new framework was executed
for this review. The result supports examining compact indexes before any
parser rewrite; it does not prove the eventual M parse/prepare peak fits.

Interpretation finding CLOSED: independently read CORRECTION.md, SHA256
`7a44c57583b35c8c52f6feb78de9afe99570545aff2cfc0ab687264e936ea53b`.
It precisely distinguishes global-peak-minus-final-retained from phase-local
temporary charges, records the 986016-byte terms example as the largest
difference supported by the snapshots, and avoids a physical-heap claim.
The frozen script/results remain untouched; no diagnostic rerun was needed.
