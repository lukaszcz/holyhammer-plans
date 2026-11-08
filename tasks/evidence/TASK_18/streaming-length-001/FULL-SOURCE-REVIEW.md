# Independent streaming-length complete source review

Status: APPROVED full source and four fixtures, no findings. Actual316
execution and later combined integration/performance gates remain pending.

Verified SOURCE
`b3ca560c70a087a67b12fc2bb7ba1f3ffe36af1bcf0f85228c12df51c29c7015`,
all six product/package pins, seven fixture/evidence pins and unchanged public
signaturec3a56686. Product14abb5c0/helper817650f3 remain exactly the previously
approved implementation83145efa. Reuse
[HELPER-SOURCE-REVIEW.md](HELPER-SOURCE-REVIEW.md) for arithmetic, true-body,
virtual scratch, work/error sequencing and checked-arena lifetime proof.

Independently checked the original312 assertion body is byte unchanged and
four assertions are appended. Existing PYCODE instrumentation is byte exact
to A43140287. The new hook and assertion fragments each occur once. The
self-contained length-inject.py and packaged old materializer are exact
copies of their frozen reviewed fragments; ordinary run.sh needs no external
worktree or .agent-files source. Replayed only both finite text transforms
on temporary source copies: exact pre-hook transformed SHA6a75b63d and one
old oracle/one streaming helper are confirmed. No native child was run.

The oracle is the complete original materializerbc82ddb2 from committed
A43140287, renamed only inside the isolated stage. Both old/new implementations
receive the same epoch, decimal, actual metered-step, size, reserve, release
and output event probes. Hooks observe the real debit/reservation points;
they do not implement a second length algorithm. The original true renderer
provides independent byte output; private synthetic grammar arenas are not
theorem/authority certificates.

The four assertions meaningfully cover:

- Every constructor, shared nodes, repeated hypotheses, empty hypotheses,
  binary atom content and unsigned decimal transitions through Int.maxInt;
  streaming size equals old true bytes and current true bytes remain equal.
- Entire result, ordered event trace and scratch/peak/index/expansion/output/
  cache-prefix metrics across size/cache/text/node/other-goal interleavings,
  with context pointer/serial unchanged. A real optional index is populated
  and budget pressure evicts it; prefix0 after traversal isolates actual
  eviction without relying on normal close.
- Real work and output limits compared against the old oracle, plus350000
  wide Oper fields/hypotheses. Each corresponding96*n reservation alone
  exceeds32MiB, so those assertions genuinely require the original virtual
  scratch guard, not a later unrelated failure.
- Interrupt injection at every observed event in the full mixed old trace,
  with old/new first error, cleanup trace, spent metrics, retry trace/result
  and final context all equal. Every retry must succeed; event count must
  exceed20, preventing an empty or skipped seam from satisfying coverage.

All test hooks/limit selectors are private to staged source. Captured
failures are inspected and prior hook/budget state is restored. No source
finding remains. This review made no product edit, build, new qualification
or inventory and does not infer a speedup from source equivalence. Actual316
then exact combined322 validation are the next distinct gates.
