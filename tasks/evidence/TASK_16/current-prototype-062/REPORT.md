# Epoch 059 fixed R/M full round trip

The single uninstrumented run exited 0. It independently reconstructed the
fixed original states, then saved, rebound, re-saved and rebound back. At both
1024 and 8192 observations, exact original usage, all fixture observation and
document fields, every provenance value, active/effective status, premise
counts and document frequencies matched after the round trip. At 8192, the
newly saved original encoding also matched the retained epoch029 snapshot
byte-for-byte; that retained snapshot was used for the first load. The
fixture-only accessor exposing complete entries was the sole addition to the
reviewed epoch059 codec source; `codec-identity.txt` records the check.

| Observations | Wire bytes | Save s | Fixture context s | First load/rebind s |
| ---: | ---: | ---: | ---: | ---: |
| 1024 | 11,859,422 | 0.230088 | 2.733898 | 2.550360 |
| 8192 | 108,286,043 | 2.156712 | 3.275980 | 26.582277 |

Save includes encoding, file write/flush/close, file fsync, read-back, rename
and parent-directory fsync. The helper is not production publication. The
unmeasured back-save and second load are included in the equality check, not
in the first-load timings. The M state had 92,220,658 semantic payload bytes
and 9,842,098 incidences. Its quota, inactive/reactivation and reset checks
also passed. Raw output is `roundtrip.log`.

Conservatively adding the whole M fixture-context plus first-load cost
(29.858257 s) to the separate current TASK15 MaSh cold screen leaves a minimum
13.658831362204553 s to its corresponding 1.10 reference ceiling. The R
minimum remainder is 39.26703691187358 s. These are arithmetic across separate
single samples, with unknown OS cache and external interference, not integrated
startup measurements or tail claims. The fixture asserts same-process
compatibility authority. Portable witness/bootstrap, ordinary public restart,
production publication and fencing remain unmeasured, and their costs may
exceed that margin; no full startup or task-acceptance pass is claimed.

Source, selected inputs/heap and the retained read-only snapshot hashes passed
before and after the run; they do not seal every layered runtime dependency.
The narrow suite passed before the full run. No unchanged trial was repeated.
The run's temporary reconstructed state and private overlay were removed after
recording results; the independently retained snapshot remains available.
