# Nested evidence checkpoint runner 005: synthetic tests

The following commands were launched against isolated synthetic inputs and
each was awaited to exit 0:

```sh
python3 -B /tmp/task01-evidence-identity-test-005.py
python3 -B /tmp/task01-evidence-check-ignore-test-005.py
python3 -B /tmp/task01-evidence-scan-test-005.py
python3 -B /tmp/task01-evidence-precommit-test-005.py
```

The identity test used the runner's exact allowlisted environment in a fresh
Git repository: both `GIT_AUTHOR_IDENT` and `GIT_COMMITTER_IDENT` matched
`Lukasz Czajka <lukasz.c@sequent.inc>`, and separately substituted author and
committer values were rejected. The other tests exercised the actual helper's
ignored/nonignored Git exits, directory-scan cases and stubbed precommit drift.
No real evidence was staged or committed.

SHA-256 values independently checked before and after all four tests:

- Runner: `9b4f3c7eafe4342f7a1332b8e27e5f123b3827f4a867c9190cfd3b51762f6e18`
- Manifest: `58cf08c6f90ff50e892cd21cce5b6bf2520da7b36984b5ce1d078b0a402ca37d`
- Identity test: `5277ba36d1e5a92f187b34dfdc564a049da9561611d9de0dd95515d65060f72b`
- Check-ignore test: `a1a96d044ea94c9ba6e1bebead54b6afee0f02cb16a2756a4829a7727c655fce`
- Scan test: `4eb56cdb8074aed8b9c58a486909f792710b04e41ede6d2d8de6a9834fe70781`
- Precommit test: `82f760920d7706c6326e32c0d1f3f21665817415586755662d672a1855021620`

The 003 failed attempt remains intact; 004 was prepared for review but never
executed. This receipt is test evidence, not a checkpoint completion record.
