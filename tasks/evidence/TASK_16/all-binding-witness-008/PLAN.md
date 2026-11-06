# All-referenced-binding experiment plan

The frozen test will use the codec's decoded `prototype_fixture_entries` to
collect all saved subjects and premises, not an external name list. The
prototype compares exact qualified names, current captured/live theorem
pointers, theorem goal/tag/dependency data, import closure, context fence, and
observed global or distinct scoped lineage. It rejects missing, ambiguous,
unobserved, or unsealed references and limits observations, reference
occurrences, unique bindings, snapshot bytes and receipt bytes. A receipt binds
an expected bootstrap digest and the snapshot SHA-256 to that inventory.

The receipt and snapshot storage must be trusted as a pair: the receipt is not
a signature or MAC. Callers must serialize mutation and file publication,
keep the snapshot immutable during each save/restore, use the trusted observed
interpreter for every relevant mutation, replay deterministically with controlled
external inputs, and trust the sealed loader, expected import closure and
SHA-256. Raw global namespace writes and hook replacement are not detectable;
unsupported local theory bindings fail closed. The reader closure check verifies
the recorded imported theory hashes/parents and reader hook in the current
context, not a complete enumeration proving absence of extra graph entries.
Requiring the complete command transcript to match is conservative and may
reject a normal restore whose non-mutating commands differ. The theorem
goal/visible-tag encoding does not independently certify kernel
revision nonce identity; authenticated source/revision lineage remains an
installation obligation. Unobserved mutation between trusted setup and receipt
creation invalidates the assumptions. This is a fixture, not production
acceptance.

Run separate fresh save/load processes and isolated negative cases using the
same frozen inputs and heap: missing binding, equal-looking global and scoped
rebinding, unsealed theory, reported unobserved mutation, and local DB mutation
followed by Context.restore. A passing restore must reactivate every observation.
Record failures and narrowly fix in a new frozen epoch if necessary. Prove
snapshot tampering is rejected before codec load in a separate process.

For the fixed 8192-observation M input, a comparable measurement requires all
279 theory imports to pass through the patched real reader before a trusted
seal with a fixed expected closure. The existing post-seal load setup cannot
supply that authority. Once this setup and a relevant manifest are independently
reviewed, measure paired load with and without authority using identical input,
report wall/CPU/RSS, receipt size, unique referenced names, and all additional
snapshot reads/hashes. Include closure validation, context and name checks,
theorem metadata, and publication; distinguish codec decode already paid from
incremental checks. A small synthetic fixture or the existing 104 MiB snapshot
alone is not evidence of maximum-state startup cost.
