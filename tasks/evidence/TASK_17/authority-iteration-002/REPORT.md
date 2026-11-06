# Authority iteration 002

A fresh isolated copy of the authority worktree was configured with
`poly < tools/smart-configure.sml`, then built with
`bin/build -t --seq=tools/sequences/kernel`. The final command passed. The
pre-build `task17-final-source.sha256` list checked successfully after the
build against the worktree. The resulting `hol.state0` SHA-256 was
`d9bdd893bf10d75b29471dce0ae6f2ba32483e4dd1682b8a4f44338242b8f920`.
The heap is a temporary runtime, not a retained artifact.

Focused selftests used `bin/hol run --holstate=bin/hol.state0 selftest` in
their fixture directories, with the matching runtime as HOLDIR. Bootstrap
checks verified the two initial imports, live graph and imported bindings,
rejection of changed DB binding, restore freshness and an extra graph node.
Graph and DB checks covered context-owned local inventory, journal success,
failed journal append and graph enumeration outside current ancestry.

The issuer fixture was built with `bin/Holmake --holstate=bin/hol.state0`
and run twice in separate processes. It checked matching descriptors,
wrong-schema rejection, namespace and context mutation revocation and a
changed descriptor after delete/recreate. Both output logs match exactly.
The fixture replaces `mlThmData` with the retained in-memory stub; it does
not exercise the real global namespace enumeration or public lifecycle.
Its trusted bootstrap, observed commands, serialized caller and absence of
raw bypass are assumptions. The fixture files were copied after the run;
they are not a pre-run input seal. A later integrated test must exercise
real `mlThmData`, codec rebind and public installation before acceptance.

The kernel log covers the frozen kernel files and reviewed pure SHA module;
the issuer fixture uses a later source copy for `hhAuthority`, which does not
change kernel sources. The broader `upto-parallel` integration build was not
run at this intermediate milestone. Earlier prototype-only iteration 001
used a different SHA implementation and did not exercise namespace checks.
