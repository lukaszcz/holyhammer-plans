NB contiguous negative gaps, final12b5244eeceb vs selective0c98c05aa66b.
Only hhNB.sml and hhNBSelftest.sml change. After first exact match,
binary seeks locate query boundaries; each preceding negative interval
uses the original ordered left fold before the same positive/absent action.
Short rows (size<=prepared query count) and unknown/different modes use
the unchanged old loop. No new model storage, mode changes or API change.

Actual001 compile failure and002 invalid-alias fixture failure are retained.
002 completed all1558 prior assertions before the newfixture rejection;
003 runs ONLY the16 corrected gap assertions and exits0. Distinct coverage
is1574, never a claim that002 passed. Both fixes are fixture-only. All4
rounding modes, nonzero negative gaps, dense/absent/interleaved/signed/extreme
queries, aliases, duplicate pools, old tie order and nonfinite failures pass
against the frozen pre-prefix query over identical already-built cells.
No performance claim. See validation/run-*.sh for exact explicit-HOLDIR,
private-NB-first commands, raw logs/resources/exits and frozen input pins.
PATHMAP retains every owned stage input without runtime or heap copies.
