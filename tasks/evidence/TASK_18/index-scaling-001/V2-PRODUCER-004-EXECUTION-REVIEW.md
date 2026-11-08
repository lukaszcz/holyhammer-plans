# Independent producer004 execution review

Status: VALID RETAINED M-SAVE FAILURE; no full producer or performance
acceptance. The underlying save/validation cause is not established.

Verified RESULT.json
`b59011722d6f8c2733374db6f8c300d3639edc98973b71bcb5ae949789dbcbc3`
and POSTRUN
`e99cb79a040f677cd15f1c73d0b75daa06a3ce679a3ac30b082b780671e3817e`.
Reused the reviewed producer004 source
`8711d1b7ce417c847bbac0264a058b026b3698336de1842da4e59765fdee89b4`
and producer003 actual24/source/build/export evidence at A 017d5236,
codec b1462b07. This producer-only epoch reused the exact verified state and
executable without another build, export or binding copy.

Independently read back the 29 newly sealed dependencies and original 116
sealed inputs, both seals, successful build/export completion receipts and
output pins. POSTRUN's new input map exactly matches the sealed map. The
recorded actual command matches the approved command. Native/final receipts
agree, and all declared log/resource/receipt pins match. The actual producer
exited 1 after 67.010727727 seconds, peak RSS 4,496,128 KiB, without timeout,
Interrupt or OOM. There is no producer .done or output receipt publication.

The log has exactly the E/R/G markers with counts 0/1024/4096 and lengths
32/3,140,404/12,700,373. All three files have HHDLTA02 headers and exactly the
same complete hashes/lengths as the prior producer002 E/R/G files. The output
directory exists and its retained entries are only E.delta, G.delta and
R.delta. M.delta is absent. The producer003 missing-directory setup issue is
closed for this epoch.

The actual failure is
`HH18_SCREEN_EXCEPTION Fail "checkpoint save failed: M"`. In the unchanged
c72 save_prefix, D.encode_snapshot returns wire before IO.save is called;
this exact Fail branch follows a non-Saved IO.save result. Thus M encoding
returned, but M was not published. The validator collapses D.CodecFailure to
IO.Format "invalid snapshot", and the save branch discards its result detail.
The log cannot distinguish validation failure from another save-stage error,
nor identify a codec resource category. No parser-budget cause is inferred.

Source/runtime guards remained unchanged. No retry, completed restart,
native run, build, corpus qualification or product edit was performed by this
review. Producer004 remains immutable. A fresh diagnostic epoch that retains
the actual first error and already encoded rejected wire is justified before
choosing any production fix. Candidate009 remains unbound because a complete
published M checkpoint is still unavailable.
