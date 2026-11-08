# Independent actual M charge-accounting review

Status: VERIFIED bounded diagnostic model, not decoder qualification or heap
measurement. Cache-only compaction cannot repair the first failing phase.

Verified RESULT.json
`6922fe8b411898a7053f742a01583bf6f3ceafe28cbf18e745676fb3b84d94ab`,
all four local artifact pins, retained M input
`6785fa0b206d2f11756e47d2941537d650f6ec412e061c1bc83eb64f899db883`,
original R script/result pins and exact finite script delta. Independently
checked the checksum/parse slice is 7684 bytes, byte identical in the old R
source and current A 017d5236/b1462b07, with SHA
`168f42d56b295e056fd91db4118f9b437f94fa9aa13d7701c9804f0978f89bce`.

Reviewed the model against actual parse reserve/release order: table staging
56*n+32 then release48*n, retained typed payloads, nested vectors and signed
text temporary release. Replayed only the frozen model's read-only body,
omitting its output-writing tail; its complete computed result exactly
matches M-PARSE-SCRATCH.json. This launched no native decoder and wrote no
accounting result or original R artifact.

For the actual M bytes, the first modeled failing reservation is
documents.raw at offset 21,057,366: 33,545,981 live + 9,776 requested =
33,555,757 > 33,554,432 by 1,325 bytes. Materializer is not reached under this
limit. Recorded counts include 5,900 types, 172,223 terms, 16,742 goals,
8,550 bindings, 8,192 documents/rows and 888,021 raw/numeric feature edges.

The model deliberately continues after recording that failure to collect all
counts. Its 38,827,389 complete raw retention and 39,221,069 global peak are
hypothetical totals with the failed guard ignored, not an executed trace or
usable budget. The later 7,843,008 fixed materializer bytes are also
unreached. The interpretation accurately distinguishes these quantities and
does not call global-peak-minus-final-retention a maximum transient burst.

These results justify repairing raw arena storage before assessing compact
materializer arrays. They do not validate semantics of the retained M wire,
prove later-phase fit, or replace actual decoding of that exact artifact.
