# TASK_10 — `tools/download-provers`

## Context

This task is part of Phase 0 of the HolyHammer–Sledgehammer parity
project (parent plan: `.agent-files/PLAN_sledgehammer_parity.md`).
The project's ultimate goals are (1) feature parity with Isabelle's
Sledgehammer and (2) a measured performance gate on a standing
whole-stdlib evaluation harness.  Sledgehammer ships with provers;
HOL4 will not bundle binaries, so a pinned, checksummed installer
script is the story for getting a working prover portfolio (owner
decisions D1, P0-6: upstream-first binaries, SHA-256 pinned).

Any work done here must be a step toward these goals, but the
ultimate plan goals are **not** acceptance criteria for this task —
only the criteria below are.

## Objective

New POSIX-sh script `tools/download-provers` implementing plan
§3.6 (`PLAN_phase_0.md`), plus related gitignore updates.

## Steps

1. Read `PLAN_phase_0.md` §2 (pin table) and §3.6 in full;
   `.agent-files/research/prover-versions-and-binaries.md` has the
   full per-platform checksum table (the plan's §2 table
   abbreviates Vampire's).
2. Embedded pin table, one line per prover×platform: name, version,
   url, sha256, archive type, member path of the binary dir.
   E 3.2.5-ho and Zipperposition 2.1-2 each have ONE
   platform-independent Isabelle-component tarball (per-platform
   dirs inside); Vampire 5.0.1 has four per-platform GitHub-release
   zips.
3. Platform detect via `uname -s`/`uname -m` →
   `{x86_64,arm64}-{linux,darwin}`; unsupported → clear error.
4. Fetch with `curl -fL` to a temp dir; verify `sha256sum`
   (fallback `shasum -a 256`) **before any extraction**; extract;
   install to `<dest>/<name>-<version>/…` preserving the archive's
   platform layout (exactly what `hhConfig` discovery reads).
5. Zipperposition: if `libgmp.so.10` is not resolvable on the
   system, emit a two-line wrapper script prepending the bundled
   platform dir to `LD_LIBRARY_PATH`.
6. macOS: after checksum verification run
   `xattr -d com.apple.quarantine` on installed binaries (ignore
   errors / absent xattr); Darwin run-failure message must name
   Gatekeeper and the manual approval path.  Untested until macOS
   hardware exists — acceptable, recorded caveat.
7. Dest resolution: `--dest DIR` > `$HOL4_HAMMER_DIR/provers` >
   `$HOLDIR/src/holyhammer/provers` if writable else
   `$HOME/.hol4/hammer/provers`.  Options: `--list`, `--only
   <prover>`, `--force`; idempotent (existing verified install →
   skip).
8. Gitignore: ensure installed prover trees under
   `src/holyhammer/provers/` are ignored (coordinate with
   TASK_09's `provers/.gitignore` rewrite; whoever lands first
   adds it).
9. Verify locally: `--list`; a real install to a temp `--dest` on
   this machine (arm64 Linux; network available) for all three
   provers; idempotency on second invocation; corrupted-checksum
   path (flip a byte in the table temporarily during manual
   testing only).
10. `shellcheck` clean; < 80 columns; `sh` not bash; no tabs, no
    trailing whitespace.

## Acceptance criteria

- Fresh install of e, vampire, zipperposition to a temp `--dest`
  succeeds on this machine and each installed binary runs
  (`--version` or equivalent).
- Checksum mismatch aborts before extraction with a clear message.
- Second run is a no-op (idempotent); `--force` reinstalls;
  `--only`/`--list`/`--dest` behave as specified.
- `shellcheck` reports nothing; style rules met.
- No selftest touches the network (the script is exercised by the
  CI smoke job of TASK_12 and by hand).

## Dependencies

None (parallel to everything; TASK_12 consumes it).

## Non-goals

- No cvc5/veriT/SPASS/iProver rows (optional provers, later
  phases).
- No CI workflow (TASK_12).
