# QUse weak-owner repair source and execution review

APPROVED source and focused saved-state evidence; no unresolved findings.
Productc698801695d6618ff77110e0592bb78a022f8e1a21d826709e35dd8832b78889;
patch73fb377bce96af9a9da9570ab19853c9be91eb40e6f9398714472d915ae1e3a7;
final identities063011c034bced97f48f7f1786efd65669e829b981bd38519d0d1667952aafb2;
results974360157314a1f530e10e48f060f3cad2ad9d17dfef7bfd71afb140da17ada6.
All15 declared source/runtime identities independently match. Baseline crash
and earlier private-harness failures remain explicit; no production runtime
or complete normal-workflow pass is inferred.

The old typed Weak use was legal. Official v5.9.2 [Weak implementation](https://github.com/polyml/polyml/blob/v5.9.2/basis/Weak.sml)
accepts optional ref targets, collects targets without other live ownership,
and defines touch as a compiler liveness operation. It does not prohibit
ordinary weak-cell mutation. Saved/executable refs are documented as
permanently reachable. [GC mark implementation](https://github.com/polyml/polyml/blob/v5.9.2/libpolyml/gc_mark_phase.cpp)
scans permanent mutable regions as roots. Exact fetched sources/hashes are
retained in provenance/SOURCES.json. These facts establish the ownership
contract; no particular failing RTS instruction is claimed diagnosed.

The minimal fix replaces one saved weak cell with an ordinary optional
weak-cell holder. Every deferred installation allocates Weak.weak(SOME token)
once; explicit revocation drops the holder and no weak cell is manually
retargeted. Installed callback/holder/token cycle and pointer-identity check
are unchanged. The registry strongly retains only the weak cell, not its
owner. Dead callback cycles remain collectible; live callers retain their
token. Observed replacement/NONE, explicit Eager and unobserved exact-bundle
ABA semantics are preserved. No strong global cache, scope registry, public
API, source delivery, exception-order or GC-test change is introduced.
Installation remains under the existing atomic transition; there is no
new published half-registration.

Independently checked actual archived source inputs against before/post
manifests and actual W product. Private namespace harness first compiles the
actual QUse source, proves observer ref differs from the preloaded binding,
and uses original eager QUse declaration boundaries to enter later dynamic
helpers. Thus tests exercise new code instead of stale heap bindings.
Unmodified maintained bulk/passive/observer tests and three actual observer
module bodies match A exactly.

Decisive saved controls (actual A executable/state0, distinct serial save/load
commands with PID/status records):

- Old private QUse saved initially NONE: save0, child SIGSEGV(-11), matching
  the cleared-owner trigger; status04f7b52e19777fdbb49d1a78ee7fe4e8877bfdaca0446674d4db452afd87d691.
- Fixed initially NONE: save0, child0 and all35 unchanged bulk checks;
  statusdee9b9a9620a0f1c8154cf4a57f96409640294f0e23b3877204dd88d9aab9240.
- Fixed saved LIVE: save0, child0; saved use/deferred behavior, exact-bundle
  ABA, explicit Eager revocation, NEW post-resume dead-target collection and
  NEW live-token GC pass, followed by all35 bulk checks (40 labels total);
  status32e9bcc83da3b3bde371b81731d14233572b775d9bb650955f66014c6c886671.

Saved targets are not falsely required to become collectible; the new
post-resume target supplies that assertion. Source before/post and consumed
heap hashes agree for every saved phase. Own generated heaps were deleted
sequentially after recorded readback, with source and heap metadata retained;
this review does not claim current saved-image byte retention. Actual child
logs plus commands and matching source archives support the reported runs.

Four further focused cases return0 with raw labels17/4/9/2 (including private
binding markers): passive, observer-limit, observer-chunk and coalesced
observer failure. Their source/post hashes agree, and actual new QUse plus
freshly compiled unchanged observer modules are bound. No native process or
duplicate probe was run by reviewer; official source reads and readonly
analysis only.

Dependency scope: hol.ML explicitly loads poly-init2, which loads QUse.
state0/min built --poly from bin/hol, numheap from state0, fullstate from
numheap and later learning/runtime children therefore need corrected
bindings. Other five embedder entries use poly-init/HOLSource/hmcore without
QUse; their unchanged binaries are reuse candidates after exact input proof,
not automatically invalidated. Application partial passes remain evidence
for recorded runtime only pending affected-path assessment. Existing common
prefix four-preimage reuse proof is invalidated for changed QUse and must
be refreshed by affected runtime construction, without new corpus/16-arm
qualification. Final workflow and full57 acceptance remain pending.
