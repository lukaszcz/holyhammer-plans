Native SHA-256 changes only the word representation. One TheorySHA256Fn
implements the existing compression/padding/hex algorithm. Native unsigned
values stay below2^32: addition and left shift mask to32bits, bitwise inputs
already satisfy that invariant, and right shifts cannot create higherbits.
Every constant is formed from16bit limbs, so unused native structures also
initialize without overflow on31bit implementations. Word.wordSize selects
one digest function once; the original pair-of-limbs implementation remains
the fallback. No signature/limit/exception handling changes or FFI are added.
StandardML functors are top-level, so the single implementation functor has
a helper name; concrete backend structures remain local. This does not
change the public TheorySHA256 signature or add a theorem-valued binding.

The existing postkernel selftest gained12 independently calculated binary
vectors. Focused attempt002 uses its SHA prefix, checks each25knownanswer
cases against public/native, forcednewlimb and originallegacy digests, tests
the16MiB boundary and all3overbounds, and compares270fixed binary lengths.
The failed001 local-module syntax attempt had zero assertions and is retained.

The generated selftest.exe shell launcher does not forward appended heap
arguments: actual focused checks use its default heap and explicitGC1. This
is correctness evidence, not a controlled latency comparison. The one fixed
1MiB micro measurement is descriptive and cannot satisfy TASK18 latency.
Core/library integration and final workflow/full engineering acceptance
remain root responsibilities; no whole-task completion claim is made here.
