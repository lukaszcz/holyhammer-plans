# Independent review of uniform compact count rows

Reviewed candidate `e80a47234a34ad1aa6a399f59d6f383152d450d6`, parent
`a4db80ca3e`, against the frozen source and receipt in this directory.
Scope: the three changed files, relevant decoder/counter/admission callers,
TASK_18 requirements, and existing narrow harness controls. No product edits,
build, harness rerun, profile, corpus walk, or performance claim was made.

Preliminary review: one validation finding remains. No product correctness
defect was found. Final validation review awaits the focused correction and
its frozen receipt.

## Finding: exercise seeded promotion with the real scratch meter

**F1 / P2 — validation completeness**, at
`src/holyhammer/delta-codec-test/run.sh:3842` and `:3884`, and
`src/holyhammer/delta-codec-test/selftest.sml:4838`.

Every new private uniform sequence and failure attempt uses `meter=NONE`.
The public mixed fixture uses only two initial features and one different
feature. Its union therefore cannot reach the four-key threshold that
starts bucket growth. Existing `ab_numeric_failures` exercises bucket
ownership and interruptions, but runs before compact identity mode is
explicitly enabled, so its frequency counters start as ordinary numeric
counters. Existing compact fixtures either have a single feature set per
premise, or only one-feature changing sets; they do not fill this gap.

The newly introduced state transition at `hhLearnDelta.sml:5526` seeds a
possibly large NumericTree in one operation. A subsequent genuinely new
feature can immediately enter `counter_replacement`, with a different
initial width/count and reservation shape from scalar tree construction.
The implementation appears correct, but the recorded tests do not establish
successful metered growth, denial to NumericFixed, or refund and retry after
an exception/IRQ during replacement from that seeded state. This is material
to the requested accounting and all-counter-state review; the NONE-meter
work-hook tests cannot observe those behaviors.

Minimal fix: extend `UniformCounterFixture` using a real V2 meter and the
existing numeric helpers/probes. Keep at least four distinct ordered features
uniform for multiple updates, then introduce a new feature. Assert actual
Uniform-to-Tree promotion and frequency-bucket ownership, exact values versus
the ordinary numeric oracle, and exact close/refund. Reuse this one fixed
sequence under optional scratch denial to establish NumericFixed fallback;
then exercise existing work/failure/IRQ probes after seeded growth, with
exact cleanup and clean retry. Keep frequency ownership separate from DF so
DF cannot satisfy the condition. No new workload matrix is needed. Freeze
and run the affected harness once after the test change.

## Source findings and invariants checked

- Only `active_bulk` receives `batch_counts direct_ids`; closure construction
  does not create counters. Optional bulk refusal returns before callbacks,
  and generic insertion explicitly passes `false`. DF still starts with
  `new_numeric_counter` and uses its original scalar path.
- Count rows are created only in admitted active callbacks. Existing exact
  premise identity lookup and source-ID routing share one authoritative
  `(total,cells)` row for an identity. New identities allocate separate total
  refs; aliases do not create additional authority.
- Equality uses pointer identity only as a sufficient shortcut, followed by
  exact list equality. V2 parsing requires strictly ordered numeric features;
  checked document construction preserves that list. Uniform publication is
  consequently ordered and duplicate-free.
- Each accepted update increments the same total once. Equal lists retain
  uniform representation while executing every old 50-unit feature debit in
  order. Any different list, including either empty/nonempty transition,
  promotes. Seeding uses the prior total, one fresh ref per old feature, and
  a fold directly into the existing map; it does not replay observations or
  allocate an intermediate feature/count pair list.
- After promotion, existing per-input debit/increment interleaving resumes.
  First-update feature work pays for deferred seeding or publication; later
  equality scans are bounded by their current feature lists. No new quota,
  cache, reservation, memo, history, or deferred callback was introduced.
- Uniform publication copies integer totals into ordinary immutable maps;
  no counter refs escape. NumericUniform rejects scalar increment and growth.
  Closing it replaces the tag and refunds zero. The existing protected outer
  close visits registered authoritative rows on success and failure, while
  the final live-world fence remains in place.
- Pure premises, duplicates, inactive observations, generic updates after
  return, and public count representations use their existing semantics.

## Receipt audit and coverage limits

The three live candidate SHA256 values exactly match `manifest.json`.
`codec.log` contains exactly 427 green OK markers, including all four new
uniform checks, and `exit` is 0. The final run script uses `set -eu` and exits
on either provider child failure before selftest; reaching the successful
selftest therefore supports the recorded child success, although individual
successful child logs are not retained here. `h4pedant.log` records `exit=0`;
a read-only `git diff --check HEAD^ HEAD` also passed during review.

The private oracle starts an ordinary numeric counter, exercises the old
scalar insertion path, compares every intermediate ordered map, and compares
all 50-unit debit events. The 32-update/128-feature sequence exercises content
equality with independently constructed lists and a late first difference.
Empty histories, independence, closed/scalar guards, and all nine debit cuts
for Resource, synchronous Interrupt, and queued Interrupt are covered. Public
checks compare compact uniform versus compact ordinary numeric and Text
fallback, include aliases/pure/duplicate/inactive controls, and exercise later
ordinary immutable-state updates. These are useful independent semantic
checks; they do not cover the metered seeded transition identified above.

The receipt establishes functional regression evidence for the pinned
candidate and runtime only. It establishes no timing, workload qualification,
TASK_18 performance acceptance, or new kernel/library build result.

## Final follow-up

F1 was corrected with tests only in
`b46d53b20b9290613f2895682136983b1f8f55ad` and independently closed after the
actual 430-check successful run. See
[final review](../uniform-count-003/REVIEW.md). This preliminary review and
its original evidence remain unchanged above.
