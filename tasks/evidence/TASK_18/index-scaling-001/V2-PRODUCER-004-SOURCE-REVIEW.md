# Independent producer004 source review

Status: APPROVED corrected producer-only route. No source findings. Final
root grant and frozen-input sealing remain the declared launch steps.

Verified SOURCE.json
`8711d1b7ce417c847bbac0264a058b026b3698336de1842da4e59765fdee89b4`,
all four local source/preflight pins and all 23 explicit read-only producer003
dependency pins. Runner SHA is
`a8cd6071473ab86cdba7a40a5d59ebe98623734a6ad1c250adedc8f907a7b6d8`.
Reused the completed producer003 source/binding/build/export review, including
its actual 24 preimages, original c72 producer and 116 sealed inputs.

Independently compared commands structurally: only HH18_STATE_DIR changes to
producer004/materials/states. Executable, cwd, arguments and every other
environment entry exactly match producer003. The exact verified executable,
role state, source binding and successful build/export receipts are reused;
there is no rebuild, export, baseline copy or recopy of the actual 24 files.

The declared output directory now exists and is empty; independently checked
it and its parent are writable and searchable. This agrees with the pinned
OUTPUT-PREFLIGHT receipt. Before launch the runner again checks that the
directory exists, is empty and is writable, and checks its writable parent.
It refuses an existing .started marker and preserves the prior failed003.

The runner verifies the old 116-input seal and the two successful completed
phase receipts through the exact reviewed003 helpers; its in-flight exception
allows only the already retained failed003 producer marker. It separately
verifies the new frozen-input seal and each declared dependency. Final sealing
must include the approved local files/SOURCE, all 23 read-only dependencies
and the new root grant, as planned.

The actual native exit receipt is persisted before checkpoint/post-run
validation. The unchanged 600-second controller and 4-GiB/GC1 command retain
failure without .done or retry. Success requires exact E/R/G/M checkpoint
labels/counts, file lengths and HHDLTA02 magic, then hashes all four files.
Only a successful native result within the retained resource policy can
publish .done after input verification. The separate verify route checks
inputs, completed receipt pins and all four output pins without executing a
native child. Python syntax parsed successfully; no runner/native execution
or new qualification was performed by this review.

The missing-output-directory setup finding is closed for this fresh route.
Full M production and performance acceptance still require actual evidence.
