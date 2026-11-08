The encoder fragment belongs inside `Codec`, after `V2Syntax` and before
`decode`. `build_v2 meter witness state` exposes the symbolic arena;
`serialize_v2 arena` writes the exact frozen physical grammar;
`encode_v2 witness state` returns the complete HHDLTA02 owner and CRC.

Saved binding identity omits schema. Bindings therefore intern by
compatibility/name/goal and retain the descriptor from their first use.
Documents retain their full descriptor and exact raw feature vector; their
uniqueness key omits numeric features. Atoms alone are lexically reordered.
Other tables follow first-use postorder of canonical source observations.

`fixture-hooks.sml` is a fixture-only export to insert after `Codec`.
Its trailing comment contains the corresponding fixture signature addition.
`fixture.sml` appends inside the existing focused selftest structure. It
checks exact materialization, grammar/layout acceptance, global sharing,
aliases, representative/all provenance, inactive descriptors, schema-shared
saved identities, optional witnesses, empty owners, colliding binary raw
features, all term forms and ordered hypothesis roots.

Run `python3 prepare.py` for source-only assembly into `overlay/` and a
SHA256 receipt. This checks the frozen seam and unchanged A92 fixture prefix,
whitespace and lexical delimiter balance. It does not compile SML. The
overlay is finite source only, with no runtime, heap or build output. Root
owns review, native validation and integration into the complete codec path.

No outer/stamp/default-writer/public-decoder code or production signature is
changed by these fragments. No performance result is claimed.
