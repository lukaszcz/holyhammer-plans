Independent narrow review: prefix execution and M004 source/binding approved.

Prefix RESULT.json SHA-256:
`93b97b5feb489c5372c3fa337694e086872c408c5f48b333909d770d8e1eb512`.
Its named receipt/log/resource/output hashes and sizes pass. All three
actual command/resource records match the approved argv and exit zero.
Export records code-only zero imports. All 60 before/after source records
agree, with successful retained readbacks. The actual new launcher and
zero.state hashes match their release pins. Restart uses these two outputs;
its three retained inputs match, its fixture is byte-identical to the
closed coalesced-prefix fixture, and all five checks pass with exit zero.

M004 SOURCE.json SHA-256:
`4d0a223611d0985c54d6f82d156bdd8be61b451b0a36cdea49827d7a68a07059`.
All declared source pins and 56 fixed inputs match current bytes; the ten
fixed M inputs match M003. Binder, role source and semantic inputs are
byte-identical to M003. Runner, verifier, commands, includes and loader
metadata differ only by the declared paths, shared prefix and epoch.
The four-phase workflow and its semantic coverage are unchanged.

The pre-build binding retains exactly 24 module files. Each current and
retained copy matches its frozen pin; all twelve .sig/.sml files match git
at clean HEAD d91f2fd63c000308bd8ba0ccf1fc7f17f7b79898. All 123 frozen
records and seal pass. Frozen-inputs SHA-256:
`9e099e633d37d3ef9c8644e403697b9b6584fc675e906e293ef4c0b62219e25e`.
The unchanged binder's "INTEGRATION REMAINS FAILED" status is an inherited
label; ROOT's normal005 passing evidence supplies current integration
status. This label does not block the granted diagnostic workflow.

No blocker found. Prior generator, FFI, producer and source qualification
are reused. No native command or new qualification was run by this review.
M004 execution and performance acceptance are outside this source review.
