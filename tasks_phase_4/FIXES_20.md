# TASK_20 review fixes

## R20-1 — stale unsupported-runtime documentation

`src/1/boolLib.sml` now states that unsupported runtimes fail explicitly. This
matches `Portable.sig`, the Moscow ML and MLton lifecycle implementations, and
the runtime probe. The correction passed file-specific `git diff --check` and
targeted tab, trailing-whitespace and line-length checks. The independent
reviewer approved the corrected final diff.
