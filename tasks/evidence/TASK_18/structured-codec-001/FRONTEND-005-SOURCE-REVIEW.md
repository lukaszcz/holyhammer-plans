# Rank baseline fixture correction review

Status: APPROVED for the next focused public 294 run. This is a fixture-only
eligibility repair; it does not weaken the rank assertion or approve an
unexecuted result.

Verified SOURCE.json
`af7d275a6fe34768fc5a6e2e849eeca44e046df2be2ef5b60762676aa4b69e1d`,
fixture `7c28a85f77ace417d1071158d68bdc2416082b3e7f8ddb2338bcfa9d4a5a63a9`,
delta `e93c76038faf9e2e6291e3b6688ea30424d562e1d3ca5d76bb53892207ae5b2c`
and BASELINE-ELIGIBILITY.md
`b6ed32634c4bf9976df3cc6bd113ecbbd6e980ca50293c212922a838ee02c6fe`.
The actual diff contains only the recorded baseline additions. Product bytes
are identical to the approved frontend004 product.

Read hhNB.targets and supplied-row correction in attach_internal. They resolve
every complete premise before pure filtering; one missing alias makes a
proof ineligible and removes its supplied effective counts. The source
fixture's captured facts are a, alias, b and pure. Both a-bearing proofs use
[a, alias], whereas the old baseline supplied only a/b. Thus the old rank
baseline did not admit the intended learned a rows.

The correction obtains exact identities for alias and pure from the same
fresh target capture. Alias keeps its distinct saved identity while sharing
a's baseline document, consistent with both names binding ADD_CLAUSES. TRUTH
has a separate document and pure=true. Existing a/b remain nonpure. All
complete dependency identities are now present; pure filtering retains the
intended effective premise semantics.

Pool [a,b], query y, observations, complete dependency lists, supplied delta
rows, authority behavior and the strong assertion V1rank=V2rank AND exact
[a,b] are unchanged. No admission or rank expectation was relaxed, and the
294-check count remains unchanged. The earlier failed epoch stays preserved.
Prior source/resource closures carry forward for the unchanged product.

No native rerun, diagnostic/checker or inventory was performed. This source
review confirms the fixture's eligibility rationale; the coordinated native
run must establish the final assertion and remaining public V2 checks.
