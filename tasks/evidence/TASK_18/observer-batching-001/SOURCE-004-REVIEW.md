Independent source004 review: narrow correction approved; no open findings.

SOURCE.json SHA-256:
`0a56cb620efa598f41772cb21fe375d2c7b30b3b0132c6cc246eae1c76489027`.
All declared hashes/sizes match. Independent comparison with the retained
source003 snapshot verifies exactly one deleted line: Weak.touch applied
to the immutable observer record. All other product and fixture bytes,
including the 76 assertions, are unchanged.

The earlier source review missed this invalid API use. Native004 correctly
failed actual QUse compilation before any fixture assertion. The previous
source003 approval therefore did not establish bootstrap correctness.

Every remaining Weak call has a ref argument: Weak.weak is initialized with
observer option ref option; retained_open touches owner obtained from its
typed private (observer option ref * (unit -> bool)) holder; policy_for
touches token obtained from the weak registry. The token is a strong local
reference during owner comparison, and the post-comparison touch keeps it
live through that comparison. Its contents retain the registered bundle.
The operation separately captures and returns hooks. The deleted record
touch is unnecessary for that ownership graph and cannot be well typed.

Callback delegation, weak collection, observer publication order, interrupt
protection, failure handling, policy scope and accounting remain unchanged.
The six-check bare model never contained the deleted record touch, so its
recorded result remains applicable to the helper/model only. Actual fixed
QUse bootstrap and the complete frontend/HH run remain required.

No native process, build, profile, new inventory or product edit was made
by this review. TASK18 full acceptance remains open.
