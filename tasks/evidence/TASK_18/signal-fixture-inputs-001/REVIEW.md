# Independent fixture review

PASS; no unresolved finding. Reviewed commit `6b1daca5da57fcc8854fb2ad9b46ede3316d7edd` against selective seam `397e94ec14395719b4f38e1dcc4c6890426d8fba`, following repository and HolyHammer AGENTS guidance. Only two fixture files change; no product implementation or expected assertion changes.

The synthetic HOLDIR now exposes the current HolyHammer source directory through one symlink. The four runners read/copy those inputs into their owned temporary stages before invoking the fake Holmake; they do not write through that source seam. This supports current/future declared source inputs without maintaining a stale individual-file list. The fake compiler and every signal assertion are byte-identical: wait for child readiness, require parent termination status143, wait for foreground-child completion, and require the retained stage directory. Removing the fixture root removes the source symlink, not its target.

The checked-identity injector changes only its exact matching literal and replacement to preserve the already-reviewed two-line source wrap. It still requires exactly one match and inserts precisely the same additional closing parenthesis; fault/IRQ and ownership assertions are not changed. The other two formatted product expressions need no matching-literal adjustment.

The retained complete synthetic run has actual EXIT0, four signal-preservation OK lines, and empty stderr. Its two changed-file hashes exactly match the reviewed commit. It exercised each existing runner through its pre-Holmake preparation, using only the sleeping fake Holmake; no real HOL/compiler execution or codec semantic PASS is claimed. Earlier missing-source and stale-literal preparation failures remain preserved separately. This fixes fixture preparation; normal021 overall acceptance remains incomplete until its real continuation passes.

Closed evidence pins:

- `complete-signal-result.json`: `a4b6740923b14aa675bd61e2ff589bf2aca558d3523f4a0c6c0305ae86798932`.
- `complete-signal.stdout`: `09dad587c301fa586b46b68626bc6c1e03beee08ef7f016558d5cc414b4917d3`.
- `complete-signal.stderr`: `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855`.

Reviewer performed no native run, source inventory, runtime copy, or consumed-artifact mutation.

F1 CLOSED (metadata): the initial RESULT mislabeled restored historical007 failure bytes as021. RESULT-before-F1.json preserves that rejected receipt; METADATA-F1.json records the correction. The final RESULT now pins the retained actual021 failure log,24779 bytes/SHA2568b3c6cf9e4ea27399cd2bac7ea59475177f3b64500acf107dbe987237d1cc12d, independently read back against FAILED-LOG-PRESERVATION.json. Historical007 bytes remain restored separately. Source/synthetic results did not change and no rerun was needed. Final repair.patch SHA256 dbbb75cd7f744a2f398df83a59e54d9523ce3b20a578201af2c852e408c6070d; both retained source copies match the reviewed commit and successful synthetic run.

Final RESULT SHA256 `1847719cda440109346195b70b3776efcd2708969830ecbc0450eea43930220e`.
