# Independent replay execution evidence review

Status: PASS for the exact reviewed V1-preserving replay extraction and its
compiler/regression checkpoint. No blocking findings. V2 table construction,
certificate/context fences and final public integration remain outside scope.

Evidence root:
`.agent-files/task18-v2-replay/.agent-files/v2-replay-001/native001/`.
RESULT.json SHA256:
`d9aa2c1f1cd90f36bef3bd1c21f94f9ab1b572b7a2ba12f07f665f7d79246f6a`.

Independently verified STARTED.json's INPUTS.json digest, the pinned source
review and extraction receipt, and all 13 input/result before-after file
identities, including actual Holmake, hol and hol.state. The frozen overlay
and consumed source are identical to the source epoch approved in
REPLAY-SOURCE-REVIEW.md: fragment
`f4712314ab12e2afb4f1070f611b535b88ca64a76f38b19df16d29b554118a1f`,
source
`19829269f47b92a9c53037aef18bf6934c2a5386d83d28cf6eabe323d990430e`.

Repeated the finite inverse-source check against the actual consumed copy:
removing exactly two current calls and reversing three dimension/map changes
reconstructs the original replay body; removing the fragment and reversing
the V1 adapter reconstructs the complete frozen source byte for byte. The
signature, authority sources, legacy oracle and 195 fixture remain unchanged.

The execution command uses the declared integration HOLDIR, /tmp working
directory, frozen driver and 180-second timeout. Driver differences are
exactly the fixed source directory and stage-retention cleanup trap.
Independently regenerated only its finite Python/text transformations; both
match the recorded preprocessing and actual retained stage:

- Source: `7d3ff9eb758f39c7fa6f0a75fc2c5d56983d0d885aa1dc3d519549d5ccc95f03`
- Signature: `4c0499bb0994168e7331e5b2dbd65f5d69699271a8bad8133a0f1f1ffcfa25ea`

Verified the stage-manifest digest and all 25 retained entries, plus all three
reported .uo hashes and their actual temporary source references. Original
`/tmp/hh-delta-codec-test.tjst3Srs` is absent; the retained stage matches the
recorded exact copy/readback manifest.

After terminal-color removal and whitespace normalization, native.log has
exactly 195 successful assertions with the same ordered labels as the earlier
V1 checkpoint. EXIT.json confirms the process finished with exit 0; RESULT.json
and the resource record independently report 0. Resource record: 21.75 seconds
wall time, peak RSS 2041344 KiB. These are functional checkpoint observations,
not performance acceptance.

No native run or build was started during this static evidence review. The
evidence supports integrating the exact replay extraction and continuing
parent V2 frontend/certificate and public-workflow validation.
