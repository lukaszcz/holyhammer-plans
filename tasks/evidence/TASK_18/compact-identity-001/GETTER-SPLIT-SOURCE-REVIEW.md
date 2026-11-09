# Purpose-split term reader source review

Verdict: APPROVED production correction. It closes the getter-purpose product
findingd257 at source level. Actual full393/restart execution remains pending;
the separately validated synthetic ambient-cut fixture issue is still open.

Reviewed frozen source003f4389c802a492132fa8dd164b54d8786f038d0bbe6b38c2786defdbfc2dcca5a
and current source0046b27ae15d2d77a2e1c900fa6b64b66e8342ce6cfa3fd17746c66a8c68c018bbf,
all16 source004 pins; source004 changes only signature trailing whitespace.
Product365f3dc49ec9576354d3dffe842e90bf38f9acf0bca965cd2fffadb777b58e62.
The root's DESIGN replacement now explicitly distinguishes semantic owner
reads from current ambient virtual-byte reads; this implementation follows
that purpose contract rather than the superseded temporal flag contract.
Unchanged full core/accounting/helper/receipt reviews remain reusable.

One term_at_using implementation reconstructs the same checked term from
identical immutable wire/offsets, with its sole word tick supplied once by
its two stored accessor closures. Ordinary table_sub remains the owner-meter
accessor. cursor_sub dynamically invokes CURRENT codec_compare_steps, not a
captured old callback or completed owner Work. Owned tables alias one safe
Vector getter. No second offsets/wire/arena or variable allocation is added.
The additional record slot/two constant accessor closures fit the existing
conservative header/fixed8192 allowance. The old phase ref, publication
callback/selection traversal and masked phase assignment are fully removed.

All five virtual helper read sites are purpose-correct: tag/field count/field
render use cursor_sub; child_count and child explicitly receive cursor_sub
for byte planning and sub for nodes_with. nodes_with also preserves its
supplied validation checkpoint and depth guard. Every noncursor table_sub
consumer stays semantic: original length/goal planning, graph nodes,
layout/uniqueness/reachability, exact captured matcher, graph definitions,
symbol classification and activation. No whole materializer is switched to
an unmetered arena. The distinct encoding_table remains two-field; the one
RawRef fixture bridge explicitly wraps semantic sub instead of widening the
serializer. All outer stamp/projection/authority/currentness checks still
precede Stored return, with no early publication or postponed validator.

The eight required compact checks and prior source002 producer correction
remain. New owner_budget seals the actual owner Work after compact owner
creation before row neutral/live traversal, requiring Resource index work.
The normal fixture mode seals completed semantic Work after replay; subsequent
outer stamps and repeated pure views/save must succeed using the cursor
accessor. This is meaningful protection against routing semantic validation
through the cursor accessor or retaining the original owner budget for byte
lookups. No work cap is raised/reset or semantic check disabled.

Open fixture finding (root VALIDATED): source003/004 stamp cut replaces the
ambient callback with a synthetic Resource index work throw. It proves
ambient callback demand only; it does not exercise the real comparison-work
limit and names the wrong resource family. Root requires a fixture-only
replacement using the current actual comparison_budget at its fixed boundary,
leaving Codec.spend_comparison installed and expecting Resource comparison
work. Restore original callback/budget state on every outcome; owner_budget
continues to expect index work. Preserve the ongoing393 result by its scope;
run only the affected focused stamp case after this fixture-only change.

Native004's readonly-staging PermissionError is a precompile setup failure,
not a product result. Native005 consumes source004 after mutable staging-copy
permission correction. Neither is reclassified here; actual receipts will
be reviewed separately. No native process, profile, qualification or broad
inventory was run by this review.
