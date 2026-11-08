# Independent profile002 setup-failure review

Status: INVALID_SETUP for profiling or product assessment. The actual retained
failure is genuine; no instrumented source was compiled and no codec finding
or profile result is established.

Verified RESULT
`f1cd3090e28d0c5b67870f0b5f164190725742e0d090050937c08e7eb9781d22`
and POSTRUN
`febe103177187a1f3c9f89b8e6b738238aa73b6a850d0e15e3e049d277d97713`.
Reviewed source002e39a1fb5 and all167 sealed baseline/private/dependency
hashes match independent readback; POSTRUN equals the finite input map.
Reference baseline24 is correctly distinguished from the unexecuted private
substitution map19aa8923. Original001 probes/source3af9f44a remain unchanged.

The actual started build command matches commands.json. Native/final
receipts and all log/resource/receipt pins verify. Build exited1 after
0.326896748 seconds, peak RSS67,632 KiB, without timeout, Interrupt or OOM.
The complete195-byte log is the loader rejection of the first explicit
private hhRestoreCoarse.uo path as suspicious, advising -f. No helper was
compiled, no state/image or sample exists, no .done was produced, and none
of the three later phases started. No retry or source/probe edit occurred.

The independent worktree is outside HOLDIR=A; the earlier inside-A profile
did not encounter this guard. The initial source preflight did not account
for that placement difference. Actual tools-poly/hol.ML confirms -f consumes
one filename as ConsForced, preserves append order, and exempts only that
forced object from check_objpath. A fresh epoch with exactly five ordered
-f/path pairs for the already reviewed helper/IO/D/NBData/role operands is
a bounded setup correction; broad -F or relocation is unnecessary.

Root released the lane and A freeze on failure. This review started no native
child/build/inventory and makes no clone-consumption, semantic or performance
acceptance claim. Keep this failed epoch immutable and review the exact fresh
argv delta before another authorized profile attempt.
