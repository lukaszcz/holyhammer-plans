TASK06 landed in main commit `b286adca1`.

# TASK06 final evidence map — review pending

Validated compiled-source candidate: `5e1ddb7c46e4dc330a23c144c69faeb1cb0cc510`,
tree `3b890f86b76dc35c98cc62d3829353dfecd9660f`; subsequent candidate
checkpoint `3990166a6` changes only the support document. The source-bound runtime is
TASK05 integration worktree `task05-integration-002` at `dcd9219fb`, with
`bin/hol` SHA256 `12773bb444d383c58f6bb187da58d54c1a65eb7e02f513fb5bb03d611caf1777`,
`bin/Holmake` `f3510d1fecdeeddd35dc57b5dcb4ff605060d0254dc1ee3d8242da3989f29bd5`,
and `bin/hol.state` `a554c13e624a19f929c7b5a5330cdbf982d8e0a364afa1932e823d596e92e46f`.
Authorities contain the remaining native, source, tools and generated-input
identities; their paths and SHA256s below are relative to this directory.

- `overlay-integration-001/`: exact normal `bin/build -t
  --seq=tools/sequences/upto-parallel` in private runtime overlay, no synthetic
  selftest target. Child exit 0; strict owner clean, one zero-status adopted
  child, no survivor or timeout; 916.45s. `selftest.log` ran normally and is
  retained with SHA256 `1ad329233b657f76ed0127e8c679dcd72c3d29c3cf2dc6d6ed14c0e74d5b720a`.
  `BEFORE.json` and `AFTER.json` are byte-identical SHA256
  `1ffed9b93929682b8bf5ccdb1cc7baf45b7f7743d0fc68581299fd6d3ef83f21`;
  `UPPER.json` records generated private-overlay changes. E and Z3 frontends
  were explicitly selected; Vampire/Zipperposition smoke checks were skipped
  because absent, optional hhEval and expensive Phase4 integration disabled.
- `full-validation-006/`: independently staged full selftest with test-only
  directory binding and repository-shaped fixture layout. Authority SHA256
  `04960413f529a2a570365cb199b4fa57b75286b95806b15019582b7f4b2c6a76`;
  run completion SHA256
  `ee6b197abed92b2e1c603801c76d8c343ddd2dd219f987e064c106617c24828f`.
  Selftest child exited 0 and required assertions passed; strict owner reported
  survivor-after-leader and 15 adopted children (12 SIGKILL, three zero), then
  final clean group. Their origins are not individually proven. This is not a
  strict-owner pass. The preceding readiness probe and build both passed clean
  strict owners. The same skip limits apply.
- `service-free-final-002/`: sixteen exact candidate support modules staged
  without learning service modules, with namespace/loader graph audit and
  pre/post runtime binding. Real resolver-driven export, prover and replay
  passed with clean strict owner. Authority SHA256
  `7438bfcdbae062ef4ce95f719005efa8889f2590968704d36412f0ca37dca17d`;
  run completion SHA256
  `a52abc94059f257185b6a35f307ac7d02151ab88373176f9075287f8782074f2`.
  The HOL foundation heap and libraries were reused; their existence and
  broader contents are not a claim of an empty foundation.
- `replay-backend-002/`: source-pinned test-only instrumentation records
  arguments then delegates to real named/string reconstruction and
  minimization. All eight assertions passed with clean owner, including
  execution of returned tactics and removal of a redundant named premise.
  Authority SHA256 `ac728baf651b53cd25e6cea41fb057d10a34b4f36aba1f84ed0d70b5a3dcf3df`;
  run completion SHA256
  `f8693d0e7d51e72aac1d3118626c795c11a292bb915e802dc4b5b9d11a121961`.
  This establishes supplied parameter forwarding and successful replay, not a
  measured elapsed-time enforcement guarantee.

The actual service-free user workflow exercised is the candidate's
`hhSchedule.run_in_resolved` with a caller-owned root, ranking, options and
resolver returning exact ordered names/theorems; the retained fixture performs
real export, prover execution and checked replay. The public learning-backed
entry points remain unchanged, and no TASK07 direct selection or service
retirement is claimed. Historical `REVIEW.md` and old scratch diagnostics are
historical evidence, not current acceptance. Failed full-validation, inventory,
namespace and service-fixture attempts are retained beside their corrections.
This map does not itself mark TASK06 complete.

After reviewed space cleanup, the large compiled executables in all six
full-validation stages, including 006, and five generated overlay-upper
helpers were removed. The original executable bytes are no longer available
for direct rehash or exact replay; their recorded hashes, source, descriptors,
raw test logs, authorities and owner receipts remain. See
`retention-audit-001/RECOMMENDATION.md`, `verified-before-removal.json`,
`removed.jsonl` and `REMOVAL-COMPLETE.json` for exact paths, verification and
reconstruction limits. Any rebuild is a new artifact and may differ in bytes.
