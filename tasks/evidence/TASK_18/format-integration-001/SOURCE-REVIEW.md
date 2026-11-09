# Final352 source integration review

APPROVED; no findings. Frozen SOURCE `3137f22b3f7287b50d91f69a01affb37d0f894f15483b06e46a2bd5c7dabdd39`, product `c7248b4aa15ceffad613328ea5f7b6cc7e4b9e22e999b872920469b9c730258b`.

Read back all ten declared A files. Independently reconstructed each complete file by a three-way merge of common BASE298eb, exact tested row commit364367f5a0a45d9055c60c270f38dae547cce4b2 and frozen decimal source a892124b. Product and length-inject.py merge without conflict. Runner and selftest each have exactly one empty-ancestor append conflict; retaining the complete row block followed by the complete decimal block reproduces the frozen A bytes exactly. All other files merge without changes/conflicts. The prior348 selftest body remains byte-exact before its closing end.

Reuse the approved row ownership/lifetime/accounting/fence review and decimal emission/width/pointer/debit review: these source changes do not overlap. Workspace release still occurs only after checked_rows unwinds and releases only the approved container fees. Decimal pooling does not change escaped row values or their retained charge. The merged injector retains the original renderer oracle and semantic decimal event ordering; all original345, row3 and decimal4 assertion bodies and controls survive intact. Public signature, authority fixtures, legacy goal and original materializer oracle remain unchanged.

Expected actual execution order is345 baseline, three row cases, four decimal cases. No prior combined349 execution is asserted. Source review is separate from the pending single352 run and M013 timing; no native/build or new qualification was performed by reviewer.
