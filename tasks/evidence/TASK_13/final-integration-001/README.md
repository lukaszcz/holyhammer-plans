# TASK13 final-source integration

`integration.tar.gz` retains the command, source hashes/check, final build log,
root/scheduler/NB selftest logs, and the two initial failure logs. The final
`bin/build -t --seq=tools/sequences/upto-parallel` completed successfully on
an isolated overlay above the corrected TASK12 runtime and prior TASK13 build
products. The forced root selftest passed in 965 s, followed by passing scheduler
and NB selftests; the post-run source hash check passed.

The first attempt stopped at h4pedant on nine overlong TASK13 source lines and
temporary timing fixtures present in the reused private runtime upper. The
source was reformatted only and the temporary fixtures excluded inside the
build overlay. The next attempt stopped on an incomplete generated
selection-test theory in that private upper; fixture `.hol` directories were
excluded in the overlay. Its failed root target was explicitly removed before
the final run, so the passing root result is a real rerun rather than reuse of
the failed log. These failures and their causes are retained in the archive.
