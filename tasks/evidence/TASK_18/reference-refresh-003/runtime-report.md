# Neutral clock runtime qualification — engineering-001

**Narrow runtime qualification passed. No timed matrix was launched.**
This is not benchmark launch-readiness, a latency result or engineering acceptance.
Both prerequisite audits were read before setup. No predecessor source or receipt
was edited. Candidate template bytes remain unchanged.

Retained root, relative to `.agent-files/`:

`artifacts/task31/reference-refresh/engineering-001/`

## Runtime and source identities

- `work/candidate/`: donor `/tmp/holyhammer-task18-repair` copied without
  `.git`, `.agent-files`, scratch/state outputs, locks, build logs or test
  executables. Ordinary object manifests and the complete saved-state stack
  are retained. Historical absolute source symlinks point inside the copy.
- `work/ordinary/fixed-theories/`: all 2,995 ordinary attachment files extracted
  from reference-audit-003's hash-verified public archive and individually
  checked against its original location manifest.
- `work/reference-graph/`: independent pinned reference graph copied from
  reference-audit-003, object edges relocated, source bytes unchanged. Native
  loading needs the additionally materialized `.hol/objs` layout; the original
  flat preparation alone is not runnable. All four differing pinned files
  (mlFeature/smlRedirect implementation/signature) remain independent of the
  candidate. Fresh-process checks confirm the actual compiled source paths for
  mlThmData, mlNearestNeighbor, mlFeature and smlRedirect, with no product
  service modules before or after loading.
- Shared executable: `work/candidate/bin/hol`, SHA256
  `c1456e024baf299e1b0d9ce252a59ec6e2720ec89f9959bd9bfcb974b82967a1`.
- Reference entry heap: **ordinary** `work/candidate/bin/hol.state`, SHA256
  `1efb3df70958a02580c0c139dfba10c472b972252ad4520585e5ecf425f2604d`.
- Candidate entry heap: `runtime/candidate-clock.state`, 8,003,390 bytes,
  SHA256 `b624be3e405f1b64c4f683ac20bc8ce5f917fd0e8998475bcf992b1d03d8f241`.
  Neither the reference nor candidate uses the donor's former child image.

The three ordinary ancestors are bin/hol.state0,
src/num/termination/numheap and bin/hol.state. Builder hierarchy output is in
`work/candidate/src/holyhammer/runtime/.hol/logs/holyHammer.state`.
`runtime/closure.json` records their exact original aliases, retained paths,
hashes, ELF-library paths/hashes and unchanged CodeOnlyStart/End/Holmakefile.

Only copied hhDeltaContext.sml was instrumented. Its original bytes were first
checked against both donor and git fc999e037, SHA256
`c6606f971afb03e5c5b1efc2fc25a623cf08a0babb2e50d2d0b3eb5da1479eec`.
Instrumented SHA256:
`7e4abcddf7614de11bb088611c07c69d5a41c1ae17efbfd227dd6cb89045b1e0`.
Exact inverse reconstruction passes. Original, instrumented source, unified
patch and exact hash-matched builder script are retained in `runtime/`.

Bootstrap timing starts immediately before originals and ends before
initial_reader, including eager witness/index work. The image preserves its
positive construction duration (0.001332 seconds in this build). Hook timing
starts only after the original reader returns and covers witness/index
installation; seconds and calls accumulate. Private outer-scope references are
exposed only through the read-only `HHRefreshClock.snapshot` projection. It
performs no IO, capture, selector work, lazy setup or forced GC. Existing code-only
context/library/model guards are unchanged and passed during image construction.
No corpus, checkpoint, feature population or selector model is preloaded.

## Sandbox and runnable paths

`run.sh` is the new wrapper. Root and predecessor/reference material are mounted
read-only; candidate aliases resolve to `work/candidate`. All non-device writable
mounts (including /tmp, HOME, cache and scratch) are backed by this epoch. No
predecessor output directories are created. A final namespace probe writes temp
and cache files, checks each alias by inode, and checks read-only predecessors;
its full mount table and output are retained in
`qualification/namespace-final-write-isolation/`.

Actual native commands, arguments, cwd and HH18 environment are preserved in
each `qualification/*/started.json`, with stdout/stderr, time and exit receipts.
`runtime/commands.json` collects them and distinguishes future driver commands.
All native launches used this epoch wrapper. Image construction used copied
bin/Holmake in copied src/holyhammer/runtime. The reference tests used the same
copied executable but its ordinary bin/hol.state, never the clock child.

Both future driver object manifests are staged under `driver/.hol/objs`.
`driver/candidate.sml` equals candidate.sml.in exactly, SHA256
`8dd33293d8dc68e8a7a6ef8b563b332e6a315b20674f02bd9c51a8a10968a4ee`.
`driver/reference.sml` is the already-generated reference-audit-003 source,
SHA256 `9c09a430e9d3dbd73cdc0d72cee9fdc203c879284c3ecc6eb0ae238855ea7e01`;
it is not the unexpanded template. Reference launches require
HHREF_MODULE_PATH to name this epoch's work/reference-graph.

## Passing coverage and retained failures

Native checks passed with fixed min=max 4096 MiB, one GC thread and serial
fresh-process execution (image construction retains the existing 2048 MiB
builder recipe):

| Retained qualification | Assertions |
| --- | ---: |
| neutral-clock-v3: saved bootstrap, empty code image, inert snapshots, hooks | 4 |
| runtime-selftest: original runtime/redirection/all-method isolation checks | 12 |
| pinned-reference-selftest-v2: literal scores/ties/dependencies/namespace | 12 |
| lifecycle-00 through lifecycle-10: full 11-step public workflow | 117 |
| hook-reader-boundary: original reader deliberately delayed by 500 ms | 4 |
| reference-ordinary-closure: ordinary graph and actual pinned source paths | 6 |
| **Total valid native assertions** | **155** |

The lifecycle workflow includes empty persistence, actual uncached E ATP plus
kernel-checked replay, exact restart state/rankings, duplicate delivery, local
updates, failures, unsaved reset, reset+save, unread FIFO and NUL-path isolation.
The boundary test charged only 0.000119 hook seconds despite the 500 ms original
reader delay. These are qualification checks, not matrix measurements.
Seven Python-only tests cover lossless/inverse instrumentation, fail-closed
source needles, read-only API, immutable completed/failed attempts and wrapper
write isolation. Final source files have no tabs or trailing whitespace and
fit within 79 columns.

All setup failures remain visible, never replaced:

1. `build-clock` stopped in bubblewrap before any HOL/build launch: absent alias
   destinations could not be created on read-only /tmp. New /tmp maps to the
   epoch's work/tmp. `build-clock-r2` then passed.
2. Initial clock qualification lacked a local object manifest and accidentally
   resolved an inherited AI selftest. Its six OKs are **not clock evidence**.
   It produced no saved image and is excluded from the table.
3. Initial reference qualification found no selftest.ui. The first absolute
   clock correction also failed before assertions because HOLFileSys requires
   `.hol/objs`. Explicit object layout/absolute module paths fixed both.
4. Final containment review replaced the cache tmpfs with epoch-backed storage.
   Scratch mapping, code, heaps and all HOL inputs are unchanged. The new
   namespace proof qualifies this mount-only correction; passing runtime
   semantic tests were not needlessly repeated.

These are setup/test attempts, not started matrix rows. Relevant receipts and
correction reasons are retained. Earlier unchanged candidate foundation tests
may be reused by their identities; no new broad receiving-checkout build is
claimed or required for this clock-only copy.

## Restart, retention and remaining work

Use read-only restart, from the receiving checkout:

```
python3 -B .agent-files/tasks/evidence/TASK_18/reference-refresh/runtime.py \
  verify --epoch engineering-001
```

Verification checks exact inverse bytes and sealed source/runtime/receipt hashes,
preserves first receipts and launches no native process. Do not rerun prepare,
build, qualify or audit over this completed epoch. `handoff.json` records the
first closure seal; `handoff-v2.json` supersedes it only for the final cache
containment/tool-formatting correction. Earlier seal/receipt bytes remain intact.
Tools, setup logs, failed attempts, commands and all native outputs are retained
under `.agent-files/`; this is local retention, not off-host backup.

No benchmark driver was executed. Independent full-corpus/state/ranking fixtures,
relocated theory path lists, controller/checker qualification, resource/budget
freeze and the timed matrix remain the parent task's work. Neither this report
nor a passing runtime receipt authorizes those trials or claims latency success.
