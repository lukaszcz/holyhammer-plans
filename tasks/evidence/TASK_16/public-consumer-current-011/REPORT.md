# Integrated launcher candidate

Epoch009 is unchanged. Its initial real runner plus bwrap narrow test rejected
a short-lived residual process group even though cleanup completed. The exact
identity and state of that transient member were not captured, so it is not
asserted to have been a zombie. This candidate allows up to 200 ms of bounded
group-exit grace after the launcher exits; any group still present is rejected
and terminated, and failed cleanup remains invalid. This does not shift the
first-result or pre-exec timestamps.

The focused `runner-selftest.log` includes the exact integrated runner plus
real bwrap and pre-exec helper, verifies PID across exec and clock namespace,
and passes the existing live sleeping-descendant rejection, timeout,
interrupt, malformed marker, error and cleanup tests. The prior failure is
retained in epoch009 and copied here as `narrow-initial-failure.log`. No M
timing was run. TIMING-PLAN.md retains the oracle, input checks, limits and
prebuilt-heap caveat; independent review is required before any trial.

Epoch011 renames the result field to `group_remains_after_grace`. A false
value means the group was absent at the end of the grace; a genuinely live
child that exits during that interval can be accepted. It does not establish
that the group was empty immediately after launcher exit. The focused live
child test covers a child that remains beyond the grace.
