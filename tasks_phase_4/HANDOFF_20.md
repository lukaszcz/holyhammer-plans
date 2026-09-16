# TASK_20 handoff — portable heap lifecycle

## Result

Main commit `5ec687a71` adds a generic heap lifecycle boundary to portableML.
TASK20 acceptance is complete. No TASK21 learning-service integration was
included.

## Interfaces and behavior

- `Portable` exposes durable lifecycle registration, unregistration, save and
  load boundaries, plus explicit lifecycle and unsupported-runtime exceptions.
- Poly/ML owns one bootstrap registry. `poly-init.ML`, `Meta.loadedMods`,
  compiled launchers, raw-theory tools and the `Portable` facade all share it.
- Save callbacks run in registration order. Every callback whose pre-save
  phase starts is unwound in reverse order after success or failure. A pre-save
  or raw-save exception remains primary; the first unwind exception is reported
  only after a successful raw save.
- Export is serialized across threads. Same-thread lifecycle reentry is
  rejected except for the raw save nested beneath its boundary. After a heap
  load, volatile synchronization state is recreated before callbacks run.
- Moscow ML and MLton reject save/load explicitly before invoking the raw
  closure.

## Integration

All 13 tracked direct `PolyML.SaveState` occurrences were audited. The
supported create/load paths and maintained checkpoint callers now cross the
lifecycle boundary, including generated TacticToe and HolyHammer load calls.
The only raw operations left are inside a lifecycle closure or the runtime
primitive wrapped by `Portable.save_heap`.

The integrated `tools/Holmake/tests/heap_lifecycle/selftest.sml` harness checks
ordering, reverse unwind, exception precedence, registration changes,
concurrent exporters, reentry, actual `Portable.save_heap`, `buildheap`, and a
fresh child process running after-load callbacks.

## Validation

The settled source passed:

- `poly < tools/smart-configure.sml`;
- `bin/build -t --seq=tools/sequences/upto-parallel`, including all 14
  lifecycle checks and the HolyHammer selftest;
- a clean focused lifecycle rerun with all 14 checks passing;
- compilation, linking and runtime probing of the exact Moscow ML
  implementation, including explicit unsupported-operation rejection;
- targeted `tools/h4pedant`, line-length and whitespace checks;
- `git diff --check`.

The only post-build change was a comment correction in `src/1/boolLib.sml`;
its targeted style and diff checks passed. The independent closure review
approved the final tree with no remaining findings.

Per the owner's 2026-09-16 decision, macOS persistence tests are removed from
Phase 4. The plan and TASK30 now require Linux persistence evidence.
