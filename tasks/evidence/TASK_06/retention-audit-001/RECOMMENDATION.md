# TASK06 large-artifact retention recommendation

No evidence artifact was deleted in this audit. The 36 candidate files in
`large-executables.json` are the six large compiled helpers in each of
`full-validation-001` through `006`, totalling 4,929,736,432 apparent bytes:
`eval-restart-process.exe`, `learn-base-process.exe`, `phase4-process.exe`,
`readiness-lifecycle-selftest.exe`, `readiness-native-selftest.exe`, and
`readiness-process.exe`. They are generated executables, not source, logs or
receipts. The 001 SHA256s were freshly read in
`full-validation-001-executables.json` (which also lists small wrappers and
zero-length files with `.exe` names under `.hol/logs`; do not delete those).
The 002–006 SHA256s in the large-file catalog come from each retained
`build/COMPLETED.json`; 006 also passed its post-run loader comparison. The
catalog's SHA256 is
`e45348eaaa884d157f1caaaa32b0897e344043f72e67b10e0041ed7130bbb598`.

After independent retention review, a safe narrow space-saving option is to
remove only these 36 named large executable files, provided each is rechecked
immediately before deletion as a regular non-symlink with the catalogued mode,
size and SHA256. In 002–005 the run failed before a complete post-run identity
check, so the build-recorded digest must be freshly compared; any mismatch,
new path or active consumer stops cleanup. Preserve the complete candidate
source/fixture trees, small wrappers, `.hol` descriptors and logs, manifests,
authorities, all owner/process receipts and all failure output. Preserve the
catalog and record actual removal. This sacrifices the original executable
bytes and their direct reinspection: rebuilds from anchored source/runtime
are new artifacts and may not be bit-identical or runnable under original
absolute paths. Do not represent a hash as retaining the executable itself.

`/tmp/task06-overlay-integration-001/upper/` contains five large generated
helpers (all of the above except `learn-base-process.exe`), individually
identified by path, mode, size and SHA256 in the retained
`overlay-integration-001/UPPER.json`. A similarly narrow option is removal of
only those five regular files after fresh per-file checks against that
inventory and consumer review; keep all other upper contents until their
retention is reviewed. The only nonempty `.log` or `.hol/logs` regular file
in that inventory is `src/holyhammer/selftest.log`, already preserved as
`overlay-integration-001/selftest.log` with the same hash. The private overlay
`work/work` directory was unreadable in this audit: do not recursively remove
or claim full inspection of the scratch directory. No mount or runtime lower
should be altered by any proposed file cleanup.

The 2.8 MiB `/tmp/task06-narrow-N2KcScAk` contains multiple historical
fixtures, with only selected evidence copied; retain the directory pending a
full file-by-file redundancy check. Since its size is small, deleting it is
not needed for the space-saving option. All recommendations require independent
review; they do not authorize deletion or diminish the accepted result's owner
and test-scope limitations.

## Reviewed removal completed

After independent review and a fresh no-consumer confirmation from the TASK07
worker, the 36 listed stage helpers and five listed overlay-upper helpers were
removed. `remove_generated.py` first verified every target's regular-file type,
non-symlink path, mode, size and SHA256, held the verified file descriptors,
then rechecked inode and metadata immediately before each unlink. The exact
pre-removal metadata is in `verified-before-removal.json` and each deletion in
`removed.jsonl`; `REMOVAL-COMPLETE.json` records 41 files and 5,605,618,016
apparent bytes removed. All other files, including source, fixture trees,
small wrappers, `.hol` objects/logs, manifests, authorities, raw test logs and
owner receipts, were retained. The original executable bytes are no longer
available, so 006's post-run executable hashes cannot be rechecked against
those raw files; its recorded hashes and receipts remain. A future rebuild is
a new artifact and is not guaranteed bit-identical. The unreadable overlay
work directory and the historical narrow scratch were left untouched.
