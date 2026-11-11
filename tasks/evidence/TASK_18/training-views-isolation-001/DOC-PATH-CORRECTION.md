The first A cherry-pick was aborted after a distinct-type conflict:
AGENTS.md is a tracked symlink to local CLAUDE.md, while the first isolated
seam had dereferenced it. No failed merge or source change remains in A.
Corrected branch starts at origin/develop, binds exactAab48 blob types, and
changes CLAUDE.md instead. Its documentation bytes equal the previously
reviewed AGENTS snapshot; selftest, Holmakefile and README bytes are exact.
The symlink type/target stays unchanged. No protected external config is
written. Original component/review/patch/proof remain in the before-docpath
archive. No native or expensive body rerun is required for this correction.
