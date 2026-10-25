# Launch-ready controller integration — benchmark-003

**Prepared and read back. No native HOL, build or matrix was launched.**
Candidate remains `aa88cdfe87b14ef4dd166fa2e37172c5f9c0a5dd`.
No semantic checker, fixture, checkpoint, ranking algorithm, native receipt,
qualified runtime or historical failure log was edited.

Final paths, relative to `.agent-files/artifacts/task31/reference-refresh/`:

- **Materials:** `controller-materials-004/`
- **Prepared, NEVER STARTED benchmark:** `benchmark-003/`
- Runtime: `engineering-002/`; runtime seal: `engineering-002/handoff.json`
- Semantic preparation: `semantics-native-010/`
- Fixture: **`engineering-002/qualified-fixture.json`** (not under work/)
- Final semantic/source seal: `engineering-002/qualification-seal-v2.json`

Authoritative final preflight manifest:
**`.agent-files/tasks/evidence/TASK_18/reference-refresh/launch-preflight-003-v2.json`**.
It contains exact executed materialize/prepare commands, future commands,
all 57 expanded child/validator argv/cwd/env and identities, clocks,
resource checks, source/runtime/fixture hashes and remaining gaps.
`controller-integration-seal-003/manifest.json` retains source/test/log identities.

## Completed workflow and repeatable readback

From the receiving repository root:

```sh
H="$PWD/.agent-files/tasks/evidence/TASK_18/reference-refresh"
B="$PWD/.agent-files/artifacts/task31/reference-refresh"

# ALREADY SUCCEEDED. Exclusive operations: do not rerun on these paths.
timeout --signal=TERM 1500s python3 -B "$H/screen.py" materialize \
  --runtime "$B/engineering-002" \
  --runtime-seal "$B/engineering-002/handoff.json" \
  --qualification "$B/semantics-native-010" \
  --fixture "$B/engineering-002/qualified-fixture.json" \
  --qualification-seal "$B/engineering-002/qualification-seal-v2.json" \
  --out "$B/controller-materials-004" --epoch "$B/benchmark-003"
python3 -B "$H/controller.py" prepare \
  "$B/controller-materials-004/config.json" "$B/benchmark-003"

# Safe read-only restart, no child launch or expensive algorithm replay:
python3 -B "$H/screen.py" verify --materials "$B/controller-materials-004"
python3 -B "$H/launch-preflight-003.py"
# Optional NEW exclusive report: append --output "$H/NEW-preflight.json".
```

`launch-preflight-003.py` forbids Popen, verifies every frozen material/epoch
file and actual external host dependency, the final qualification seal,
current semantic source identity, original/new native receipts, exact
per-arm rankings/snapshots (including empty MePo), actual expanded wrapper,
ordinary/reference heap separation, driver manifests, bool namespace setup,
all commands/environments/checkpoints/exports, zero starts and projected
retained-output headroom. Successful final readback is
`launch-preflight-003-v3.log`; the earlier `-v2.json` is the final JSON name.

## Fixes and regression coverage

1. `screen.py` binds CURRENT `semantics.py` to fixture `checker_sha256` AND the
   v2 seal's external/retained checker identity. The older preparation checker
   is retained unchanged under `qualification/prepared/preparation/semantics.py`;
   the consumed version is separately frozen as `qualification/semantics.qualified.py`
   and in implementation/tools. No false staged=current requirement remains.
2. The full read-only oracle audit runs ONCE; its just-verified rankings are
   passed to candidate parity and fixture comparison. Final materialization
   completed in about 128 seconds under the 1500-second monitor. All 128
   comparisons and complete state projections passed; no native replay.
3. Wrapper ELF dependencies are discovered transitively from actual host ELF
   metadata, not hard-coded x86 paths. This AArch64 host needs tinfo, cap,
   selinux and pcre2 as well as loaders/common libraries. No ldd/native child.
4. The reused oracle retains ORIGINAL n007 process receipts and original
   manifest, not the nonexistent, unlaunched n010 oracle label. New candidate
   receipts still come exclusively from engineering-002/n010.
5. `controller.py` accepts a legitimate empty ranking. All four independent
   MePo `bool/BOOL_CASES_AX` rankings are exactly `[]`. Missing/non-list values,
   empty names and duplicate names still fail. Every public call still has to
   match its exact independent oracle, including `[]`.

The v2 qualification seal predates the controller-only empty-ranking fix.
Its original controller bytes are still verified and copied from
`retained-sources-v2/controller.py` into `qualification/controller.qualified.py`.
The CURRENT controller is independently frozen in implementation/tools and
manifest identities. `screen.qualification_seal` explicitly accounts for this
ONE integration-source supersession; current semantic code MUST still equal
both fixture and v2 seal. Other sealed external evidence must still match.
Do not use the historical `qualification-002.py verify` live-controller hash
as the final integration readback; use the command above. The historical seal
and its original controller bytes have not been rewritten to hide the change.

## Commands/clocks/public behavior before launch

- 57 distinct serial processes: 48 candidates, nine natural reference kNN;
  reference blocks before, between and after candidates; rotations 0/1/2.
- Candidate heap is the qualified `candidate-clock.state`. Reference uses
  ordinary `work/candidate/bin/hol.state`, never the clock image. Same executable,
  fixed min=max 4096 MiB, one GC thread; candidate public driver unchanged.
- Both global drivers open boolTheory during charged setup before imports.
  Candidates call public `hh_learning_load` once with ORIGINAL E/R/G/M files,
  then public `select_current`; ordinary arms skip learned acquisition.
- Parent cold: launch to flushed public-first plus saved bootstrap.
  Postload cold: launch to entry + setup + bootstrap + hook + post.
  Restore/rank are inside post, not charged twice. 20x8 individual warm calls;
  no GC subtraction, hidden prewarming, per-goal batch division or retries.
- Reference graph is pinned; full actual corpus is exported after timing to
  a unique writable slot directory. Validator uses independent retained
  fixture/corpus, not candidate replay. Drivers and all .ui/.uo files are frozen.
- Every slot has a fresh private writable row namespace; all payloads,
  historical aliases and predecessor installations are read-only.
- Child/validator deadlines <=600 seconds and remaining whole-epoch budget;
  hard serial budget 4200 seconds; RSS <=8 GiB. Future latency success is NOT
  inferred from qualification or synthetic clocks.

## Storage and identities

The first final readback had only about 11 GiB free. Fixed successful-output
projection (all learned snapshots, deliberately overcounted rankings, nine full
reference exports, plus 1 GiB metadata reserve) is **4,620,054,625 bytes**.
That would risk crossing the mandatory 8 GiB floor.

`dedup-retained-003.py` exclusively hard-linked 25,378 byte/mode-identical
immutable final material/prepared pairs. Only `controller-materials-004` and
`benchmark-003` directory entries changed; no logical retained file, historical
attempt, failure log or external/live source was removed or linked. Native
sandboxes cannot write these shared assets. This is local storage retention,
not independent/off-host backup. Post-dedup byte readback passed. Do not edit
immutable files in either root: they share storage.

Final readback: free **17,426,157,568 bytes**, available memory
**80,056,905,728 bytes**, projected free after output reserve
**12,806,102,943 bytes** (>8 GiB). Resources are dynamic and checked again
before every child. Dedup receipt: `retained-copy-dedup-003.json`.

| Identity | SHA256 |
| --- | --- |
| config.json | `7b5d5c856e9c617d7853d35048e1fe973f23b7bc2eb09c629b94cdcf9fb188fc` |
| prepared manifest.json | `2017c402f844563f237eb42cc4e23be10e23fc7a0385be1e9969ff426192a547` |
| qualified fixture | `8708c4cb094c6dd6c6d008111ed69655a3170024cfb761da85222e86f63b2fd8` |
| consumed semantics.py | `6318db85bfb06286de96e9ccf2f6a8d56f6b86f46ee58ec0843d61397b20c332` |
| v2 qualification seal | `db77819b7891ae15b9a097e0dd752344ed96c8b10caa0ed21b8b4134291cb343` |

## Acceptance and preserved failures

- `all-tests-003.log`: **92 tests pass**, covering source supersession,
  seal/fixture/preparation/retained-source drift rejection before output creation,
  original-oracle receipts, exact empty MePo, all arms/rotations, state/capture/
  hook/restore/call mutations, clocks/deadlines and no-retry semantics.
- `controller-synthetic-003/verification.json`: all 57 fake children and
  validators complete; completed restart launches zero children and leaves
  every first receipt byte unchanged. Synthetic latency is NOT a matrix result.
- `screen-materialize-004.log`, `screen-readback-004.log`,
  `controller-prepare-003.log`: real materialize/readback/prepare succeeded.
- `bash -n screen.sh.in` passed. No compiled product source changed: no build.
- Original `screen-materialize-002.log` is untouched; SHA256:
  `49e19b0fe4acbcf0c723682116a1e5e415b7967bc2b40eb368c7a29d925db1fc`.
  `screen-materialize-002-v2.log` retains the architecture closure failure;
  `-v3.log` retains the nonexistent reused-oracle receipt failure.
  Partial `controller-materials-002/` was never reused. Complete but superseded
  `controller-materials-003/` and failed `benchmark-002/` preparation remain.
  `controller-prepare-002.log` records the empty-ranking rejection. Hence final
  fresh suffixes 004/003. Neither benchmark epoch has any native starts.
- The audit script's initial false match of shell `args[@]` as a placeholder
  is retained in `launch-preflight-003.log`; the bounded corrected audit passes.

## Remaining gaps and separately authorized launch

**No remaining configuration/preparation gap.** Separate native launch
authorization and actual 57-row native semantic/resource/latency acceptance
remain. The new final wrapper was statically/read-only checked, not natively
executed (as instructed). No matrix result or runtime prediction is claimed.

Only after separate launch authority, from the same unchanged checkout:

```sh
python3 -B "$H/launch-preflight-003.py"
python3 -B "$H/controller.py" run "$B/benchmark-003"
python3 -B "$H/controller.py" verify "$B/benchmark-003"
python3 -B "$H/controller.py" normalize "$B/benchmark-003" \
  --output normalized.json
python3 -B "$H/checker.py" "$B/benchmark-003/checker-manifest.json" \
  "$B/benchmark-003/normalized.json"
```

Do not prepare again, relocate paths or mutate tools/frozen assets. A started
failed/interrupted row invalidates that epoch; never retry/filter it.
Completed `run` is read-only and launches no child, including validators.
`normalize --output` is exclusive and must not overwrite an existing report.
