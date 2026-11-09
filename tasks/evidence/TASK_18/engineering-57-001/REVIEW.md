# Unbound 57-process preparation review

Changes required. No native run or epoch was created. Reviewed frozen SOURCE
`fc724aec75a0d3cdbf201a47111f8549ec0b3005128feafc5dc9371bef2bad62`.

1. `generate-config.py` sets `HHREF_ROW` to the role. The adopted controller's
   `command` requires that controlled variable to equal the physical slot ID;
   preparation would reject every slot. Use its slot placeholder or let the
   controller supply the variable.
2. Generated input identity groups omit `qualification/reference.projection`.
   The unchanged validator requires that exact qualified projection in the
   reference input group. Preserve the declared semantic evidence coverage.
3. The generator replaces both current commands' path maps with the old
   `inputs/paths.txt`, SHA `8a965e6d...`, whose paths start with the obsolete
   `/tmp/task18-lifecycle-runtime`. Reuse the already approved current map
   from `task18-next-screen-005/paths.txt`, SHA `c0ee1d16...`, with its existing
   ordinary-transport evidence.
4. The candidate's sealed input map predates production of its executable and
   role state. Add those actual produced image hashes from successful phase
   receipts to retained files and runtime identities. The controller separately
   fingerprints argv[0], but that does not provide the explicit image retention
   and role runtime binding required for later worktree cleanup.

The transport-only fixture/oracle metadata derivative, unchanged qualified
outputs, adopted slot order and use of timed validators for all 16 semantic
arms are appropriate. Fix the four issues in a new small preparation revision;
keep the original frozen preparation and all prior evidence intact.
