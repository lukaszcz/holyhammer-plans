# V2 producer preparation source review

Status: APPROVED static preparation. Final committed-source/final 24 binding
and root native lane grant remain required before execution. No findings.

Reviewed A/.agent-files/task18-v2-producer-001/PREPARATION.json
`dbfebdbbbdc649fcdce0d9eb472e5b1dbfec69af67a6ac9904e9771c4165e101`,
runner `c54f293d6965beff561f13b0b68ba9b92ae045864ccccc869b4c86372b51a3c7`
and commands `a730461a098f71a2533a64c0d829e7c1998cf52b5cac6a57068a61f65945ac9e`.

The producer body is byte identical to the retained original, SHA256
`c72a4ba17b07c21c1bcdb61b7a6df3f828daf2fe9de0da976094fb3cf5ff7b86`.
The compiled role source contains that actual producer and dispatches the
declared producer role, while the candidate branch remains unselected. It
loads the same 279 theories and exact 8192 observation input, uses the same
LIST_CONJ proof construction, feature/dependency checks, observed authority
flow and public D.encode_snapshot/IO.save path. Checkpoints are explicitly
validated and saved at E 0/R 1024/G 4096/M 8192; final active/observation count is
checked against 8192. No input or semantic qualification was changed.

The binder is byte identical to candidate-diagnostic-008, SHA256
`e8222d8ecc9ba808f8dcf3c1e483e986387ae3fc8892e0f5f2838df760d26aa9`.
It requires a final clean committed A revision, verifies immutable prefix
inputs, retains/pins the actual 24 module source/signature/load metadata files,
and seals a single binding. The current A-baseline is provenance only and
cannot substitute for that final binding after default-V2 integration.

The runner's actual diff is limited to three declared output phases, durable
native exit receipt before postguards, exact E/R/G/M count/size/V2-magic guards,
and a read-only completed verify command. Existing source/revision/input
guards, completed-prefix hashes, output hashes, resource/exit checks and
started-phase no-retry policy remain. Postguard failure leaves the actual
native exit receipt and started phase intact; it cannot be silently retried.
The verify route checks completed receipts and outputs without regenerating
states or launching native processes.

Commands use the released coalesced-reader launcher/code-only zero state,
new output paths, declared 4 GiB/GC1 parameters and 600-second phase deadlines.
Normal role/bridge .uo metadata points to the new material sources and final
A module paths; prior executable/state outputs are not reused as producer
outputs. Root must complete the pending final 24 binding after the reviewed
default-V2 source is integrated, then execute the existing phases in order.

No native run, build, diagnostic, prefix regeneration or extra qualification
was performed during this source review. This does not approve produced
checkpoints, full-state equivalence, performance or TASK18 acceptance.
