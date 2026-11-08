Frozen preparation reference

hhNBData.sml is the complete, unmodified source from HOL commit
92bfb24e97a69b0c03f2793bea3a87e34a13abbc, before captured metadata reuse.
SHA256:
28dbf9bea8c48a6014723dfb0a80dc6ec774b00e36b2a79aea26f6f765d8e619

The focused selftest transforms a private copy into hhNBDataReference and
compares the new preparation with its original demand, fallback, counts,
features and errors. The numeric implementation and captured_binding API
are shared. Fixture-only counters are added to both private copies.

Keep this historical oracle unchanged when editing current hhNBData.
run.sh obtains it from this directory; no task evidence or external
reference checkout is required. Set HOLDIR to a configured HOL installation.
