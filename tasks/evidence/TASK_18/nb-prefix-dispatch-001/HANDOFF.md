Only hhNB.sml changes. Known equal mode always enters first_match;
its no-match exact negative prefix applies to every row. At first equality,
shortrows resume the literal oldloop with the same cachednegativeprefix,
while longrows use gaps. Unknown/differing mode retains oldloopfromzero.
No math, accumulator order, eligibility, storage or public API changes.
ONE unchanged full1574 harness exited0. All18inputreadbacks match.
PrivateNB loads FIRST with explicitA/minheap/no_prereqs. No newfixtures,
profile, performance acceptance or runtimecopies. See validation raw and
PATHMAP for durable shared unchanged fixtures; WT/stage wait rootmerge.
