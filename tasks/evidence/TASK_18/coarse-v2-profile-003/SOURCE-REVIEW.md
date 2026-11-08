# Independent profile003 loader setup review

Status: APPROVED bounded argv correction. No findings. The prior loader setup
failure is closed at source level; actual four-phase profiling remains pending.

Verified SOURCE
`2e6da8b2fc2502a56e076bc7d12bd9d1b552b136dc69c96162fb241b3882f35a`,
all12 declared pins and exact argv delta
`2d3c19ab804f532d5b1a57379ad3886d37b740191b6e1e670d87595b95d8370e`.
Reused the complete001 probe/clone source review and corrected002 analyzer
review, plus retained002 INVALID_SETUP executionf1cd3090. Those epochs remain
immutable.

The build command replaces exactly the former five explicit operands with
five -f/path pairs in the same helper, IO, D, NBData, role order. Each path
appears exactly once; no ordinary duplicate, broad -F, extra object or export
-f is present. Reversing owned003 output/cwd substitutions and removing these
five -f tokens exactly restores all002 commands.

Verified FLAG-PROOFdd007372 and the actual tools-poly/hol.ML source hash.
ConsForced consumes one filename and appends to forced_objs in insertion
order; forced objects retain that order before ordinary objects. The true
flag bypasses check_objpath only for each explicitly forced path. This is the
appropriate loader mechanism for the already authorized, pinned private
sources outside HOLDIR; no relocation or prefix change is required.

All private001 SML/signatures/metadata and002 analyzer/tests/runner/verifier/
semantic map bytes remain unchanged. Explicit private preload identities and
the unchanged whole-expression probes retain their prior source approval.
Normal24 is reused as reference bindingcdda2387, with the actual private
substitution map retained separately. No baseline source copy is performed.
All new declared immutable guards, previous source/failure/binding pins and
fixed M6785fa0b verify.

The new roles directory exists, is empty and writable/searchable; control
directory permissions are valid and no binding/rows exist yet. The unchanged
runner enforces final input sealing, one-shot phase receipts, failure stop and
completed restart verification. Root grant and sealing precede the four
actual phases. This review started no native child, build, source inventory
or new qualification. Any resulting instrumented timings remain diagnostic
attribution evidence, not performance/TASK_18 acceptance.
