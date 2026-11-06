# Single kernel-base maximum public diagnostic

The one fixed trial exited zero. The fixed-order reader replay, 286-event seal,
authority, restore, public publication, selection, selection_check,
selection_resolve and ordered ranking completed. Both independent post-result
source/goal and public-owner oracles succeeded. Input receipts, markers, exit
and bounded group cleanup passed. Raw output and resource records are here.

External process-to-result was 76.511586392 s; post-theory-to-result was
37.124665758 s. The conservative pre-exec producer-to-result upper bound was
76.494302467 s, charging the replay, module load and all measured public work.
Against separate TASK15 M median 1.10 ceilings, process time was
16.602268888727149 s below 93.113855280727149 s, while the conservative bound
exceeded the 63.4942 s charged-postload ceiling by 13.000102467 s. Thus this
bound does not establish a charged-postload pass; because it includes ordinary
base replay, the excess alone does not prove that the actual comparable charge
fails. Boundaries and runs differ. The p95 ceilings are 93.188537810556595 s
and 63.5316 s; one observation is not a p95 measurement. The mandatory
post-result oracle marker arrived 46.978697456 s after the result marker.

HOL reported VmHWM 3,501,244 KiB, VmRSS 3,443,296 KiB, read_bytes 23,781,376
and write_bytes 544,768. Direct process CPU was 11,759 user and 484 system
ticks at 100 Hz: 117.59 s user and 4.84 s system through the post-result
oracle. These are not system-wide measurements. Wait4 belongs to the launcher,
not HOL.

This prototype starts with bool and coreboolSupport already present in the
patched kernel heap; authority-specific reader hashing/ledger work for those
two events is precomputed and unmeasured. Fixed-order replay of 42 other base
imports is a controlled experiment, not a normal production startup. The
authority is fixture-only, with trusted installation/receipt, serialized
callers and no raw bypass assumptions. It does not provide full cold-reader
coverage, production atomicity, portable startup or TASK16 acceptance. No
unchanged retry was performed.
