# Default V2 writer source review

Status: APPROVED for the focused 298 native checkpoint. No findings.

Verified frozen SOURCE.json
`7fd95c1610cb5231443dfff211a748b5f46cbc3cf6be6f0c92827d815e42705d`,
product `96f238522bb71ba6ab3f61eec16ad340e3a4688cb3156b5a3fd38887736b7575`,
fixture `30babf0b8cf967196fc37b650f3ebad35ddda2125c0429383adeeda1e2b2fadb`,
patch `b1a885b9c26a03080ec9310cea174a9628ae6e0dbf146017ab62acff800c6c78`.
The baseline is integrated A64775d0668, including the preserved captured
metadata prefix and signature. Existing codec reviews carry forward.

The production change selects version 2 in the real public encode_snapshot.
new_owner now accepts the enclosing Stored.format, supplied at its sole
stored_add call site. Existing owners keep their own versions; retained V1
stores create V1 owners, V2 stores create V2 owners, and reset retains the
store's format. This preserves legacy retained bytes and does not silently
migrate loaded V1 owners. Public signatures and capture behavior are unchanged.

The fixture retains the previous 294 body with a scoped D override only for
its explicit legacy encode_snapshot oracle. PublicD refers to the actual
hhLearnDelta structure, so its four appended tests exercise the new public
default rather than the V1 alias. The V1 helper exists only in the transformed
fixture interface, with no production public API addition.

The first new test requires public outer/inner 02, exact private-V2 parity,
fresh target state and empty outer 02 retention. The learn/save test starts
with one loaded nonwritable owner and uses different raw features/dependencies
to make a genuinely new document/proof key; requiring two inner 02 owners
proves it creates a new owner and inherits format 2. It also checks Accepted,
exact expected state, stored roundtrip and retained bytes. The analogous V1
test requires outer 01 plus two inner 01 owners and exact state/roundtrip.
Reset/relearn checks empty outer 02 and a new inner 02 owner with exact state.

The changes preserve the existing 294 expectations while adding genuine
default/load-learn-save/legacy-retention/reset coverage, for 298 expected
checks. No admission, rank, authority or retained-state expectation was
weakened. No native run, build or new qualification was performed for this
bounded source review. Actual 298 execution remains required; no performance
or TASK18 acceptance is inferred.
