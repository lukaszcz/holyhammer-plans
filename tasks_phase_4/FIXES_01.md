# TASK_01 review fixes

All findings from `REVIEW_01.md` are fixed.

## R1 — captured optional DB lookup can raise during dash resolution

`src/postkernel/DB.sml` now factors foreground and supplied-context theorem
matching through `thm_class_from`. The supplied-context normalizer is invoked
only when the function protected by `Lib.total` receives the theorem name, so
a captured context without a current theory produces `NONE` for `"-"` lookup.
Matching uses the already-normalized theory name and does not consult live
current-theory state.

`src/1/snapshot-selftest.sml` captures the initialization context before its
fixture calls `new_theory`. It asserts that this context has no current theory
and that `DB.lookup_in` with `Thy = "-"` returns `NONE` after the foreground
context changes.

## R2 — decoder purity requirement was undocumented

`src/parse/AncestryData.sig` now documents the requirement in both public
contract locations: the `fullresult` context-reader contract and the
`fullmake` constructor contract. A client relying on `get_deltas_in` as a
captured read must supply a pure decoder that is independent of live context
and does not mutate state. Values returned as captured generic data must also
be immutable. No callback machinery or serialization behavior changed.

## Validation

```
(cd src/1 && HOLSELFTESTLEVEL=1 ../../bin/Holmake snapshot-selftest.log)
bin/build -t --seq=tools/sequences/upto-parallel
tools/h4pedant/h4pedant src/postkernel src/parse src/1
git diff --check
```

- Focused snapshot regression: `snapshot-selftest.log (7s) OK`.
- Standard kernel/library sequence: `Hol built successfully.` It included the
  rebuilt affected directories, snapshot fixture, and HolyHammer selftest.
- `h4pedant`: exit 0, no findings.
- `git diff --check`: exit 0, no findings.

No branch, worktree, commit, or task-status change was made.
