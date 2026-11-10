# Graph-node traversal: allocation-only entry/finish split

The measured checked-rows interval invokes neutral proof -> view.nodes false.
This walker still supplied a `fn () => children` thunk to visit before checking
its epoch mark, including every already visited DAG edge. This is the same
allocation pattern removed earlier from goal_walk, now in the actual row phase.
No claim about measured seconds saved is made before a later combined run.

begin_node preserves step, depth check, bounded reference, then mark read in
literal old order. It returns the nonnegative checked global ID or sentinel~1;
there is no SOME or pair per visit. typ/term execute their old child cases only
on a miss, then finish_node retains reserve64 -> charged increment -> pending
cons -> local-ID update -> mark publication. at equals old offset+j because
reference returns its validated argument. Node order, marks, traversal count,
work/debit order, logical depth, returned lists and failure cleanup are identical.
The closure-passing visit helper is removed. No semantic constructors, optional
storage, array, cache, quota, output check, callback or deferred validation is
added. Frozen835 function is used literally as the staged independent oracle.

Under the existing8-byte-word closure model with24-byte closure header and
separate environments, old visit captures8 values (88B). New begin_node captures
meter,generation,marks (48B); finish_node captures the same8 old values (88B).
Changing each typ/term reference from visit to begin+finish adds at most8B per
closure. Thus fixed helper growth is at most64B. The old root-term children thunk
captures j,d,terms,typ,term:64B, is allocated before its visit and remains live
through children; it is absent entirely now. Consequently the peak frontier
under the existing per-call allowance does not grow, without compiler sharing
or inlining assumptions. Every additional old nested child thunk is also gone.
All old node/list fees remain charged unchanged; no new refund is introduced.

Focused tests compare exact returned postorder lists, complete existing
step/reserve/release traces and work/scratch/peak totals for both type-only and
all-node modes, shared/repeated goals, invalid references, exact/short work,
required-scratch denial, and depth4096 versus4097. In particular a marked leaf
at excessive depth must still fail before the mark fast path. Step/reserve IRQ
cuts compare cleanup, retry output/trace/work, and unchanged Context/serial.
