Independent private reader-prefix preparation review: approved; no findings.

SOURCE.json SHA-256:
`058a087d1f98ad380253c185090f41e584bb2e1327834c52a63750ebe4592435`.
Declared prep, generated, helper and configuration/tool pins match. Actual
thirteen source inputs equal retained copies at clean A revision
c28ea7724e588affb1db70a860fb7408e2949f37. The unchanged generator's single
successful invocation uses actual A as its source root without adaptation.

Exactly four of thirteen generated outputs change relative to the approved
updated-reader prefix: HOLSource.sig/sml and QUse.sig/sml. The parser files
are exact current A sources; QUse receives the established instrumentation.
The other nine outputs and all clock, FFI, thread-guard, ordinary transport,
mapping and accounting helpers remain byte-identical. Their qualification
is reusable without repeating it.

The launcher differs only by its new private prefix path. Its override list
selects current generated core files and retains ordinary source resolution
for other modules. Both ordinary helper ui/uo pairs are correctly relocated
to their local source paths, with the existing Exn dependency preserved.
No old launcher, model, heap or claimed native-output identity is copied.

The three declared commands retain the bare Poly export, polyc link and
--poly code-only zero-state route with one GC thread, 4 GiB limit and
600-second bounds. Poly/polyc and finite configuration inputs match their
pins. The restart fixture is byte-identical to the accepted five-check
source, with the recipe selecting only the new launcher/zero-state paths
and a fresh unique temporary working directory after root's grant.

Native outputs do not yet exist. This is source-preparation approval only;
actual export/link/zero-state execution and all five restart checks remain
required. No native command, prefix build, inventory or repeated clock/tool
qualification was performed by this review. TASK18 acceptance remains open.
