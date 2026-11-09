# Retained integration E003 source review

APPROVED. No remaining source or fixture findings.

Reviewed frozen SOURCE `53d1fbc9c0eeb1cf155a22fd8d4f542cafc7ed43c31ff9f0e8b12759a3f1e1de`, product `a3b01b46372dee5b5cbface37b339ac6edd99a7a7e7876a25f53f1f8d76f000f`, and factory-policy delta `1bf31914fdda5a5dbb69fd602eb4ac6a1d4dfa678035f88416bc18e6585b574b`. All eleven source pins and four integration-proof pins match their frozen bytes.

The only changes from E002 are the conservative optional registration-factory fee and corresponding private fixture accounting. Admission uses count <= (scratch_limit - 1024) div 8 and optional_cells(count + 124, 8), exactly 8*N + 1024 including its header; protected cleanup releases that exact fee. The new fixed allowance explicitly includes the complete source-getter, registration/action, replay, bulk-build/fallback and capture/cleanup factory chain. The same shared 32 MiB meter and optional refusal path remain. No mandatory quota, work debit, authority check, V1 behavior or admission order changes.

For N=3 the private capacity fixture now admits with exactly 1048 bytes, falls back with 1047 or zero, and checks exact cleanup and state parity. Its initial-charge and release hooks match the new product expression. The public selftest and all other nine prepared files are byte-identical to E002. Expected composition remains the original 352 ordered checks followed by cache five and bulk five, total 362.

The previously reviewed composition is preserved: the source-ID registration scope encloses both bulk selection and the same-row generic fallback; bulk NONE occurs only before registration, and exceptions after admission never retry partially accumulated data. Source IDs remain owner-local, complete original premises include pure facts, and the default ordinary adapter shares the original lazy policy. V1 remains the literal old no-meter fold. Inner bulk cleanup unwinds before outer flags cleanup, both before active projection. Returned state contains no mutable staging arrays or registration factories. Original semantic quotas, duplicate short circuit, provenance, collision authority, freshness fences and explicit restore debits remain intact.

Standalone cache 357 and corrected bulk 357 source/execution reviews remain separately scoped evidence. Historical unstarted preparations and the bulk fixture compile failure are preserved. This approval permits the ordinary combined 362 regression; actual combined execution and performance acceptance are still pending. No native execution was performed by this reviewer.
