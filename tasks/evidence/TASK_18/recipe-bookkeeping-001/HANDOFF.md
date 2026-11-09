# Scoped recipe-bookkeeping implementation handoff

Ready for independent review; functional batch PASS, performance unmeasured. No TASK_18 or latency acceptance claim.

Implementation commit `12bcb1913caeb6ca8090136e4b2ceeaca79a39ce` changes exactly three files relative to seam commit `5e89784979`: hhLearnDelta.sml, delta-codec-test/run.sh, and delta-codec-test/selftest.sml. The isolated branch starts at origin/develop `4412c61b66`; BASE.json records the exact de95 source/fixture materialization. A and MAIN product source were not edited.

The private `recipe_layout` type distinguishes `RetainCanonical of unit ref option` from `PrecheckedLayout of unit ref`. Only `new_v2_certificates`, after the existing arena preparation, selects PrecheckedLayout. Legacy wire graphs and existing typed-reference fixture graphs select RetainCanonical, including scoped graphs that explicitly exercise canonical replay.

The prechecked graph omits only the canonical reference array and each successful definition's unused reference-list/pair/option bookkeeping. Its recipe array, definition validation, type comparisons, work counters, native type state, scope/order/live validation, current-context checks, admission fees, and shared caps are unchanged. No quota is refunded or reduced because an allocation disappeared. The omitted reference list was reconstructed only after the same node shape had already passed define_body; no independent rejecting case is removed. Only canonical_roots reads this bookkeeping. Calling canonical on a prechecked graph raises Internal before allocating the traversal array or inspecting any root, so absent metadata cannot silently produce a partial result.

The added assertion uses the existing private typed-reference fixture to compare retained and prechecked semantic outcomes, reference/expansion traces, and index/expansion/scan/byte metrics across budgets 0, 1, 2, 4, and 1000. It verifies wrong-scope rejection and unchanged context identity/serial, valid retained canonical replay, and immediate prechecked canonical rejection even for an invalid root with zero additional demands. Existing typed-reference canonical equivalence/error/IRQ checks remain unchanged in retained mode. The existing public V2 semantic, scope/freshness, old-format, quota, rollback, and saved-child coverage all ran in the same fixture.

One frozen batch ran through the established codec harness in an owned /tmp stage, using A's existing configured base heap and ordinary dependencies. The retained control changes only the fixture source location, stage retention, and explicit Holmake holdir/heap/--no_prereqs options. Actual primitive exit is 0 (tool session 30670): 403 main checks (402 existing plus one new) and four checks in the two existing CRC/compact-owner save/restart children, both exit 0. No failed native run or retry occurred. Source pins were rechecked after completion; git diff --check passed. The native lane was released to next_diagnostic; no subsequent native job is pending here.

Evidence was moved once to this directory outside the worktree. Frozen source files are hardlinked; actual generated ML, signatures, loader descriptors, and child logs are retained with PATHMAP aliases. No heap or runtime copy was made. Historical absolute paths in commands/source receipts identify the actual execution and resolve through PATHMAP for review. The original temporary stage still holds its sole generated CRC child state; it need not be rerun. Root owns integration, independent-review acceptance, and eventual worktree/stage cleanup.

Pins (SHA-256):

- SOURCE: `7d185e4c2e18b57ac4428c131668fd66d75bef5ca8a3cf87f8f58dbcf8988e48`
- RESULT: `86d39ac1129fb90d6ef105ef411c79e4a324c22e82e59c2bf9bc0d732056e8a2`
- COMMAND: `46ee008ee5e3d8ac2f39cbb7c6bf41a2e2a2db203d77012380f2408929c2af0c`
- PATCH: `da597cbc5e56ba851be2d752d8e2bdc0ab8edec9fd038f8f615669c5f66aa333`
- PATHMAP: `7dff82b646a889986a7c7d02aad3b7d766048bd94b44e46bdb57c9dbc7ce41e3`
- codec log: `6e6cba8170111b4eb8083504ccee340d87e51ea73f9573c17dbd9840524305a4`
- product source: `3ea6db2c4ed264438f875fdb863c5da8d83ea33ced3af408745b6a7c4c07d998`
- fixture runner: `fb8ee87f9d1a66b17188236ce472c9e2d11b6358c09197addde15f647f1eb87c`
- fixture selftest: `3253e15a3018180a7b6fbccc56edad0023d108500f05d3dc43c10daff5546831`
