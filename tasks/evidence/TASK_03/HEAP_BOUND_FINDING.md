# TASK03 generated selftest wrapper: heap-argument correction

The retained 007 reference `selftest.exe` is a shell script (SHA256
`e79413adf60d81c8c0348a5f73a5804bb02a8ab9af8e0651bd926cf8d252db86`).
It invokes the 007 `bin/hol` with `--gcthreads=1 run --holstate=... selftest`
and does not include `"$@"`. Thus command-line arguments passed to the shell
wrapper are not forwarded to the HOL process.

The 012 semantic selftest and fixture-execution-002 passed
`--maxheap=1024` to that wrapper. Their recorded semantic outcomes remain
historical facts, but those arguments do not establish a 1 GiB HOL heap cap.
They must not be cited as proof of such a cap or as a 1 GiB bounded workload
qualification. No raw evidence, output, exit or timing has been changed. The
actual heap limit for those runs was not measured here.

Pinned `tools/Holmake/poly/BuildCommand.sml` (SHA256
`cf3db7fc6fa92008f7a42c03def6f37afbb318e6c03fb1ebdc8e1dae26c40484`)
emits the wrapper without argument forwarding; its own direct execution path
places `--maxheap <MiB>` before `run`. Pinned `tools-poly/hol.ML` (SHA256
`3052c44a4ae42e808d3bc65a30780a65601a3949a74f2600ca8443eadd7053f6`)
also documents runtime options before the subcommand. A prospective direct
invocation must therefore supply the actual compiled selftest module as:

```text
<007>/bin/hol --gcthreads=1 --maxheap 1024 run \
  --holstate=<007>/bin/hol.state selftest
```

The direct command and exact generated wrapper must be independently checked,
with source/runtime identities and resource evidence, before use. This finding
is a source audit only; it does not itself execute or qualify a bounded run.
