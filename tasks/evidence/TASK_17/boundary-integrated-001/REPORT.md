# TASK17 independent resource boundaries, iteration 001

These two separate synthetic fixtures use the production codec and real
filesystem save/load with a test-only authority. They target the independent
semantic quotas rather than representing the 279-theory startup workload.
The staged codec was `634b503578bb5955044ce7eac8377f5011dc1e70aacec8abec7c25ce02743d4d`.

The payload fixture accepted exactly 134,217,728 semantic bytes, rejected
an additional provenance without changing the state, durably saved the file,
restored exact counts and reset. Its snapshot was 134,217,920 bytes; encode
was 2.235 s, save including read-back validation 1.944 s, read/decode 1.896 s,
and process peak RSS 1,824,388 KiB. These are single samples, not bounds.

The incidence fixture accepted exactly 16,777,216 feature-premise incidences
(4,096 observations with 256 features and 16 saved premises each), and
rejected the next incidence without changing the state. Its save read-back
validation failed with `CodecFailure (Resource "comparison scan")`, so no
durable save or load timing was established at this limit. This is an open
codec defect, not an accepted result. The first failed run and diagnostic
rerun used identical production sources; logs and fixture source are retained.
