# Independent V2 encoder source review

Status: no blocking source findings; suitable for controlled integration and
focused compilation/testing. Actual SML compilation and execution remain
pending. This does not approve the complete V2 codec or public load path.

Reviewed the finite child source under
`.agent-files/task18-v2-encoder/.agent-files/v2-encoder-001/` against the
frozen encoder seam `07580a57d5d6950c24304eb47a5b137f00ca1444fd9922cb030ac72e4ddf1f05`
and DESIGN `df5b45fa177730e030543a4fe1bb8bf1a32e80fa1205c98b4e27f20398d978a7`.
Encoder SHA256:
`a460c38af4ee9e69d21380095bac473219fbd3d74959f655ab1236f98095c7b3`.
Fixture hooks SHA256:
`c88f74db5895bb0de7c7d5858237f0ba3900386b0275b718a688b18cefab133d`.
Fixture SHA256:
`abc1be20127015d4de443b04321cf59b8a95d01a6d4fe6e9609bac48af5fc077`.

## Correctness and canonical representation

Exact map keys decide equality throughout; feature hashes do not decide
atom, recipe or document identity. Processing the retained canonical local
goal DAG in its existing postorder preserves global first-use postorder
without unfolding shared terms/types. Types and terms retain separate ID
domains; local references explicitly check their sort and backward direction.
Goal source caching compares exact views, so equal goals shared across saved
and anonymous subjects converge to the same structured recipe.

Bindings correctly intern by compatibility/name/goal rather than descriptor
ID: legacy saved identity omits schema. The retained descriptor is the one
from first use, while each document retains its own complete descriptor and
authority/witness data. This matches the parent's announced binding
injectivity correction. Witness evaluation is cached once per full
compatibility/schema descriptor. Document keys retain descriptor, subject
variant and exact raw features; numeric features remain separate derived data.

Only atom IDs are lexically remapped. Every atom-bearing field is remapped,
including witnesses, type/constant names, binding names, raw features,
provenance and representative provenance. Other reference domains are left
unchanged. Serialized tags, table order, scalar/option/vector framing and CRC
match the frozen parser grammar. Row base bytes are exactly
`8 * (1 + premise_count)`; provenance framing remains separate, as in V1.

## Resources and integration scope

Frame-list cells, local reference arrays, new exact-key table entries, arena
vectors and copied atoms receive scratch reservations. Counts have explicit
caps, and combined type/term insertion shares the recipe cap. Traversal is
over stored bounded DAG definitions rather than expanded trees; map/index
operations and frame parsing spend work. The encoder checks retained state,
row and aggregate incidence quotas and uses existing bounded serialization
builders. Parent integration must retain the codec guard and its aggregate
accounting around the final writer workflow; this fragment does not install
an outer grouped writer or loader.

The private empty-owner encoder case is meaningful for grammar isolation;
it does not authorize empty owners in the public grouped format. Multiple
descriptor cases exercise symbolic construction, while public owner splitting
and mixed owner versions remain parent integration responsibilities.

## Fixture and evidence scope

Verified every receipt fragment, seam and overlay hash and independently
reconstructed the exact source-overlay composition and unchanged fixture
prefix plus appended fragment. Seven new assertions cover exact saved and
anonymous identities, inactive/schema variants, retained alias premises and
all provenance, global sharing, witness values/call counts, deterministic
envelopes, empty private arenas, colliding binary raw features and all term
forms with ordered hypothesis roots. Exact hooks compare materialized values
against the original observations rather than comparing only table counts.
They call the frozen parser/layout checker before materialization.

No native execution or build was performed for this review. The prepare
script checks assembly, pins, whitespace and lexical delimiter balance;
those checks cannot establish SML type correctness or passing assertions.
Final parser/binding-layout corrections, resource-boundary tests, public
roundtrips and retained/stamped workflow validation remain outside this
encoder-only source approval.
