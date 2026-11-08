# Compact materializer metadata design review

Status: PRINCIPLED bounded representation change; actual M peak accounting
and frozen implementation/source review remain required. This is not a claim
that the proposal alone resolves the retained M failure.

At A 017d5236 / codec b1462b07, materializer retains boxed (epoch,id) marks for
each type/term and option-boxed text/length caches for each goal/binding/doc.
Separate integer epoch and local-ID arrays remove pair allocation and permit
16 rather than 32 charged bytes per type/term. Immediate string references
and integer lengths remove cache option boxes and permit combined 16 rather
than 64 bytes per goal/binding/document. Required output strings continue to
use the existing cumulative expanded-byte/output accounting.

Every cached text is a nonempty framed sequence: goal-dag, saved-premise or
document. Therefore empty string is an unambiguous uncomputed sentinel.
Every computed sequence length is nonnegative, so ~1 is an unambiguous length
sentinel. Goal text, binding text and document text must retain separate
caches and the same exact size-versus-materialized checks. No identity,
canonical order or validation condition changes.

For T=types+terms and C=goals+bindings+documents, cell savings are 16*T+48*C
bytes before fixed array headers. Charge all new headers before allocation:
the marks become four arrays rather than two; the six cache arrays remain
six. The existing cells helper adds a 32-byte header per call, so a combined
cell reservation must explicitly account for all arrays it covers.

Both goal_plan.marked and graph_nodes.visit must share the same epoch arrays
and preserve every root-generation increment. A local ID is read only after
its mark equals that generation; update both ID and epoch consistently when
a node is emitted. Keep existing traversal order, depth/work/output checks,
per-root temporary reservations (including wide Oper parent fields), and
node-list release accounting unchanged.

These are representation savings within the unchanged 32-MiB scratch policy,
not an arbitrary charge reduction or limit increase. Retained M raw-parse,
layout-index and later live metadata peaks must still be checked using actual
table counts before choosing this as the sufficient fix. No parser rewrite
or further native run was performed by this review.
