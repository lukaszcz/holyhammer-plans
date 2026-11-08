# Independent checked-replay source review

Status: no blocking findings; approved for controlled integration and the
ordinary focused V1 compilation/regression checkpoint. Actual native
compilation/execution remains pending. This does not approve a V2 frontend.

Reviewed the finite frozen source in
`.agent-files/task18-v2-replay/.agent-files/v2-replay-001/` against replay seam
`dc5b4bcf4d3a1285913ad85da850f4d5359640c8b88005c0b978fd0e80d0c237`.
Fragment SHA256:
`f4712314ab12e2afb4f1070f611b535b88ca64a76f38b19df16d29b554118a1f`.
Overlay source SHA256:
`19829269f47b92a9c53037aef18bf6934c2a5386d83d28cf6eabe323d990430e`.

## Semantic and resource preservation

The checked-row type preserves original observations, optional projected
observations, source-indexed effective premises and canonically indexed full
premises as distinct values. source_id_count sizes staged_by_source;
rebound_id_count sizes seen_premises; rebound_intern remains the exact
ordered canonical identity map. The V1 adapter supplies precisely the old
string-table dimension, rebound counter and map value. These local decode
refs cannot be changed by replay callbacks, so taking their values at the
adapter introduces no changed staging behavior.

Independently removed the two current calls and reversed exactly the three
dimension/map substitutions. The resulting 9297-byte body is byte identical
to the original, SHA256
`f2e452ec8b5883edad7ab3e0d0b8b13296b8e9a3509e8f69dc6dde7d960c9a3f`.
This preserves all restore-work and semantic-quota checks, inert and active
fold order, duplicate/provenance handling, effective count increments, DF
first activation, full-premise membership charging, source-key tracking,
witness construction and immutable freeze order. Codec.Loaded is unchanged.

The current callback runs before temporary hook installation and after the
existing Exn/Thread_Attributes scope has restored codec_restore_step. Either
fence can abort without publishing a partial Loaded value. Interrupted replay
still restores the old hook before rethrowing. V1 passes literal
`fn () => ()`, introducing no new V1 validation or public debit.

## Independent evidence checks and remaining scope

Verified all finite seam, fragment, overlay and preprocessed receipt pins.
Independently reconstructed the complete original source from the extracted
overlay and adapter, byte for byte. The entire V1 parser prefix is unchanged:
grant_incidence, trailing-input, used-string and used-descriptor checks remain
before the adapter. The production signature and legacy195 selftest are
byte identical to the frozen seam.

The only driver edits adapt the two array-dimension anchors and their
fixture replacements; reversing those edits reconstructs the driver exactly.
Independently exercised only its finite Python/text preprocessing in a
temporary directory and matched the recorded preprocessed signature/source.
No SML, HOL, Holmake or native regression process was started in this review.

Private CheckedTable construction remains a trusted frontend seam: later V2
integration must establish ID bounds, exact per-source target consistency,
rebound ordering and complete neutral/live validation before construction,
and supply its actual context/generation/namespace callback. Those obligations
are not discharged by this V1-preserving extraction or its pending195 run.
