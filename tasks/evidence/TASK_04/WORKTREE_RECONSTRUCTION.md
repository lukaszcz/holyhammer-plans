# TASK04 source worktree reconstruction

The TASK04 evidence includes absolute references to these two source worktrees.
The source contents are retained in Git, and the branch refs below must be
retained. This recipe recreates the paths and source identities; it does not
establish that a historical run can be resumed or replayed. Only tracked
source files are reconstructed; ignored/generated files and bytecode caches
are not retained by this recipe.

| Original path under repository root | Retained branch | Recorded HEAD |
| --- | --- | --- |
| `.agent-files/task04-build-worktree` | `task04-grouped-build` | `af2f0711644dbd1731e5661e13ac8d107cfdbb2f` |
| `.agent-files/task04-qualification-worktree` | `task04-qualification` | `ce7b5b57df9657f6215ceac66b2578b15bee407b` |

From the original main checkout `/home/lukasz/work/HOL/worktrees/holyhammer`,
first verify the branch refs still resolve to those exact commits and the
paths are absent. Do not overwrite an existing path or move a branch ref.
A detached checkout leaves both retained branches untouched:

```sh
set -eu
ROOT=/home/lukasz/work/HOL/worktrees/holyhammer
BUILD=af2f0711644dbd1731e5661e13ac8d107cfdbb2f
QUAL=ce7b5b57df9657f6215ceac66b2578b15bee407b
test "$(git -C "$ROOT" rev-parse task04-grouped-build)" = "$BUILD"
test "$(git -C "$ROOT" rev-parse task04-qualification)" = "$QUAL"
test ! -e "$ROOT/.agent-files/task04-build-worktree"
test ! -L "$ROOT/.agent-files/task04-build-worktree"
test ! -e "$ROOT/.agent-files/task04-qualification-worktree"
test ! -L "$ROOT/.agent-files/task04-qualification-worktree"
git -C "$ROOT" worktree add --detach "$ROOT/.agent-files/task04-build-worktree" "$BUILD"
git -C "$ROOT" worktree add --detach "$ROOT/.agent-files/task04-qualification-worktree" "$QUAL"
for spec in "task04-build-worktree:$BUILD" "task04-qualification-worktree:$QUAL"; do
  name=${spec%%:*}; expected=${spec#*:}; dir="$ROOT/.agent-files/$name"
  test "$(git -C "$dir" rev-parse HEAD)" = "$expected"
  git -C "$dir" diff --exit-code "$expected" --
  test -z "$(git -C "$dir" ls-files --others --exclude-standard)"
done
printf '%s  %s\n' \
  6c6a6df68b48883a0b96402bb71038ac255fdf9cd33cc5489f6969fd87979080 \
  "$ROOT/.agent-files/task04-build-worktree/tools/task04-reference/build.py" \
  df6466aef235c92e31221fdbc3eeffa9ee465bdcc3224b359845d8113a7b5e77 \
  "$ROOT/.agent-files/task04-qualification-worktree/tools/task04-state/selftest.sml" \
  11980bd586f83a0f3fcba58b78943b47c39381fb8bd10809fcb5d3a9a2a2d95b \
  "$ROOT/.agent-files/task04-qualification-worktree/tools/task04-qualification/controller.py" | sha256sum -c -
```

Also validate every source, input and dependency hash required by the specific
receipt being inspected. These three hashes are spot checks, not a substitute
for its complete authority. Some receipts bind earlier commits or staged source
bytes; recreating the final HEAD does not make those identities interchangeable.

Preserve the separate `.agent-files/task03-provider-build-001` runtime and all
TASK04 evidence and authorities. Historical scripts may also require exact
runtime, heap, compiler, environment, resource and absolute-path identities;
inspect their individual frozen plans, identity checks and no-retry rules before
using them. Do not modify the provider or reuse existing receipt directories.
A reconstructed source checkout alone is neither a qualified runtime nor an
authorization to resume or repeat measured observations.
