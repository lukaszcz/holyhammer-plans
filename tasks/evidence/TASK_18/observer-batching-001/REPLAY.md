The observer batching variant was withdrawn unmerged. It has no acceptance
result. The exact failure history and diagnosis are in
`owner/.agent-files/observer-batching-001/CLOSURE.json`.

Finite retained evidence verification (no native execution):

    python3 -B restore_paths.py

After the root agent removes the worktree, original task-owned paths can be
recreated without Git metadata or runtime copies:

    python3 -B restore_paths.py --restore

That restores only RELOCATION.json's declared files and refuses to overwrite
any differing file. It does not recreate intentionally deleted temporary
stages. Native INPUTS.json files preserve actual historical commands,
environments, revision and dependency/runtime hashes. Each retained-stage
holds exact consumed source, load metadata and generated text dependency
lists; replay needs a fresh external temporary stage with those absolute
source-load paths relocated and exact recorded A/runtime dependencies.
Replaying a withdrawn variant is diagnostic work requiring a coordinated
native lane, not part of these restoration commands. No full checkout,
runtime, compiler, corpus, or qualification is duplicated here.
