# Input-scaled private constructor bookkeeping allowance

BASE is explicit committed A d91f2fd63c000308bd8ba0ccf1fc7f17f7b79898,
not later A302 membership work. Only hhLearnDelta.sml and codec fixture
run.sh/selftest.sml change. No runtime was copied or executed.

## Production change

new_live_validation receives a separate IntInf allowance explicitly.
new_goal_cache reads the immutable index_limit field from its existing Work
and selects max(old max_bytes/8 floor, public index_limit). Its private
counter is an IntInf. The public Work refs are neither enlarged nor spent by
this selection or private bookkeeping. No public signature changes.

At production capacity, the floor remains4,194,304 steps. Wire bytes already
pass new_work's fixed285,212,672-byte bound, with index_limit=8*bytes. Thus
private work is bounded by max(floor,8*bytes), with maximum2,281,701,376;
IntInf avoids a32-bit conversion. No public index, expansion, scan, identity
or restore resource guard changes.

The4096-entry and32MiB retained-byte caps, independent32MiB private scan
allowance, current-context fences and permanent ordinary-construction
fallback are unchanged. Constructor readbacks and constant-type expansion
precharges are byte-identical to BASE. Exact keys and constructor results
are unchanged; extra reuse is still conditional on those existing checks.

## Fixture coverage

The previous tiny-budget test now explicitly selects16 private steps,
which was its original135-byte/8 allowance. Its original assertion remains
unchanged. Other original181-prefix assertions are retained.

Seven appended checks cover:
- Actual old4,194,304-step edge:524288-byte budget bypasses,524289-byte
  budget retains the same exact cached value and a later hit. These are
  isolated private-factory boundary probes, not synthetic valid-wire or
  performance claims. Public Work remains unspent by those probes.
- Explicit old/zero private allowance fallback on the same inputs.
- Exact index, expansion, byte, scan and comparison debit ledgers on real
  validated ground goals, plus unchanged readbacks/precharges/results.
- Exact public index and expansion acceptance/rejection boundaries under
  zero versus larger private allowances.
- Interrupt at private bookkeeping step5, then fresh successful recovery.
- Context drift permanently bypasses the scaled memo; the prior real-goal
  drift test also still runs.

Public limit controls and private overrides/probes are injected only into
this isolated fixture, never exported in the production signature. Boundary
probes perform3*4,194,304=12,582,912 explicit loop steps. Five lookup and
follow-up step callbacks bring the total to12,582,917, without a large
corpus or inventory. Existing byte/entry limits, polymorphism, malformed
input, readback, precharge and native-stage Interrupt tests remain.

STATIC-RECEIPT.json records baseline/current pins and unchanged guard block
checks. Python-only fixture transformation assertions and shell/whitespace
checks pass. transformed-source/ is source text only; no ML typecheck or
native test has run. Independent review/root grant precedes native work.

This proposal changes optional bookkeeping policy, not public trust or
resource bounds. There is no claimed timing improvement; the unchanged
private scan cap can still become the next fallback trigger.
