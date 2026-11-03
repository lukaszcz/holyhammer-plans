# Synthetic precommit test 005

Command: `python3 -B /tmp/task01-slice-precommit-test-005.py > /tmp/task01-slice-precommit-test-005.log`

Exit 0. The test reads the actual 004 guard as an AST and stubs Git calls. It
accepts a matching state and rejects eight independently injected cases:
staged entry, unstaged change, untracked file, HEAD, branch, extra staged path,
missing staged path and duplicate staged path. It never stages or modifies the
real worktree.

Independent `sha256sum` invocations before and after the command produced the
same hashes for both inputs:

- `/tmp/task01-slice-checkpoint-execute-004.py`: `84b65398eb271e964b9f203e4b6707e624d5e4accddf208d318076ec2c51a9b1`
- `/tmp/task01-slice-precommit-test-005.py`: `4bfd366c18335bf40839564036e63f1cd1a8a82d1c328e1796ebcae9515f03d1`

The log SHA-256 is `0a13f35f44b43a70b43e9d5cc55d6635b685a7c00c5f40be715894046046ef19`.
The previous 004 test and its counting-typo correction remain unchanged.
