# Prover versions, prebuilt binaries, and invocation drift — verified research

Date of research: **2026-07-15**.  Every claim below was verified by fetching
the cited URL (or by downloading and running the cited artifact) on that date.
Empirical claims marked *[run]* were verified by executing the actual binary
on this machine (arm64 Linux) against a small TPTP problem.

---

## 1. Current stable releases

### E theorem prover
- **Current announced stable: E 3.2.5 "Puttabong Moondrop", released 2025-02-10.**
  Source: the official download page lists "E 3.2.5 (2025-02-10)" as the newest
  version — https://wwwlehre.dhbw-stuttgart.de/~sschulz/E/Download.html
  The homepage still announces the 3.2 series ("E 3.2 *Puttabong Moondrop* is
  now available") — https://wwwlehre.dhbw-stuttgart.de/~sschulz/E/E.html
- Release tarball URL: `http://wwwlehre.dhbw-stuttgart.de/~sschulz/WORK/E_DOWNLOAD/V_3.2/E.tgz`
  — **note this URL is per-minor-version, not per-patch**: it currently serves
  3.2.5 and is overwritten on patch releases.  Observed
  `sha256(E.tgz) = 074c8e5fc3062476341ce790fd15ad8004d322d6b6627844bd2768a8830bd4ae`
  (2026-07-15; tarball root directory is `E/`).
- GitHub (https://github.com/eprover/eprover) publishes **no releases at all**
  ("There aren't any releases here" — /releases page).  Tags exist:
  `E-3.2.5` (commit dated 2025-02-10), and newer tags `E-3.3.3`, `E-3.3.5`,
  `E-3.3.6`, `E-3.5.1` — but the latter are all committed **2026-07-13** with
  messages like "Hacked in new strat for CASC" (`E-3.5.1`), i.e. CASC-2026
  competition snapshots, not announced releases (GitHub API,
  `/repos/eprover/eprover/tags`, `/commits/E-3.5.1`, `/commits/E-3.3.6`).
  A pinned alternative source URL is the tag archive
  `https://github.com/eprover/eprover/archive/refs/tags/E-3.2.5.tar.gz`
  (observed sha256 `de98e5d972318c08cf8ff5f14f8a0a911715200de828637926c56813f9d562a8`,
  but see the GitHub-archive caveat in §2).
- **Higher-order build**: E ≥ 3.0 supports monomorphic HOL in the *same
  codebase*, but it is **not unified into the default binary**.  README.md at
  tag E-3.2.5: "E 3.2 supports (monomorphic) higher-order logic. To build a
  binary that supports higher-order reasoning, use ... `./configure
  --enable-ho && make rebuild` ... `eprover-ho -h`" —
  https://raw.githubusercontent.com/eprover/eprover/E-3.2.5/README.md
  So the HO-enabled build is a separate configure producing a binary named
  `eprover-ho`.  (Isabelle's component builds with `--enable-ho` and installs
  the result under the name `eprover`; it self-reports `E 3.2.5-ho` *[run]*.)
  Sledgehammer's exec list is `["eprover-ho", "eprover"]` (see §4).

### Vampire
- **Current stable: Vampire 5.0.1, released 2026-01-18** —
  https://github.com/vprover/vampire/releases/tag/v5.0.1
  (GitHub API `published_at: 2026-01-18T16:23:55Z`).
  Previous: 5.0.0 (2025-09-27), 4.9 (tag `v4.9casc2024`, 2024-07-12).

### Zipperposition
- **Current (and last) release: 2.1, released 2021-09-09** —
  https://github.com/sneeuwballen/zipperposition/releases/tag/2.1
  (GitHub API `published_at: 2021-09-09T11:36:06Z`).  No release since;
  the repo is not dead (latest master commit 2026-05-28,
  "Add corollary, interpretation, logic to role_of_string (#109…)" — GitHub
  API `/commits?per_page=1`), but 2.1 has been "current" for ~5 years.

### For reference (pins owned by the HolSmt sub-project)
- **cvc5 1.3.4, released 2026-05-07** —
  https://github.com/cvc5/cvc5/releases/tag/cvc5-1.3.4 (GitHub API
  `/releases/latest`, `published_at: 2026-05-07T15:28:37Z`).
- **Z3 4.16.0, released 2026-02-19** —
  https://github.com/Z3Prover/z3/releases/tag/z3-4.16.0 (GitHub API
  `/releases/latest`, `published_at: 2026-02-19T04:36:56Z`).

---

## 2. Prebuilt binary availability per prover

### E — **no upstream prebuilt binaries**
- GitHub releases page is empty (verified 2026-07-15).
- Download page: "E is available as a source distribution" and "Some people
  are kind enough to provide compiled or prepackaged versions of E" (i.e.
  third-party only: Homebrew, distro packages) —
  https://wwwlehre.dhbw-stuttgart.de/~sschulz/E/Download.html
- Prebuilt E binaries for all four HOL4 target platforms exist **only** via
  the Isabelle component server (§3), where the `e-3.2` component ships an
  HO-enabled 3.2.5 build.

### Vampire — **yes, full platform coverage, checksummable**
v5.0.1 release assets (GitHub API; immutable release-asset URLs):

| asset | sha256 (verified 2026-07-15) |
|---|---|
| `vampire-Linux-X64.zip` | `6ff2f42ea7fb9753ee104efc3e623d5e39443190f7c82a63e1e1517bf9d2cde3` |
| `vampire-Linux-ARM64.zip` | `2fc419d3ac1eb075b4ceb6ce770242247507afd8c64f897799e479643f4b2c6b` |
| `vampire-macOS-X64.zip` | `e252f1bf8c41f17f620a0009f8952809fc473a1250cad010fc1a8c43ae9af1a9` |
| `vampire-macOS-ARM64.zip` | `8c92e649fe7bc622a70000afbdf5a5c51007b384e2d8b8235c95474cc7a68f35` |

plus `vampire-Windows-{X64,ARM64}.zip` and source tarballs `vampire.tar.gz` /
`vampire-z3.tar.gz`.  URL pattern:
`https://github.com/vprover/vampire/releases/download/v5.0.1/vampire-<OS>-<ARCH>.zip`.
Each zip contains a single `vampire` executable *[run: Linux-ARM64 zip
contains one aarch64 ELF PIE, dynamically linked against glibc, runs fine;
`--version` → "Vampire 5.0.1 (Release build, commit 1b13eaf on 2026-01-18
...) ... Linked to Z3 4.14.0.0"]*.  From the v5.0.0 release notes (the
release that introduced these binaries): "We offer pre-built binaries
(including Z3) for common platforms ... are static for Linux systems,
dynamically link to the C++ runtime on Mac, dynamically link to the C++
runtime and to Cygwin on Windows" —
https://github.com/vprover/vampire/releases/tag/v5.0.0
(Note: the 5.0.1 Linux ARM64 binary is a dynamically-linked PIE per `file`,
not fully static; it ran on stock Ubuntu glibc.)

### Zipperposition — **partial upstream binaries; Isabelle component is the only full-coverage channel**
- GitHub 2.1 release assets:
  `zipperposition-bin-ubuntu-latest-4.12.x.exe.zip` (verified: x86-64 Linux
  ELF), `zipperposition-bin-macos-big-sur.exe.zip` (Big Sur era ⇒ x86_64;
  arch not independently verified), `zipperposition-bin-windows-latest-4.12.x.exe.zip`.
  **No arm64 binaries of any kind upstream.**  (GitHub API asset list;
  ubuntu zip downloaded and inspected with `file`.)
- opam has `zipperposition` 2.0 and 2.1 (source builds, license
  BSD-2-Clause) — https://opam.ocaml.org/packages/zipperposition/
- The Isabelle component `zipperposition-2.1-2.tar.gz` covers
  x86_64-linux, arm64-linux, x86_64-darwin, arm64-darwin, x86_64-cygwin
  (verified by listing the tarball, §3), each dir containing `zipperposition`
  plus a bundled `libgmp` (`libgmp.so.10` / `libgmp.10.dylib`).
  *[run: arm64-linux binary works with `LD_LIBRARY_PATH` pointing at its dir;
  `--version` → "zipperposition 2.1"]*.

### Checksummability
- GitHub **release assets** are immutable files at stable URLs — safe to pin
  by sha256 (Vampire, cvc5, Z3, Zipperposition-2.1 assets).
- GitHub `/archive/refs/tags/...` tarballs are generated on the fly and their
  byte-stability has historically changed (Jan 2023 gzip incident); pin them
  only with a fallback plan.  (Caveat noted, not re-verified from a fetched
  page.)
- Isabelle component tarballs: versioned immutable filenames (see §3),
  sha256s recorded below.

---

## 3. Isabelle component server

### Existence and mechanism
- https://isabelle.in.tum.de/components/ exists: a plain HTTP directory
  listing (an HTML table of `name-version.tar.gz` + size, nothing else — no
  license text, no usage restrictions stated on the page).  Fetched
  2026-07-15.
- Isabelle's own default component repository (both current master and
  Isabelle2025 `etc/settings`) is
  `ISABELLE_COMPONENT_REPOSITORY="https://isabelle.sketis.net/components"` —
  https://raw.githubusercontent.com/isabelle-prover/mirror-isabelle/master/etc/settings ,
  https://isabelle.in.tum.de/repos/isabelle/raw-file/Isabelle2025/etc/settings
  Both hosts serve the same files (HEAD 200 on
  `https://isabelle.sketis.net/components/e-3.2.tar.gz`; the tum.de copy's
  sha1 matches Isabelle's own manifest, below).  `isabelle components -a`
  downloads from this repository, so scripted fetching is exactly the
  intended use.

### Prover components currently hosted (from the directory listing)
- `e-`: 1.5, 1.6(-1,-2), 1.8, 2.0(-1..-5), 2.5(-1), 2.6(-1), 3.0.03(-1),
  3.1(-1), **3.2**
- `vampire-`: 1.0, 4.2.2, 4.5.1(-1), 4.6, 4.8(-1,**-2**)
- `zipperposition-`: 2.0(-1), 2.1(-1,**-2**)
- `cvc5-`: 1.0.2, 1.1.1, 1.2.0(**-1**) (also legacy cvc3/cvc4)
- `z3-`: 3.2(-1), 4.0, 4.3.0, 4.3.2pre(-1), 4.4.0pre(-1..-6), 4.4.0_4.4.1,
  4.4.1, 4.8.3
- `spass-`: 3.8ds(-1..-5)
- `verit-`: 2016post … 2021.06.2-rmx-3

Old versions are never deleted (files back to e-1.5/z3-3.2 still present),
and revisions of a component get a `-N` suffix rather than overwriting —
i.e. **URLs are stable and versioned**.  Isabelle records the sha1 of every
component in
https://raw.githubusercontent.com/isabelle-prover/mirror-isabelle/master/Admin/components/components.shasum ;
the three tarballs downloaded for this report match it exactly:

| component tarball | sha1 (Isabelle manifest = observed) | sha256 (observed 2026-07-15) |
|---|---|---|
| `e-3.2.tar.gz` | `e3d287ba174f63602195a8f1ce075bd21bbdf39b` | `adc35617f10c74ab8d3d13aacac57a68b9ce2c61b6da9ced5e2e370469b77305` |
| `vampire-4.8-2.tar.gz` | `6ff19d58695f33007537ccad05e03726c61df842` | `ff311ffda48a746bbc1a2171103b2ee47e19df13afa88f0458ceec77a63aac6c` |
| `zipperposition-2.1-2.tar.gz` | `a455b3d8af50d74507e51e2bce1f07cf8f56e0f4` | `98adec94cf87507b6762eca7d9618fcee7d94496c09368c146001c59174874b8` |

### Tarball structure (verified by `tar -tzf` on the three tarballs above)
`<name>-<ver>[-<rev>]/` containing platform subdirectories
**`x86_64-linux/`, `arm64-linux/`, `x86_64-darwin/`, `arm64-darwin/`,
`x86_64-cygwin/`** (all five present in e-3.2, vampire-4.8-2, and
zipperposition-2.1-2), plus `etc/settings`, `README`, `LICENSE`/`LICENCE`,
and sometimes `src/`.  Windows is cygwin-x86_64 (`.exe`), there is no
`x86-windows` dir in these components.  Example `etc/settings` (e-3.2):
`E_HOME="$COMPONENT/${ISABELLE_APPLE_PLATFORM64:-$ISABELLE_PLATFORM64}"`,
`E_VERSION="3.2"`.
The e-3.2 README states it was built from
`.../E_DOWNLOAD/V_3.2/E.tgz` with `./configure --enable-ho && make`
(06-Apr-2025, Makarius); the shipped `x86_64-linux/eprover` self-reports
**`E 3.2.5-ho Puttabong Moondrop`** *[run: arm64-linux copy]*.  The
vampire-4.8-2 binary self-reports **`Vampire 4.8 HO - Sledgehammer schedules
(2023-10-19)`** *[run]* — i.e. it is the special HO+`snake_slh` build from
tag `v4.8HO4Sledgahammer`, not stock 4.8.

### Isabelle2025 pins (Admin/components/main)
The GitHub mirror has **no `Isabelle2025` tag** (checked
`git ls-remote --tags https://github.com/isabelle-prover/mirror-isabelle`:
newest release tags are from the 1990s/2021 era); fetched from official hgweb
instead — https://isabelle.in.tum.de/repos/isabelle/raw-file/Isabelle2025/Admin/components/main :
`cvc5-1.2.0-1`, `e-3.1-1`, `spass-3.8ds-2`, `vampire-4.8`,
`verit-2021.06.2-rmx-1`, `z3-4.4.0pre-4`, `zipperposition-2.1-1`.
Current master (2026-07) —
https://raw.githubusercontent.com/isabelle-prover/mirror-isabelle/master/Admin/components/main :
`cvc5-1.2.0-1`, `e-3.2`, `spass-3.8ds-4`, `vampire-4.8-2`,
`verit-2021.06.2-rmx-3`, `z3-4.4.0pre-5`, `zipperposition-2.1-2`.

---

## 4. Invocation/output drift vs HOL4's pinned ancients (E 2.0, Vampire 4.2.2, Z3 4.0)

### What Sledgehammer passes today
From `src/HOL/Tools/Sledgehammer/sledgehammer_atp_systems.ML` at commit
`f7e02b7e1f311d9c41ee075d22ff788b3e0de6db`
(https://raw.githubusercontent.com/isabelle-prover/mirror-isabelle/f7e02b7e1f311d9c41ee075d22ff788b3e0de6db/src/HOL/Tools/Sledgehammer/sledgehammer_atp_systems.ML):

- **E** (exec `(["E_HOME"], ["eprover-ho", "eprover"])`):
  ```
  --tstp-in --tstp-out --silent <extra> --cpu-limit=<2*t> --proof-object=1 <file>
  ```
  where `<extra>` is normally `--auto-schedule`, and in abduction mode
  `--auto --print-saturated=ieIE --print-sat-info --soft-cpu-limit=<...>`
  instead (lines 184–208).  Proof delimiters include
  `# SZS output start CNFRefutation` / `# SZS output end CNFRefutation`.
- **Vampire** (exec `["vampire"]`):
  ```
  --input_syntax tptp --proof tptp --output_axiom_names on
  --mode portfolio --schedule snake_slh          (non-Windows only)
  [--proof_extra free --forced_options avatar=off:...   (full_proofs)]
  -t <t> --input_file <file>
  ```
  (lines 387–406).
- **Zipperposition** (exec `["zipperposition"]`):
  ```
  --input tptp --output tptp --timeout <t> <slice-specific extra options> <file>
  ```
  where extras are long HO tuning strings, e.g. `--mode=ho-pragmatic
  --tptp-def-as-rewrite --rewrite-before-cnf=true ...
  --try-e="$E_HOME/eprover" --e-timeout=2 --e-auto=true ...` (lines 460–485);
  known failure `SZS status ResourceOut` treated as timeout.

### E 3.2.5 vs E 2.0
All the flags HOL4 uses are still valid.  From
https://raw.githubusercontent.com/eprover/eprover/E-3.2.5/PROVER/e_options.h :
- `-s` / `--silent` (= `--output-level=0`), line 275
- `-p` / `--proof-object` — now takes an **optional level 0–3** (1 = compact
  proof object with inference rules and dependencies), line 292
- `--cpu-limit[=s]` and `--soft-cpu-limit[=s]`, lines 483/494
- `--tstp-in`, `--tstp-out`, `--tstp-format` ("Equivalent to --tstp-in and
  --tstp-out"), lines 648–662
- `--auto` and `--auto-schedule` — `--auto-schedule` now takes an **optional
  number-of-cores argument** (default 1; `Auto` = all cores), lines 682–697.
  NEWS for 3.2.5: "Disabled -xAuto and cut out most of the relics of the old
  auto-mode stuff" — old-style `-x`/`-H` auto relics are gone, but
  `--auto`/`--auto-schedule` are the supported path
  (https://raw.githubusercontent.com/eprover/eprover/E-3.2.5/DOC/NEWS).
- SZS + provenance: `BASICS/clb_defines.h` defines
  `TSTPOUT(file,msg) fprintf(file, "# SZS status %s\n", msg)`, and
  `CLAUSES/ccl_clauseinfo.h` prints TSTP sources via
  `ClauseSourceInfoPrintTSTP` → `file('<source>', <name>)`.
- *[run]* `eprover(-ho) 3.2.5 --auto-schedule --tstp-in --tstp-out -s
  --cpu-limit=10 --proof-object=1 test.p` outputs:
  `# SZS status Theorem`, `# SZS output start CNFRefutation`,
  axioms as `fof(ax1, axiom, ..., file('test.p', ax1)).`, unused axioms
  omitted.  **Caveat:** with `--auto-schedule` the scheduler prints extra
  `#`-comment chatter (`# Starting <strat> ...`) even under `-s`; proof
  parsers must skip `#` lines.

### Vampire 5.0.1 vs 4.2.2
From `Shell/Options.cpp` at v5.0.1
(https://raw.githubusercontent.com/vprover/vampire/v5.0.1/Shell/Options.cpp):
- `--proof` / `-p` with values `{off,on,proofcheck,tptp,property,smt2_proofcheck,smtcheck}` (line 322) — `--proof tptp` still valid.
- `--output_axiom_names` still exists, default off (line 636).
- `-t` / `--time_limit` reads **seconds** by default (line 396).
- `--input_file` exists (line 420).
- `--mode portfolio` + `--schedule` with values
  `{casc, casc_2024, casc_2025, casc_sat, casc_sat_2024, casc_sat_2025,
  file, induction, ..., snake_tptp_uns, snake_tptp_sat, ...}` (lines 171–192).
- **Drift: `snake_slh` does not exist in 4.9/5.0/5.0.1** — it exists only in
  the Isabelle-special tag `v4.8HO4Sledgahammer` (verified by grepping
  Options.cpp at tags v4.8HO4Sledgahammer, v4.9casc2024, v5.0.0).
  *[run]* `vampire501 --schedule snake_slh` → `User error: snake_slh is an
  invalid value for schedule`.
- The v5.0.0 release notes declare the **supported stable interface**:
  "The only supported interface is the default mode and the portfolio mode,
  `--mode portfolio`.  Supported portfolio schedules are `casc` and
  `casc_sat` ... TPTP and SMT-LIB input via `--input_syntax` ... output flags
  `-p tptp` ... `-t <seconds>`" —
  https://github.com/vprover/vampire/releases/tag/v5.0.0
- *[run]* `vampire501 --mode portfolio --schedule casc --proof tptp
  --output_axiom_names on -t 10 --input_file test.p` outputs
  `% SZS status Theorem for test`, `% SZS output start Proof for test`, and
  TSTP steps with `file('test.p',ax1)` provenance.  (It also prints
  `% Solution written to "/tmp/vampire-proof-..."` in portfolio mode, but the
  proof is printed to stdout as well.)
- *[run]* Vampire 5.0.1 accepts THF higher-order input in default mode
  (proved a trivial `thf` conjecture); release binaries are Z3-linked
  ("Linked to Z3 4.14.0.0").

### Zipperposition 2.1 (HOL4 currently doesn't ship it)
From the 2.1 source (https://github.com/sneeuwballen/zipperposition/archive/refs/tags/2.1.tar.gz):
- `--input {zf,tptp}` / `-i`; `--output {zf,tptp,default,none}` / `-o`
  (`src/core/Options.ml` lines 86–89); `--timeout <float-seconds>` / `-t`
  (`src/prover/params.ml` lines 99–100).
- SZS lines: `% SZS status <Status> for '<file>'` incl. `ResourceOut`,
  `InternalError`, `GaveUp` (`src/prover_phases/phases_impl.ml` lines 36,
  451–476); proof wrapped in `SZS output start Refutation` / `SZS output end
  Refutation` (lines 477–479).
- TSTP proof sources printed as `file('<file>', '<name>')` when known
  (`src/core/Proof.ml` lines 165–166).
- *[run]* `zipperposition --input tptp --output tptp --timeout 10 test.p` →
  `% SZS status Theorem for 'test.p'`, refutation in `thf(...)` form where
  input axioms keep their original names (`thf(ax1, axiom, ...)`), unused
  axioms omitted — used-axiom extraction = collect named `axiom` statements
  in the refutation.

---

## 5. License constraints

- **E: GPL-2** (with parts under LGPL-2.1).  `COPYING` at tag E-3.2.5
  contains the GNU GPL "Version 2, June 1991" (and LGPL 2.1 text further
  down), with a header noting other-license copies may exist —
  https://raw.githubusercontent.com/eprover/eprover/E-3.2.5/COPYING ;
  the download page says "GNU General Public License (currently 2.0)" —
  https://wwwlehre.dhbw-stuttgart.de/~sschulz/E/Download.html
  Implication: *fetching* E (source or the Isabelle-built binary) at install
  time imposes nothing on HOL4; *redistributing* E binaries would require
  offering corresponding source per GPL-2.  A download-on-demand
  `tools/download-provers` avoids redistribution entirely.
- **Vampire: modified BSD 3-Clause** (since the 2020 relicensing).
  `LICENCE` at v5.0.1: "Vampire licence - BSD 3-Clause ... Copyright © 2020
  ... This Vampire licence supersedes all previous licences covering usage of
  Vampire." — https://raw.githubusercontent.com/vprover/vampire/v5.0.1/LICENCE
  Binary redistribution permitted with copyright/notice reproduction.  (The
  bundled Z3 is noted in the LICENCE as more permissively licensed.)
- **Zipperposition: BSD-2-Clause.**  `LICENSE` at tag 2.1 contains exactly
  the two BSD clauses —
  https://raw.githubusercontent.com/sneeuwballen/zipperposition/2.1/LICENSE ;
  opam metadata also says "BSD-2-Clause" —
  https://opam.ocaml.org/packages/zipperposition/
- **Isabelle component server**: the directory listing carries no stated
  license or usage restriction; each component tarball embeds the upstream
  LICENSE/LICENCE plus a README documenting exactly how the binaries were
  built (observed in e-3.2, vampire-4.8-2, zipperposition-2.1-2).  It is the
  plain public HTTP directory that `isabelle components -a` itself downloads
  from (`ISABELLE_COMPONENT_REPOSITORY` in etc/settings), so fetching from it
  is the intended, normal mode of use.  Redistribution obligations are those
  of the contained provers (for `e-*`, GPL-2 applies to the binaries within).

---

## Unverified / could not confirm

- **Whether E 3.3.x/3.5.1 will become announced releases** — the tags exist
  (committed 2026-07-13) but neither the E homepage nor the download page
  mentions anything newer than 3.2.5.  Also could not confirm the exact
  content difference between the `E.tgz` currently served and tag `E-3.2.5`
  (did not build/diff them; the Isabelle component built from that URL
  self-reports 3.2.5).
- **Architecture of Zipperposition's macOS GitHub binary** ("big-sur" zip):
  presumed x86_64 from the name/date; not downloaded and inspected.
- **Vampire 5.0.1 release-notes body**: GitHub API returned an empty body for
  v5.0.1, so binary-property statements ("static for Linux", "including Z3")
  are quoted from the v5.0.0 notes; empirically the 5.0.1 Linux-ARM64 binary
  is a *dynamically linked* PIE (runs on stock glibc), so "static for Linux"
  should not be relied on literally.
- **Long-term byte-stability of GitHub `/archive/` tag tarballs** (relevant
  only to the E source pin): known historical caveat, not re-verified from a
  fetched authoritative statement.  GitHub *release assets* (Vampire, cvc5,
  Z3) are uploaded files and stable.
- **Formal mirror guarantee between isabelle.sketis.net and
  isabelle.in.tum.de**: both serve the component files today and the tum.de
  copies match Isabelle's sha1 manifest, but no page was found stating a
  mirroring policy.
- **Extent of Vampire 5.x higher-order completeness**: 5.0.1 parses and
  proves a trivial THF problem, but how much of the 4.8-HO Sledgehammer
  build's HO strength is in mainline 5.x was not determined.
- **SPASS**: only the Isabelle component (`spass-3.8ds-4`, an
  Isabelle-specific "3.8ds" fork) was catalogued; upstream SPASS was not
  researched (out of scope).
