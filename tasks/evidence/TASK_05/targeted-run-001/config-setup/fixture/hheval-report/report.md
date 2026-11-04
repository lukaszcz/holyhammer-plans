# hhEval report

Partial journals are reported as observed cells only. For schedule runs, size `ncore` to `machine_cores div cores_per_cell`; peak prover load is `ncore × cores_per_cell`.

## Conditions

| condition | prover | filter | G | A | P | P% | R | R% | p50 | p90 | max |
|---|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| deps-e | e | deps | 5 | 4 | 2 | 50.00 | 1 | 25.00 | 0.20 | 1.00 | 1.00 |
| deps-vampire | vampire | deps | 5 | 4 | 3 | 75.00 | 2 | 50.00 | 0.70 | 2.00 | 2.00 |
| filter-collision | schedule | per-slice | 2 | 2 | 2 | 100.00 | 1 | 50.00 | 0.40 | 0.40 | 0.40 |
| report-mash | e | mash | 1 | 1 | 1 | 100.00 | 1 | 100.00 | 0.20 | 0.20 | 0.20 |
| report-mepo | e | mepo | 1 | 1 | 1 | 100.00 | 1 | 100.00 | 0.20 | 0.20 | 0.20 |
| report-mesh | e | mesh | 1 | 1 | 1 | 100.00 | 1 | 100.00 | 0.20 | 0.20 | 0.20 |
| sched-main | schedule | deps | 4 | 4 | 3 | 75.00 | 2 | 50.00 | 0.80 | 1.20 | 1.20 |
| subset-fixture | e | deps | 2 | 2 | 2 | 100.00 | 1 | 50.00 | 0.10 | 0.10 | 0.10 |

## HO subsets

| condition | subset | G | A | P | P% | R | R% | p50 | p90 | max |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| deps-e | HO | n/a |
| deps-e | non-HO | n/a |
| deps-vampire | HO | n/a |
| deps-vampire | non-HO | n/a |
| filter-collision | HO | 0 | 0 | 0 | - | 0 | - | - | - | - |
| filter-collision | non-HO | 2 | 2 | 2 | 100.00 | 1 | 50.00 | 0.40 | 0.40 | 0.40 |
| report-mash | HO | 0 | 0 | 0 | - | 0 | - | - | - | - |
| report-mash | non-HO | 1 | 1 | 1 | 100.00 | 1 | 100.00 | 0.20 | 0.20 | 0.20 |
| report-mepo | HO | 0 | 0 | 0 | - | 0 | - | - | - | - |
| report-mepo | non-HO | 1 | 1 | 1 | 100.00 | 1 | 100.00 | 0.20 | 0.20 | 0.20 |
| report-mesh | HO | 0 | 0 | 0 | - | 0 | - | - | - | - |
| report-mesh | non-HO | 1 | 1 | 1 | 100.00 | 1 | 100.00 | 0.20 | 0.20 | 0.20 |
| sched-main | HO | n/a |
| sched-main | non-HO | n/a |
| subset-fixture | HO | 1 | 1 | 1 | 100.00 | 1 | 100.00 | 0.10 | 0.10 | 0.10 |
| subset-fixture | non-HO | 1 | 1 | 1 | 100.00 | 0 | 0.00 | 0.10 | 0.10 | 0.10 |

## Seen/fresh subsets

| condition | filter | subset | G | A | P | P% | R | R% | p50 | p90 | max |
|---|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| deps-e | deps | seen | n/a |
| deps-e | deps | fresh | n/a |
| deps-vampire | deps | seen | n/a |
| deps-vampire | deps | fresh | n/a |
| filter-collision | per-slice | seen | 2 | 2 | 2 | 100.00 | 1 | 50.00 | 0.40 | 0.40 | 0.40 |
| filter-collision | per-slice | fresh | 0 | 0 | 0 | - | 0 | - | - | - | - |
| report-mash | mash | seen | 1 | 1 | 1 | 100.00 | 1 | 100.00 | 0.20 | 0.20 | 0.20 |
| report-mash | mash | fresh | 0 | 0 | 0 | - | 0 | - | - | - | - |
| report-mepo | mepo | seen | 1 | 1 | 1 | 100.00 | 1 | 100.00 | 0.20 | 0.20 | 0.20 |
| report-mepo | mepo | fresh | 0 | 0 | 0 | - | 0 | - | - | - | - |
| report-mesh | mesh | seen | 1 | 1 | 1 | 100.00 | 1 | 100.00 | 0.20 | 0.20 | 0.20 |
| report-mesh | mesh | fresh | 0 | 0 | 0 | - | 0 | - | - | - | - |
| sched-main | deps | seen | n/a |
| sched-main | deps | fresh | n/a |
| subset-fixture | deps | seen | 1 | 1 | 1 | 100.00 | 1 | 100.00 | 0.10 | 0.10 | 0.10 |
| subset-fixture | deps | fresh | 1 | 1 | 1 | 100.00 | 0 | 0.00 | 0.10 | 0.10 | 0.10 |

## Slice contributions

| format | encoding | lambda | prover | filter | facts | wins | reconstructed |
|---|---|---|---|---|---:|---:|---:|
| fof | legacy | legacy | collision | mepo | 77 | 1 | 1 |
| fof | legacy | legacy | collision | mesh | 77 | 1 | 0 |
| fof | legacy | legacy | e | deps | 3 | 4 | 2 |
| fof | legacy | legacy | e | mash | 96 | 1 | 1 |
| fof | legacy | legacy | e | mepo | 64 | 1 | 1 |
| fof | legacy | legacy | e | mepo | 96 | 1 | 1 |
| fof | legacy | legacy | e | mesh | 96 | 1 | 1 |
| fof | legacy | legacy | vampire | deps | 2 | 1 | 0 |
| fof | legacy | legacy | vampire | deps | 3 | 2 | 2 |
| fof | legacy | legacy | vampire | mepo | 64 | 1 | 0 |
| fof | legacy | legacy | zipperposition | mepo | 64 | 1 | 1 |

## Portfolio unions

| portfolio | G | A | P | P% | R | R% | p50 | p90 | max |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| bushy/5s | 6 | 5 | 4 | 80.00 | 2 | 40.00 | 0.70 | 2.00 | 2.00 |
| bushy/6s | 2 | 2 | 2 | 100.00 | 1 | 50.00 | 0.10 | 0.10 | 0.10 |
| chainy/17s | 3 | 3 | 3 | 100.00 | 3 | 100.00 | 0.20 | 0.20 | 0.20 |

## Unique solves

| portfolio | prover | proved | reconstructed |
|---|---|---:|---:|
| bushy/5s | e | 1 | 0 |
| bushy/5s | vampire | 2 | 1 |
| bushy/6s | e | 2 | 1 |
| chainy/17s | e | 3 | 3 |

## Schedule distributions

| condition | slices run (value:count) | stop reasons (value:count) |
|---|---|---|
| filter-collision | 1:2 | MaxProofs:2 |
| sched-main | 2:1, 3:3 | Exhausted:1, MaxProofs:2, Timeout:1 |

## Schedule vs portfolio union

| schedule | portfolio | S P | U P | ΔP | S R | U R | ΔR |
|---|---|---:|---:|---:|---:|---:|---:|
| sched-main | bushy/5s | 3 | 4 | -1 | 2 | 2 | 0 |

## Theories

| theory | condition | G | A | P | P% | R | R% | p50 | p90 | max |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| arithmetic | deps-e | 1 | 1 | 0 | 0.00 | 0 | 0.00 | - | - | - |
| arithmetic | deps-vampire | 1 | 1 | 1 | 100.00 | 0 | 0.00 | 0.70 | 0.70 | 0.70 |
| arithmetic | sched-main | 1 | 1 | 1 | 100.00 | 1 | 100.00 | 0.80 | 0.80 | 0.80 |
| collision | filter-collision | 2 | 2 | 2 | 100.00 | 1 | 50.00 | 0.40 | 0.40 | 0.40 |
| ensemble | report-mash | 1 | 1 | 1 | 100.00 | 1 | 100.00 | 0.20 | 0.20 | 0.20 |
| ensemble | report-mepo | 1 | 1 | 1 | 100.00 | 1 | 100.00 | 0.20 | 0.20 | 0.20 |
| ensemble | report-mesh | 1 | 1 | 1 | 100.00 | 1 | 100.00 | 0.20 | 0.20 | 0.20 |
| list | deps-e | 4 | 3 | 2 | 66.67 | 1 | 33.33 | 0.20 | 1.00 | 1.00 |
| list | deps-vampire | 4 | 3 | 2 | 66.67 | 2 | 66.67 | 0.40 | 2.00 | 2.00 |
| list | sched-main | 3 | 3 | 2 | 66.67 | 1 | 33.33 | 0.40 | 1.20 | 1.20 |
| subset | subset-fixture | 2 | 2 | 2 | 100.00 | 1 | 50.00 | 0.10 | 0.10 | 0.10 |
