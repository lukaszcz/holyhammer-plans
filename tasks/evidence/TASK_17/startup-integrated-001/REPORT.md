# TASK17 integrated maximum-observation startup sample

One producer and one fresh consumer used the final production reader,
authority, grouped codec and filesystem boundary with the fixed 279-theory
TASK10 workload. The producer built 8,192 verified observations from the
fixed input, checked every frozen feature row, and saved an authorized
snapshot. The consumer replayed the same observed bootstrap, promoted the
exact context supplied by `holyHammer.mash_initialize`, captured authority,
loaded the snapshot inside that public initializer, and verified all 8,192
observations were active. It then performed public MaSh selection, freshness
checking and resolution for `integral/gauge'`; its exact 128-name result
matched the retained TASK16 oracle. Both processes exited successfully.

| Boundary | Seconds |
| --- | ---: |
| Theory load, consumer | 20.435 |
| Bootstrap seal and observer start, after theory load | 0.020 |
| Public initialization including 25.387 s read/decode | 35.643 |
| Public initialization plus first checked/resolved selection | 35.988 |
| Post-theory boundary to first checked/resolved result | 36.008 |
| In-process measured boundary to result | 56.443 |
| Whole process, including setup and exit | 63.45 |

The individual sample is below the separate TASK15 median natural-kNN
ceilings of 63.4942 s post-theory and 93.113855 s process wall. It is an
engineering sample, not a p95 claim. Peak RSS was 2,666,608 KiB. The snapshot
contained 9,842,098 incidences and 91,634,996 semantic bytes; it reaches the
observation limit but neither independent incidence nor payload maximum.
The snapshot is 107,733,488 bytes, SHA-256
`40e7c89fcb35f5b4e182c63bddc608df7bbfb1db0903e024202681767e25dc5f`.

The runner reused `/tmp/task17-authority-fix-kernel` and the same qualified
TASK17 279-theory directory mounts. No runtime copy was made. The measured
heap `bin/hol.state` SHA-256 was
`6c3df8b19cf8d477fcd48cce18634acc77a70e5e3d90113cfc34ec0245088e68`.
The staged codec source SHA-256 was
`634b503578bb5955044ce7eac8377f5011dc1e70aacec8abec7c25ce02743d4d`;
the authority source was
`f38fbb5463e655e7c5651bf0b4f4093e7f352681bef120bf7b1a45f9a0b99ead`.
The driver source, exact launcher, import plan and logs are retained here.
The expected 286-import order was derived from the fixed boss-heap plan and
`Meta.loadPlan` for the executable and declared theory list; the live reader
ledger was only checked against it. The heap preloads its first 44 imports,
so their original heap-build costs are not charged to the process sample.
This is not TASK18 public lifecycle or p95 certification.

A preceding alternate-path trial is retained under `alternate/`. It used
`mlThmData.create_thmdata` and a manually assembled MaSh model rather than
the actual public initializer. It reported 85.700 s post-theory and 109.61 s
process wall and failed the ranking oracle. Its candidate population and
work differ from the retained public oracle, so it does not establish the
performance or ranking of the actual public path. Two earlier setup attempts
stopped before measurements due to dependency metadata/overlay setup; no
sample was discarded after reaching a timing boundary.
