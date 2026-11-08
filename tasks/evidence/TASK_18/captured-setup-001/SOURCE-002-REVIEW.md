Independent self-contained fixture review: approved; maintainability issue
closed, with native001's 33-check execution evidence reusable.

SOURCE002 SHA-256:
`37d4864810ac6d0795ef9ce76a8c9b6df5967c983ff4dadd6308a4426a90acd9`.
All declared pins match. The three product files and selftest assertions
are unchanged from reviewed source001. The fixture now takes its reference
from its own reference directory, with only a configured HOLDIR required;
the driver contains no task-evidence path or HH_CAPTURE_BASE dependency.
Its comment and configuration message are suitable for ordinary use.

The shipped 30,731-byte reference matches the complete original hhNBData
source at A92 commit 92bfb24e97 byte for byte, with SHA-256:
`28dbf9bea8c48a6014723dfb0a80dc6ec774b00e36b2a79aea26f6f765d8e619`.
README.txt identifies its commit, exact hash, purpose and preservation rule.
No external checkout is needed to obtain it.

The Python transformation is byte-identical to the actual native001 frozen
driver, as are the downstream Holmake/selftest commands. All eight prepared
transformed SML files exactly match the retained sources consumed by the
passing native001 run. With unchanged product/fixture inputs and the exact
same reference bytes, this is consumption equivalence rather than merely
similar test outcomes. Shell syntax also passes. No native rerun is needed.

Source001 and native001 receipts remain immutable. Their prior source and
execution reviews remain applicable under this exact-byte reuse proof.
No open finding remains; no performance or full TASK18 acceptance is implied.
