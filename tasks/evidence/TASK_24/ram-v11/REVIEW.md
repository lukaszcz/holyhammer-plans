# Independent V11 final-readiness review

Decision: conditional GO to seal the reviewed delivery and run the documented
`run.py verify`. Launch one fresh final cohort only after the complete seal
verifies, the actual execution scope passes the fresh prelaunch capacity and
identity gate, and the reviewed source identities below remain unchanged. This
is not TASK24 acceptance; no V10 or qualification observation earns timing
credit. A monitor or other terminal error must be inspected and retained.

## Checks performed directly

- The V11 qualification result reports PASS, 15 semantic and 15 filesystem
  checks and zero timing credit. Its case order exactly matches the fixed plan.
  I independently checked all 15 case/row, observer and saved trace-audit hash
  bindings and all observer snapshot hashes. Each native and validator has
  exit 0, no timeout, interruption or OOM, and finished within the original
  four-hour deadline. Every saved trace audit reports pass and no errors. The
  stored execution coverage reports 15 HOL, 30 shell and 30 minisat execs.
  I did not independently reparse raw syscall traces or recompute semantics.
- The two current root manifests match their qualification and final freeze
  hashes. The final root has neither execution.json nor started rows. Its
  manifest has 360 slots, 336 candidates across 14 physical method/state arms
  with three of each rotation per arm, and 24 references in blocks 000–007,
  176–183 and 352–359. Candidate and reference revisions are the original
  003065a55e249324f1242a52619dfbb8cf31ee66 and
  cccaa27d7099cbadc886983020cbe745db7793f3. Manifest workload records 279
  theories, 29,376 raw and 27,587 admitted rows, n=128, eight goals and
  E/R/G/M prefixes 0/1024/4096/8192. Heap is 4096 MiB, GC threads one and
  native timeout 600 seconds. The detailed source and numerical checker
  closure still requires the documented final `run.py verify`.
- I reviewed the absolute supervisor and monitor paths and the barrier: before
  run.py starts, the real monitor writes its first journal observation and an
  atomic ready receipt binding both process identities. The supervisor checks
  monitor PID/start ticks and rejects zombie or reused PIDs. The wrapper records
  early monitor exit and allows already started work to finish. A process may
  fail after the final liveness check; monitor and terminal markers must still
  be watched throughout collection. The native-free integrated test exercises
  the real monitor, startup failure and timeout; the separate identity test
  reproduces the old relative-path failure. Logs report 130 full harness tests,
  five monitor tests, three wrapper tests and four delivery tests passing. I
  inspected source and logs but did not rerun the full suite during review.
- The prelaunch gate checks the exact pinned effective resource identity and
  rejects unexpected bounded ancestors, charges non-reclaimable current scope
  usage plus retained V9 roots, and checks both physical memory and tmpfs and
  persistent storage headroom. `launch_scope.sh` runs the gate and supervisor
  in the same scope. The current delivery-seal producer includes both scripts,
  monitor/barrier code and tests. The seal has not yet been created or verified.

## Retention, capacity and limits

The V11 archive receipt reports 2,208,445,381 bytes, SHA256
8fe9b761acc51a678bdd94841aa333a7b8d3d7eeb5ae17165fc2aa6b77ed0b80,
three full byte/metadata comparisons and restored replay exit 0 without new
natives. I checked the receipt and current manifest bindings; I did not repeat
its full archive compare or replay. V10 remains INVALID with one interrupted
case and 359 unstarted. Its receipts report full retained comparison and
extracted replay exit 2, with bwrap/python execs only; V10 RAM copies were
released after retention and V9 RAM roots remain.

Post-producer V11 scope accounting records 33,918,122,720 of 48,318,382,080
bytes. Adding retained V9 allocated roots of 2,625,544,192 and 963,026,944 bytes
conservatively yields 37,506,693,856 bytes. At review, /dev/shm had
35,525,865,472 bytes free, persistent storage had 61,308,715,008 bytes free,
and MemAvailable was 51,521,138,688 bytes. These are not reservations; run the
actual prelaunch gate in the eventual scope and inspect the resulting receipt.
Historical V8 capacity drafts included for the unchanged base seal are not
current resource measurements. No exclusive-host or cold-OS-cache claim is made.

Reviewed SHA256 identities:

- launch_final.py: 4eedda5b4d5850a4223972ab7097ea7e6d015108e8cd213674e0e4b4ca6e6163
- monitor_live.py: d681efb7d8bd5974bb6647333c9711f8e6353adcfc36e75f3023462926224b3d
- final_scope.sh: 8a2c0267fc338ae97ed2a5cb49d57916dd9c6df6ecc85089a09878b315c71460
- test_monitor_barrier.py: 18e58d592110cfbcb09e29b198c7cf49830e1730386eace92302aa93733c859d
- test_monitor_identity.py: 52b6fa6d4f82acf71f0dfb996aba96f15e5765c79024ec8dcbabb19bc66b76c8
- test_final_scope.py: 26f7d19c05d64ac8c3e798fc4f865d3b4fa8ade9e799c8a86a32aea8e6f9d294
- test_delivery.py: 1ee42355492118d1c7dd539c685033bd65399f7eb8dd6ece8208b02535d0bdb8
- prelaunch_gate.py: 5ac39dc78c1810b5d789ebec593b8fdb10bcd5f1c561659d8484b671097c3f8f
- launch_scope.sh: ea7e146238be0b68a0d5c6c2233dfb5a2110201195e7dca49f71b76a67246d72
- seal_delivery.py: f0c0784bf19b69b2fc80a4ce858d3aebcf682ed3a9701f655ae0efdb2f89b043
- qualify_runtime.py: 04dfd417c0041c48252f53d251b8b7ec7773289e22b10bd9776a386077bc6096
- qualification-result.json: d8b5b81c04f4564d83c420db7e06675aa2e3e0fd6e095c90680b1cae73effc75
- qualification-execution.json: 6686616dc1b354a2d49f5d8a204802eb06b4eaa7fd5e038952593a8852dd9729
- archive-receipt.json: 1744d75602e47fb68102359d9e247f53ab90161bb549cfbcdaf485e1eda696eb
- post-qualification-memory.json: 922341eafccf4983f3bb01693989dcb9e05c5a44a421108ad68219b9c0c11185

Bind this review, the reviewed delivery and tests into the final workflow seal;
check all hashes and run the documented verifier before launch. Retain the
original numerical thresholds, reference guards and immutable 24-hour deadline.
Preserve every result; a new INVALID or VALID FAIL remains unaccepted.

## Additional prelaunch condition: outcome-independent retention

The inherited `archive_final.py` handles a complete 360-row valid FAIL only.
It does not establish the required archive and replay path for PASS or INVALID.
Before final launch, implement and review a separate outcome-independent
retention and replay workflow that preserves the actual terminal result and
all available rows, verifies the restored restart without new native or
validator, and binds its source/tests into the final seal. The decision above
is conditional on this outstanding delivery requirement too.

## Independent retention and capacity addendum

The previously noted outcome-dependent archival blocker has been addressed.
I reviewed the revised `retain_final.py`, its tests, the prelaunch capacity
calculation and delivery seal producer. After confirming the final scope is
empty, the retention path snapshots the full evidence directory, keeps the
original RAM root, checks persistent capacity for archive and extraction,
creates and fsyncs an archive, compares it with the originals, extracts to
separate persistent storage, and checks a traced restart against the exact
retained report or terminal stop condition. It verifies no extra execs and
records monitor exit and wrapper error separately from run exit. If replay is
not provably safe it retains the packet and explicitly reports that limitation.
The root remains retained if extraction or replay fails. Post-producer space is
checked both before archival and before extraction. Actual free space is not a
reservation; abort safely if it has changed.

The six retention tests report PASS and cover PASS/FAIL/INVALID, unsafe replay,
live scope, insufficient storage, report mismatch and saved monitor/error data.
The tests mock the trace/replay process. A separate V10 archived INVALID replay
from persistent disk reports the exact retained report, only bwrap/python
execs, zero new natives, and full comparison after replay. I inspected that
receipt, not a fresh execution of the disk replay. A future result still needs
its own outcome audit and retention/replay; monitor failure cannot be treated
as acceptance merely because the candidate report passes.

This addendum supersedes the earlier reviewed hashes for `prelaunch_gate.py`
and `seal_delivery.py` and binds the newly reviewed retention inputs:

- retain_final.py: fbfe2c97129e9df7bb9956ac5457ea42b002213d5d93445c066418a9f6dfc9e8
- test_retain_final.py: 9b9d7a9509613563054b6dca239e31a4d8a671c118b80ac6e1ee1db1a3ca571a
- retain-final-tests.log: d050fbcbccd6ccaa63a3706d6986e97979419fdcdebdcb447cdf77a36600f9db
- prelaunch_gate.py: 24883dc60253b78c4ac0506254f5f18418109c2a3a53985cc4d21a5c6ed7b0fe
- seal_delivery.py: a71ef4ed4fbb5429cb20b8a1c0aba6d5025c253caeb23802f473b7f4dd3c91b0
- V10 invalid-disk-replay-receipt.json:
  3ad38db29178a175b733bfe88c416198ec7006f723306855d2ee1cb3df48ae3a

Conditional GO remains: bind this complete review and the reviewed delivery
files, pass the documented final verifier, then pass the actual execution-scope
capacity/identity gate before starting. The final execution, all reference
controls and independent acceptance/retention audit remain outstanding.
