# V11 cold comparison report

The fresh cohort passed all 720 cold comparisons and all 76 reference
controls. Each of 20 logical arms has 24 valid observations; the 14
physical candidate arms implement the TASK23 verified sharing. All 360
processes were valid, including 24 independent reference observations.
There are no first-goal failures. The table shows pooled candidate/reference
ratios; full precision, per-goal results, raw data locations and checks are
in `cold-report.json` and `final-audit.json`.

| Method | State | Parent median | Parent p95 | Postload median | Postload p95 |
| --- | --- | ---: | ---: | ---: | ---: |
| kNN | E | 0.955404 | 0.956439 | 0.583509 | 0.595120 |
| MePo | E | 0.908505 | 0.907530 | 0.346384 | 0.363835 |
| NB | E | 0.922639 | 0.938974 | 0.423870 | 0.504526 |
| MaSh | E | 0.931628 | 0.937612 | 0.474205 | 0.499280 |
| MeSh | E | 0.934278 | 0.948652 | 0.482444 | 0.593620 |
| kNN | R | 0.955404 | 0.956439 | 0.583509 | 0.595120 |
| MePo | R | 0.908505 | 0.907530 | 0.346384 | 0.363835 |
| NB | R | 0.917998 | 0.930336 | 0.428649 | 0.473323 |
| MaSh | R | 0.927115 | 0.957125 | 0.471879 | 0.543022 |
| MeSh | R | 0.970349 | 0.977130 | 0.650907 | 0.713167 |
| kNN | G | 0.955404 | 0.956439 | 0.583509 | 0.595120 |
| MePo | G | 0.908505 | 0.907530 | 0.346384 | 0.363835 |
| NB | G | 0.925487 | 0.949848 | 0.457905 | 0.515383 |
| MaSh | G | 0.930250 | 0.960959 | 0.491256 | 0.564614 |
| MeSh | G | 0.976740 | 0.989999 | 0.705497 | 0.765854 |
| kNN | M | 0.955404 | 0.956439 | 0.583509 | 0.595120 |
| MePo | M | 0.908505 | 0.907530 | 0.346384 | 0.363835 |
| NB | M | 0.939340 | 0.949885 | 0.485429 | 0.525776 |
| MaSh | M | 0.941561 | 0.942111 | 0.521295 | 0.538031 |
| MeSh | M | 0.979005 | 1.004962 | 0.735582 | 0.810624 |

Natural and matched references use the same audited ordinary corpus, order,
features and dependencies as proven in TASK23. Fresh process does not imply
cold OS caches; native ordinary files and outputs were RAM-backed, proc/sys/
dev remained live, and outside bootstrap cache state was unknown. Full exact
outputs, learned snapshots, raw logs and controls are in the retained archive.
The complete warm report is retained for TASK25; TASK25 is not claimed done.

V8 remains a valid historical failure and contributed no observations. The
user authorized one unchanged-candidate fresh cohort after the diagnosis did
not reproduce its slowdown; the historical measurements are not altered.
