# TASK_22 review fixes

## R22-1 — metadata-aware context cache

Added `create_context_for_with_metadata` and passed the supplied metadata
through context construction and cache-key comparison. A proof-only generation
or selection change now rebuilds the cached context.

## R22-2 — complete proposition inventory

Captured contexts now receive `captured_facts` independently of `mepo_facts`.
The full inventory supplies proposition equality while the MePo subset remains
lazy and selectable. A captured alias omitted from MePo verifies the split.

## R22-3 — ranking and stability coverage

The selector selftest compares captured and uncached `none`, `mash`, and
`mesh` rankings and confirms the captured context is unchanged by a live
theory declaration.
