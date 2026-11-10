# Independent review — count-cell hints

PASS. No remaining actionable finding. Final reviewed commit
`5cd105cc2abff4e82544ae95a4bb83cf1fe0b977`; three-file patch SHA256
`ae5bd971d2054d98e25c622ffc02d4eff71d922997775b6a8f6b956665bdff63`.
Corrected epoch002 passes438 main assertions and four child assertions, all
primitive exits0 with both child DONE markers. Actual001 EXIT1 at the
existing active-builder owned-fault assertion remains a valid failed
validation attempt; both001 children passed and its five new assertions
were not reached.

Reviewed selective seam `8fe391ba9d4c5239eaa755aacec1509f096be03a` against
frozen001 product source SHA256
`a3842aa45920bb3abea84e85ee3a4ea9d7b9dd73830e3b53408b6c4d92aebe24`.
Bounded source/receipt review only; reviewer ran no native process, profile,
benchmark or inventory.

The canonical row ref remains the sole authority. NumericCellHints contains
a core VALUE, not a second counter ref. Core assignments reacquire the
current wrapper, so reclamation cannot detach a later write. Hints retain
only exact positional integer keys and existing count-cell refs; rehash moves
those same refs. No borrowed hint arrays cross step50, growth or reclaim.
Every feature executes its original step50 before the current hint probe or
ordinary increment. Uniform promotion happens before hint admission; current
Uniform/Closed cores cannot be hit, and Closed hooks retain ordinary errors.

Successful hits allocate no SOME. Miss publication allocates its SOME first,
then invalidates the old slot before changing the key and publishing the new
cell under the interrupt mask. Failed/interrupted construction refunds its
fee without publishing. Clearing first strips the wrapper in a callee that
unwinds before the fee is refunded. Canonical count authority is retained.

The optional fee1024+48C covers both arrays16C, retained SOME16C and16C
frontier, with fixed headers/two wrappers/capture/helper headroom; C<=512.
DESIGN.md supplies fixed active-builder accounting:2896B prior fixed objects
plus<=256B pool/controller under the unchanged4096B fee, alongside unchanged
row/height frontier fees. The pool and all optional metadata are publication
local. First pressure disables admission, strips optional metadata only,
and retries the original counter/DF growth room comparison. The live-byte
scalar suppresses an empty scan, so at most one extra input-linear staged-row
scan occurs. Normal/exception cleanup strips hints before freeze; outer close
is idempotent. No registry, worker, query/history bank or immutable output
change was found, and no additional semantic work debit is introduced.

A valid001 test-adapter defect was independently confirmed from the diff:
the prior count-only frequency-owned observer was moved into shared
increment_numeric_cell, where DF growth can set it before the earlier
owned-fault threshold. Product source is unaffected. The final narrow correction restores observation to the original generic
count path and the actual cached-count miss, removing it from the shared DF
helper. Independently compared both staged modules and runners: only this
observer placement differs, while product and assertion files are byte
identical. The unchanged failing aggregate and all subsequent assertions
pass in002. The001 aggregate failure alone does not establish its precise
runtime conjunct. This valid adapter finding is closed; no product change
was needed between the two epochs.

New fixture review covers heterogeneous signed-key overlap and shifted
positions against an independent old map; canonical-ref alias/growth/Fixed
fallback and full refund; Uniform/Closed hooks; no hit writes; ordered
Resource/synchronous IRQ/scheduled IRQ cuts; and an IRQ exactly after key
publication while the slot is invalid. Independently verified all52 retained owned PATHMAP files, both SOURCE and
raw-log hashes, their declared retained source/descriptor inputs and borrowed
runtime pins, both primitive exits, unchanged product/assertion bytes across
epochs, exact final committed patch bytes and SHA256,438 actual main OK
lines and four child OK lines with exits0 and DONE markers. The corrected
actual results close the validation condition. Owned stage identities and
commands are retained outside the worktree. Guidance overlays are excluded
from the patch. No native reviewer rerun occurred.

No latency or TASK18 acceptance claim follows from this functional review.
Integration remains subject to the parent's affected combined milestone;
worktree/stage cleanup must follow the parent's explicit authorization.
