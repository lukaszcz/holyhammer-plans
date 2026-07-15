# Installing veriT, SPASS, iProver on arm64 (aarch64) Linux

Date: 2026-07-15. Machine: arm64 (aarch64) Linux. Target install pattern:
canonical immutable store under `/home/lukasz/.hol4/hammer/provers/<name>-<version>/`,
with `~/.local/bin` symlinks — the same pattern already used for
E (`e-3.2`), Vampire (`vampire-5.0.1`), and Zipperposition
(`zipperposition-2.1-2`), documented in
`.agent-files/research/prover-versions-and-binaries.md`.

Every URL below was fetched live on 2026-07-15; no URL was guessed.

---

## 1. SPASS — installed

- Source: Isabelle component server,
  `https://isabelle.in.tum.de/components/spass-3.8ds-4.tar.gz`
  (HTTP 200, 2555980 bytes).
- **sha256(spass-3.8ds-4.tar.gz) =
  `ca49b2786c7432bc778f677c936cca42983b5f07ac979241e4a8fc6495f74156`**
- Tarball contents (`tar -tzf`): platform dirs `x86_64-darwin/`,
  `x86_64-cygwin/`, `arm64-linux/`, plus `src/`, `README`, `LICENSE`
  (root) and `src/LICENCE` (British spelling, source copy). No
  `x86_64-linux/` dir in this particular component revision, but
  **`arm64-linux/SPASS` is present** — a 895 KB aarch64 binary.
- `arm64-linux/SPASS`: `file` → "ELF 64-bit LSB pie executable, ARM
  aarch64, ... dynamically linked". `ldd` → only `libm.so.6`,
  `libc.so.6`, and the standard dynamic linker — no bundled/private
  libraries, no RPATH needed.
- Install action:
  - Extracted `spass-3.8ds-4/arm64-linux/`, `README`, `LICENSE` to
    `/home/lukasz/.hol4/hammer/provers/spass-3.8ds-4/`.
  - Copied the source tarball itself to
    `/home/lukasz/.hol4/hammer/provers/spass-3.8ds-4.tar.gz` (matches
    the existing pattern of keeping the raw tarball next to the
    extracted tree, as already done for e-3.2 and zipperposition-2.1-2).
  - Symlinked `/home/lukasz/.local/bin/SPASS ->
    /home/lukasz/.hol4/hammer/provers/spass-3.8ds-4/arm64-linux/SPASS`.
    No `LD_LIBRARY_PATH` wrapper needed (plain system libs only).
  - `~/.local/bin/SPASS` did not previously exist — no conflict.
- Smoke test *[run]*: `SPASS` with no arguments prints the usage
  banner:
  ```
            /home/lukasz/.local/bin/SPASS V 3.8ds
         Usage: SPASS [options] [<input-file>]
  Possible options: Auto Stdin Interactive Flotter SOS MaxDepth ...
  ```
  confirming version **3.8ds** and a working binary. (`-h` is not a
  recognized flag for this DFG-oriented option parser — reports
  "Unrecognized option h" and continues, which is expected: SPASS
  takes DFG-style `Option=value` flags, not GNU-style `-h`.) Per the
  task brief, since SPASS's native input is DFG, no TPTP proof smoke
  test was attempted — the version/usage banner is sufficient
  confirmation of a working binary.

## 2. veriT — installed

- Source: Isabelle component server,
  `https://isabelle.in.tum.de/components/verit-2021.06.2-rmx-3.tar.gz`
  (HTTP 200, 4629861 bytes).
- **sha256(verit-2021.06.2-rmx-3.tar.gz) =
  `fcf4466d94a863722ac1a6a6b0515dbe8832a20dbd74bdf81cfc9c704c8288a5`**
- Tarball contents: platform dirs `x86_64-darwin/` (+`libgmp.10.dylib`),
  `x86_64-windows/`, **`arm64-linux/`** (+`libgmp.so.10`), plus `src/`,
  `README`, `LICENSE`. `arm64-linux/veriT` is an 899 KB binary named
  simply `veriT` (matches the invocation name in the task brief).
- `arm64-linux/veriT`: `file` → aarch64 PIE, dynamically linked.
  `ldd` → `libc.so.6`, `libm.so.6`, and
  `libgmp.so.10 => .../arm64-linux/libgmp.so.10` (resolved from the
  bundled copy sitting next to the binary). `readelf -d` confirms
  `RUNPATH: [$ORIGIN]` — the binary looks for `libgmp.so.10` in its own
  directory via `$ORIGIN`, which glibc's dynamic linker resolves from
  the canonicalized real path of the executable (via `/proc/self/exe`),
  **not** the path used to invoke it — so a plain symlink from
  `~/.local/bin` works correctly with no wrapper script needed. This
  was confirmed empirically: `veriT` runs correctly when invoked via
  the `~/.local/bin/veriT` symlink. (This mirrors how the existing
  Zipperposition install — which has the identical `$ORIGIN`/bundled-
  libgmp situation — was already done as a plain symlink, not a
  wrapper script.) Note the host system *also* has `libgmp.so.10` via
  `ldconfig`, so even a same-directory `LD_LIBRARY_PATH` failure would
  likely still resolve — but the bundled copy is what's actually used.
- Install action:
  - Extracted `verit-2021.06.2-rmx-3/arm64-linux/`, `README`, `LICENSE`
    to `/home/lukasz/.hol4/hammer/provers/verit-2021.06.2-rmx-3/`.
  - Copied the source tarball to
    `/home/lukasz/.hol4/hammer/provers/verit-2021.06.2-rmx-3.tar.gz`.
  - Symlinked `/home/lukasz/.local/bin/veriT ->
    /home/lukasz/.hol4/hammer/provers/verit-2021.06.2-rmx-3/arm64-linux/veriT`.
  - `~/.local/bin/veriT` did not previously exist — no conflict.
- Smoke test *[run]*:
  - `veriT --version` → `This is veriT, version 2021.06.2-rmx`.
  - Wrote a trivial SMT-LIB2 problem
    (`/tmp/.../scratchpad/test.smt2`):
    ```smt2
    (set-logic QF_UF)
    (declare-const p Bool)
    (declare-const q Bool)
    (assert (not (=> (and p (=> p q)) q)))
    (check-sat)
    ```
  - Ran `veriT --disable-banner test.smt2` → output ends with `unsat`
    (preceded by `success` lines from earlier implicit SMT-LIB
    directives), i.e. correctly proved the (valid) implication's
    negation unsatisfiable.

## 3. iProver — NOT installed; no official arm64 Linux binary exists

Exhaustive check performed, in the order specified by the task brief:

### 3a. Isabelle component server
Fetched the directory listing at `https://isabelle.in.tum.de/components/`
and searched for any `iprover-*` entry. **None exists.** (This matches
the prior research note that iProver was not seen on the component
server, and Isabelle's `Admin/components/main` pin list — `cvc5`, `e`,
`spass`, `vampire`, `verit`, `z3`, `zipperposition` — has no iProver
entry either; Sledgehammer does not use iProver.)

### 3b. Upstream GitLab project
The official project is `https://gitlab.com/korovin/iprover` (confirmed
via `GET /api/v4/projects?search=iProver`, which lists it as
`korovin/iprover`, alongside several unrelated forks/mirrors —
`vbgl/iprover`, `armbiant/iprover`, `inpefess/iprover`,
`korovin/iprover-smac`, none of which are more authoritative).

- **Releases**: `GET /api/v4/projects/korovin%2Firprover/releases`
  returned 404 (wrong path); the correctly-encoded
  `korovin%2Fiprover` project has **no GitLab Releases** with attached
  binary assets.
- **Tags**: `https://gitlab.com/korovin/iprover/-/tags` lists 4 tags —
  `v0.99`, `commit-2ca9b4cd`, `v3.9.2`, `v3.8.1` — none of which carry
  release notes or binary assets (source-only tags).
- **README-advertised CI artifact downloads**: the project README
  (`https://gitlab.com/korovin/iprover/-/raw/master/README.md`)
  explicitly links two GitLab CI job-artifact downloads as the
  recommended install path:
  - Linux: `https://gitlab.com/korovin/iprover/-/jobs/artifacts/master/download?job=build`
  - macOS: `https://gitlab.com/korovin/iprover/-/jobs/artifacts/master/download?job=build-macos`

  Both were fetched and inspected:

  | artifact | sha256 (2026-07-15) | `iproveropt` binary arch |
  |---|---|---|
  | Linux build (`iprover-build-linux.zip`, 29593373 bytes) | `acb36abef1a84f44a8d7f4bf4c565ce82895523347f39c7f6beb1c4bd3383763` | **x86-64**, statically linked ELF (`file`: "ELF 64-bit LSB executable, x86-64, ... statically linked") |
  | macOS build (`iprover-macos.zip`, 16022947 bytes) | `64cb7f3f41bd65563264035a04f9b3b3e05081a828d53857a6f32a0da903b89f` | **arm64** Mach-O (Apple Silicon) |

  So the project's CI *does* build an Apple-Silicon (arm64 macOS)
  binary, but its "Linux build" job targets x86_64 only — there is no
  Linux/arm64 (aarch64) job or artifact anywhere in this project.
  These are also **mutable, unversioned** artifacts of whatever
  `master` happens to be (dated 2026-07-07 at fetch time), not
  reproducible release assets — a further reason not to treat them as
  an installable "release" even for x86_64.

### 3c. Package managers / other official channels
- **opam**: `https://opam.ocaml.org/packages/iprover/` → HTTP 404, no
  `iprover` opam package exists.
- **GitHub**: no official `korovin/iprover` (or similar) mirror exists;
  a GitHub repository search for "iprover" returns only unrelated
  third-party/fork repos (`edechter/iprover`, `gburel/iProverModulo`,
  etc.), none of which are the upstream project or carry Releases with
  binaries.
- **Docker Hub**: no official image; the only hit for "iprover" is a
  third-party, non-automated `inpefess/iprover-builder` image (not an
  official upstream artifact, and not verified for architecture) — not
  used.

### Conclusion for iProver
**No prebuilt arm64 Linux binary exists through any official channel**
(Isabelle components, GitLab releases/tags, GitLab CI artifacts, opam,
or an official GitHub mirror). The only official Linux artifact
(`korovin/iprover`'s CI `build` job) is x86_64-only and statically
linked; the only official arm64 artifact is for macOS, not Linux.
Per the task brief, **iProver was intentionally not built from
source** and is **not installed**. `~/.local/bin` has no `iprover`/
`iproveropt` entry (none existed before this task, either).

If iProver support becomes a hard requirement later, the only
currently-viable paths are (a) build from source on this arm64 Linux
machine following the project's documented opam/`./configure`/`make`
build (requires OCaml, `zarith`, `ocamlgraph`, `yojson`, and
optionally Z3), or (b) run the x86_64 static binary from the CI
artifact under emulation (`qemu-user`/`binfmt_misc`) — neither was
attempted here since the brief explicitly excludes building from
source.

---

## 4. Final state

`/home/lukasz/.hol4/hammer/provers/`:
```
spass-3.8ds-4/            (README, LICENSE, arm64-linux/SPASS)
spass-3.8ds-4.tar.gz
verit-2021.06.2-rmx-3/    (README, LICENSE, arm64-linux/{veriT,libgmp.so.10})
verit-2021.06.2-rmx-3.tar.gz
```
(alongside the pre-existing `e-3.2/`, `vampire-5.0.1/`,
`zipperposition-2.1-2/` trees from prior work).

`~/.local/bin` additions (both newly created, no pre-existing name
conflicts):
```
SPASS -> /home/lukasz/.hol4/hammer/provers/spass-3.8ds-4/arm64-linux/SPASS
veriT -> /home/lukasz/.hol4/hammer/provers/verit-2021.06.2-rmx-3/arm64-linux/veriT
```
No `iprover`/`iproveropt` symlink was created.

## 5. Unverified / not installed — summary

- **iProver**: not installed. No official arm64 Linux binary exists
  anywhere (Isabelle components, GitLab releases, GitLab CI artifacts,
  opam, GitHub). See §3 for full detail and every URL checked.
