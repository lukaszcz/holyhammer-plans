Independent review: **PASS for the bounded D source/functional repair. No
unresolved findings.** This is not performance acceptance or TASK18 completion.
Combined integration, public restart/REPL and engineering gates remain pending.

Reviewed commit `f2b3c1a776d8cecc34c875455fd3a2b9b25bfcdc` against the selective
baseline `c8bad7f91288c98ed16cb429c0262da8c8f09429`. Apply only the five declared
file deltas, not the sparse worktree branch wholesale. Review followed the
repository instructions, holyhammer guidance, TASK18 and the current design.
No reviewer build, native test, profiling or qualification run was launched.

The product removes the unused virtual cursor machinery and uses the existing
logical_size pass in both modes. Comparisons use complete canonical strings;
layout, control collision, source/payload/output/work/depth checks remain on
the existing path. Checked identity representation, mixed Text behavior,
authority/context/namespace fences, stamps, old-format handling and fallback
remain unchanged. Final checked owners retain immutable strings and receipt
metadata; the materializer closes after checked-row callees unwind.

The checked-mode receipt reserves the same F = 8192+32+8*(nb+nd). Its close
transition masks interruption, refunds once and marks ownership closed before
restoring caller attributes. Constructor and unpublished failure cleanup retain
the existing unwind boundaries. Admission keeps the already-live materializer,
row fees and full planning/node maxima; it removes only absent cursor storage.
The conservative admission is F+max(P,R+P), with no cap increase or reset.

Neutral graph collection retains only type IDs but still traverses every term
and type edge, with the original marks, references, depth and work checks.
Retained type postorder is unchanged. Arity registration consumes that list;
scope and hypothesis ordering still run on the complete graph. Live activation
still requests all nodes. Planning/node peaks come from the unchanged full
render walk, so smaller neutral lists do not understate later live workspace.

Fixture adaptations target actual direct comparisons, emission, materializer
close and receipt refund. The frozen original renderer/walker remains unchanged
(`bc82ddb25edb97b6e24fbf7f375327a0fff5ff0e38f9ed8b1da50a89eac3d886`).
The new neutral test compares against its filtered all-node result and checks
order, full walk debits, exact list fees and interrupted retry. The receipt
test checks exact/idempotent refund across a queued interrupt. Existing tests
cover quotas, first causes, failure atomicity, mixed identities and live fences.

Actual execution was checked from primitive exit receipts and logs, not merely
the RESULT status. codec-003 exited 0 with 402 OK lines (400 existing plus both
new checks); its CRC/compact-owner save and restart children each exited 0 and
passed two checks. setup-001 exited 0 with 51 OK lines and the explicit
CAPTURED_SETUP_CHECKS 51 marker. Commands use /tmp as cwd and the ordinary A
runtime with explicit HOLDIR/hol.state. Runtime identity reuses the already
reviewed normal008 runtime-final.json pin
`e1460761544dce15726aba0c28454e0ed79d8371b43b92bf9203ffa13a7c90a0`.
No private public-restart run is required: root reserved that combined milestone.

Both fixture failures remain failures. codec-001 exited 1 after 400 existing
checks because new assertions were outside their local scope. codec-002 exited
1 because the two new helpers were absent from the private signature. The
assertions were moved inside the scope and both signature declarations added;
codec-003 exercises the corrected complete fixture. Neither correction changes
product logic. Original sources, logs and exits are retained through PATHMAP.

The review's documentation finding is resolved: current DESIGN now describes
direct canonical comparison, receipt F, live materializer/row accounting and
type-only retention; its SHA256 at review was
`56aa01ae579083a8349d6eafcfe9699cfa9fbe026088c790f614bfa8bf23bffc`.
The stale product discard-cursor comment was also corrected. No other valid
source or functional finding remains open.

Final retained metadata and changed-source/readback pins were checked. The
retained generated codec/setup ML, signatures and selftests match the actual
consumed stages. No heap or binary copy was needed for this review.

| Artifact | SHA256 |
| --- | --- |
| HANDOFF.json | `75d97b08fbd6caab92597a26b633a756209a6108acb44cc505b2f03f32a742ba` |
| RESULT.json | `c32c4f632c5214f8bd88bdd018d738d583894ea5df8f54635fa222427f306ea3` |
| CHANGE.patch | `2a28834c2f447e9741abdc76e2b9c82e3e827b9665573dd62ffa30fa6ffd351a` |
| PATHMAP.json | `20ad6fe230e644444ffb6c3c4ccd727f1ec36f505bc39372230816b839793970` |
| controls/SOURCE-003.json | `0ecd07505e2f322eba78a69d32f9a6697b89a3dccb45a89d7147410fbe692e6d` |
| source/src/holyhammer/hhLearnDelta.sml | `d0a04b9298f4a8ef6e6885abcab74a1f91d89e0e68066c43b30c2b6aec684f9b` |
| stages/codec-003/hhLearnDelta.sml | `53fe09761554170908851bd0278a2d67969332350e42ef16b01fb9aeb22aedd5` |
| stages/setup-001/hhLearnDelta.sml | `9bb73d92082c1411491e7d46c589cb832bafe805503d9bdbcadfb36fc4d8a5b7` |
| raw/codec-003.log | `ab5c83134157bcc9f55069e4fd4a22b1c7892b9e03e6871b978103d35bbce30a` |
| raw/codec-003.EXIT.json | `f4c42858ed6e58ffb6158684bbfe26cedfe6421a9dd544cd2af1942405eaf9e5` |
| raw/setup-001.log | `a1752e84979a99a19e8118563002cd9b411c609372ae23124de94c7ba9dcd8f3` |
| raw/setup-001.EXIT.json | `b0f24c83e5f1e977e88b067742c445d96967d06cf8015870abe998507068f868` |

Review completed 2026-11-09 by independent reviewer normal008_review.
