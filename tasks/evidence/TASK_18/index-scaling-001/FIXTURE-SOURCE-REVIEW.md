# Independent scaling fixture source review

Status: APPROVED corrected fixture002 for combined 306 validation. The frozen
fixture001 selector finding is closed; no remaining findings.

Verified fixture002 SOURCE.json
`1b2fd082f68cac9f191cc30b946476f5d319ce05a2a1d026e105770eb8134334`,
hook `c58452464f5a009c777dfd5eb637705678d7f29cf1a5a3fadd050e8b27d98405`
and correction `d14c5566176a43319e8f5e6031558d57f5822a74961c00af6a82b9d6d5356668`.
All seven manifest pins match; other fragments are byte identical to the
preserved fixture001. Its two invalid nested #remember selectors were reported
immediately and corrected to actual `#remember index 512` calls before native.

The previous five hook tests change only two room constants 2200->2224,
matching 2080 buckets+96 registration+48 one hash/ID entry. Their assertion
fragment is byte identical. Existing 304 assertion bodies remain unchanged;
two new assertions exercise the real helper rather than a mirrored algorithm.

The hints test uses 0/256/512/768: identical low 8 bits but distinct full hashes.
An exact miss must perform zero equality callbacks; a hit exactly one.
Forcing all full hashes equal instead requires four miss comparisons and a
real exact hit, proving hash matches cannot establish identity.

The growth test requires actual capacity 256->512->1024 and prefix 512->513->1025,
exact results for all 1025 indexed values, an earlier ID for a suffix duplicate,
and a distinct unindexed suffix lookup/miss. A separate real mandatory
reservation leaves only 48 bytes: optional resize must fail without evicting
the valid index, while one real entry still fits. Lookup and close accounting
must remain correct afterward.

The fixture-only staged step injection preserves both actual owner/aggregate
debits and raises after them. Countdown 10 reaches actual Array.tabulate
initialization after resize precharge and before publication. The assertion
requires Interrupt, unchanged old capacity/prefix/scratch, increased peak and
spent work, then a normal successful resize/recovery. It does not introduce
a product flag/API or replace helper behavior.

No limit, corpus, semantic oracle, prior assertion or public signature is
weakened. Expected scope is 304 existing checks plus two new checks. No native,
build or separate checkpoint was performed; final integration/execution must
use this corrected freeze and the actual reviewed helper.
