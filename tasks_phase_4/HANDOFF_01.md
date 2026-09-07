# TASK_01 handoff

Implemented narrow supplied-`Context.t` readers for immutable term-signature
membership, DB bindings, theory graph/revision metadata, loadable theory data,
ancestry data, theorem-set data, definition classification names, and TypeBase
data. Existing foreground readers retain their interfaces and behavior.

## Interfaces

- `Context.term_name_exists`
- `DB.{thy_in,lookup_in,listDB_in}`
- `Theory.{current_theory_in,hash_in,mod_time_in,parents_in,ancestry_in}`
- `Theory.LoadableThyData.segment_data_in`
- `TheoryGraph.current_in`
- `ThyDataSexp.new` result field `segment_data_in`
- `AncestryData.fullresult` fields
  `DB_in`, `get_deltas_in`, `parents_in`, and `get_global_value_in`
- `ThmSetData.{current_data_in,theory_data_in,all_data_in}`
- `DefnBaseCore.{userdef_thmnames_in,lookup_indn_in}`
- `TypeBase.{theTypeBase_in,thy_typebase_in,thy_updates_in,fetch_in,elts_in}`

The readers reach their owner slots using the supplied immutable context. They
do not restore global state or replay foreground merge/update callbacks.
Theorem-set decoding, including both exporter forms, resolves references using
`DB.lookup_in`. Signatures document ownership, `"-"` resolution, open-theory
hash failure, and the need to check historically retained theorem/tyinfo values
for freshness when later used in a live context.

## Tests and evidence

`src/1/snapshot-selftest.sml` is a Poly/ML-only selftest executable; the shared
Moscow ML target filters its object out. It uses bounded synchronization and
propagates worker exceptions. It covers concurrent context mutation, capture
and restore, DB `"-"` rebinding/deletion, term membership, a distinct linked
theory revision with parents/hash/metadata and ancestry graph changes, direct
ancestry/exporter data for both exporter forms, definition names, and an actual
TypeBase update.

After regenerating stale build tools with:

```
poly < tools/smart-configure.sml
```

the final kernel checks were run as follows. Kernel-dependent `src/bool`
artifacts were cleaned before each kernel switch so serialized standard data
could not be reused by the experimental kernel.

```
(cd src/bool && ../../bin/Holmake clean)
bin/build --expk -t --seq=tools/sequences/upto-parallel
(cd src/bool && ../../bin/Holmake clean)
bin/build --stdknl -t --seq=tools/sequences/upto-parallel
```

Both builds ended with `Hol built successfully.` The experimental log
`/tmp/task01-expk-final5.log` shows regenerated `boolTheory` and
`coreboolSupportTheory`, then `snapshot-selftest.log (6s) OK`. The restored
standard log `/tmp/task01-std-final3.log` shows the same regeneration and
`snapshot-selftest.log (7s) OK`. Both full sequences include the existing
`src/1/selftest.log`, tool selftests, libraries, and HolyHammer selftest.
The checkout is left configured and built with the standard kernel.

`tools/h4pedant/h4pedant src/prekernel src/postkernel src/parse src/1`
passes (exit 0, no findings); log:
`/tmp/holyhammer-phase4-task01-pedant.log`. `git diff --check` passes.
A targeted scan found no new trailing whitespace;
new SML lines stay within 90 columns (the sole longer line reported is an
unchanged line in `DB.sml`). Make recipe tabs remain where required.

## Outstanding issues

None. Astra approved both review fixes. Landed as main-repository commit
`68bd59d1f` (read-only logical context snapshot readers).

## Review fixes

All findings in `REVIEW_01.md` were addressed.

- `DB.lookup_in` now shares theorem matching with the foreground lookup and
  performs supplied-context `"-"` normalization inside `Lib.total`. A captured
  startup context with no current theory is checked explicitly by
  `snapshot-selftest.sml`; dash lookup returns `NONE` after the fixture has
  established a foreground current theory.
- `AncestryData.fullresult` and `fullmake` now document that captured delta
  decoding requires a pure decoder independent of live context and mutation,
  and that values exposed as captured data must be immutable.

Final validation after the fixes:

```
(cd src/1 && HOLSELFTESTLEVEL=1 ../../bin/Holmake snapshot-selftest.log)
bin/build -t --seq=tools/sequences/upto-parallel
tools/h4pedant/h4pedant src/postkernel src/parse src/1
git diff --check
```

The focused regression ended `snapshot-selftest.log (7s) OK`. The standard
sequence rebuilt the affected directories, ran the snapshot fixture and the
HolyHammer selftest, and ended `Hol built successfully.` Both hygiene commands
passed without findings. The checkout remains configured for the standard
kernel.
