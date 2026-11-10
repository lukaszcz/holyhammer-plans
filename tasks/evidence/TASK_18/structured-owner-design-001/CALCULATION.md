# One-input packed-owner admission calculation

Static calculation completed once, EXIT0, on the specified qualified M.delta:
26,619,754 bytes, SHA256
`6785fa0b206d2f11756e47d2941537d650f6ec412e061c1bc83eb64f899db883`.
Code follows aa4ba V2 scalar syntax; both CRCs, length boundaries, references,
scalar ordering/limits, graph depth and known8192 rows are checked. This is
not new theorem/authority qualification, a HOL run, or a timing experiment.

Local `/usr/local/bin/poly` is Poly/ML5.9.2. Its namespace reports no
Word32Vector or Word32Array, and Word8Vector exists. Use four packed Word8
bytes per field, not generic Word32.word vectors with an assumed4-byte cell.
The small plain-Poly query and transcript are retained separately.

## Exact M totals

| Quantity | Value |
| --- | ---: |
| atoms/types/terms | 43,939 /5,900 /172,223 |
| goals/bindings/documents/rows | 16,742 /8,550 /8,192 /8,192 |
| canonical keys K | 16,742 |
| sum emitted nodes V | 2,321,901 |
| sum fields F / hypotheses H | 5,669,262 /48 |
| traversal visits, including marked hits | 4,112,096 |
| sum/max canonical goal characters | 40,430,635 /18,884 |
| sum/max packed words | 12,735,465 /5,741 |
| sum/max P under original32+4W formula | 51,477,604 /22,996 bytes |
| sum/max honest Word8 allocation bound | 51,510,816 /23,000 bytes |
| old binding key characters | 7,601,987 |
| old document key characters | 83,235,365 |
| L, old complete-key characters | 90,837,352 |

Thus the profile's approximately2.3M count agrees here with emitted nodes;
it must still not be substituted for V without this traversal.

## Retained representation inequality

For each goal, W=6+H+3V+F. The proposed32-byte conservative vector header and
8-byte payload rounding give

`P_g = 32 + 8*ceil(4*W_g/8)`.

Directory `D_program=32+8G=133,968`; key-length vector
`D_length=32+8K=133,968`. Conservatively counting both gives

`sum(P_g)+D_program+D_length = 51,778,752 <= L = 90,837,352`.

The retained-size margin is **39,058,600 bytes**. This resolves the proposed
M packed-versus-old-key payload inequality for this specified representation.
It does not prove a future implementation uses only these components.
The rank and owner-key pointer vectors each cost another133,968 bytes but
already exist in the old owner; the length vector replaces its old text
pointer vector. Program-directory storage must remain explicitly charged as
metadata; inclusion in the retained inequality is also conservative.

The existing owner already retains the source wire through raw-feature
WireRefs, atom strings/vector and binding/document records. Borrow these exact
immutable values: wire26,619,754 bytes; atom characters3,220,637; atom pointer
vector351,544. They are not extra savings or new free credit. Drop decoded
types/terms/goals after program adoption; retaining those as well would need
additional accounting. Keep no old materializer or metered term getter.

Packed goal programs alone are **larger than canonical goal characters** by
11,080,181 bytes. The dominance depends on replacing complete binding/document
key strings and borrowing their existing raw atoms, not on compression of
goal text itself. It establishes no measured speed benefit.

## Separate scratch inequality

Sum old planning metadata is990,594,496 bytes, but this is sequential work,
not simultaneous storage. Its maximum is449,216. The largest simultaneous
old goal plan plus one new packed candidate is only472,216 bytes.

With the current compact-room formulas:

- F0=8192+2*(32+8K)=276,128;
- Q=2*(32+8K)=267,936;
- V0=(32+8A)+max(old_plan_metadata)=800,760;
- I=program directory=133,968;
- Pmax=23,000;
- C=16,384 is an explicit proposed cursor allowance, to be reserved and
  justified by the eventual fixed cursor implementation;
- R0 is the existing checked-row bound. Using operators<=types=5900 gives
  the conservative M bound R0<=7,079,680.

A sufficient admission condition is

`B + F0 + I + C + max(V0+Q+Pmax, R0+V0) <= 33,554,432`,

hence, conservatively for M:

`B + 8,306,920 <= 33,554,432`, or **B<=25,247,512 bytes**.

B is actual metered decoder scratch at the existing mode-admission point.
This pure calculation does not infer B from the profile or assert that M
passes that branch. The implementation must evaluate the predicate there and
choose the original Text path on denial before new row/owner effects.

The51.5MB of complete programs cannot be retained as scratch under32MiB.
They can become required authoritative identity values only after validation,
under the proved retained bound above; a partial one-goal candidate remains
charged scratch. Unused builder capacity, directories, cursor buffers and
traversal plans never receive that semantic transfer. Do not retain a separate
event tape or silently transfer existing traversal metadata.

Existing bounds remain distinct: source claim90,904,320<=285,212,672;
semantic payload91,863,676<=134,217,728; virtual expanded output286,867,438
<=2,147,483,647; maximum goal18,884<=134,217,728. Depths are13(type)/150(term).
The static size calculation does not authorize changing any debit order or
omitting validation/work/output checks.

Code, exact machine-readable counts, scratch substitution and receipt are
[calculate.py](calculate.py), [CALCULATION.json](CALCULATION.json),
[SCRATCH-BOUND.json](SCRATCH-BOUND.json), and [RECEIPT.json](RECEIPT.json).
Stop here for the root's architecture decision; no fast path is authorized.
