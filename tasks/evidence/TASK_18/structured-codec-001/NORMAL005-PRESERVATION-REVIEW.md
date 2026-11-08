# Independent normal005 output preservation review

Status: APPROVED exact preservation/readback of the ten declared prior
normal005 outputs. No findings. This adds no build or functional acceptance.

Reviewed A/.agent-files/task18-integration-batch-005/
runtime-final-preserved.json, its script and runtime-final.json. Verified the
script SHA256
`895ae7eeacc19d111e41ab6447a507e3598882ea14720a5a575704f625366c4e`
and manifest
`a85461c41ee347f8ef4224e3b7cb23ec2cce52ab822ed607f58b640228678512`.

The archive is 22259159 bytes, SHA256
`c60e6a874897e29d51a0b96bfaa4604768e9225807906a891f299e302bf1a62a`.
Independently opened it read-only and verified its member sequence is exactly
the ten declared manifest names, all regular files with the expected lengths.
Streamed every member and checked every original SHA256, covering all 109341671
uncompressed bytes. Independently checked each original remains a regular,
non-symlink file with the same size/hash. No undeclared files were included.

The preservation script checks original pins before copying, archives only
the explicit nonrecursive files, and verifies archive and source bytes before
writing its receipt. No native/build process or broad inventory was involved.
This review extracted no files and copied no runtime. The retained bundle
preserves historical evidence before the affected outputs may be rebuilt;
it does not claim the later build has occurred or passed.
