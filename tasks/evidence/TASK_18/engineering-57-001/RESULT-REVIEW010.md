# Independent engineering010 outcome audit

Audit PASS/MATCH; benchmark is a valid failure:479/512 latency,66/66 reference validity,errors[]. All57 native processes and validators exited0, with9120 individual warm calls. The prior MePo ranking defect does not recur in this full run. TASK18 remains open; no unchanged retry or acceptance claim follows from this result.

The unchanged audit_actual_003.py independently checked frozen/source identity bindings, full57 raw receipts/resources/outputs/seals, protocol/rankings/clocks and decision arithmetic. It reproduced every512/66 verdict within the serial deadline. Source6161/config/runtime authority reuses the pre-run reviewed010 packet and closed controller readbacks; no extra runtime qualification was performed. Root's exactly one completed zero-HOL verification exited1 and left analysis/complete hashes unchanged.

All33 latency failures are classified individually in FAILED-CHECKS010.json, including scope/statistic/goal and exact candidate/reference values. Their clusters are:

| Method | State | Boundary | Failed checks | Goal/scope |
| --- | --- | --- | ---: | --- |
| NB | G | postload | 5 | pooled median; gcd and seq first-goal median+p95 |
| NB | M | postload | 8 | pooled median+p95; integral, gcd, seq first-goal median+p95 |
| MeSh | G | postload | 8 | pooled median+p95; integral, gcd, seq first-goal median+p95 |
| MeSh | M | postload | 8 | pooled median+p95; integral, gcd, seq first-goal median+p95 |
| MeSh | E | warm | 2 | pooled p95, transfer and HolSmt |
| MeSh | M | warm | 2 | pooled p95, transfer and HolSmt |

There are no parent-boundary, kNN or MePo failures. Exact warm p95 candidate/reference seconds are E transfer.080654/.052086, E HolSmt.078565/.067172, M transfer.067367/.052086 and M HolSmt.074069/.067172; the unchanged ratio ceiling is1.10.

COLD-COMPONENTS006-010.json retains all48 matched candidate slot pairs, raw-log identities, recorded restore/first-rank/post components and descriptive three-rotation medians for all16 method/state groups. Important measured006→010 medians (seconds) are:

| Method/state | Restore006→010 | First rank006→010 | Raw post006→010 |
| --- | --- | --- | --- |
| NB/G |6.312366→7.649874 |.087621→.062842 |6.395733→7.709509 |
| NB/M |10.585585→11.097677 |.060012→.060283 |10.662010→11.159331 |
| MeSh/G |6.253866→7.654156 |1.619349→1.066375 |7.845535→8.739752 |
| MeSh/M |10.614422→11.112015 |1.406813→1.558437 |12.015253→12.671804 |

Thus G restore increased1.337508s(NB)/1.400290s(MeSh), despite first-rank savings.024779s/.552974s. M restore increased.512092s/.497593s, and MeSh/M first rank increased.151624s. NB/R first rank also saved.255623s(.319498→.063875), but its restore increased.771481s. kNN first-rank medians increased.148084–.205451s across states; MePo raw-post changes range−.003739 to+.018577s. These are matched saved-run observations, not causal attribution or forecasts; independently taken component medians need not add. No new profiling or sampling occurred.

Exact result/closure/verification/audit/classification/component pins are in RESULT-PINS010.json. Earlier failures and006 evidence remain unchanged. This reviewer launched no native/controller retry and changed no consumed source/runtime/input.
