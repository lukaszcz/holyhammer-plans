# Bounded hash reuse and goal-length architecture review

Status: PRINCIPLED two focused optimizations. Frozen source and meaningful
equivalence/resource tests remain required; no limit change or speedup is
established by this design review.

Actual coarse003 attribution justifies investigating repeated feature hashing
inside row assembly and allocation in length/canonical preparation. Those
windows include other work, so their full durations are not promised savings.
Outer CRC overlaps the numeric worker/shared GC and is not isolated CRC cost.

An owner-local atom-ID hash memo is sound after complete parser/layout
validation: each ID denotes one immutable atom string. Cache only the exact
existing feature hash, retaining actual hash computation on a miss and the
unchanged comparison against the complete derived numeric feature vector.
An equal hash is not evidence of equal atoms or authority. Do not carry IDs
across owner scopes. Charge array/header/registration before allocation,
make storage evictable under the existing meter, avoid old-array borrows
across reservation, and clear/unregister on owner completion/error. Use a
sentinel outside the actual hash range or separate valid bits; no zero-hash
alias. The current disabled new_feature_hash directly invokes span_hash and
consumes no codec debits, so a hit can avoid repeated hash CPU without
inventing or removing codec work charges. All actual reference reads and
numeric validation keep their current work/error semantics.

A streaming length-only goal walk can avoid definition/field/hypothesis text
collections while reusing scalar marks/local IDs. The materialize=true path
must remain exact. Virtual scratch still follows the original allocations,
including parent fields reserved before recursive Oper children, cumulative
192+96*field_count per emitted definition, hypothesis96*n+32 and the same
success release. This preserves unchanged policy/error behavior even when
physical collections disappear.

Precise current false-path sequencing that source must preserve:

- Oper traverses every argument before field_size computes any child-ID
  decimal width/step. A second pass over completed local_ids can recover those
  widths without another typ traversal; doing it at child return moves debits
  and Interrupt/resource precedence.
- Each emitted node reserves metadata, checks its own sequence size, then
  checks the local-ID limit. Keep that order.
- The combined nodes sequence size is checked only after all hypotheses and
  the conclusion have been traversed. Accumulating a length must not enforce
  that final cap earlier and hide a later depth/work/scratch error.
- Hypothesis decimal steps occur after the nodes size check; conclusion
  decimal step follows them, then the outer goal-dag length check. Numeric
  digit calculation may avoid text allocation, but the corresponding existing
  metered steps and their order remain exact.

Checked accumulation must preserve large intermediate arithmetic and final
overflow/error checks rather than relying on an unchecked machine-int sum.
The same per-root generations, canonical node numbering, depth caps and
cache-domain bounds apply. Test length/text equality plus exact old work,
virtual scratch peaks and competing-failure/Interrupt order on actual private
helpers, retaining the original true path as the output oracle.

No product edit, native experiment, broader optimization framework or corpus
regeneration was performed by this review. Ordinary performance acceptance
requires actual final-source evidence after these bounded changes.
