# Creation report correction

The active `REPORT.md` contains the corrected output-path provenance wording:
the runner did not enforce absent or exclusive output paths, and no pre-run
absence receipt was retained. Prior absence is therefore not established.
The reported single creation run and post-run output hashes are unchanged; no
creation or restore was rerun.

The original report and checksum receipt are preserved byte-for-byte as
`REPORT-historical.md` and `SHA256SUMS-historical`. The first correction and
its receipt are retained as `CORRECTION-historical.md` and
`SHA256SUMS-correction-historical`; `REPORT-corrected.md` is the unchanged
first corrected report. Historical receipts use their original filenames, so
verification requires mapping the renamed report or correction path to its
historical name. The current `SHA256SUMS` is a retrospective inventory of
all retained files in this directory, including both historical receipts. It
is not a pre-run seal.
