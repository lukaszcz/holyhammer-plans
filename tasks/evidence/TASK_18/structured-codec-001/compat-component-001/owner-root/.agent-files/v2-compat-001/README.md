This is an appended compatibility fixture, frozen from compat-seam-001.
It contains 83 mandatory assertions in addition to the unchanged legacy195
prefix. If the parent's seven encoder checks are also appended, the complete
focused fixture should produce 285 assertions; this fragment alone gives 278.

Append `fixture.sml` inside the existing selftest structure after every
legacy check. All contexts are fresh at that point. `fixture-hooks.sml`
contains read-only state/stamp inspection and logical-size comparison hooks;
its comment lists the fixture signature additions. Insert those hooks after
the stored helpers. The parent owns the promised V2 writer/probe wrappers and
all decoder, certificate, resource, authority and admission implementation.

The fixture checks public V1/V2 projection/retained parity, exact identity
strings, count rows and DF, NB rank, pure and aliased premises, provenance,
mixed owners/schema descriptors, optional authority, refresh/reactivation,
stamps, representative ordering, retained byte identity and mixed V1/V2 inner
payloads. Logical owner sizes are compared against actual legacy encoding,
including exact equality between control atoms and structured identities.

The raw binary packer builds independent inner02 and grouped outer02 owners
with valid CRCs. Positive controls load those independently packed owners.
Negative cases cover references, sorts, application domains, binder scope,
shared bound nodes under distinct environments, canonical hypotheses/rows,
unused/duplicate tables, schema-independent binding identity, features and
their hash collisions, provenance, incidences, base bytes and stamp fields.

Resource cases include small valid symbolic controls, exponential unfolded
type work, exact type depth, 8192 valid observations/documents and count+1,
u32-max declared counts, feature and premise caps. A <1MiB shared-goal owner
expands beyond the existing semantic payload cap: it must specifically raise
Resource "semantic state" before canonical allocation, as the parent promised.
The stronger 134MiB semantic cap precedes the 285MiB logical wire cap. The
depth case specifically requires Resource "type depth".

Every promised probe tag must fire for Interrupt, Fail and Context.restore
tests. None is skipped. Recovery compares fresh decodes and existing immutable
states. Actual namespace ABA writes run through the authority fixture's
generation hook and persistence contexts, while proving that the environment
pointer and mutation serial agree. Their callbacks run before the ensuing
real fence; the parent must preserve that placement.

Run `python3 check-source.py` for source identity, style, delimiter and fixed
assertion-count checks and source-only fixture assembly. No native execution,
runtime copies, parent source edits, driver edits or builds were performed.
The seam's decoder is incomplete: root review and a separate lane grant must
precede native use after the parent wires the full pipeline.
