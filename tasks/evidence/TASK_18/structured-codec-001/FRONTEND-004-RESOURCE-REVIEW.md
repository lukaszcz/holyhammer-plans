# Frontend004 targeted resource closure

**Approved: all four production resource groups and the remaining test issue
are closed.** No finding remains in this targeted repair review. This reuses
the closed certificate/fence/K/counter conclusions from
FRONTEND-RESOURCE-REVIEW.md; no native or public294 result is claimed.

Verified SOURCE004 SHA256
`3a2d33762fa380ca9f265157a883c67dfb51fecdad735d66f8896af9b72357bf`,
all seven declared files, and the exact one-value change from frozen003:
arity300000 becomes360000. The product remains
`f5b7c53f2e3e8a67e7fe2a1e0a55090c6b26715287927d454af5c6ab372a2898`;
the final fixture is
`7181652e97957ecdee2a4afd812ba64fefea6c585cbe96cf0451d3530236686f`.
The test-only delta is
`d8878ab0d8b9328f069c391d7f7cb6043298c0d57a316a541bdaafeb9fd26291`.
The003 production repair delta is
`a24bcab01989c2868a0e69c744e09c63fd9f4e54e06f5d5c3922e05a88ec3908`.

## Production repairs

- V2 uses `new_feature_hash 0 0`. The helper takes its direct span_hash
  fallback before taking an owned key, looking up, or inserting a cache
  entry. It therefore retains no input-scaled optional feature cache.
  The V1 helper and its invocation are unchanged.
- Both atom-origin and descriptor-certificate array reservations now precede
  their allocations. The neighboring document/binding bulk arrays retain
  their existing prior bulk charge.
- `Oper` calls `reserve_fields (Vector.length args+2)` before vector_map.
  Parent field/list capacity is therefore held during child traversal and
  allocation. The parent uses emit_reserved, which does not charge again.
  Fixed-arity emit still reserves once. The same metadata accumulator is
  released at the end of a successful goal plan; failure discards the
  unpublished decoder arena. Checked input counts keep this arithmetic
  bounded, and reserve rejects before updating the metadata accumulator.
- Outer raw stamps call shared `cells meter stamp_count 128` before any
  stamp tuple, accumulator or reversal is built. The charge remains live
  through publication; no later phase reuses this allowance. Existing count
  and physical-reference checks precede the reservation.

## Meaningful boundary controls

The small control is a real neutral, well-typed goal: predicate has type
`wide(bool,bool) -> bool`, argument has the matching foreign type, and their
application is boolean. References are backward, all types/terms are used,
and first-use order is canonical. With authority NONE no live foreign kernel
symbol is required; one retained inactive observation is the correct positive
outcome. This is not an ill-sorted or malformed negative disguised as a
resource control.

For360000 arguments the parent reservation is
`192 + 96*(360000+2) = 34,560,384`, exceeding the entire33,554,432 scratch cap.
It must reject before building that parent's variable field list, regardless
of remaining scratch. Earlier parsing requires20,160,032 bytes for the large
argument accumulator/reversal/vector; its retained portion is2,880,032.
The large layout key adds11,520,224, giving about14.4MiB with that retained
portion; the fixture's other fixed tables/atoms are small. Thus parsing and
layout fit and do not mask the intended planner guard. The repeated argument
IDs also keep recipe count and depth small. Source/payload and live-symbol
validation occur later than the failing parent reservation.

The physical argument words occupy1,440,000 bytes plus the small fixed
fixture envelope, below the unchanged2MiB predicate. The exact
Resource(v2 scratch) assertion, the two-argument control, and expected294
checks are preserved. The earlier300000 case did not force this guard and
was corrected without relaxing either the resource cap or assertion.

The repaired metadata stays within the original shared32MiB policy; no new
exemption, hash-only proof, trusted wire flag, cache lifetime or publication
path was introduced. Public294 execution and its independent execution review
remain the next validation boundary. No native, build, inventory, or new
checker/framework was run for this closure.
