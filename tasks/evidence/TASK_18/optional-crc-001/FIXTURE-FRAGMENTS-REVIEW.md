# Independent CRC vector/classifier fragment review

APPROVED, no findings. SOURCE `b2f625cb71bce1cd7be787fd53b82452409bc82292a7feb68817b96f6432b3c9`, all seven declared files, two AGENTS pins and approved provider003 correspondence checked. Hook78922eb4, selftest7ff67485 and private signatureb46637a2 match the frozen composition instructions.

The two unit exports are correctly scoped: Codec.V2Syntax is opened only inside CRCVectorFixture, with outer wrappers exported by private signature append. Existing Codec.checksum supplies a separate retained SML oracle, reinforced by literal empty/123456789/NUL IEEE results. Cases cover embedded zeros/all byte values, zero/nonzero offsets, untouched prefix/suffix, 65535/65536/65537 and 131089-byte lengths. Every view checks the actual checksum caller. An available native backend is also called directly and checked against the oracle, recording canonical absolute path/nonempty version. Unavailable provider explicitly reports portable-only and makes no false native coverage claim. Actual native availability/library hash remains an execution gate.

Classifier cases isolate typed ENOENT/ENOTDIR from ENOMEM/EMFILE/no errno and misleading text, then exercise path-contaminated resource reasons, missing/unsupported images, wrong prefixes, exact symbols, misleading symbol suffixes and resource/ambiguous errors. They use the actual approved classifiers, not a mirrored algorithm.

Fixture-only substring copies are confined to the independent oracle; production buffer/meter/cancellation controls belong to the companion group and full composition review. No reset, synthetic backend, product flag, API change or independent harness is introduced. Both assertions append inside the existing selftest structure. Source style is under80/no tabs/trailing.

Source-only approval for these two fragments. Full composed377 fixtures, native compilation/execution, actual dependency identities and integration remain pending. No native run, product edit, new inventory or qualification performed.
