# TASK_22 handoff — captured selectors and lazy MePo

## Result

Main commit `28252583c` completes TASK22. HolyHammer now accepts explicit
captured theorem, stature, and MePo data; the foreground wrappers remain
available for live compatibility.

## Interfaces and behavior

- `hhStature`, `hhMePo`, and `hhLearn` expose captured-data constructors that
  do not fetch the worker's live DB or namespace state.
- `hhLearn` separates the full captured inventory used for proposition
  equality from the lazy MePo fact subset. Candidate pools remain enforced
  after dependency expansion and kNN ranking.
- MePo context construction is deferred until a MePo-dependent filter is
  requested. Context metadata includes model generation, source view, feature
  schema, policy, and selection; the cached foreground constructor keys on all
  of it, including proof-only generation changes.
- Captured and uncached rankings are checked for `none`, `mash`, and `mesh`,
  with MePo laziness, metadata invalidation, live-context stability, and a
  proposition-alias inventory regression covered by selftests.

## Validation

`bin/build -t --seq=tools/sequences/upto-parallel` passed after the final
source and selftest changes, including the HolyHammer selftest. Static
whitespace checks and the independent review are clean. Linux validation is
the required platform; macOS persistence tests remain dropped by decision.
