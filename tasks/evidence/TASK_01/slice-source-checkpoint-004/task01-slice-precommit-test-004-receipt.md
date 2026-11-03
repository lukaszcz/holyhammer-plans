# Synthetic precommit test 004

Command: `python3 -B /tmp/task01-slice-precommit-test-004.py > /tmp/task01-slice-precommit-test-004.log`

Exit: 0. The test loads the actual final-check statements from the frozen 004
script as an AST and stubs Git calls; it does not run the checkpoint or mutate
the worktree. It tests the matching case and **five** drift cases: staged
entries, unstaged changes, untracked files, HEAD and branch. The retained log
says "six drift classes"; that is a counting typo, not a sixth tested case.

- Test SHA-256: `3efb0b53441ab289062095aaa7b511ac4a86def21b603004f1e8016f56f182e6`
- Log SHA-256: `791d2a2f1f1dbe395f36ecf2e7fadefc25b8801fabbda657ff3c90ec6a7000d9`
- Checkpoint script SHA-256: `84b65398eb271e964b9f203e4b6707e624d5e4accddf208d318076ec2c51a9b1`
