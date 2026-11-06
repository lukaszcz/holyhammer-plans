# Pre-exec upper-bound diagnostic: review required

Do not run M before independent review. Use the exact fixed M inputs, retained
heap and authority workflow of epoch008, with one GC thread, 4096 MiB heap,
fixed environment, input receipts, timeout and post-result source/goal/owner
oracle. Publication, authority, rebind, public selection, check and resolve
remain inside the measured boundary. A failed oracle, input check, cleanup or
process exit invalidates the trial; no unchanged retry is authorized.

The bwrap helper verifies CLOCK_MONOTONIC, reads its time-namespace identity,
writes the complete producer timestamp using unbuffered writes, then execs
HOL. The external reader requires exactly one well-formed marker, identical
clock implementation and time namespace, and start <= producer <= receipt
<= post-theory < resolved-result < oracle <= finish. The new upper bound is
external receipt of resolved result minus the producer timestamp. It includes
the marker write, exec, every HOL startup operation, live witness and all
product work; only earlier external launcher/sandbox setup is excluded. Compare
this prospective conservative upper bound with the TASK15 63.4942 s median
ceiling, while retaining all other timing fields and their different scopes.

The saved heap already contains historical reader events: their parsing and
hashing are unmeasured, so this is not complete cold startup or TASK16
acceptance. A single M sample cannot establish a population p95. The prior
epoch008 result and its 0.045367747 s conservative upper-bound miss remain
unchanged; this instrumentation cannot revise them retrospectively.

After the launcher exits, process-group cleanup allows up to 200 ms for exit
bookkeeping to settle. A group still present at the deadline invalidates the
trial and is terminated; cleanup must independently succeed. This grace is
after the first-result marker and does not reduce any measured result time.

The `group_remains_after_grace` result does not report whether any child was
live immediately after launcher exit: a child that exits during the grace can
be accepted.
