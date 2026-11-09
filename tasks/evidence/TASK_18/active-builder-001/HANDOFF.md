# Active publication integration handoff

BASE is committed A ee9ef637d1bb5faa116fabb4c1919162fe54e0f4.
Apply only these three exact tested source003 files to A:

- `src/holyhammer/hhLearnDelta.sml`: `39530c462157c173d1c20770c25b91feb0748323108b0169f23c1059b8b5265f`
- `src/holyhammer/delta-codec-test/run.sh`: `f8ccc44c74bf09003e8ba55a39ca0820bbd49a120f7552cbdae469634bf5b1b3`
- `src/holyhammer/delta-codec-test/selftest.sml`: `9e6aabb1ed3a04286051952df448392c9d7e9c6338d96301fbb6d36043c57e08`

The complete finite 15-file source/AGENTS list is source003/SOURCE.json;
the other 12 source pins are unchanged from BASE. Product uses the existing
shared admission and provenance primitives, plus a shared document activity
calculation. The optional ordered active publisher requires the private V2
checked-table path and exactly one current compatibility/schema descriptor.
Every document/binding identity is then preserved, so the filtered checked
rows retain source ordering. Other cases and optional room denial use the
old generic fold. Numeric builders/freeze, budgets, authority/freshness,
wire format and public API are unchanged. The new helper reserves its full
conservative temporary/frontier envelope in the same 32 MiB scratch meter,
and releases only after its callee unwinds. No partial callback fallback.

Source review: CORE-SOURCE-REVIEW c28edcb0; FULL-SOURCE-REVIEW 560f0066;
SOURCE-003-REVIEW 0130cb72; NATIVE-005-PREP-REVIEW 00fec8f0, all under
this MAIN active-builder-001 evidence directory. Actual execution audit is
separate and was requested after the actual exit.

Actual sole corrected run command:

    python3 -B <E>/native-005/launch.py

Declared cwd /tmp, 240s timeout, main 4 GiB GC1 and two serial 512 MiB CRC
restart sidecars. Full executable command is native-005/COMMAND.json.
385 assertions PASS: exact prior 381 ordered labels plus 4 active-builder
checks. Actual real CRC save/restart also PASS. RESULT 82264241 and
POSTRUN db417a1f record 30 input pins, 15 source pins, 12 evidence pins,
45 retained stage files and removed original temporary stage.
No latency acceptance, M timing or TASK18 completion claim follows.

Actual failed native-003 (fixture name collision, 0 assertions) is retained
with its source002/log/stage/primitive exit and RESULT 9b5763f7. Unstarted
native-001/002/004 preparations are labeled accurately; none was executed.
Source001/002/003 and all approved core/fixture bytes remain immutable.
Do not remove the author worktree until root confirms exact integration
and grants serialized cleanup. No A source was edited by this component.

E: /home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-active-builder/.agent-files/active-builder-001
SOURCE003: `db01aa8d27cf00ff02950510cba9e40c18fc61b93d4f738480d90432c14949d7`
RESULT: `82264241923f9dadd8d1ef44bbf6ec1df248c5888390a1a9544667f2304fd978`
