# Independent review: native SHA-256

PASS for the corrected source and focused functional evidence. No product
findings remain. This is not TASK18 performance or integration acceptance.

Reviewed component `efd0baf12f9687b345f2a6d205209a224464b3fb`, the two-file
repair against worktree base `881dc8a0d6` (the exact
`9f7495a17d` core seam). The product SHA source is
`929ee082c2b0bfaf6fd970dce2a904ae6576e7d00422ca4736b1bdd74d7de8dc`;
the postkernel selftest is
`3bbdcf184dce85e2e44ad079bd69db4b77b8489d976419230856bf445ad3be3d`.
Root and HolyHammer AGENTS.md, TASK18 and the relevant plan requirements
were considered. `git diff --check` passes.

One algorithm functor serves both representations. The original two-limb
operations remain unchanged apart from the identity `fromPair` adapter.
Native operands stay in the unsigned 32-bit range: addition and left shift
mask their results; bitwise operations, right shift and xor with the mask
preserve the range. The mask and constants use only 16-bit literals, so
initializing the unused native backend on a 31-bit host cannot raise a word
conversion overflow. The once-only selector chooses the old limb backend
there. This portability argument is source review, not a claim of an actual
31-bit runtime test. The public signature, byte limit, padding, digest
format, error behavior and Interrupt propagation are unchanged. The top-level
functor follows Standard ML module grammar; its backends remain local.

Corrected attempt002 is one completed focused run: primitive exit0, no
timeout, 5.472149 seconds and269964KiB maximum RSS. Its27 successful labels
represent25 known-answer inputs evaluated by all three digests (native,
forced new limbs and original limbs), the over-limit rejection evaluated by
all three, and270 differential inputs. The exact16MiB boundary ran because
`HOL_SHA256_LONG_SELFTEST=1`. Independently verified all12 newly added binary
vectors with Python hashlib. Read back all9 frozen inputs; verified that the
forced-limb source changes only its exported structure name and backend
selector, and that the legacy source changes only its exported name.
The initial syntax failure with zero assertions remains in attempt001.
All27 retained stage files and four borrowed tool/Overlay identities read
back correctly; the frozen component worktree is clean. Attempt002 RESULT
is `8db529b6cfe51c63fc186a0c56e25ac7c6a5d3fdfc233ab721bd8519a79c3611`.

The generated `selftest.exe` shell wrapper ignores appended heap arguments.
Its actual child is A/bin/hol with `--gcthreads=1 run --poly` and the four
declared modules, using the runtime's default heap settings. Therefore this
is functional coverage, not a controlled4096MiB performance experiment.
The fixed1MiB sample (old.123357s/native.019129s) is descriptive only.
No unchanged rerun is needed to correct that evidence description.

Audited attempt002 hashes:

- SOURCE.json: `0b2888fc24d362559421318b0231343af15bd5ea297646012a35b6da0e212d71`
- EXIT.json: `22e65f011148d2a8ad32c41de82de4684b32aca5ce5bf628b53143afeadfde97`
- run.log: `2486bd45a4ffbf9ece91e7e5e5957d922a84ec3386ec39a6bdda397d38f354db`
- repair.patch: `db8d2abfdf02065e84fd7aab9e4b1936f9cfbeb764e6d0653a88aa1c81362a1e`

The affected core/library build, fresh runtime binding and final TASK18
engineering and public-workflow gates remain required at integration.
