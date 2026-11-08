# Persistence format documentation review

Status: APPROVED documentation-only fix. No findings; no build/native check
is required for this text change.

Verified DOC-SOURCE.json
`7d4f176ff7e3a0b865d9590c3c323c77094bb2c39ca4c9a57c7058e9f9420bb3`,
README `877bf95ed861d99341c2472be448078080a70545c9385357a5f2b22ed8d19d43`,
patch `068dc5273346e74148a6c9704c5f0ba9c3932949ed82681ffc33fa4821ca7e5b`
and exact A bce9 baseline
`1b3dd6c4175da7e0b12b74d5916b90c9806431fd6c22d38e10f281f71a31734c`.
The original independent helper fixture manifest/hooks/append remain pinned
and unchanged.

The new text accurately distinguishes the fresh HHDLTA02 default, decoding
both versions and preserving loaded V1 bytes without automatic migration.
It describes the unchanged common outer group marker 1, owner framing,
four-byte lengths/counts/references, exact EOF and independent CRC envelopes.
The eight structured tables are correctly scoped within each owner, with
typed type/term DAG sharing and goal/binding/document/proof references. Raw
and hashed features and complete premise/provenance evidence are retained.
The old string-table grammar is explicitly labeled legacy V1.

The patch changes only this format section of README-persistence-design.md.
It introduces no API, limit, corpus, test or speculative memory-implementation
claim. It is suitable to merge before the final runtime source freeze;
unchanged functional evidence does not need rerunning because of this edit.
