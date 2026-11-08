# Independent capture/codec merge review

Status: READY to install the prepared merged source and the two exact approved
codec fixture files into integration A. No conflicts or review findings.
A has not been edited by this preparation.

A revision: `c28ea7724e588affb1db70a860fb7408e2949f37`.
Merged source SHA256:
`a959f782861c7c0744f9aa6b532e54d123188b3e5789a531efe477ff51a3bed6`.
Exact input, command, output and fixture pins are in [MERGE.json](MERGE.json).

Ran git merge-file -p with current A, the finite A92 baseline and approved
structured codec source `f5b7c53f2e3e8a67e7fe2a1e0a55090c6b26715287927d454af5c6ab372a2898`.
It exited 0 without conflicts. The actual boundary is the two-line
`structure Codec =` followed by `struct`.

Independent byte comparisons prove A's entire suffix from Codec equals the
baseline suffix, and V2's entire prefix before Codec equals the baseline
prefix. The merge is exactly A's current prefix plus V2's approved Codec
suffix. This preserves captured_input/captured_binding_info metadata, eager
public captured_binding behavior and deferred captured document normalization
without modifying the reviewed codec. Input readback hashes are unchanged.

Keep A's current hhLearnDelta.sig, SHA256
`c3a56686278df4abfb325d27d114cb1f3ad1346c6eefd3d14345f54d07cd7acd`.
Its captured_input addition is implemented by the preserved A prefix. The
codec changes keep its existing public API, with private V2 writer,
certificate and format data behind the signature. No datatype or capture
record changed at the merge seam; the only A source changes relative to
baseline are the capture helpers before Codec. No signature adaptation is
needed or justified.

A's focused run.sh and selftest.sml both equal the baseline exactly, so the
approved fixture replacements do not overwrite independent A fixture edits.
Install the exact approved driver `ad1a3e7c3e0994bbc76ee8974e75292588fdf501e2f7a76c50581ef44e81ba90`
and fixture `7c28a85f77ace417d1071158d68bdc2416082b3e7f8ddb2338bcfa9d4a5a63a9`.
The prepared source is [hhLearnDelta.sml](hhLearnDelta.sml).

The 294 public functional result and prior capture evidence remain valid for
their unchanged components. This merge review is source compatibility and
composition evidence, not a new integrated execution or performance result.
No native run, build or runtime copy was performed. Root retains ownership
of installation, commit and the applicable integration/workflow validation.
