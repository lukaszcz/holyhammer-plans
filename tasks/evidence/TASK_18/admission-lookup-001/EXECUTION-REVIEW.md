# Admission lookup execution review

APPROVED for narrow functionality and compiler coverage. RESULT `763d3a65de4793bd0abf189d3b1f03782bc8d695338208726dd593f161dc6852`, source002 `67394e41230654c244ca01fee2f30a4348f6d082f233189e3c24fc9590a88082`, POSTRUN `e41c65ec325ec981d278e1aca352ed760140800d4f3f4543b2e229f23a8c5ee6`. No remaining findings; no performance or Task18 acceptance claim.

Independently read back all 17 INPUTS pins and their identical POSTRUN map, all ten frozen source files, result-linked receipt hashes/sizes, and all 25 retained stage entries (624,016 bytes). Runtime3 hashes are unchanged. Six actual ui/uo metadata hashes match; the three uo records point to the declared original stage. The original temporary directory is absent.

The driver differs from frozen run.sh only at the fixed source directory and retained-stage cleanup trap. Replaying its Python source transformation plus the frozen length injector and signature/source append fragments in an isolated temporary directory reproduces the actual staged SML and signature byte-exactly. No ML or native process was launched by the reviewer.

Actual COMMAND equals STARTED.command; STARTED/EXIT agree on PID3 and exit0 (session85356). GNU time reports 39.80 seconds and 3,803,484 KiB maximum RSS; timeout180 seconds, GC1 and heap4096 MiB remain declared. Actual log contains exactly 327 successful labels. Its ordered first322 match the independently retained combined322 log; the five new labels all passed, including public active/inactive restore, lookup-count reduction, explicit debit parity and interrupted restore recovery.

Native001 RESULT `01940f2ba9fb394d6cbbea55cefe6b483abac7e025c95099b832a23f1de6d40f` remains immutable and linked. Its log has exactly the first325 successful labels and then Unauthorized stale v2 capture; EXIT is1. This is the source001 fixture setup defect described in SOURCE-REVIEW.md, not a production regression or a passing327 run. Source002 corrects only that fixture setup and the independently audited native002 run establishes all327 checks.
