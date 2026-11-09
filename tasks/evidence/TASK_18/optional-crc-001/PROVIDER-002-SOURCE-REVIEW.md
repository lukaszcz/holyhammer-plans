# Optional CRC provider 002 correction review

The original broad exception-catch group is corrected. One additional root-validated classifier fix remains before approval.

SOURCE `0d60d69b474d991017ff3b0cef1ef3824f7e34be7f56e63e88ee89f1bb5f7bae` and four pinned files checked. Typed OS.SysErr fallback now permits only ENOENT/ENOTDIR; unavailable symbol handling requires the exact requested-symbol prefix plus a known missing reason. Explicit forcing resolves all three symbols before FFI builders, invocation and conversion, which lie outside availability catches. All other provider behavior from the completed001 review remains unchanged.

Remaining finding: native_crc32_missing_library searches known reason substrings across the entire message including canonical path. For path `/tmp/No such file or directory`, the resource message `Loading </tmp/No such file or directory> failed: Cannot allocate memory` incorrectly selects absence. Root validated classification of only the suffix after the exact matched loader prefix. Preserve002 and correct this one function in003; no additional finding in the finished delta pass.

Provider lifecycle/span/ABI/chunk/allocation facts remain as reviewed in PROVIDER-001-SOURCE-REVIEW.md. Full caller scratch/attribute release ordering, Lock metadata and actual backend dependency identities remain pending wiring/execution gates. No native run, A edit or inventory performed.
