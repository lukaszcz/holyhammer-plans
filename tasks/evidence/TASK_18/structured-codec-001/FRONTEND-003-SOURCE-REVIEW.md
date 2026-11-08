# Independent frontend-003 semantic/fixture delta review

Status: original schema fixture issue closed; production correction groups
accepted by the coordinated resource review. One remaining test-only arity
threshold needs correction before the first public native checkpoint.

Reviewed SOURCE.json
`bb022a8d6efba5f8e6ff8070e9a0027fd15a68465da46489370befb76260c18e`,
product `f5b7c53f2e3e8a67e7fe2a1e0a55090c6b26715287927d454af5c6ab372a2898`,
fixture `cb28bede200ef0d5d4ba54932125f78bf3835f4091d634f063120397fa728d97`,
all-fix delta `a24bcab01989c2868a0e69c744e09c63fd9f4e54e06f5d5c3922e05a88ec3908`
and since-002 delta
`3c7ef2c0ad105885070ea081f9bddf8ce55788b71fdd16f4ee9a2444dba0e6cd`.
Reused the completed full production review and unchanged component evidence.

## Closed schema fixture issue

The new fixture-only test_v2_layout hook parses and checks the actual inner
tables before materializing them, without the public owner gate. The valid
control proves exact schema-independent saved identity and distinct document
identities. Representative-descriptor and duplicate-binding negatives now
call this private layout hook on corresponding mutations. They can no longer
pass merely because public policy rejects a mixed-descriptor owner.

The public positive builds two separate single-descriptor owners and checks
two retained observations, one inactive and one active. A separate public
mixed-descriptor-owner rejection retains the production restriction. No
production authority or owner policy was relaxed. The original intended
binding-interning coverage is retained and is better isolated.

The mixed01/02 overflow case uses the real public decoder, requires the exact
aggregate-owner-quota resource classification, checks the existing retained
snapshot remains identical, and then checks recovery with a valid decode.
It is consistent with the resolved single-pass V1 admission policy.

## Remaining wide-arity fixture issue

The two-argument NONE-authority control is well typed and exercises neutral
retention of the foreign type. The large case currently chooses arity 300000
and requires the exact resource reason "v2 scratch". That arity does not
force the corrected reservation to fail: parent metadata is
`192 + 96 * (300000 + 2) = 28800384` bytes; retained parsed arguments add
approximately 2400000 bytes. The live total is approximately 31.21 MB, below
the 33554432-byte ceiling. It may proceed to the missing foreign live type
under the supplied authority and fail with a different classification.

Independently confirmed this threshold issue with the resource reviewer and
reported it immediately to root and implementer. Use arity 360000: parent
metadata alone becomes 34560384 bytes, above the scratch ceiling; preceding
parser/layout reservations remain below it and the approximately 1.44 MB wire
still meets the existing 2 MiB physical assertion. This is a test-only change;
the production precharge fix itself is correct.

## Production and coverage scope

The reviewed delta only disables the V2 optional feature cache, moves two
array precharges before allocation, reserves Oper parent metadata before
traversal with matching lifetime, and precharges raw stamp metadata. The
coordinated resource reviewer closed those four memory groups. Encoder,
replay, public owner policy and default V1 behavior remain as previously
reviewed. The fixture changes preserve the prior 195+7 and intended 83
compatibility checks, with the additional owner-policy, overflow and wide
controls yielding 294 expected checks after the arity correction.

No native run, build, broad inventory or new validation harness was started.
Actual public V2 execution and final performance acceptance remain pending.
