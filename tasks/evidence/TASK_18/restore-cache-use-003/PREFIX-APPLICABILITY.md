# H/Readiness overlap: prefix applicability

Source-only finite dependency conclusion; no runtime execution or qualification.

C008 module declaration: `/home/lukasz/work/HOL/worktrees/holyhammer/.agent-files/task18-lifecycle/.agent-files/task18-final-candidate-008/module-declaration.json`; SHA256 `6fdaf7bc09474de560e5d973577dc3d1953c3ce07e2eece962ab6c6b02aa3b9b`. It declares eleven ordinary selector modules, four files per module (44), including holyHammer but excluding hhReadinessMetrics.

Prefix003 remains applicable. Its launcher loads TheoryReader, Future and Event_Timer before export. The generated hhGlobalObserver dependency has no Readiness, MePo or holyHammer dependency; zero.state additionally loads only hhPostColdOrdinary. The changed H and Readiness implementations are ordinary module bindings, outside this stored prefix.

For C009, extend the finite declaration with hhReadinessMetrics.sig/.sml/.ui/.uo: twelve modules, 48 files. Load the new Readiness instance before MePo and H, and produce a fresh ordinary candidate checkpoint and executable. Existing C008 images retain their prior H/Readiness and do not cover the overlap repair. No prefix or core rebuild follows from these two module changes.

Evidence inspected: prefix003/boundary/launcher-build.sml, generated-source/hhGlobalObserver.sml, hhPostColdOrdinary.sml, zero-state.log; A ordinary hhGlobalObserver.uo, hhReadinessMetrics.uo, hhMePo.uo and holyHammer.uo. No broad dependency inventory.
