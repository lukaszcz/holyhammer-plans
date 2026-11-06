# Ordered persistence selftests and signal cleanup

The `HOLSELFTESTLEVEL` graph now orders filesystem/authority checks, the
existing codec fixture, and both grouped and real-authority integration
fixtures after the existing observation suite. The four scripts were run
sequentially against `/tmp/task17-authority-fix-kernel` with the final codec,
authority and filesystem sources copied from the main checkout into the
integration worktree. All passed; the corresponding logs are retained here.
The SHA target and Moscow ML check remain in maintained-selftests-001.

The filesystem runner and the three existing codec/integration runners now
exit nonzero on HUP, INT or TERM and retain their task-owned stage on signals,
so they do not delete files a foreground child might still use. Normal exits
continue to clean their stages. The small maintained
`persistence-test/signal-selftest.sh` sends TERM to each runner while its
short-lived task-owned fake Holmake child is running, verifies exit 143 and a
retained stage, waits for that child, and cleans the test's own files. All
four cases passed; see `task17-signal-selftest-002.log`. It exercises TERM;
the HUP and INT handlers use the same code with their conventional exit codes.
No broad build was rerun.

`source.sha256` identifies the changed target graph, runner scripts and final
codec source used for this iteration. The earlier selftest and SHA evidence
is retained without alteration in maintained-selftests-001.
