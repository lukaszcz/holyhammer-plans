# Independent producer002 execution review

Status: VALID RETAINED FAILURE. Build/export and E/R/G publication are
supported; M, full producer functionality and performance acceptance are not.

Verified RESULT.json
`ae7895e804d6122925e6f5ad5d98e9e0669f665709e38d3aaa4e49d8f8ba60e9`,
SOURCE `b7eadfbd4493bf1929a0da3de6cb95afd28de63b224c172cbec36c670ad42205`,
bound clean A `5b1f827887e72a3e286547c5d219212a8a6d8b52` and actual codec 9072eb14.
Reused the earlier final-source/actual 24 retained-vs-git preaudit. Final
readback verified the frozen-input seal and all 116 declared hashes, including
source/runtime/input consumption; no inventory or requalification was repeated.

Independently checked every phase's started command against commands.json,
native receipt against final receipt, and declared log/resource/receipt/done
hashes. Successful build/export output pins and completed-prefix seals match.

- build-state exited 0 in 15.843556429s; .done present.
- export-image exited 0 in 1.480635927s; .done present.
- producer exited 1 in 157.939638344s, peak RSS 4475532 KiB, without timeout,
  Interrupt or OOM; .started/native/final receipts remain, .done absent.

Actual checkpoint markers are E 0/32 bytes, R 1024/3140404 bytes and
G 4096/12700373 bytes, followed by
`CodecFailure (Resource "encode v2: comparison work")`. All E/R/G complete
byte lengths, hashes and HHDLTA02 headers match RESULT. M.delta is absent.
The unchanged next checkpoint is M 8192, so failure precedes M publication.
Role state/executable and POSTRUN pins match. The source and inputs remained
frozen and no retry or completed restart was performed.

This shows that the compact representation passed the earlier G boundary,
but does not establish M memory/functional or performance acceptance. The
comparison-work resource classification is genuine; it is not an OS resource
failure or a waived limit. Candidate-M cannot run from this incomplete epoch.
No native run, build, diagnostic or new framework was started by this review.
Another corrected source must use a new reviewed and bound epoch.
