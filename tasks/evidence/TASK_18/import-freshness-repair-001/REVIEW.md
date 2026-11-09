Independent review: **PASS for the bounded snapshot-identity correction and
its recorded functional evidence. No unresolved findings.** This is not a
combined-A workflow, performance or TASK18 acceptance verdict.

Reviewed repair commit `142d999993d2d32cf455e0c6bed330d8acbf4c29`, containing
only hhDirectKnn.sml and the existing selftest.test_hhDirectKnn section. Its
parent is selective baseline materialization and must not be integrated as
part of the repair. Applicable repository/holyhammer instructions and the
existing Context implementation/API contract were considered. Reviewer
launched no native process, test suite, qualification or diagnostic probe.

Context.sig explicitly guarantees an identity owned by each exact snapshot:
new contexts have distinct snapshot_key references and restoration preserves
the key. Context.t is opaque; its initial value and component-map constructors
mint fresh unit refs, while restore installs the saved context. Comparing
these refs with SML equality therefore tests the documented exact identity,
independently of immutable record allocation. It does not admit a merely
equivalent context or compare mutable ref contents.

All eight DirectKnn Context-record pointer comparisons were replaced by the
local typed key comparison. The theorem-pointer and ordered namespace-binding
comparisons remain unchanged. Current theory, ancestry, ancestor/local/dependency
inventories and both namespace-bracketing snapshot checks remain present.
The new require_fresh calls preserve short-circuit predicate/read order and
stop at the first failed requirement. Labels append to the existing stale
message prefix without introducing an extra inventory read. There is no
Context, kernel, public signature or authority-policy change, no mutation-serial
bypass newly introduced, and no weakening of theorem or namespace identity.

The existing DirectKnn test retains natural-row/weight/ranking parity and
namespace addition, rebinding, deletion and exact-binding restoration checks.
Added checks establish stable/no-mutation keys, distinct mutation keys, exact
restoration keys, stale prior scored/names-only captures, revival of both prior
captures on restoration and rejection of a newer capture after restoration.
The actual focused function was independently compared with the candidate's
existing selftest section and is exact. Its setup creates a current theory,
matching the original harness prerequisite.

Actual result receipts record EXIT0 for the five-module object build, one
fresh owned heap, corrected focused build/run and full original REPL run.
Reviewer independently counted 13 focused OK checks and 28 REPL OK checks,
including observed-import authority revocation/recapture and checked-proof
restart. The three original REPL fixture sources were compared byte-for-byte
with A; none contains diagnostic assertions or relaxed expectations.

COMMANDS.json binds the object and heap build to A/bin/hol.state and ordinary
Meta loading, with HOL_LEARNING_HEAP_BUILD=1 only for heap construction. The
new heap loads the five affected modules once: DirectKnn, NBData, ScheduleCore,
Schedule and holyHammer. It is not a reload into normal009's opaque HH heap.
The actual ui/uo metadata for that closure and the focused/REPL/bridge loaders
was inspected: affected references resolve to the local corrected modules,
not A's old affected modules. PRE_INCLUDES gives those modules priority.
The same single owned heap is used for the successful focused and REPL runs.

The first focused extraction exited 1 before its first assertion because no
current theory existed. That harness setup failure remains recorded. Adding
the theory prerequisite and local module routing changed neither candidate
product nor test-function semantics and required no second heap. Initial
diagnostic/setup failures and unreproduced003/004 attempts remain preserved.

Diagnostic005 located the original failure at DirectKnn.check_built's common
raise, but did not identify its individual predicate or machine cause. The
snapshot-key correction is justified by the API contract independently of
that diagnosis. Neither this source review nor the passing candidate workflow
proves that a copied Context record caused the original failure. Failed
normal009 and diagnostic005 remain failures; root's integrated documented
workflow is still required after exact repair integration.

Evidence was moved outside the worktree once. RELOCATION.json maps historical
actual-run paths to the retained directory; the single 13,401,208-byte heap
kept its inode and byte hash. Narrow final readback matched the two source
hashes, heap hash and closure metadata. No broad inventory was repeated.

| Artifact | SHA256 |
| --- | --- |
| HANDOFF.md | `74444a2888684a4bc15ff7599e34604a36983020e4189467467b2b09bd966ca4` |
| SOURCE-PINS.json | `4257d3982371c12c6f07edbb12e5914c66400de3f552d5bd94d692beaa865292` |
| repair.patch | `e736716b371a6f4220f7147e8cb9d52a067ceec03709a763c85e1a9c9f1b1f29` |
| RELOCATION.json | `1e0a5f233261bb4fae3e30d943dee18422e36f8b7c7755cf1d8aaf34685834e0` |
| hhDirectKnn.sml | `b7190ffdd09856f491b00e1234b56c50b08fbe94fda450141de12bb3a7e554af` |
| selftest.sml | `d70a285019957e2626d9943ea97db3db2d182e8194a7be49fd4de9a3bb0c8b4a` |
| import-repair-001/VALIDATION.json | `4ec8351878526167af29259074dce9d48dabb60557c88b26b3bced771147784f` |
| import-repair-001/learning.state | `8c65fbd8d92bff8974f0147cfaddecc7390e29d4bb21d36a8aa0f0bb7d8cf402` |
| import-repair-001/COMMANDS.json | `e910bbcf4b46c056fb9d9024d374228e5d85f418d04d24cac67ea4e8fd71ac83` |
| import-repair-001/LOCAL-TYPE-ROUTE.json | `de0613046923045abbaf8bfebce93232f009932a8e66beb0a7fd017a6f9c8d34` |
| import-repair-001/FIXTURE-TYPE-ROUTE.json | `43f1d79b14312aa6b5d3e2ce604fde43dfbabe60c79e638a3abaf8b5fe626620` |
| harness-fix-002/focused.log | `8f9e930c462ffa63004823a19ea66c7d8b0445ba9c43c5524420e41b8fc835e1` |
| harness-fix-002/repl.log | `e5c2c58486b0cb10d639ef9b946daec4d3c55907d31b224bf9b991dd0692e0a3` |

The harness-fix-002 paths above are relative to import-repair-001.
Reviewed 2026-11-09 by independent reviewer normal008_review.
