# Creation report correction

`REPORT-corrected.md` supersedes `REPORT.md` for the output-path provenance
claim. The original report and its original `SHA256SUMS` are retained without
modification. The runner did not enforce absent or exclusive output paths, and
there is no retained pre-run absence receipt; prior absence is therefore not
established. The reported single creation run and post-run output hashes are
unchanged. No creation or restore was rerun.

`SHA256SUMS-correction` is a retrospective receipt for this correction and the
corrected report; it is not a pre-run seal.
