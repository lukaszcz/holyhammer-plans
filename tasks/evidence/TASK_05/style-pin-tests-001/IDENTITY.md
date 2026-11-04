# Style-only source identity change

TASK04 `src/AI/machine_learning/task04_baseline/Reference.sml` changed in
`d1b6728b7` solely by line wrapping. SHA256 before:
`c73c6db1b93ebeeaac8fc85b59a77151eba3ae6004404d1bde6b38b60b91b166`;
after: `7a4e0a6f51f0c3640f7a38b0db940c3f5b13880c4f75a4bf7ad765df2f313cc9`.
Prior TASK04 receipts remain bound to the earlier bytes, not the reformatted
source. No TASK04 timing or qualification was rerun.

The local source-bound Python test command was `/usr/bin/python3 -B
.agent-files/tasks/evidence/TASK_05/style-pin-tests-001/run.py` from the main
checkout; it exited 0 and its retained output reports 12 passing tests. It
compiled pinned Python source bytes, verified each pin before and after, and
ran focused tests including the Poly/ML writer-owner fixture. It is not an
integration build or the instrumented full fault fixture.
