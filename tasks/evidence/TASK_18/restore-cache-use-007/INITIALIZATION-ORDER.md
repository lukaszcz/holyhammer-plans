# Reuse in normal026 and candidate009

Use dependency-driven MePo loading. With prefix003 and private current modules,
load pure hhReadinessMetrics first, then privateD/NB, then H and role/entry.
Keep privatehhMePo source/signature and its generatedmetadata available in
the declared local stage. Let H.uo load privateMePo at H's original relative
dependency position before H.sml; do NOT list MePo as an earlier explicit
build-state/preload unit. The tested007 explicitorder is helper→Metrics→D→NB→H→role.
Preserve original H dependency ordering, rather than manually placing MePo
afterNB but beforeH's other dependencies. Normalworkflow module dependencies
must select currentMetrics(has_scope) and the same unchangedMePo source.

Reason: MePo→hhStature top-level BasicProvers.srw_ss can force theory imports.
TheoryReader's chronological importevents feed hhAuthority's bootstrap
commitment. Moving that side effect beforeD/authority initialization changes
the captured witness although final theory names appear equivalent.005/006
returned8192observations allinactive;007's correcteddependencyroute has actual
publicfirst/all8192active on identical producte367/checkpoint/guards. Full007
originalsemantic verification now passes165events/160rankings/fullM.

This is a source/initialization correction for new workflow/image controls,
not a state/corpus regeneration, compatibility-guard weakening, candidate
source repair, generalperformance acceptance or extraqualification request.
Keep the original semantic validator and population assertion unchanged.
