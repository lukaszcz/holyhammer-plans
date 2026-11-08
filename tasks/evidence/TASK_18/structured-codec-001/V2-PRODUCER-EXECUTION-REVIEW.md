# Independent failed V2 producer execution review

Status: VALID RETAINED FAILURE. Build/export and partial E/R production are
supported by the evidence; G/M generation, full producer functionality and
performance/TASK18 acceptance are not established. No retry is approved.

Reviewed producer001 RESULT.json SHA256
`adf48b30e8bbe6f1b56e81a11a35d2140ac0f434226a6bab23d86805db819165`,
SOURCE.json `972247fedbe27ca93c40e3dd55459fdd16cb98986a0527a1c2fb6c7ff6ecb7a2`
and final A `bce9f1a62a1c11d35f9b1e6e0f808c85c3aef9c3`.
The actual default codec is the approved 96f23852 source epoch.

Independently verified the frozen-input seal and all 142 declared input hashes,
the final SOURCE pins, actual 24 retained module files against current inputs,
and retained .sig/.sml against git content at the bound revision. Current A
remains at that clean committed revision. Grant/release/source/runner/commands
and unchanged original observation/theory inputs remain pinned. Actual role
and bridge normal metadata select the retained material sources and final A
modules; the producer body is the unchanged c72a4ba1 epoch.

Verified all declared phase receipt/log/resource/done descriptors, native
receipts against final receipts, started commands against commands.json, and
the completed build/export output hashes. Observed results are:

- build-state: exit 0, 15.851845759s, no timeout/Interrupt/OOM; .done present.
- export-image: exit 0, 1.546275483s, no timeout/Interrupt/OOM; .done present.
- producer: exit 1, 45.047944067s, no timeout/Interrupt/OOM; .started and durable
  native/final receipts retained, .done absent and no successful output map.

The producer log has exactly E 0/32 bytes and R 1024/3140404 bytes checkpoint
markers, followed by the actual
`CodecFailure (Resource "encode v2: v2 scratch")`. With the unchanged checkpoint
sequence, this is the next save at G 4096, before IO publication. Verified
E/R byte lengths, complete hashes and HHDLTA02 headers against RESULT; G.delta
and M.delta are absent. State/executable hashes match their build/export
receipts. POSTRUN hash and current frozen-input readback also match.

The retained .started phase and missing .done prevent rerunning producer or
claiming a completed restart. The failure was not converted into acceptance,
and no new native run, diagnostic, build or qualification was performed by
this review. The bound image is valid historical build evidence; it cannot
produce a future candidate-M trial from this failed epoch because M is absent.
Any corrected source requires a new reviewed/frozen execution epoch.

See [ENCODER-MEMORY-DESIGN-REVIEW.md](ENCODER-MEMORY-DESIGN-REVIEW.md) for the
source-level planning overhead findings. Existing 298 focused coverage remains
evidence for its actual scope, not for this uncompleted 8192 producer workflow.
