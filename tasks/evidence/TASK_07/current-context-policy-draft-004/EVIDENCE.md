# Current-context policy draft evidence

The draft prospectively changes the adopted cross-revision comparison rule.
It is not adopted or qualification evidence. The user authorized weakening
unavailable historical-material requirements; develop remains available in
its own context, while the demonstrated binding is absent in candidate. Failed
`composite-direct-owner-candidate-002/output.log` retains the real candidate
failure: its full natural/direct checks passed, but cross-reference replay
raised `DB.fetch` for `list$list_bnd`; that failed run was not a clean overall
consumer acceptance. The retained develop `reference-rows.tsv` includes
`listTheory.list_bnd` at row 1003. A separate reviewed population difference
analysis reported 745 develop-only and 110 candidate-only names; the report
must be retained and checked before any detailed attribution claim.

The following source identities were checked read-only:

- Develop `task03-provider-build-001/src/list/src/listScript.sml`: SHA256
  `737cad11d350bed7a2532b40c7e81cbeb05db21dffe37a569514675f1ee351e0`.
- Develop generated `.hol/objs/listTheory.sml` in that directory: SHA256
  `7cc657038402b20dbbbbb58a3eeef2ff7fb731b15140fe660178d764d5ac9604`.
- Candidate `task05-integration-002/src/list/src/listScript.sml`: SHA256
  `4fe0f019dcf9c73fcfa733412baac440eb0bad9859cdb3d78b98d9b8ec016e27`.
- Candidate generated `.hol/objs/listTheory.sml` in that directory: SHA256
  `f5f7c8c2fe6f91a51006d63d1a7c4e8d2b9aa33598d6f034fbd9f522ad25b00d`.

Develop script line 67 uses the newer datatype declaration with map/set/rel;
its generated theory registers `list_bnd` at line 106. Candidate script line
66 uses `Hol_datatype`, and its generated theory has no `list_bnd` match.
This establishes a source-backed reason for this particular unavailable
cross-revision name, not a classification of every difference.
