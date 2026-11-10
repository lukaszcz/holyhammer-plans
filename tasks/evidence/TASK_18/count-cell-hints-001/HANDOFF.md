# Publication cell hints

Functional PASS:438 main +4 child assertions, corrected epoch002; epoch001 failure retained. No performance claim.

Commit `5cd105cc2abff4e82544ae95a4bb83cf1fe0b977`, selective baseline `8fe391ba9d4c5239eaa755aacec1509f096be03a` (origin/develop-based WT with exact A d247 seam). Exact three-file `repair.patch` SHA256 `ae5bd971d2054d98e25c622ffc02d4eff71d922997775b6a8f6b956665bdff63`. Guidance overlays excluded.

See RESULT.json, epoch-002/SOURCE.json, epoch-002/raw.log and child exit/log files under epoch-002/stage. Epoch001 has its original SOURCE, reconstructed-and-hash-verified original runner, raw failure and child PASS. Product identical between001/002. The correction only restores count-only observer meaning; it changes no production source or assertion.

PATHMAP.json maps all owned frozen source/commands/descriptors/logs to durable retained files. Generated child states are disposable; borrowed A runtime is not copied. WT `/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-count-cell-hints` and stages remain pending root merge/cleanup; no native process remains.

epoch-001/DESIGN.md bounds wrapper ownership, scratch and one-time reclamation work. Independent review must close before integration.
