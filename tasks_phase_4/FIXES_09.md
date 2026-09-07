# TASK_09 review fixes

All findings in `REVIEW_09.md`, plus the parent-discovered lock-path issue,
are resolved and approved by Astra. Landed in main commit `460b66e9d`.

- **R1:** `selftest.exe` now has `base-process.exe` as an explicit
  prerequisite while retaining `selftest.uo` as `$<`. Removing only the
  helper and running `../../bin/Holmake selftest.exe` rebuilt it successfully.
- **R2:** `generate` validates every requested sealed revision before it
  captures shared rows or constructs the one dependency index. Open and
  missing requests become individual `Failed` statuses; a mixed request test
  proves a sealed artifact is still published when an open theory contains a
  fresh saved binding.
- **R3:** artifact installation uses metadata lookup and treats only ENOENT
  as absence. A mode-zero artifact test proves reading really fails and that
  generation reports failure without changing its inode or bytes.
- **R4:** decoding requires exactly one fact, document, source proof, and
  witness per base row, with no observations. It ties their identities and
  variants together; ties compatibility scope, extractor, mode, and witness
  to the row; checks source metadata and raw dependency order; and confines
  resolved dependency scopes and every raw dependency owner to the declared
  closure. Recomputed-digest
  tests reject mode-only, witness-only, missing-fact, and valid-generic but
  mismatched parent-record rows.
- **R5:** each complete artifact is written, fsynced, decoded, and validated
  in its destination directory before locking. A synchronized process-local
  counter supplements the PID in temporary names. Under the stable lock the
  writer rereads the manifest, checks exact destination bytes, installs or
  discards the prepared file, and merges the manifest. Every normal and
  exceptional path removes an unused temporary. Tests retain two outstanding
  same-target temporaries and exercise real concurrent writers.
- **R6:** the compiled parent/child fixture now contains a definition, axiom,
  nonempty ordered dependencies, and a binder-clash theorem. The test installs
  genuine same-ID aliases with `DB.bindl`, compares parent and child rows with
  current uncached feature/dependency APIs, and checks classes, definitions,
  ordinals, canonical alias sets, and exact raw/human order. It dynamically
  replaces the resolver's first alias with a stale `INST_TYPE` theorem while
  a distinct later same-ID alias remains fresh, proving no fallback. Missing
  artifact and missing manifest cases both return `Generated`.
- **P7:** advisory locking canonicalizes the existing parent directory and
  appends the not-yet-created lock leaf. Fresh processes use direct and
  symlink/`..` spellings of one initially absent output root and retain all
  immutable variants and manifest entries.

`mlThmData.thmid_of_depid` is newly exposed in its existing signature so the
fixture can compare the production dependency result with the ordinary live,
uncached first-representative resolver. Its implementation is unchanged.
