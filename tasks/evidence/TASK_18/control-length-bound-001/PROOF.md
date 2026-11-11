# Marked-control maximum length

After normal per-key validation and a dynamic exact owned/noop-hook gate,
a private immutable packed length larger than every marked control string
proves inequality. Compatibility/schema/witness and row origins are the exact
old marked set. Max is returned by the same ascending atom-compaction fold;
the existing overwrite-prefix invariant is preserved. Equal/below max keep
literal membership search. Empty controls have max0 and remain correct.

The generic logical_size_by_mode wrapper explicitly disables early length
reads. Custom hooks likewise take the literal path, preserving arbitrary
length/comparison callbacks, hook replacement, failures and IRQ ordering.
Only the private packed caller enables this proof; its pure immutable length
is read once and reused if the key is added. All validation, string-count,
wire-byte and independent work/quota maxima remain unchanged. Unperformed
search work is omitted rather than increasing any budget.

No new reference/array/cache/option record or reservation is introduced.
The fold returns one immediate maximum. Conservative extra fixed/callee
space for the pure flag/max capture, reused length and fold argument is64B;
936+64=1000 fits the existing1024 common controller. Control cell ownership
and scratch allowance are unchanged. Direct generic fixture adapters do not
create a new product ownership path or persistent storage.

Literal717 compact search is retained as an exact source oracle. All five
focused groups passed in one actual run:0/13.752139037s/RSS955700KiB. SOURCE16
and six retained consumed-file readbacks match. Public wire/error parity is
required, while tiny public admission may validly select bounded fallback.
No runtime heap was copied and no latency acceptance is inferred.
