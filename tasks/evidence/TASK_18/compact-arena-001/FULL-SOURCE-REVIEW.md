# Independent assembled compact source review

Status: APPROVED final source003 for 312 validation. Both fixture findings
are closed on exact frozen deltas below. No production, integration-seam or
fixture source finding remains. Actual passing execution and retained-M
validation remain required.

Verified source001 SOURCE.json
`d1170b1b212fe0b2b150f821c10a3ae61dbae287e879fbb97e1daa7d50e794ed`,
all seven source/fixture pins, product
`36983be56ed92ba555f708864a38cf4e81cb23c059ef0647faaec2e9de19a4e0`,
driver 9fda9236 and selftest a38005a9. Reused the exact core001 and rawref001
reviews. The core-to-assembled production diff is exactly the reviewed raw
view patch with its materializer context adapted to scalar caches; no other
production change is introduced. Span bounds, term getter lifetimes, owner
wire retention, current fences and certificate close paths remain as reviewed.

Independently checked the entire old 306 assertion body is unchanged and six
assertions are appended. The raw hook appears once with exactly the agreed
terms=table terms to terms=terms adaptation; its three-assertion fragment
appears once unchanged. Executed only the finite text preprocessor against
temporary source copies: every real transformation anchor succeeds. No native
compiler/test was run by this review.

The three core assertions use actual helpers. Term access checks both bounds,
read-work growth, unchanged scratch, deterministic fixed-shape reads and eager
bad backward-reference rejection. Materializer checks interleaved goal sizes,
node-list traversal/releases, repeated text/size memoization and actual
Interrupt/recovery through the metered step seam. The inherited 306 assertions
provide the broad independent canonical/semantic behavior checks; the new
getter consistency comparison alone is not an independent recipe oracle.

Open finding: the symbol test increments test_v2_evictions from clear_symbols
both on mandatory eviction and ordinary owner close. Its positive count can
therefore pass solely from close even if the forced reserve never occurs or
evicts only another optional index. The current assertion does not isolate
the advertised mandatory-eviction path. Reported immediately to root and
implementer. Correct the staged-only hook to observe symbols=NONE and zero
symbol charge immediately after the forced reservation and count that forced
event separately; keep restored-state parity. Preserve frozen source001.

STATIC's actual-M fixed retention/headroom numbers are explicitly marked as
not a full peak proof. Their precise derivation and later temporary/optional
phases must remain distinct from actual decoding. Unchanged limits and a
successful old fixture prefix cannot establish M fit. Exact retained005 M
native validation remains required after source/test closure.

Independently verified M-FIXED-FORECAST.json
`06b2189cf90f9971301a4066f48b51b26f1bc6c356397166714c9f63b7505045`
against actual M counts and every stated formula/sum: new raw retention
21,225,365; partial fixed retention29,252,965; headroom4,301,467. The complete
optional symbol memo5,699,968 cannot fit after these fixed charges. This
partial forecast correctly excludes later arity/goal/index/list allocations
and does not assert full peak fit or remove their mandatory reservations.

Source002 follow-up: independently verified SOURCE
`bae239b1d0c181f564536c7ce978a5f894c4195980d2468b6d9bd78e9e017b06`,
all seven pins and exact test-only driver delta
`82a4f12f6a172a218ba25ab4c64cda063f63093385c15218ca08aa47f47ef49a`.
Product36983be5 and selftesta38005a9 remain byte identical. The original
false-positive finding is semantically closed: normal-close counting is
removed, the forced reservation immediately checks symbols absent and charge
zero, and only that successful event increments the returned counter; the
wrapper also requires the trigger was consumed before restoring it.

A second concrete compatibility finding was reported promptly: the inserted
predicate Option.isNone is absent from the configured basis. Root confirmed
native002's actual compiler error at staged line3736, exit1 with zero
assertions. That frozen source/run remains retained. A fresh source003 using
the portable not(Option.isSome ...) predicate is pending exact-delta closure;
there is no further production/source scope change to review.

Final source003 closure: independently verified SOURCE
`f0f36d1a44a8f20e9c387e0840f03f65d596649631097ab1b4e7d86a482bdc19`,
all seven pins, all six non-driver files unchanged from002, and exact patch
`a9a0f08152558281918da00c5b7f4d6716f1cc62f6d14d2a75b5bd784867bfb6`.
The only driver change is Option.isNone (!symbols) to
not (Option.isSome (!symbols)). This uses the established basis predicate
and preserves all forced-event counting, immediate zero-charge/absent-array
checks, trigger consumption and restored-state parity. The compatibility
finding is closed. Product36983be5 and all312 assertion bodies remain exact.
This closes source review without another native run by the reviewer.
