# Independent producer005 diagnostic execution review

Status: VALID RETAINED M DECODE SCRATCH FAILURE. No full producer or
performance acceptance. The exact rejected wire is available for analysis.

Verified RESULT.json
`7f5fac8a2b641f9a748674bed71d724a9bcc91f532b8a5dc7fade5faf24d9291`,
approved diagnostic SOURCE
`fe88c29517df041670622e064f92c7cf420abe9256c25b0e8bf1e84f2ad3f684`,
POSTRUN `d0c5de12f5b8362e5fa7be13c926792aa23ba860a49b23dbec63ec1d6b2e03ff`
and all 134 sealed input hashes on independent readback. POSTRUN equals that
finite input map. The source/runtime remains A 017d5236, codec b1462b07;
the previously reviewed actual24 binding and prefix are reused.

All three actual started commands match commands.json. Native/final receipts
agree; log/resource/receipt pins, successful output pins and both .done seals
verify. build-state exited 0 in 17.543787511 seconds; export-image exited 0 in
1.559155837 seconds. The producer exited 1 in 66.659584907 seconds, maximum RSS
4,445,568 KiB, without timeout, Interrupt or OOM. Producer .done is absent.

The actual first codec diagnostic is
`CODEC_FAILURE M decode CodecFailure (Resource "v2 scratch")` (tab-separated
in the log). IO.save returned NotPublished at validate, cause Format:invalid
snapshot, with temporary=NONE and cleanup=NONE. The unchanged first failure
then remains `Fail "checkpoint save failed: M"`. M encoding returned before
validation; the diagnostic does not identify which decoder subphase exhausted
scratch. No raw-parser or materializer attribution is inferred from this log.

The actual E/R/G marker counts and complete byte hashes match the prior004
files exactly. M.delta is absent. The separately named M.rejected-wire is
26,619,754 bytes, starts HHDLTA02 and independently hashes to
`6785fa0b206d2f11756e47d2941537d650f6ec412e061c1bc83eb64f899db883`.
The successful REJECTED_WIRE marker agrees with this complete artifact.

Source and inputs remained frozen, and no retry or completed restart was
performed. This review started no native child, build, source inventory or
corpus regeneration. The original first cause is now established sufficiently
to investigate actual decoder accounting against the retained M bytes; full
producer/performance acceptance and candidate009 binding remain pending.
