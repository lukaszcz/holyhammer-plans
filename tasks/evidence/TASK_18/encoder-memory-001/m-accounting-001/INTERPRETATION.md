The actual retained M wire is 26,619,754 bytes, SHA2566785fa0b...db883.
This is a read-only wire-layout and source-charge model, not a decoder run,
semantic acceptance, authority qualification or physical heap measurement.

Raw parsing does not fit the unchanged33,554,432-byte scratch limit. Its
first modeled failing reservation is documents.raw at absolute wire offset
21,057,366:33,545,981 live +9,776 requested =33,555,757, exceeding by1,325.
The model continues accounting after recording this first failure so every
table count remains available. The resulting38,827,389 retained and
39,221,069 global peak are hypothetical complete-layout charges with that
failure ignored. They are not an executed parser trace or a usable budget.

The late peak belongs to rows.premises. No peak-minus-final-retained value is
claimed to be the maximum transient allocation. In particular, table-local
list/vector staging has its own larger intermediate charges.

Materializer fixed arrays alone would add7,842,912 bytes from the requested
32*(types+terms)+64*(goals+bindings+documents) formula, plus96 bytes for the
three cells headers, totaling7,843,008. The hypothetical first materializer
reservation is5,699,968 epoch-mark bytes, after38,827,389 retained raw bytes.
That stage is not reached under the actual raw parser limit. Compacting only
these later arrays cannot repair the first raw parsing failure.

The checksum/parse source slice is byte-identical between the retained
producer001 source used for the R model and current A017d5236. The model's
reserve/release grammar and ordering are unchanged. The new invocation uses
the actual M wire hash and no linear R-to-M extrapolation. Original R source,
result and correction remain unchanged. No native process was launched.
