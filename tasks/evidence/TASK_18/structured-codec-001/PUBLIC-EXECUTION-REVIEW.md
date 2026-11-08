# Independent public V2 execution evidence review

Status: APPROVED for focused functional coverage of the exact reviewed codec
source and frontend005 fixture. No blocking evidence findings. This is not
integration, performance or TASK18 acceptance; the default writer remains V1.

Evidence root:
`.agent-files/task18-structured-codec/.agent-files/structured-codec-001/public-native-002/`.
RESULT.json SHA256:
`98d85ce47810007088e2f612e89614e06d336ef70e3ac835d57284f9f9fcd643`.

Independently verified all 13 STARTED/result before-after input pins, including
the actual Holmake, hol and hol.state. Every consumed source file matches
approved frontend005 manifest
`af7d275a6fe34768fc5a6e2e849eeca44e046df2be2ef5b60762676aa4b69e1d`:
product `f5b7c53f2e3e8a67e7fe2a1e0a55090c6b26715287927d454af5c6ab372a2898`,
fixture `7c28a85f77ace417d1071158d68bdc2416082b3e7f8ddb2338bcfa9d4a5a63a9`.

The driver differs from its frozen source only by the fixed input directory
and stage-retention trap. It invokes the declared integration Holmake and
hol with the recorded full heap and flags, under the stated /tmp working
directory and 180-second timeout. Independently regenerated its finite
Python/text source/signature transformations without native execution and
matched the retained stage exactly:

- Source: `4d56ff0a62ceb5d6e57e87b3c23def7c9003552afbfc302bc08e6c82bb9112bd`
- Signature: `0a0393ec0102547e8fee9e2fa4c4e1a6be80110a9d01c01817826653761dbb53`

Verified the stage-manifest digest and all 25 retained file entries, all three
normal .uo metadata hashes and their references to the actual temporary
authority, hhLearnDelta and selftest sources. The original temporary stage
is absent. Retention/readback pins match the recorded manifest.

The native log contains exactly 294 successful assertions after terminal-color
removal. Its first 202 ordered labels match the approved checkpoint exactly;
all 294 labels match RESULT.json. One long tprint label is truncated and ends
in `...OK` without padding; it is a real successful assertion. Coverage is
the reviewed 195 legacy + 7 encoder + 83 compatibility + 4 initial aggregate/
outer-version cases + 3 owner-policy/mixed-overflow + 2 wide-arity checks.
The strong rank parity AND exact [a,b] assertion passes with the corrected
complete fact universe.

Verified actual successful labels for each of the eight preflight/neutral/
live/certificate-hit/admission tags under Interrupt cleanup, Fail cleanup and
Context.restore invalidation, plus all four actual namespace ABA cases,
including certificate-hit and admission-after. The frozen fixture asserts
each injected event fires exactly once, aborts correctly, leaves existing
state unchanged and permits recovery; the namespace cases also establish
unchanged Context pointer/serial and invalidated old capture authority.

RESULT.json and the native resource record report exit 0. Resource record:
38.90 seconds wall time, peak RSS 3160576 KiB. The failed public-native-001
RESULT remains unchanged at SHA256
`55c585ea4d0fd90b3bbf4e0a6cc5ac267d422e66a87f171ff6adec97fb61a215`
with exit 1. No result was replaced or recast as a success.

No extra native process, build or broad inventory was started for this review.
The evidence supports integrating the exact three-file codec delta with the
separately changed capture context, followed by that integration's applicable
checks. It establishes no timing improvement or final documented workflow
acceptance beyond this focused fixture.
