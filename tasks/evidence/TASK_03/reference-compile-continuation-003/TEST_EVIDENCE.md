# Prior focused-test evidence and limitation

`reference-rebuild-run-002` recorded 24 Python tests `OK` and a zero test-process
exit. The owner reported `group_clean=true` and no observed live/unknown
children, but reaped three adopted children with SIGKILL status and marked its
stricter `surviving_group_after_leader` field true. The stage therefore failed
its own strict policy, and its original FAILED receipt remains unchanged.
The negative process tests intentionally exercise interruption and kill paths,
but the receipt did not attribute individual PIDs to tests. The independent
review accepted the scoped test-output evidence and no live observed group;
it did not relabel the original policy failure as a strict-policy pass.
