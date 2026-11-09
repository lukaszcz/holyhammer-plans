# Merged emitter/source-index source review

APPROVED source composition; actual merged focused run is a separate gate.
COMPOSITION8e182ed96368d735e5c4ad494f3da63bc075a4036d9d5ee8722e0d19f161a481.
Four actual A source hashes match this manifest; D is
746b374b3003e758c1c6bac12c2fbce5b59e3c5a91d3975a27a674fc4a7b31c5.

Independently reconstructed three-way merges from exact da7053a8 base and
approved component files: production D and run.sh are byte-exact clean
merges; checked injector is byte-exact emitter component. The sole selftest
append conflict preserves both sides in order (emitter queued-close test,
then four source-index labels), with only an extra blank separator. No test
body, predicate, quota or exception policy is removed or weakened.

Reuse emitter reviewb84ab029 and source-index review4f022b3a. Source-index
reservation occurs during replay after oldview/cursor close, so it uses
actual remaining same-meter room and can independently deny to old fold;
no changes to the conservative emitter preflight or retained metadata.
Both helper paths preserve the one identity/admission engine and exact
canonical order. No overlapping product hunk, loader/API change or new
concrete interaction issue was found. Final full400 checks are source
composition only until root's affected normal workflow executes them.
No native/build/qualification or broad inventory was run by reviewer.
