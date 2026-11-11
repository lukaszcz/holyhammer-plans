UNFINISHED: user stopped implementation; do not apply to A/main.

The patch is based on exact A717e source seam e4df886683. It drafts subtree-live bit2 in the existing ByteSymbols array, keeps bit1 mask/OR, adds an optional private collector predicate and adapts existing test interfaces. The sole untracked live-subtree-inject.py is also unfinished; its anchors predate the latest draft and no companion fixture/selftest was written. No subtree build/native test or stage was started.

Reviewer blocker remains unresolved: a proposed512-byte optional transient receipt (draft now1024) can consume mandatory old traversal headroom even if initial admission fits. Need conservative remaining peak admission, or a design preserving the old required peak. New helper frontier accounting and focused ownership/fallback/IRQ/public semantics tests are incomplete. No correctness, build, performance or acceptance claim.

Previously reviewed A45250d08c6 remains the intended partial landing. This unfinished patch is evidence only.
