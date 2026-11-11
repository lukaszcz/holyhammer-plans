# Independent review: fixed-Int feature hash sets

PASS: no correctness, completeness or maintainability findings remain.
Reviewed component `5b0e77166a3500561469bd44a3c3aa9c7f5b4270` against
`44553bdd70`, the exact current integration seam. Root and HolyHammer
AGENTS.md, TASK18 and the relevant plan requirements were considered.
The component is clean and `git diff --check` passes.

The one shared helper preserves strictly ascending inputs by returning the
original list. Otherwise Listsort.sort orders integers and adjacent dedup
returns exactly the old ascending set. Integer comparison and equality are
pure, so sort tie stability is immaterial. All three callers still evaluate
their complete hash map before entering the helper. No hash demand, failure,
Interrupt or goal-callback order changes. The generic `unique` function is
byte-identical; arbitrary observed comparator paths, hooks, debits, quotas,
public APIs and protocol/ownership operations are untouched. No new cache
or optional workspace is introduced.

One focused run passes exactly four groups and its completion marker:
primitive exit0,12.131142 seconds,833112KiB maximum RSS. The groups cover
signed limits, duplicates, empty/singleton and512-element/generated inputs
against the literal old helper; exact legacy custom-hash success, collision,
malformed, Interrupt and exception traces; actual human, legacyV1 and
checkedV2 uptake with byte/count parity; and a resealed, ordered V2 numeric
feature mismatch retaining the malformed feature-hash outcome. The fixture
asserts nonzero use of every changed call site for both implementations.
No failed or replacement focused attempt occurred.

All9 frozen input hashes and20 retained stage mappings read back correctly.
The canonical predecessor-runtime map and its retained hol.state match the
declared old heap; this avoids a per-repair runtime copy before the SHA core
rebuild. Reviewed the command's explicit working directory, heap and GC1
arguments. This is focused functional evidence, not a performance claim.

Evidence hashes:

- repair.patch: `d719aa25b02d50befbc6f1ebcbaf7d821bd0da28af4b5459cfb4a05ef1f8a37f`
- RESULT.json: `35067134731b772e122323b719270e7455cfe2f013cac300fca17170e26176dc`
- SOURCE-PRETEST.json: `c036d8e479f641ed9023d6396060c16e730e7d41330bb689a947986d2589942c`
- EXIT.json: `6bb3dadf5f2860f9f4d32f222a3e718d97f47c9bcdd477a472351022b676a0ac`
- native.log: `16d78505f9890af18446c6c21e3e56f352080a2e8baa61912c8038db3631ac5c`

The combined runtime measurement, final public workflow and full TASK18
engineering gates remain required at integration.
